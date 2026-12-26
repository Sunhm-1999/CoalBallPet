// 摄像机「今日动态」事件控制器。
//
// 负责 QueryEventDays（日历标记）与 QueryEvents（选中日事件列表）的
// 拉取、竞态防护与失败状态，供 `DeviceDetailLayer` 消费；
// 页面只消费状态，不直接调用 API。

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../device/camera_event_models.dart';
import '../device/camera_event_repository.dart';
import '../device/camera_preview_sources.dart';
import '../device/device_repository.dart';
import '../network/api_transport_types.dart';

/// 事件列表 provider 参数。
///
/// [preview] 非空表示「虚拟体验」预览态（未接入摄像机时的模拟消息页）：
/// 事件列表走注入的预览数据源，不请求真实摄像机接口。
typedef CameraEventsArgs = ({String license, CameraPreviewSources? preview});

final class CameraEventsState {
  const CameraEventsState({
    this.eventDaysLoading = false,
    this.eventDaysUtc = const <DateTime>{},
    this.daysFailure,
    this.eventsLoading = false,
    this.events,
    this.eventsFailure,
    this.loadedDay,
  });

  /// QueryEventDays 是否加载中。
  final bool eventDaysLoading;

  /// 有抓图已就绪事件的 UTC 自然日（UTC 零点）。
  final Set<DateTime> eventDaysUtc;

  final DeviceFailure? daysFailure;

  /// 选中日事件列表是否加载中。
  final bool eventsLoading;

  /// 选中日事件（时间倒序）；首次加载完成前为 null。
  final List<CameraEvent>? events;

  final DeviceFailure? eventsFailure;

  /// 当前事件列表对应的本地日期（date-only）；与选中日不一致时 UI 应忽略。
  final DateTime? loadedDay;

  CameraEventsState copyWith({
    bool? eventDaysLoading,
    Set<DateTime>? eventDaysUtc,
    Object? daysFailure = _unset,
    bool? eventsLoading,
    Object? events = _unset,
    Object? eventsFailure = _unset,
    Object? loadedDay = _unset,
  }) {
    return CameraEventsState(
      eventDaysLoading: eventDaysLoading ?? this.eventDaysLoading,
      eventDaysUtc: eventDaysUtc ?? this.eventDaysUtc,
      daysFailure: identical(daysFailure, _unset)
          ? this.daysFailure
          : daysFailure as DeviceFailure?,
      eventsLoading: eventsLoading ?? this.eventsLoading,
      events: identical(events, _unset)
          ? this.events
          : events as List<CameraEvent>?,
      eventsFailure: identical(eventsFailure, _unset)
          ? this.eventsFailure
          : eventsFailure as DeviceFailure?,
      loadedDay: identical(loadedDay, _unset)
          ? this.loadedDay
          : loadedDay as DateTime?,
    );
  }

  static const Object _unset = Object();
}

final class CameraEventsControllerNotifier extends Notifier<CameraEventsState> {
  CameraEventsControllerNotifier(this.args);

  final CameraEventsArgs args;

  /// 日历标记窗口：服务端 `QueryEventDays` 要求窗口右开不超过 366 天
  /// （`endDate + 1 天 - startDate <= 366 天`），客户端取 365 天起点，
  /// 恰好落在上限内。
  static const _eventDaysMaxWindow = Duration(days: 365);

  /// 「今天」事件列表结束时间容忍：服务端 `QueryEvents` 要求时间窗终点
  /// 不晚于当前时间 +5 分钟；客户端取 +1 分钟缓冲，避免本地时钟微偏
  /// 导致请求被拒。
  static const _eventsEndFutureTolerance = Duration(minutes: 1);

  static const _pageSize = 30;

  RequestCancellation? _cancellation;
  bool _disposed = false;
  bool _initialized = false;

  /// 事件列表缓存：键为 `(本地日期, 关注项 id)`，不同 focusId 不共用缓存。
  final Map<(DateTime, String?), List<CameraEvent>> _dayCache =
      <(DateTime, String?), List<CameraEvent>>{};

  CameraEventRepository get _repository =>
      args.preview?.events ??
      ref.read(cameraEventRepositoryProvider) ??
      PreviewCameraEventRepository(language: ref.read(appLanguageProvider));

  @override
  CameraEventsState build() {
    ref.onDispose(() {
      _disposed = true;
      _cancellation?.cancel();
    });
    return const CameraEventsState();
  }

  /// 进入摄像机详情时初始化日历标记（幂等）。
  void initialize() {
    if (_initialized || args.license.trim().isEmpty) return;
    _initialized = true;
    scheduleMicrotask(() {
      unawaited(loadEventDays());
    });
  }

