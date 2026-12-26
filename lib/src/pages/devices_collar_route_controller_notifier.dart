import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../activity/activity_models.dart';
import '../activity/activity_repository.dart';
import '../activity/activity_track_path.dart';
import '../activity/route_track_geometry.dart';
import '../activity/route_track_playback.dart';
import '../app/providers/activity_providers.dart';
import '../app/providers/app_providers.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../network/api_transport_types.dart';
import 'devices_collar_common.dart';

typedef CollarRouteArgs = ({String petId, String license, String deviceId});

final class CollarRouteState {
  const CollarRouteState({
    required this.selectedDate,
    this.activityDaysUtc = const <DateTime>{},
    this.track,
    this.stats,
    this.failure,
    this.deviceLocation,
    this.entryLoaded = false,
    this.loading = false,
    this.playing = false,
    this.playbackActive = false,
    this.playbackPosition = 0,
    this.playbackSpeed = 1,
    this.trackPath,
  });

  final DateTime selectedDate;

  /// 有 GPS 轨迹/运动数据的 UTC 自然日（日历打点；`activity/days` 契约）。
  final Set<DateTime> activityDaysUtc;
  final ActivityGpsTrack? track;
  final ActivityStats? stats;
  final ActivityFailure? failure;

  /// 进入页面时通过设备定位接口获取的最近一次 GPS（空轨迹回退视野用）。
  final DeviceLocation? deviceLocation;

  /// 首次进入的加载门禁是否已结束；之后切换日期/重试不再整页加载。
  final bool entryLoaded;
  final bool loading;
  final bool playing;
  final bool playbackActive;

  /// 播放/拖动进度：**允许小数**的原始点进度（例如 3.25 = 第 3 个原始点到
  /// 第 4 个之间走了 1/4）。取小数是为了让地图上的折线与宠物大头针沿线滑动，
  /// 而不是一个原始点一个原始点地跳（原始点间隔可达 30 秒~数分钟）。
  final double playbackPosition;
  final double playbackSpeed;

  /// 贴路几何（服务端 `activity/track_path` 或客户端兜底现算）。
  ///
  /// 为空表示当天还没拿到贴路几何，地图回退本地「去尖刺 + 圆角加密」几何；
  /// 贴路失败不影响轨迹展示，也不写入 [failure]。
  final ActivityTrackPath? trackPath;

  int get pointCount => track?.points.length ?? 0;

  double get playbackProgress {
    final count = pointCount;
    if (count <= 1) return 0;
    return (playbackPosition / count).clamp(0.0, 1.0);
  }

  DateTime? get trackStart =>
      track?.points.isEmpty == false ? track!.points.first.occurredAt : null;

  DateTime? get trackEnd =>
      track?.points.isEmpty == false ? track!.points.last.occurredAt : null;

  /// 当前播放时间在 0-1440 分钟（全天时间轴）中的位置。
  ///
  /// 取大头针所在位置对应的时间（按原始点时间戳分段线性插值），而不是
  /// 「起始时间 + 全天时长 × 进度」：原始点间隔不均匀，后者会让时间轴上的
  /// 时刻和大头针位置对不上。
  ///
  /// 保留秒的小数部分（`second / 60`）：播放卡「当前时间」要显示到秒
  /// （用户口径 2026-12-02），只截到分钟会一分钟才跳一次。
  double? get currentPlaybackMinute {
    final points = track?.points ?? const <ActivityGpsPoint>[];
    final current = routePlaybackTimeAtPosition(<DateTime>[
      for (final point in points) point.occurredAt,
    ], playbackPosition);
    if (current == null) return null;
    final local = current.toLocal();
    return local.hour * 60 + local.minute + local.second / 60;
  }

  /// 轨迹活动区间：从 GPS 起始点到结束点整段连续覆盖（中间即使有
  /// 未上报 GPS 的时间点也保持颜色），单位为当天 0-1440 分钟。
  List<({double start, double end})> get activityRanges {
    final points = track?.points ?? const <ActivityGpsPoint>[];
    if (points.isEmpty) return const [];
    double toMinute(DateTime time) {
      final local = time.toLocal();
      return (local.hour * 60 + local.minute).toDouble();
    }

    return [
      (
        start: toMinute(points.first.occurredAt),
        end: toMinute(points.last.occurredAt),
      ),
    ];
  }

