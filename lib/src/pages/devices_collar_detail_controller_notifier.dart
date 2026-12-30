import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../activity/activity_models.dart';
import '../activity/activity_repository.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../device/device_map_position.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../device/geofence_overlays.dart';
import '../native_amap/native_amap_models.dart';
import '../network/api_transport_types.dart';
import '../widgets/pet_location_pin.dart';
import 'devices_collar_common.dart';

typedef CollarDetailTrackArgs = ({String petId, String license});

typedef CollarActivityStatsArgs = ({String petId, String license});

/// 设备卡片项圈地图预览的 provider family key。
///
/// 只放**值语义且稳定**的字段。两张表都不能进 key：
///
/// * `homePetsProvider` 每次刷新都会产出内容相同但实例不同的 `List<HomePet>`
///   （`List` 的 `==` 是同一性判断）；
/// * 头像 URL 每次刷新都会被服务端重新签名（`q-sign-*` 全变），把它放进 key 会让
///   卡片在每次列表刷新时换一个 provider 实例、三段加载全部从零开始。
///
/// 头像字节改由 `petAvatarThumbRepositoryProvider` 只凭 `petId` 取（见
/// `_loadPinIcon`），所以 key 里只需要设备 / license / 宠物三个稳定 ID。
typedef CollarMapPreviewArgs = ({
  String deviceId,
  String license,
  String petId,
});

final class CollarDetailTrackState {
  const CollarDetailTrackState({
    this.loading = false,
    this.track,
    this.failure,
  });

  final bool loading;
  final ActivityGpsTrack? track;
  final ActivityFailure? failure;

  CollarDetailTrackState copyWith({
    bool? loading,
    Object? track = _unset,
    Object? failure = _unset,
  }) {
    return CollarDetailTrackState(
      loading: loading ?? this.loading,
      track: identical(track, _unset) ? this.track : track as ActivityGpsTrack?,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as ActivityFailure?,
    );
  }

  static const Object _unset = Object();
}

final class CollarDetailTrackControllerNotifier
    extends Notifier<CollarDetailTrackState> {
  CollarDetailTrackControllerNotifier(this.args);

  final CollarDetailTrackArgs args;

  RequestCancellation? _cancellation;
  bool _disposed = false;
  bool _initialized = false;

  @override
  CollarDetailTrackState build() {
    ref.onDispose(() {
      _disposed = true;
      _cancellation?.cancel();
    });
    return const CollarDetailTrackState();
  }

  void initialize() {
    if (_initialized) return;
    _initialized = true;
    scheduleMicrotask(() {
      unawaited(loadTrack());
    });
  }

  Future<void> loadTrack() async {
    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    state = state.copyWith(loading: true, failure: null);
    final result =
        await collarActivityRepository(
          ref.read(activityRepositoryProvider),
        ).getGpsTrack(
          petId: args.petId,
          license: args.license,
          localDate: collarActivityToday(),
        );
    if (_disposed || cancellation.isCancelled) return;
    state = state.copyWith(loading: false);
    switch (result) {
      case ActivitySucceeded<ActivityGpsTrack>(:final value):
        state = state.copyWith(track: value);
      case ActivityFailed<ActivityGpsTrack>(:final failure):
        state = state.copyWith(failure: failure);
    }
  }
}

final class CollarActivityStatsState {
  const CollarActivityStatsState({
    this.loading = false,
    this.stats,
    this.failure,
  });

  final bool loading;
  final ActivityStats? stats;
  final ActivityFailure? failure;

  CollarActivityStatsState copyWith({
    bool? loading,
    Object? stats = _unset,
    Object? failure = _unset,
  }) {
    return CollarActivityStatsState(
      loading: loading ?? this.loading,
      stats: identical(stats, _unset) ? this.stats : stats as ActivityStats?,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as ActivityFailure?,
    );
  }

  static const Object _unset = Object();
}

final class CollarActivityStatsControllerNotifier
    extends Notifier<CollarActivityStatsState> {
  CollarActivityStatsControllerNotifier(this.args);

  final CollarActivityStatsArgs args;

  bool _disposed = false;
  bool _initialized = false;

  @override
  CollarActivityStatsState build() {
    ref.onDispose(() {
      _disposed = true;
    });
    return const CollarActivityStatsState();
  }

  void initialize() {
    if (_initialized) return;
    _initialized = true;
    scheduleMicrotask(() {
      unawaited(loadStats());
    });
  }

  Future<void> loadStats() async {
    state = state.copyWith(loading: true, failure: null);
    final result =
        await collarActivityRepository(
          ref.read(activityRepositoryProvider),
        ).getStats(
          petId: args.petId,
          license: args.license,
          localDate: collarActivityToday(),
        );
    if (_disposed) return;
    state = state.copyWith(loading: false);
    switch (result) {
      case ActivitySucceeded<ActivityStats>(:final value):
        state = state.copyWith(stats: value);
      case ActivityFailed<ActivityStats>(:final failure):
        state = state.copyWith(failure: failure);
    }
  }
}

