import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../activity/activity_models.dart';
import '../activity/activity_repository.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../network/api_transport_types.dart';
import '../widgets/pet_location_pin.dart';
import 'devices_collar_common.dart';
import 'devices_common_actions.dart';

/// 只放**值语义且稳定**的字段：`homePets` 这类 `List` 每次首页刷新都是新实例
/// （`List` 的 `==` 是同一性判断），放进 family key 会让地图 provider 在一轮
/// 刷新里反复重建、把已加载的定位 / 轨迹 / 大头针全部清零重来。头像改由
/// `petAvatarThumbRepositoryProvider` 按 petId 取，这里不再需要宠物列表。
typedef CollarLocationArgs = ({
  String petId,
  String license,
  DeviceLocation? initialLocation,
  DeviceFailure? initialLocationFailure,
});

/// 地图页「定位宠物」提示条的阶段（体表温度胶囊下方那一条）。
///
/// 用户口径 2026-12-02：点「宠物定位」后先常驻「正在定位宠物…」，后端接口
/// 返回 200 受理后改成「宠物位置已刷新」，停留一小段再隐藏；每次点击重来一遍。
enum CollarLiveLocationPhase {
  /// 没有进行中的定位：提示条隐藏。
  idle,

  /// 已触发、等后端受理（设备随后才上报坐标）。
  locating,

  /// 后端已受理（200）：提示条显示「宠物位置已刷新」。
  refreshed,
}

final class CollarLocationState {
  const CollarLocationState({
    this.loading = false,
    this.refreshing = false,
    this.track,
    this.failure,
    this.liveLocation,
    this.liveRefreshing = false,
    this.liveLocationPhase = CollarLiveLocationPhase.idle,
    this.liveCityName,
    this.resolvingLiveCity = false,
    this.deviceCityName,
    this.resolvingCity = false,
    this.liveOffline = false,
    this.alarmPending = false,
    this.pinIconBytes,
    this.pinIconResolved = false,
    this.noticeSequence = 0,
    this.notice,
  });

  final bool loading;
  final bool refreshing;
  final ActivityGpsTrack? track;
  final ActivityFailure? failure;
  final DeviceLocation? liveLocation;
  final bool liveRefreshing;

  /// 「定位宠物」提示条的阶段；只在切到 [CollarLiveLocationPhase.refreshed]
  /// 之后停留一小段再回到 [CollarLiveLocationPhase.idle]。
  final CollarLiveLocationPhase liveLocationPhase;
  final String? liveCityName;
  final bool resolvingLiveCity;
  final String? deviceCityName;
  final bool resolvingCity;
  final bool liveOffline;

  /// 声光报警命令是否正在发送（防连点）。
  final bool alarmPending;
  final Uint8List? pinIconBytes;
  final bool pinIconResolved;
  final int noticeSequence;
  final String? notice;

  CollarLocationState copyWith({
    bool? loading,
    bool? refreshing,
    Object? track = _unset,
    Object? failure = _unset,
    Object? liveLocation = _unset,
    bool? liveRefreshing,
    CollarLiveLocationPhase? liveLocationPhase,
    Object? liveCityName = _unset,
    bool? resolvingLiveCity,
    Object? deviceCityName = _unset,
    bool? resolvingCity,
    bool? liveOffline,
    bool? alarmPending,
    Object? pinIconBytes = _unset,
    bool? pinIconResolved,
    int? noticeSequence,
    String? notice,
  }) {
    return CollarLocationState(
      loading: loading ?? this.loading,
      refreshing: refreshing ?? this.refreshing,
      track: identical(track, _unset) ? this.track : track as ActivityGpsTrack?,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as ActivityFailure?,
      liveLocation: identical(liveLocation, _unset)
          ? this.liveLocation
          : liveLocation as DeviceLocation?,
      liveRefreshing: liveRefreshing ?? this.liveRefreshing,
      liveLocationPhase: liveLocationPhase ?? this.liveLocationPhase,
      liveCityName: identical(liveCityName, _unset)
          ? this.liveCityName
          : liveCityName as String?,
      resolvingLiveCity: resolvingLiveCity ?? this.resolvingLiveCity,
      deviceCityName: identical(deviceCityName, _unset)
          ? this.deviceCityName
          : deviceCityName as String?,
      resolvingCity: resolvingCity ?? this.resolvingCity,
      liveOffline: liveOffline ?? this.liveOffline,
      alarmPending: alarmPending ?? this.alarmPending,
      pinIconBytes: identical(pinIconBytes, _unset)
          ? this.pinIconBytes
          : pinIconBytes as Uint8List?,
      pinIconResolved: pinIconResolved ?? this.pinIconResolved,
      noticeSequence: noticeSequence ?? this.noticeSequence,
      notice: notice ?? this.notice,
    );
  }