  CollarRouteState copyWith({
    DateTime? selectedDate,
    Object? activityDaysUtc = _unset,
    Object? track = _unset,
    Object? stats = _unset,
    Object? failure = _unset,
    Object? deviceLocation = _unset,
    bool? entryLoaded,
    bool? loading,
    bool? playing,
    bool? playbackActive,
    double? playbackPosition,
    double? playbackSpeed,
    Object? trackPath = _unset,
  }) {
    return CollarRouteState(
      selectedDate: selectedDate ?? this.selectedDate,
      activityDaysUtc: identical(activityDaysUtc, _unset)
          ? this.activityDaysUtc
          : Set<DateTime>.unmodifiable(activityDaysUtc as Set<DateTime>),
      track: identical(track, _unset) ? this.track : track as ActivityGpsTrack?,
      stats: identical(stats, _unset) ? this.stats : stats as ActivityStats?,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as ActivityFailure?,
      deviceLocation: identical(deviceLocation, _unset)
          ? this.deviceLocation
          : deviceLocation as DeviceLocation?,
      entryLoaded: entryLoaded ?? this.entryLoaded,
      loading: loading ?? this.loading,
      playing: playing ?? this.playing,
      playbackActive: playbackActive ?? this.playbackActive,
      playbackPosition: playbackPosition ?? this.playbackPosition,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      trackPath: identical(trackPath, _unset)
          ? this.trackPath
          : trackPath as ActivityTrackPath?,
    );
  }

  static const Object _unset = Object();
}

final class CollarRouteControllerNotifier extends Notifier<CollarRouteState> {
  CollarRouteControllerNotifier(this.args);

  final CollarRouteArgs args;

  static const _playbackSpeeds = <double>[1, 2, 4, 8, 16];

  RequestCancellation? _cancellation;
  RequestCancellation? _pathCancellation;
  int _pathGeneration = 0;
  Timer? _playbackTimer;
  bool _disposed = false;
  bool _initialized = false;

  @override
  CollarRouteState build() {
    ref.onDispose(() {
      _disposed = true;
      _playbackTimer?.cancel();
      _cancellation?.cancel();
      _pathCancellation?.cancel();
    });
    return CollarRouteState(selectedDate: DateTime.now());
  }

  void initialize() {
    if (_initialized) return;
    _initialized = true;
    scheduleMicrotask(() {
      unawaited(_resolveEntry());
      unawaited(_loadStats());
      unawaited(loadActivityDays());
    });
  }

  /// 拉取有 GPS 轨迹/运动数据的 UTC 自然日（日历打点；近一年窗口）。
  ///
  /// 契约：`GET /furball_home/devices/pets/{petId}/activity/days`，后端待实现；
  /// 失败时静默保留空打点，不阻塞轨迹加载。
  Future<void> loadActivityDays() async {
    final now = DateTime.now().toUtc();
    final end = DateTime.utc(now.year, now.month, now.day);
    final start = end.subtract(const Duration(days: 365));
    final result =
        await collarActivityRepository(
          ref.read(activityRepositoryProvider),
        ).getActivityDays(
          petId: args.petId,
          license: args.license,
          startDateUtc: start,
          endDateUtc: end,
          cancellation: _cancellation,
        );
    if (_disposed) return;
    if (result is ActivitySucceeded<ActivityDays>) {
      state = state.copyWith(activityDaysUtc: result.value.days.toSet());
    }
  }

  Future<void> retry() => _loadTrack();

  /// 首次进入：先取设备最近一次 GPS（离线也有缓存），再加载今日轨迹；
  /// 全部就绪后释放加载门禁，空轨迹时以设备位置作为初始视野。
  Future<void> _resolveEntry() async {
    state = state.copyWith(loading: true);
    await _loadDeviceLocation();
    if (_disposed) return;
    await _loadTrack();
    if (_disposed) return;
    state = state.copyWith(entryLoaded: true);
  }

  Future<void> _loadDeviceLocation() async {
    // 这里刻意**不**调实时定位接口：那条接口会真的触发设备定位，几米 A64 类设备要等
    // 搜星超时再回落基站/WiFi，实测 7~9 秒（2026-09-18 真机日志 8909ms），
    // 而本页是轨迹回看，进页面不需要让设备再定一次位。改用纯读库的最后一次上报
    // （实测 ~300ms，离线也有缓存）作为初始锚点。
    final license = args.license.trim();
    final repository = ref.read(deviceRepositoryProvider);
    if (license.isEmpty || repository is! DeviceLastReportRepository) return;
    final lastReportRepository = repository as DeviceLastReportRepository;
    final result = await lastReportRepository.getLastReport(license: license);
    if (_disposed) return;
    if (result is DeviceSucceeded<DeviceLastReport?> && result.value != null) {
      final report = result.value!;
      state = state.copyWith(
        deviceLocation: DeviceLocation(
          latitude: report.latitude,
          longitude: report.longitude,
          occurredAt: report.reportedAt,
        ),
      );
    }
  }