final class CollarMapPreviewState {
  const CollarMapPreviewState({
    this.position,
    this.loading = true,
    this.fenceLoading = true,
    this.pinIconBytes,
    this.pinIconResolved = false,
    this.polygons = const <NativePolygon>{},
    this.circles = const <NativeCircle>{},
  });

  final DeviceMapPosition? position;
  final bool loading;
  final bool fenceLoading;
  final Uint8List? pinIconBytes;
  final bool pinIconResolved;
  final Set<NativePolygon> polygons;
  final Set<NativeCircle> circles;

  CollarMapPreviewState copyWith({
    Object? position = _unset,
    bool? loading,
    bool? fenceLoading,
    Object? pinIconBytes = _unset,
    bool? pinIconResolved,
    Set<NativePolygon>? polygons,
    Set<NativeCircle>? circles,
  }) {
    return CollarMapPreviewState(
      position: identical(position, _unset)
          ? this.position
          : position as DeviceMapPosition?,
      loading: loading ?? this.loading,
      fenceLoading: fenceLoading ?? this.fenceLoading,
      pinIconBytes: identical(pinIconBytes, _unset)
          ? this.pinIconBytes
          : pinIconBytes as Uint8List?,
      pinIconResolved: pinIconResolved ?? this.pinIconResolved,
      polygons: polygons ?? this.polygons,
      circles: circles ?? this.circles,
    );
  }

  static const Object _unset = Object();
}