  static const Object _unset = Object();
}

final class CollarLocationControllerNotifier
    extends Notifier<CollarLocationState> {
  CollarLocationControllerNotifier(this.args);

  final CollarLocationArgs args;

  RequestCancellation? _cancellation;

  /// _livePollGeneration 是本轮"触发 + 轮询"的代号：新一轮开始或页面销毁时自增，
  /// 旧的轮询循环发现代号变了就退出，避免把手动刷新/离开页面后的结果写回 state。
  int _livePollGeneration = 0;
  bool _disposed = false;

  /// 「宠物位置已刷新」的停留计时（见 [_markLiveRefreshed]）。
  Timer? _livePhaseResetTimer;

  /// 「宠物位置已刷新」在提示条上停留多久：够读一眼，又不至于挡住地图。
  static const _refreshedPhaseHold = Duration(milliseconds: 1500);
  bool _initialized = false;

  /// 这台项圈是否已经绑定宠物。
  ///
  /// 设备位置是 license 维度（`last_report` 不需要 petId），今天的轨迹、轨迹日历
  /// 以及 `location/refresh` 的 `petId` 仍是宠物维度。未绑定时整条宠物链路跳过，
  /// 只保留「设备最后一次上报的位置」，不给用户弹 400 / 404 的错误。
  bool get _hasPetId => args.petId.trim().isNotEmpty;

  @override
  CollarLocationState build() {
    ref.onDispose(() {
      _disposed = true;
      _livePollGeneration++;
      _livePhaseResetTimer?.cancel();
      _cancellation?.cancel();
    });
    return CollarLocationState(
      liveOffline: isCollarLocationOfflineFailure(args.initialLocationFailure),
    );
  }

  void initialize({required double pixelRatio}) {
    if (_initialized) return;
    _initialized = true;
    final initial = args.initialLocation;
    scheduleMicrotask(() {
      unawaited(_loadPinIcon(pixelRatio: pixelRatio));
    });
    if (initial != null) {
      scheduleMicrotask(() {
        state = state.copyWith(liveLocation: initial);
        unawaited(_resolveLiveCity(initial));
      });
      return;
    }
    // 入口已预取过实时位置但失败（离线等）：地图页仍自己再调一次实时定位
    // 接口——设备离线时后端也会返回最近一次缓存 GPS，成功则直接展示设备
    // 定位 + 宠物大头针；仍失败再回退今日轨迹/手机定位。非离线错误已在
    // 入口提示过，这里不重复 toast。
    if (args.initialLocationFailure != null) {
      scheduleMicrotask(() {
        unawaited(_resolveLiveOrTrackFallback(notifyFailure: false));
      });
      return;
    }
    // 与项圈卡片「地图」入口一致：进入地图先尝试实时定位，成功直接
    // 展示实时地图；失败（含离线）再回退加载今日轨迹地图。
    scheduleMicrotask(() {
      unawaited(_resolveLiveOrTrackFallback());
    });
  }

  Future<void> _resolveLiveOrTrackFallback({bool notifyFailure = true}) async {
    state = state.copyWith(loading: true);
    // 先铺"最后一次已知定位"（纯读库，实测 ~300ms），再后台"触发 + 轮询"。
    //
    // 为什么不在入口等实时定位：这条链路会真的触发设备定位，几米 A64 类设备要等
    // 搜星超时再回落基站/WiFi，实测 7~9 秒（2026-09-18 真机日志：8909ms）。
    // 现在把"下发"与"读结果"拆开：下发只等设备受理（实测 0.5~1.3s），
    // 坐标由设备上报后落时序库，客户端按固定节奏轮询最后一次上报，
    // 因此入口不会被设备耗时挡住，轮询也随时可以取消。
    await _loadLastKnownPosition();
    if (_disposed) return;
    // 未绑定宠物：位置只能来自设备最后一次上报（`last_report` 是 license 维度）。
    // `location/refresh` 与老的 `location` 目前都要求 petId，硬发只会拿到 400，
    // 再回退老接口仍是 400，用户看到的是「定位请求参数有误」。这里直接不进实时
    // 定位链路，等用户绑定宠物后重新进入页面再走；后端把 petId 改成可选后，
    // 去掉这里与 `_triggerAndPollLiveLocation` 里的两处守卫即可恢复
    // 「进地图自动触发定位」。
    if (!_hasPetId) return;
    unawaited(_triggerAndPollLiveLocation(notifyFailure: notifyFailure));
  }

  /// 用设备最后一次上报的定位铺首帧；没有历史定位时回退今日轨迹地图。
  Future<void> _loadLastKnownPosition() async {
    final license = args.license.trim();
    final repository = ref.read(deviceRepositoryProvider);
    if (license.isNotEmpty && repository is DeviceLastReportRepository) {
      // 与 devices_common_actions 一致：provider 的静态类型是 DeviceRepository?，
      // 与 DeviceLastReportRepository 无继承关系，需要显式转换后再调用。
      final lastReportRepository = repository as DeviceLastReportRepository;
      final result = await lastReportRepository.getLastReport(license: license);
      if (_disposed) return;
      switch (result) {
        case DeviceSucceeded<DeviceLastReport?>(:final value):
          if (value != null) {
            final location = DeviceLocation(
              latitude: value.latitude,
              longitude: value.longitude,
              occurredAt: value.ingestedAt ?? value.reportedAt,
            );
            state = state.copyWith(loading: false, liveLocation: location);
            unawaited(_resolveLiveCity(location));
            return;
          }
        case DeviceFailed<DeviceLastReport?>():
          // 历史定位读失败不打断首帧：继续走今日轨迹兜底，实时刷新仍在后台进行。
          break;
      }
    }
    await _loadTrack();
  }

  Future<void> _loadPinIcon({required double pixelRatio}) async {
    if (!collarShouldUseAmap || !ref.read(amapAvailableProvider)) {
      state = state.copyWith(pinIconResolved: true);
      return;
    }
    // 只凭 petId 取缩略图（见 `network/pet_avatar_thumb_repository.dart`）：
    // 不再依赖宠物列表是否已返回，也不再被签名地址轮换打断。
    final avatarBytes = await ref
        .read(petAvatarThumbRepositoryProvider)
        .bytesFor(args.petId);
    if (_disposed) return;
    final bytes = await renderPetLocationPinIcon(
      pixelRatio: pixelRatio,
      avatarBytes: avatarBytes,
    );
    if (_disposed) return;
    state = state.copyWith(pinIconBytes: bytes, pinIconResolved: true);
  }

  Future<void> refresh() async {
    if (!_hasPetId) {
      await _reloadLastKnownPosition();
      return;
    }
    if (state.liveLocation != null) {
      await _triggerAndPollLiveLocation();
      return;
    }
    if (state.refreshing) return;
    await _loadTrack(userRefresh: true);
  }

  Future<void> refreshLiveLocation() => _triggerAndPollLiveLocation();

  Future<void> retry() async {
    if (!_hasPetId) {
      await _reloadLastKnownPosition();
      return;
    }
    await _loadTrack();
  }

  /// 未绑定宠物时的「刷新 / 重试」：只重读设备最后一次上报（license 维度），
  /// 不碰任何宠物链路，也不弹错误提示。
  Future<void> _reloadLastKnownPosition() async {
    if (state.refreshing) return;
    state = state.copyWith(loading: true, refreshing: true, failure: null);
    await _loadLastKnownPosition();
    if (_disposed) return;
    state = state.copyWith(loading: false, refreshing: false);
  }

  /// 触发项圈一键报警（真实设备命令，pending 防重复点击）。
  /// 返回是否发送成功，供页面决定是否展示报警闪烁大头针。
  Future<bool> playAlarm() async {
    if (state.alarmPending) return false;
    final license = args.license.trim();
    if (license.isEmpty) {
      _notify(ref.read(deviceMessagesProvider).collarNoDeviceNotice);
      return false;
    }
    final Object rawRepository =
        ref.read(deviceRepositoryProvider) ?? const PreviewDeviceRepository();
    final CollarAlarmRepository alarmRepository;
    if (rawRepository is CollarAlarmRepository) {
      alarmRepository = rawRepository;
    } else {
      alarmRepository = const PreviewDeviceRepository();
    }
    state = state.copyWith(alarmPending: true);
    final result = await alarmRepository.playCollarAlarm(license: license);
    if (_disposed) return false;
    state = state.copyWith(alarmPending: false);
    switch (result) {
      case DeviceSucceeded<DevicePlayAlarmResult>():
        // 成功不弹 toast：报警状态由地图上的红色报警大头针承接。
        return true;
      case DeviceFailed<DevicePlayAlarmResult>(:final failure):
        if (failure.kind != DeviceFailureKind.cancelled) {
          _notify(
            collarAlarmFailureMessage(
              failure,
              messages: ref.read(deviceMessagesProvider),
            ),
          );
        }
        return false;
    }
  }

  /// 触发一次设备定位，然后按固定节奏轮询"最后一次上报"，拿到本次触发的新位置就更新地图。
  ///
  /// 为什么拆成"触发 + 轮询"而不是一次同步等待：
  ///   1. 设备侧耗时不可控（室内要 7~9 秒才回落基站/WiFi），挂在 HTTP 长请求上容易被
  ///      移动网络、代理空闲超时或切后台打断；拆开后每次请求都是短请求，也随时可取消。
  ///   2. "是不是本次触发的新位置"用服务端时间轴判定：触发返回 triggeredAt，
  ///      轮询返回 ingestedAt（服务端入库时间），两者可比；设备时钟不可信。
  ///
  /// 用户口径 2026-12-02：提示条从「正在定位宠物…」开始常驻，后端接口返回 200
  /// （设备受理）后改成「宠物位置已刷新」，停留 [_refreshedPhaseHold] 再隐藏；
  /// 不再弹「定位已刷新」toast，每次点击都重来一遍。
  Future<void> _triggerAndPollLiveLocation({bool notifyFailure = true}) async {
    if (state.liveRefreshing) return;
    // 防御：正常入口在 `_resolveLiveOrTrackFallback` 已经拦掉；这里再拦一道，
    // 避免将来新增调用点（下拉刷新等）在无宠物时把空 petId 发给服务端。
    if (!_hasPetId) return;
    final repository = ref.read(deviceRepositoryProvider);
    final license = args.license.trim();
    if (license.isEmpty) return;

    final generation = ++_livePollGeneration;
    _livePhaseResetTimer?.cancel();
    state = state.copyWith(
      liveRefreshing: true,
      liveLocationPhase: CollarLiveLocationPhase.locating,
    );
    // 是否已经在"受理"那一刻给过结论：给过就不再重复走结果分支。
    var announced = false;
    final result = await fetchRefreshedCollarLocation(
      repository ?? const PreviewDeviceRepository(),
      petId: args.petId,
      license: license,
      onTriggerAccepted: (trigger) {
        if (_disposed || generation != _livePollGeneration) return;
        if (!trigger.accepted) return;
        announced = true;
        state = state.copyWith(liveRefreshing: false, liveOffline: false);
        _markLiveRefreshed(generation);
      },
    );
    if (_disposed || generation != _livePollGeneration) return;
    switch (result) {
      case DeviceSucceeded<DeviceLocation>(:final value):
        // 坐标到得晚也照样更新大头针（可能与旧点完全相同）；结论已给过就不再重复。
        state = state.copyWith(
          liveLocation: value,
          liveRefreshing: false,
          liveOffline: false,
        );
        if (!announced) {
          announced = true;
          _markLiveRefreshed(generation);
        }
        unawaited(_resolveLiveCity(value));
      case DeviceFailed<DeviceLocation>(:final failure):
        // 失败：提示条直接收起（失败提示仍按错误码弹 toast）。
        _livePhaseResetTimer?.cancel();
        state = state.copyWith(
          liveRefreshing: false,
          liveLocationPhase: CollarLiveLocationPhase.idle,
        );
        // 设备离线：由页面底部组件常驻提示，不弹 toast。
        if (isCollarLocationOfflineFailure(failure)) {
          state = state.copyWith(liveOffline: true);
        }
        // 用户点了「宠物定位」/ 进页自动定位后，失败也要有一句结论，
        // 不能只让提示条消失（离线时同样走这句，文案按错误码给出）。
        // 触发已受理的不再补失败提示：结论在受理那一刻就给了。
        if (!announced && notifyFailure) {
          _notify(
            collarLocationFailureMessage(
              failure,
              messages: ref.read(deviceMessagesProvider),
            ),
          );
        }
    }
  }

  /// 后端已受理（200）：提示条改成「宠物位置已刷新」，停留一小段后隐藏。
  ///
  /// [generation] 是本轮触发代号：期间又点了一次「宠物定位」或页面销毁时，
  /// 旧计时器不再改动新的提示条状态。
  void _markLiveRefreshed(int generation) {
    state = state.copyWith(
      liveLocationPhase: CollarLiveLocationPhase.refreshed,
    );
    _livePhaseResetTimer?.cancel();
    _livePhaseResetTimer = Timer(_refreshedPhaseHold, () {
      if (_disposed || generation != _livePollGeneration) return;
      if (state.liveLocationPhase != CollarLiveLocationPhase.refreshed) return;
      state = state.copyWith(liveLocationPhase: CollarLiveLocationPhase.idle);
    });
  }

  Future<void> _loadTrack({bool userRefresh = false}) async {
    // 轨迹按宠物归集（path 里就是 petId）：没有宠物时不发请求。空 petId 会拼成
    // `/devices/pets//activity/gps_track`，网关按路由匹配不到直接回
    // `404 page not found`，既污染埋点，也会让地图页出现「暂时找不到今日轨迹」的假失败。
    if (!_hasPetId) {
      state = state.copyWith(loading: false, refreshing: false, failure: null);
      return;
    }
    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    state = state.copyWith(
      loading: true,
      refreshing: userRefresh ? true : state.refreshing,
      failure: null,
    );
    final result =
        await collarActivityRepository(
          ref.read(activityRepositoryProvider),
        ).getGpsTrack(
          petId: args.petId,
          license: args.license,
          localDate: collarActivityToday(),
        );
    if (_disposed || cancellation.isCancelled) return;
    state = state.copyWith(loading: false, refreshing: false);
    switch (result) {
      case ActivitySucceeded<ActivityGpsTrack>(:final value):
        state = state.copyWith(track: value);
        unawaited(_resolveDeviceCity(value));
      case ActivityFailed<ActivityGpsTrack>(:final failure):
        state = state.copyWith(failure: failure);
    }
  }

  Future<void> _resolveLiveCity(DeviceLocation location) async {
    state = state.copyWith(liveCityName: null, resolvingLiveCity: true);
    // §7.4：走共享的逆地理 Provider（复用 http client 与超时配置），
    // 不再各自 `const ActivityReverseGeocoder()` 新建 client。
    final result = await ref
        .read(activityReverseGeocoderProvider)
        .geocode(latitude: location.latitude, longitude: location.longitude);
    if (_disposed) return;
    state = state.copyWith(liveCityName: result.city, resolvingLiveCity: false);
  }

  Future<void> _resolveDeviceCity(ActivityGpsTrack track) async {
    final latest = track.points.isEmpty ? null : track.points.last;
    if (latest == null) {
      if (_disposed) return;
      state = state.copyWith(deviceCityName: null, resolvingCity: false);
      return;
    }
    state = state.copyWith(deviceCityName: null, resolvingCity: true);
    final city = await ref
        .read(activityReverseGeocoderProvider)
        .cityNameFor(latitude: latest.latitude, longitude: latest.longitude);
    if (_disposed) return;
    final currentLatest = state.track?.points.isEmpty == false
        ? state.track!.points.last
        : null;
    if (currentLatest?.pointId != latest.pointId) return;
    state = state.copyWith(deviceCityName: city, resolvingCity: false);
  }

  void _notify(String message) {
    state = state.copyWith(
      noticeSequence: state.noticeSequence + 1,
      notice: message,
    );
  }
}

final collarLocationStateProvider = NotifierProvider.autoDispose
    .family<
      CollarLocationControllerNotifier,
      CollarLocationState,
      (Object, CollarLocationArgs)
    >((key) => CollarLocationControllerNotifier(key.$2));