  Future<void> _loadTrack() async {
    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    final selectedDate = state.selectedDate;
    state = state.copyWith(loading: true, failure: null);
    final result =
        await collarActivityRepository(
          ref.read(activityRepositoryProvider),
        ).getGpsTrack(
          petId: args.petId,
          license: args.license,
          localDate: selectedDate,
        );
    if (_disposed || cancellation.isCancelled) return;
    state = state.copyWith(loading: false);
    switch (result) {
      case ActivitySucceeded<ActivityGpsTrack>(:final value):
        _resetPlayback();
        state = state.copyWith(track: value);
        unawaited(_loadTrackPath(value));
      case ActivityFailed<ActivityGpsTrack>(:final failure):
        state = state.copyWith(failure: failure);
    }
  }

  /// 拉取贴路几何（服务端优先、客户端兜底）；失败静默保留本地几何。
  ///
  /// 与 [_loadTrack] 一样带 generation + 取消：切日期/切宠物时旧结果不得写回。
  Future<void> _loadTrackPath(ActivityGpsTrack track) async {
    final petId = args.petId.trim();
    if (_disposed || track.points.length < 2 || petId.isEmpty) return;
    _pathCancellation?.cancel();
    final cancellation = RequestCancellation();
    _pathCancellation = cancellation;
    final generation = ++_pathGeneration;
    final selectedDate = state.selectedDate;
    final fixes = <RouteTrackFix>[
      for (final point in track.points)
        RouteTrackFix(
          latitude: point.latitude,
          longitude: point.longitude,
          occurredAt: point.occurredAt,
        ),
    ];
    final path = await ref
        .read(activityTrackPathResolverProvider)
        .resolve(
          petId: petId,
          license: args.license,
          localDate: selectedDate,
          fixes: fixes,
          cancellation: cancellation,
        );
    if (_disposed ||
        generation != _pathGeneration ||
        cancellation.isCancelled ||
        state.selectedDate != selectedDate) {
      return;
    }
    state = state.copyWith(trackPath: path);
  }

  Future<void> _loadStats() async {
    final selectedDate = state.selectedDate;
    final result =
        await collarActivityRepository(
          ref.read(activityRepositoryProvider),
        ).getStats(
          petId: args.petId,
          license: args.license,
          localDate: selectedDate,
        );
    if (_disposed) return;
    if (result is ActivitySucceeded<ActivityStats>) {
      state = state.copyWith(stats: result.value);
    }
  }

  void togglePlay() {
    final count = state.pointCount;
    if (count < 2) return;
    if (state.playing) {
      _playbackTimer?.cancel();
      _playbackTimer = null;
      state = state.copyWith(playing: false);
      return;
    }
    state = state.copyWith(
      playbackActive: true,
      playing: true,
      playbackPosition: state.playbackPosition >= count
          ? 0
          : state.playbackPosition,
    );
    _startPlaybackTimer();
  }

  /// 重播：回到轨迹起点并从头自动播放。
  void replay() {
    final count = state.pointCount;
    if (count < 2) return;
    _playbackTimer?.cancel();
    state = state.copyWith(
      playbackActive: true,
      playing: true,
      playbackPosition: 0,
    );
    _startPlaybackTimer();
  }

  void pauseForScrub() {
    if (!state.playing) return;
    _playbackTimer?.cancel();
    _playbackTimer = null;
    state = state.copyWith(playing: false);
  }

  void seekTo(double fraction) {
    final count = state.pointCount;
    if (count == 0) return;
    state = state.copyWith(
      playbackActive: true,
      playbackPosition: (count * fraction.clamp(0.0, 1.0)).clamp(
        0.0,
        count.toDouble(),
      ),
    );
    // 正在播放时点按 / 拖动时间轴：从新进度重新起计时（否则下一拍会被旧
    // 已播时长拉回去）。
    if (state.playing) _startPlaybackTimer();
  }

  /// 把全天时间轴上的 0-1440 分钟换算为轨迹进度并跳转。
  ///
  /// 进度按每个原始点的时间戳分段换算（见 [routePlaybackPositionAtTime]），
  /// 拖动 / 点按到某个时刻时，大头针就落在这个时刻对应的位置上。
  void seekToMinute(double minute) {
    final points = state.track?.points ?? const <ActivityGpsPoint>[];
    if (points.isEmpty) return;
    final localStart = points.first.occurredAt.toLocal();
    final clampedMinute = minute.clamp(0.0, 1440.0).toInt();
    final target = DateTime(
      localStart.year,
      localStart.month,
      localStart.day,
      clampedMinute ~/ 60,
      clampedMinute % 60,
    );
    state = state.copyWith(
      playbackActive: true,
      playbackPosition: routePlaybackPositionAtTime(<DateTime>[
        for (final point in points) point.occurredAt,
      ], target.toUtc()),
    );
    if (state.playing) _startPlaybackTimer();
  }