final class CollarMapPreviewControllerNotifier
    extends Notifier<CollarMapPreviewState> {
  CollarMapPreviewControllerNotifier(this.args);

  final CollarMapPreviewArgs args;

  /// 设备刚配网 / 刚绑定时，第一条定位上报往往比绑定成功晚几秒才入库
  /// （2026-12-03 真机日志：绑定成功后约 2.3 秒 `last_report` 才有第一条记录）。
  ///
  /// 卡片如果只在首帧读一次，这第一次读到的就是空结果 → 落手机定位 / 城市兜底，
  /// 之后永远不会再读；而地图页进页面时再读一次已经有设备上报点，于是出现
  /// 「设备卡片一个位置、点进地图另一个位置，返回卡片还不变」。
  /// 这里在第一份结果不是设备上报点时按下面的节奏补读几次，拿到设备点就停。
  static const List<Duration> _positionRetryDelays = <Duration>[
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 4),
  ];

  RequestCancellation? _fenceCancellation;
  Timer? _positionRetryTimer;
  int _positionRetryIndex = 0;
  bool _positionLoading = false;
  bool _refreshQueued = false;
  bool _disposed = false;
  bool _initialized = false;

  @override
  CollarMapPreviewState build() {
    // 项圈详情（地图 tab）关闭后外面会 +1：地图页可能刚触发过实时定位，
    // 返回列表时卡片要改成同一份「最后一次上报」，不能再停在进入前的旧位置。
    ref.listen<int>(collarMapPreviewRefreshProvider, (previous, next) {
      if (previous == next) return;
      unawaited(refreshPosition());
    });
    ref.onDispose(() {
      _disposed = true;
      _positionRetryTimer?.cancel();
      _positionRetryTimer = null;
      _fenceCancellation?.cancel();
    });
    return const CollarMapPreviewState();
  }

  /// 幂等启动三项并行加载；由卡片在 `build` 中按当前 provider 实例调用，
  /// 因此 family key 变化导致 notifier 重建时也会重新发起加载，不会停在加载态。
  void initialize({required double pixelRatio}) {
    if (_initialized) return;
    _initialized = true;
    scheduleMicrotask(() {
      unawaited(_loadPosition());
      unawaited(_loadFences());
      unawaited(_loadPinIcon(pixelRatio: pixelRatio));
    });
  }

  Future<void> _loadPinIcon({required double pixelRatio}) async {
    // 测试环境 / 非移动端 / 地图能力关闭：不需要高德大头针位图，直接放行加载门禁。
    if (!collarShouldUseAmap || !ref.read(amapAvailableProvider)) {
      state = state.copyWith(pinIconResolved: true);
      return;
    }
    // 只凭 petId 取缩略图：不再依赖 `/users/home/pets` 是否已返回，也不受
    // 签名地址轮换影响；失败返回 null，渲染回退默认珊瑚色大头针。
    final avatarBytes = await ref
        .read(petAvatarThumbRepositoryProvider)
        .bytesFor(args.petId);
    if (_disposed) return;
    Uint8List? bytes;
    try {
      bytes = await renderPetLocationPinIcon(
        pixelRatio: pixelRatio,
        avatarBytes: avatarBytes,
      );
    } on Object {
      // 位图渲染异常时回退默认大头针即可；加载门禁必须放行，
      // 否则卡片会永久停在「地图加载中…」。
      bytes = null;
    }
    if (_disposed) return;
    state = state.copyWith(pinIconBytes: bytes, pinIconResolved: true);
  }

  /// 静默重读一次设备位置：不把卡片打回加载态，也不拿「手机定位 / 空结果」
  /// 覆盖已有的设备上报点。
  ///
  /// 地图页关闭后由 [collarMapPreviewRefreshProvider] 触发，保证「内外一致」；
  /// 默认定位链路仍只读库（`last_report`），不会触发设备再定一次位。
  Future<void> refreshPosition() async {
    if (_positionLoading) {
      // 首读可能正在等手机定位（权限差时最长 8 秒）：不丢这次刷新请求，
      // 等本轮结束后补一轮（见 [_loadPosition] 末尾）。
      _refreshQueued = true;
      return;
    }
    await _loadPosition(silent: true);
  }

  Future<void> _loadPosition({bool silent = false}) async {
    if (_positionLoading) return;
    _positionLoading = true;
    final resolver = DeviceMapPositionResolver(
      deviceRepository:
          ref.read(deviceRepositoryProvider) ?? const PreviewDeviceRepository(),
    );
    // 首读允许「设备上报点 → 手机定位 → 空」的完整兜底；补读 / 静默刷新只读
    // `last_report`：不重复拉手机定位（权限差时一次要等 8 秒，会把 1s/2s/4s 的
    // 补读节奏拖慢），也避免拿手机位置盖掉已经画出来的设备点。
    final deviceOnly = silent || _positionRetryIndex > 0;
    DeviceMapPosition? position;
    try {
      position = deviceOnly
          ? await resolver.resolveDeviceLastReport(args.license)
          : await resolver.resolve(args.license);
    } on Object {
      // 定位服务异常（权限/系统定位设置/平台错误）不阻塞卡片：
      // 与详情页地图一致，保持默认地图位置继续渲染。
      position = null;
    }
    if (_disposed) return;
    _positionLoading = false;
    if (_refreshQueued) {
      _refreshQueued = false;
      // 本轮状态先落完，再补一次静默刷新（微任务保证不打断上面的赋值）。
      scheduleMicrotask(() {
        if (_disposed) return;
        unawaited(_loadPosition(silent: true));
      });
    }

    final hasDevicePosition =
        position?.source == DeviceMapPositionSource.deviceLastReport;
    if (hasDevicePosition) {
      _positionRetryTimer?.cancel();
      _positionRetryTimer = null;
      _positionRetryIndex = 0;
      state = state.copyWith(loading: false, position: position);
      return;
    }
    if (silent) {
      // 静默刷新只接受设备上报点：手机定位 / 空结果不能把卡片上已经显示的
      // 设备位置退回去（否则从地图返回后卡片反而跳回手机附近）。
      return;
    }
    // 手机定位可用就先铺出来，不为了等设备再空转几秒；手机也不可用时保持
    // 加载态，免得多闪一次城市兜底视野。两种情况下都继续补读设备上报点。
    //
    // 补读期间不允许降级：中途一次空结果 / 手机定位不能把已经画出来的设备点
    // 抹掉，也不能把画面打回加载态。
    final current = state.position;
    final nextPosition =
        position == null ||
            (position.source != DeviceMapPositionSource.deviceLastReport &&
                current?.source == DeviceMapPositionSource.deviceLastReport)
        ? current
        : position;
    state = state.copyWith(
      loading:
          nextPosition == null &&
          _positionRetryIndex < _positionRetryDelays.length,
      position: nextPosition,
    );
    _schedulePositionRetry();
  }

  void _schedulePositionRetry() {
    if (_disposed || _positionRetryIndex >= _positionRetryDelays.length) return;
    final delay = _positionRetryDelays[_positionRetryIndex++];
    _positionRetryTimer?.cancel();
    _positionRetryTimer = Timer(delay, () {
      _positionRetryTimer = null;
      if (_disposed) return;
      unawaited(_loadPosition());
    });
  }

  Future<void> _loadFences() async {
    final repository = collarGeofenceRepository(
      ref.read(deviceRepositoryProvider) ?? const PreviewDeviceRepository(),
    );
    _fenceCancellation?.cancel();
    final cancellation = RequestCancellation();
    _fenceCancellation = cancellation;
    final DeviceResult<List<Geofence>> result;
    try {
      result = await repository.getGeofences(
        deviceId: args.deviceId,
        cancellation: cancellation,
      );
    } on Object {
      // 围栏请求异常按「无围栏」处理，不能让卡片停在加载态。
      if (_disposed || cancellation.isCancelled) return;
      state = state.copyWith(fenceLoading: false);
      return;
    }
    if (_disposed || cancellation.isCancelled) return;
    state = state.copyWith(fenceLoading: false);
    switch (result) {
      case DeviceSucceeded<List<Geofence>>(:final value):
        final enabled = value
            .where((fence) => fence.enabled)
            .toList(growable: false);
        state = state.copyWith(
          polygons: _previewPolygons(enabled),
          circles: _previewCircles(enabled),
        );
      case DeviceFailed<List<Geofence>>():
        break;
    }
  }

  Set<NativePolygon> _previewPolygons(List<Geofence> fences) {
    return fences
        .where(
          (fence) =>
              fence.geometry.type == GeofenceGeometryType.polygon &&
              fence.geometry.points.length >= 3,
        )
        .map((fence) {
          final color = geofenceColorForId(fence.geofenceId);
          return NativePolygon(
            id: fence.geofenceId,
            points: fence.geometry.points
                .map((point) => NativeLatLng(point.latitude, point.longitude))
                .toList(growable: false),
            strokeWidth: 3,
            strokeColor: color,
            fillColor: color.withValues(alpha: 0.18),
          );
        })
        .toSet();
  }

  Set<NativeCircle> _previewCircles(List<Geofence> fences) {
    return fences
        .where((fence) => fence.geometry.type == GeofenceGeometryType.circle)
        .map((fence) {
          final color = geofenceColorForId(fence.geofenceId);
          return NativeCircle(
            id: fence.geofenceId,
            center: NativeLatLng(
              fence.geometry.center.latitude,
              fence.geometry.center.longitude,
            ),
            radiusMeters: fence.geometry.radiusMeters.toDouble(),
            strokeWidth: 3,
            strokeColor: color,
            fillColor: color.withValues(alpha: 0.18),
          );
        })
        .toSet();
  }
}