  /// 重新拉取有事件的自然日（打开日历前刷新一次）。
  Future<void> loadEventDays() async {
    final now = ref.read(appClockProvider)().toUtc();
    final end = DateTime.utc(now.year, now.month, now.day);
    final start = end.subtract(_eventDaysMaxWindow);
    final result = await _repository.getEventDays(
      license: args.license,
      startDateUtc: start,
      endDateUtc: end,
    );
    if (_disposed) return;
    switch (result) {
      case DeviceSucceeded<CameraEventDays>(:final value):
        state = state.copyWith(
          eventDaysLoading: false,
          eventDaysUtc: Set<DateTime>.unmodifiable(value.days),
          daysFailure: null,
        );
      case DeviceFailed<CameraEventDays>(:final failure):
        state = state.copyWith(eventDaysLoading: false, daysFailure: failure);
    }
  }

  /// 下拉刷新：忽略当天缓存重新请求一次（成功后仍写回缓存）。
  ///
  /// [loadDay] 命中缓存就直接复用、不发请求（相机消息列表 / 换日期回来都靠它），
  /// 因此下拉刷新必须走这里，否则用户拉一下什么都不会重拉。
  Future<void> refreshDay(DateTime localDay, {String? focusId}) async {
    final day = DateTime(localDay.year, localDay.month, localDay.day);
    _dayCache.remove((day, focusId));
    await loadDay(day, focusId: focusId);
  }

  /// 加载指定本地日期的事件列表；命中缓存（同日期同关注筛选）时直接复用。
  Future<void> loadDay(DateTime localDay, {String? focusId}) async {
    final day = DateTime(localDay.year, localDay.month, localDay.day);
    final cached = _dayCache[(day, focusId)];
    if (cached != null) {
      state = state.copyWith(
        eventsLoading: false,
        events: cached,
        eventsFailure: null,
        loadedDay: day,
      );
      return;
    }
    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    state = state.copyWith(eventsLoading: true, eventsFailure: null);
    final result = await _fetchAllEvents(
      day: day,
      focusId: focusId,
      cancellation: cancellation,
    );
    if (_disposed || cancellation.isCancelled) return;
    switch (result) {
      case DeviceSucceeded<List<CameraEvent>>(:final value):
        _dayCache[(day, focusId)] = value;
        state = state.copyWith(
          eventsLoading: false,
          events: value,
          eventsFailure: null,
          loadedDay: day,
        );
      case DeviceFailed<List<CameraEvent>>(:final failure):
        state = state.copyWith(
          eventsLoading: false,
          events: null,
          eventsFailure: failure,
          loadedDay: day,
        );
    }
  }

  Future<DeviceResult<List<CameraEvent>>> _fetchAllEvents({
    required DateTime day,
    required String? focusId,
    required RequestCancellation cancellation,
  }) async {
    final all = <CameraEvent>[];
    var cursorTimestamp = 0;
    var cursorEventId = 0;
    final startUtc = DateTime.utc(day.year, day.month, day.day);
    var endUtc = DateTime.utc(day.year, day.month, day.day + 1);
    final nowUtc = ref.read(appClockProvider)().toUtc();
    final latestAllowedEnd = nowUtc.add(_eventsEndFutureTolerance);
    if (endUtc.isAfter(latestAllowedEnd)) {
      endUtc = latestAllowedEnd;
    }
    if (!startUtc.isBefore(endUtc)) {
      // 设备时钟超前或选择了不可用日期：退化为空结果，不发非法时间窗。
      return DeviceSucceeded<List<CameraEvent>>(
        List<CameraEvent>.unmodifiable(const <CameraEvent>[]),
      );
    }
    while (true) {
      final result = await _repository.getEvents(
        license: args.license,
        startUtc: startUtc,
        endUtc: endUtc,
        cursorTimestamp: cursorTimestamp,
        cursorEventId: cursorEventId,
        limit: _pageSize,
        focusId: focusId,
        cancellation: cancellation,
      );
      switch (result) {
        case DeviceSucceeded<CameraEventPage>(:final value):
          all.addAll(value.events);
          if (!value.hasMore || value.events.isEmpty) {
            return DeviceSucceeded<List<CameraEvent>>(
              List<CameraEvent>.unmodifiable(all),
            );
          }
          cursorTimestamp = value.cursorTimestamp;
          cursorEventId = value.cursorEventId;
        case DeviceFailed<CameraEventPage>(:final failure):
          return DeviceFailed<List<CameraEvent>>(failure);
      }
    }
  }
}

final cameraEventsStateProvider = NotifierProvider.autoDispose
    .family<
      CameraEventsControllerNotifier,
      CameraEventsState,
      CameraEventsArgs
    >(CameraEventsControllerNotifier.new);