  void setPlaybackSpeed(double speed) {
    if (!_playbackSpeeds.contains(speed)) return;
    state = state.copyWith(playbackSpeed: speed);
    if (state.playing) _startPlaybackTimer();
  }

  void selectDate(DateTime date) {
    _playbackTimer?.cancel();
    _playbackTimer = null;
    _pathCancellation?.cancel();
    _pathGeneration += 1;
    state = state.copyWith(
      selectedDate: date,
      track: null,
      trackPath: null,
      stats: null,
      failure: null,
      loading: false,
      playing: false,
      playbackActive: false,
      playbackPosition: 0,
    );
    unawaited(_loadTrack());
    unawaited(_loadStats());
  }

  void close() {
    _playbackTimer?.cancel();
    _playbackTimer = null;
    _cancellation?.cancel();
    _pathCancellation?.cancel();
  }

  void _startPlaybackTimer() {
    _playbackTimer?.cancel();
    final points = state.track?.points ?? const <ActivityGpsPoint>[];
    final count = points.length;
    if (count < 2) return;
    final times = <DateTime>[for (final point in points) point.occurredAt];
    final start = times.first;
    final realDuration = times.last.difference(start);
    // 真实时间口径：1× 播完整条轨迹的真实时长，用户觉得慢可自己切 x2/x4
    // 快进；这里不压缩、不按距离重新分配时间。
    // 时间戳全相同等退化数据没有可播的真实时长，退回 8 秒把点位走完。
    final fallback = realDuration <= Duration.zero;
    final duration = fallback ? routePlaybackEmptyDuration : realDuration;
    var elapsed = fallback
        ? _linearElapsedAt(state.playbackPosition, count, duration)
        : _realtimeElapsedAt(times, start, duration, state.playbackPosition);
    _playbackTimer = Timer.periodic(routePlaybackTick, (timer) {
      if (_disposed) {
        timer.cancel();
        return;
      }
      elapsed += Duration(
        microseconds: (routePlaybackTick.inMicroseconds * state.playbackSpeed)
            .round(),
      );
      final finished = elapsed >= duration;
      final target = finished ? duration : elapsed;
      final nextPosition = fallback
          ? _linearPositionAt(target, count, duration)
          : routePlaybackPositionAtTime(times, start.add(target));
      state = state.copyWith(
        playbackPosition: nextPosition,
        playing: finished ? false : state.playing,
      );
      if (finished) {
        timer.cancel();
        _playbackTimer = null;
      }
    });
  }

  /// 播放进度对应的「已播真实时长」（退化数据的线性兜底见 [_linearElapsedAt]）。
  static Duration _realtimeElapsedAt(
    List<DateTime> times,
    DateTime start,
    Duration duration,
    double position,
  ) {
    final time = routePlaybackTimeAtPosition(times, position);
    if (time == null) return Duration.zero;
    final elapsed = time.difference(start);
    if (elapsed <= Duration.zero) return Duration.zero;
    return elapsed >= duration ? duration : elapsed;
  }

  /// 退化数据（时间戳全相同）按点位线性推进的已播时长。
  static Duration _linearElapsedAt(
    double position,
    int count,
    Duration duration,
  ) {
    final maxIndex = count - 1;
    final fraction = maxIndex <= 0
        ? 0.0
        : ((position - 1) / maxIndex).clamp(0.0, 1.0);
    return Duration(microseconds: (duration.inMicroseconds * fraction).round());
  }

  static double _linearPositionAt(
    Duration elapsed,
    int count,
    Duration duration,
  ) {
    if (duration <= Duration.zero) return count.toDouble();
    final fraction = (elapsed.inMicroseconds / duration.inMicroseconds).clamp(
      0.0,
      1.0,
    );
    return (1 + fraction * (count - 1)).clamp(1, count).toDouble();
  }

  void _resetPlayback() {
    _playbackTimer?.cancel();
    _playbackTimer = null;
    state = state.copyWith(
      playing: false,
      playbackActive: false,
      playbackPosition: 0,
    );
  }
}

final collarRouteStateProvider = NotifierProvider.autoDispose
    .family<
      CollarRouteControllerNotifier,
      CollarRouteState,
      (Object, CollarRouteArgs)
    >((key) => CollarRouteControllerNotifier(key.$2));