final collarDetailTrackStateProvider = NotifierProvider.autoDispose
    .family<
      CollarDetailTrackControllerNotifier,
      CollarDetailTrackState,
      (Object, CollarDetailTrackArgs)
    >((key) => CollarDetailTrackControllerNotifier(key.$2));

final collarActivityStatsStateProvider = NotifierProvider.autoDispose
    .family<
      CollarActivityStatsControllerNotifier,
      CollarActivityStatsState,
      (Object, CollarActivityStatsArgs)
    >((key) => CollarActivityStatsControllerNotifier(key.$2));

final collarMapPreviewStateProvider = NotifierProvider.autoDispose
    .family<
      CollarMapPreviewControllerNotifier,
      CollarMapPreviewState,
      (Object, CollarMapPreviewArgs)
    >((key) => CollarMapPreviewControllerNotifier(key.$2));

/// 设备卡片小地图的刷新信号：项圈详情（地图 tab）关闭后 +1。
///
/// 设备卡片与地图页读的是同一份 `last_report`，但卡片只在进入页面时读一次。
/// 地图页里一旦触发了实时定位（或设备刚上报了第一条 GPS），服务器上的
/// 「最后一次上报」就变了；返回列表时若不重读，卡片会继续显示进入前的位置，
/// 与刚看过的地图对不上（2026-12-03 真机反馈「内外位置不一致」）。
final class CollarMapPreviewRefreshSignal extends Notifier<int> {
  @override
  int build() => 0;

  /// 通知所有设备卡片重新读一次设备最后一次上报的位置。
  void bump() => state = state + 1;
}

final collarMapPreviewRefreshProvider =
    NotifierProvider<CollarMapPreviewRefreshSignal, int>(
      CollarMapPreviewRefreshSignal.new,
    );
