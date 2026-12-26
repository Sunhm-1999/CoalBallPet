// 摄像机「卡回看」设备直查控制器。
//
// 负责 4 个设备直查接口的拉取、游标/偏移分页、竞态防护与失败状态：
//   - 月历：QueryRecordDays + QueryEventDays 并行，两套点独立打点；
//   - 选日：QueryDeviceEvents 懒加载（offset/limit，首屏一页、滚动到底翻页）；
//     QueryRecordSegments 按时间轴可视窗口懒加载（窗口内游标续页），
//     拖动/缩放时补拉未覆盖窗口，渲染色块与事件标记。
// 页面只消费状态，不直接调用 API。

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../config/app_log.dart';
import '../device/camera_record_models.dart';
import '../device/camera_record_repository.dart';
import '../device/device_repository.dart';
import '../network/api_transport_types.dart';

typedef CameraRecordArgs = ({String license, int cameraId});

/// 控制器层请求参数日志（本地日期、UTC 窗口、游标/偏移），
/// 方便核对 23/24 这类时区换算；开关与 release 短路统一走 [appLogEnabled]
/// （此前只读 `FURBALL_API_LOGS` 而不判 `kDebugMode`，release 包会照打）。
void _logRecord(String message) => appLog('FURBALL_CAMERA_RECORD $message');

String _dateKey(DateTime value) {
  final year = value.year.toString().padLeft(4, '0');
  final month = value.month.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

final class CameraRecordState {
  const CameraRecordState({
    this.calendarLoading = false,
    this.recordDaysUtc = const <DateTime>{},
    this.eventDaysUtc = const <DateTime>{},
    this.calendarMonth,
    this.calendarFailure,
    this.dayLoading = false,
    this.segments,
    this.segmentsMoreLoading = false,
    this.segmentsLoadingFromUtcMs = 0,
    this.segmentsLoadingToUtcMs = 0,
    this.loadedSegmentWindows = const <({int startUtcMs, int endUtcMs})>[],
    this.segmentsFailure,
    this.events,
    this.eventsMoreLoading = false,
    this.eventsHasMore = false,
    this.eventsTotal = 0,
    this.eventsFailure,
    this.failedEventDatesUtc = const <DateTime>{},
    this.loadedDay,
  });

  /// QueryRecordDays / QueryEventDays 是否加载中。
  final bool calendarLoading;

  /// 有录像的 UTC 自然日（UTC 零点，升序去重）。
  final Set<DateTime> recordDaysUtc;

  /// 有事件的 UTC 自然日（UTC 零点，升序去重）。
  final Set<DateTime> eventDaysUtc;

  /// 当前日历标记对应的本地月份（date-only 当月 1 日）。
  final DateTime? calendarMonth;

  final DeviceFailure? calendarFailure;

  /// 选中日首次加载（首页片段 + 事件首页）是否进行中。
  final bool dayLoading;

  /// 选中日已加载的录像片段（升序）；首次加载完成前为 null。
  final List<RecordSegment>? segments;

  /// 片段是否还有下一页在串行拉取中。
  final bool segmentsMoreLoading;

  /// 片段未加载区域起点（UTC 毫秒，即下一页游标）；为 0 表示没有未加载区。
  final int segmentsLoadingFromUtcMs;

  /// 片段未加载区域终点（UTC 毫秒）；为 0 表示没有未加载区。
  final int segmentsLoadingToUtcMs;

  /// 已加载/已尝试过的片段窗口（UTC 毫秒，升序、互不重叠）。时间轴拖到
  /// 已加载窗口内且无片段的位置可本地判定「该时间无录像」，无需等设备回包。
  final List<({int startUtcMs, int endUtcMs})> loadedSegmentWindows;

  final DeviceFailure? segmentsFailure;

  /// 选中日已加载的事件（时间倒序）；首次加载完成前为 null。
  final List<DeviceEventItem>? events;

  /// 事件列表下一页是否在加载中（懒加载翻页）。
  final bool eventsMoreLoading;

  /// 事件列表是否还有下一页（`total` 未拉完时为 true）。
  final bool eventsHasMore;

  /// 设备返回的符合条件事件总数（不受分页影响）。
  final int eventsTotal;

  final DeviceFailure? eventsFailure;

  /// 事件列表按 UTC 自然日查询时失败待重试的 UTC 日期
  /// （一个本地日跨两个 UTC 日，失败互不中断、按日重试）。
  final Set<DateTime> failedEventDatesUtc;

  /// 当前单日数据对应的本地日期（date-only）；与选中日不一致时 UI 应忽略。
  final DateTime? loadedDay;

  CameraRecordState copyWith({
    bool? calendarLoading,
    Set<DateTime>? recordDaysUtc,
    Set<DateTime>? eventDaysUtc,
    Object? calendarMonth = _unset,
    Object? calendarFailure = _unset,
    bool? dayLoading,
    Object? segments = _unset,
    bool? segmentsMoreLoading,
    int? segmentsLoadingFromUtcMs,
    int? segmentsLoadingToUtcMs,
    Object? loadedSegmentWindows = _unset,
    Object? segmentsFailure = _unset,
    Object? events = _unset,
    bool? eventsMoreLoading,
    bool? eventsHasMore,
    int? eventsTotal,
    Object? eventsFailure = _unset,
    Object? failedEventDatesUtc = _unset,
    Object? loadedDay = _unset,
  }) {
    return CameraRecordState(
      calendarLoading: calendarLoading ?? this.calendarLoading,
      recordDaysUtc: recordDaysUtc ?? this.recordDaysUtc,
      eventDaysUtc: eventDaysUtc ?? this.eventDaysUtc,
      calendarMonth: identical(calendarMonth, _unset)
          ? this.calendarMonth
          : calendarMonth as DateTime?,
      calendarFailure: identical(calendarFailure, _unset)
          ? this.calendarFailure
          : calendarFailure as DeviceFailure?,
      dayLoading: dayLoading ?? this.dayLoading,
      segments: identical(segments, _unset)
          ? this.segments
          : segments as List<RecordSegment>?,
      segmentsMoreLoading: segmentsMoreLoading ?? this.segmentsMoreLoading,
      segmentsLoadingFromUtcMs:
          segmentsLoadingFromUtcMs ?? this.segmentsLoadingFromUtcMs,
      segmentsLoadingToUtcMs:
          segmentsLoadingToUtcMs ?? this.segmentsLoadingToUtcMs,
      loadedSegmentWindows: identical(loadedSegmentWindows, _unset)
          ? this.loadedSegmentWindows
          : List<({int startUtcMs, int endUtcMs})>.unmodifiable(
              loadedSegmentWindows as List<({int startUtcMs, int endUtcMs})>,
            ),
      segmentsFailure: identical(segmentsFailure, _unset)
          ? this.segmentsFailure
          : segmentsFailure as DeviceFailure?,
      events: identical(events, _unset)
          ? this.events
          : events as List<DeviceEventItem>?,
      eventsMoreLoading: eventsMoreLoading ?? this.eventsMoreLoading,
      eventsHasMore: eventsHasMore ?? this.eventsHasMore,
      eventsTotal: eventsTotal ?? this.eventsTotal,
      eventsFailure: identical(eventsFailure, _unset)
          ? this.eventsFailure
          : eventsFailure as DeviceFailure?,
      failedEventDatesUtc: identical(failedEventDatesUtc, _unset)
          ? this.failedEventDatesUtc
          : failedEventDatesUtc as Set<DateTime>,
      loadedDay: identical(loadedDay, _unset)
          ? this.loadedDay
          : loadedDay as DateTime?,
    );
  }

  static const Object _unset = Object();
}

/// 单个 UTC 自然日的事件分页游标。
final class _EventDayCursor {
  _EventDayCursor(this.date);

  /// 查询的 UTC 自然日（当天 0 点）。
  final DateTime date;

  /// 下一页 offset。
  int offset = 0;

  /// 该日是否还有下一页。
  bool hasMore = false;

  /// 该日事件总数（接口返回）。
  int total = 0;
}

final class CameraRecordControllerNotifier extends Notifier<CameraRecordState> {
  CameraRecordControllerNotifier(this.args);

  final CameraRecordArgs args;

  static const _segmentPageSize = 50;
  static const _eventPageSize = 30;

  /// 时间轴初始窗口：以默认/选中时刻为中心前后各 30 分钟，
  /// 覆盖默认视口（约 5 分钟）并留出拖动余量；其余区域按需补拉。
  static const _initialWindowHalfSpan = Duration(minutes: 30);

  /// 未提供初始时刻时的时间轴默认中心（本地 08:00）。
  static const _defaultCenterHour = 8;

  /// 播放游标距当前已确认录像末端多少毫秒内时，向前扩展拉取新窗口：
  /// 设备持续录像，早前查询到的“末端”可能已过期；提前一段距离拉取，
  /// 让时间轴在游标到达前把空白区补成新的录像色块。
  static const _aheadFetchLeadMs = 60 * 1000;

  /// 上次向前扩展重拉末端的时间戳；活动录制片段 end 随查询增长，连续触发
  /// 会形成小窗请求风暴（时间轴一直转圈），这里做最小间隔防抖。
  int _lastAheadExtendAtMs = 0;
  static const _aheadExtendMinIntervalMs = 10 * 1000;

  RequestCancellation? _dayCancellation;
  bool _disposed = false;
  bool _initialized = false;

  /// 月历请求代次：翻月按钮在加载期间不禁用（`camera_card_review_page.dart`
  /// 的 `_changeMonth` 每次点击都直接再发一轮），连翻会同时有多轮在飞，
  /// 只有**最新**那轮允许写 `recordDaysUtc` / `eventDaysUtc`（见
  /// [loadCalendarMonth]）。
  int _calendarGeneration = 0;

  /// 事件懒加载游标：本地日可能横跨两个 UTC 自然日（如 UTC+8 时本地 0-8 点
  /// 落在前一天 UTC 日），每个覆盖的 UTC 日各维护一个分页游标（倒序：
  /// 最新 UTC 日在前）。
  final List<_EventDayCursor> _eventCursors = [];

  /// 时间轴已加载/已尝试的片段窗口（UTC 毫秒，升序、互不重叠）。
  final List<({int startUtcMs, int endUtcMs})> _loadedSegmentWindows = [];

  /// 正在拉取的片段窗口；为 null 表示空闲。
  ({int startUtcMs, int endUtcMs})? _segmentFetchingWindow;

  /// 拉取过程中新出现的待拉窗口（拖动/缩放时合并，避免请求风暴）。
  ({int startUtcMs, int endUtcMs})? _segmentPendingWindow;

  CameraRecordRepository get _repository =>
      ref.read(cameraRecordRepositoryProvider) ??
      PreviewCameraRecordRepository(language: ref.read(appLanguageProvider));

  @override
  CameraRecordState build() {
    ref.onDispose(() {
      _disposed = true;
      _dayCancellation?.cancel();
    });
    return const CameraRecordState();
  }

  /// 进入卡回看页时初始化：并行拉当月日历标记与选中日数据（幂等）。
  /// [initialCenter] 为时间轴初始视口中心（本地时刻），决定首段录像窗口。
  void initialize(DateTime selectedDay, {DateTime? initialCenter}) {
    if (_initialized) return;
    _initialized = true;
    scheduleMicrotask(() {
      unawaited(loadCalendarMonth(selectedDay));
      unawaited(loadDay(selectedDay, initialCenter: initialCenter));
    });
  }

  /// 拉取指定本地月份（当月 1 日）的录像日 + 事件日，两套点并行请求。
  ///
  /// **代次守卫**：只允许最新一轮写打点。旧月份那轮晚回来时若照写，`calendarMonth`
  /// 已是新月份、`recordDaysUtc`/`eventDaysUtc` 却是旧月份的 —— 页面按
  /// `calendarMonth` 判定「当月已加载」（`_isCurrentMonthLoaded`），当月日历就会
  /// 一个点都不显示、且既不 loading 也没有失败重试，只能再翻一次月才恢复
  /// （审计 TEST-07）。
  Future<void> loadCalendarMonth(DateTime month) async {
    final monthStart = DateTime(month.year, month.month);
    final nextMonthStart = DateTime(month.year, month.month + 1);
    final generation = ++_calendarGeneration;
    if (args.license.trim().isEmpty) {
      state = state.copyWith(
        calendarLoading: false,
        recordDaysUtc: const <DateTime>{},
        eventDaysUtc: const <DateTime>{},
        calendarMonth: monthStart,
        calendarFailure: null,
      );
      return;
    }
    state = state.copyWith(
      calendarLoading: true,
      calendarFailure: null,
      calendarMonth: monthStart,
    );
    // 用 UTC 自然日窗口完整覆盖本地月份（跨时区时本地月初/月末会落在
    // 相邻 UTC 日期上，区间左闭右开，取覆盖本地月末最后一天的 UTC 日期）。
    final startInstant = monthStart.toUtc();
    final endInstant = nextMonthStart.toUtc();
    final startDateUtc = DateTime.utc(
      startInstant.year,
      startInstant.month,
      startInstant.day,
    );
    final endDateUtc = DateTime.utc(
      endInstant.year,
      endInstant.month,
      endInstant.day,
    ).add(const Duration(days: 1));
    _logRecord(
      'calendarMonth local=${_dateKey(monthStart)} '
      'startDateUtc=${_dateKey(startDateUtc)} '
      'endDateUtc=${_dateKey(endDateUtc)} '
      'license=${args.license} cameraId=${args.cameraId}',
    );
    final results = await Future.wait<DeviceResult<RecordCalendarDays>>([
      _repository.getRecordDays(
        license: args.license,
        cameraId: args.cameraId,
        startDateUtc: startDateUtc,
        endDateUtc: endDateUtc,
      ),
      _repository.getDeviceEventDays(
        license: args.license,
        cameraId: args.cameraId,
        startDateUtc: startDateUtc,
        endDateUtc: endDateUtc,
      ),
    ]);
    if (_disposed || generation != _calendarGeneration) return;
    final recordDays = results[0];
    final eventDays = results[1];
    final recordFailure = _calendarPart(
      recordDays,
      monthStart: monthStart,
      nextMonthStart: nextMonthStart,
    );
    final eventFailure = _calendarPart(
      eventDays,
      monthStart: monthStart,
      nextMonthStart: nextMonthStart,
    );
    state = state.copyWith(
      calendarLoading: false,
      recordDaysUtc: recordFailure.days,
      eventDaysUtc: eventFailure.days,
      calendarFailure: recordFailure.failure ?? eventFailure.failure,
    );
  }

  /// 加载指定本地日期：事件首页 + 时间轴初始窗口并行，完成后即渲染；
  /// 事件后续页由 [loadMoreEvents] 滚动触发，录像窗口由
  /// [ensureSegmentsWindow] 按可视范围补拉。
  Future<void> loadDay(DateTime localDay, {DateTime? initialCenter}) async {
    final day = DateTime(localDay.year, localDay.month, localDay.day);
    if (args.license.trim().isEmpty) {
      state = state.copyWith(
        dayLoading: false,
        segments: const <RecordSegment>[],
        segmentsMoreLoading: false,
        segmentsLoadingFromUtcMs: 0,
        segmentsLoadingToUtcMs: 0,
        loadedSegmentWindows: const <({int startUtcMs, int endUtcMs})>[],
        segmentsFailure: null,
        events: const <DeviceEventItem>[],
        eventsMoreLoading: false,
        eventsHasMore: false,
        eventsTotal: 0,
        eventsFailure: null,
        failedEventDatesUtc: const <DateTime>{},
        loadedDay: day,
      );
      return;
    }
    _logRecord(
      'loadDay local=${_dateKey(day)} '
      'license=${args.license} cameraId=${args.cameraId}',
    );
    _dayCancellation?.cancel();
    final cancellation = RequestCancellation();
    _dayCancellation = cancellation;
    _eventCursors
      ..clear()
      ..addAll(_eventQueryUtcDays(day).map(_EventDayCursor.new));
    _loadedSegmentWindows.clear();
    _segmentFetchingWindow = null;
    _segmentPendingWindow = null;
    _lastAheadExtendAtMs = 0;
    state = state.copyWith(
      dayLoading: true,
      segments: null,
      segmentsMoreLoading: false,
      segmentsLoadingFromUtcMs: 0,
      segmentsLoadingToUtcMs: 0,
      loadedSegmentWindows: const <({int startUtcMs, int endUtcMs})>[],
      segmentsFailure: null,
      events: null,
      eventsMoreLoading: false,
      eventsHasMore: false,
      eventsTotal: 0,
      eventsFailure: null,
      failedEventDatesUtc: const <DateTime>{},
      loadedDay: day,
    );
    // 先拉事件首页：用最新事件时间决定时间轴初始窗口中心，避免默认 08:00
    // 空窗口阻塞首屏（旧逻辑并行拉默认窗口后被定位丢弃）；事件失败时
    // 回退到调用方传入时刻 / 默认 08:00，语义与页面初始定位规则一致。
    await _loadInitialEvents(day: day, cancellation: cancellation);
    if (_disposed || cancellation.isCancelled) return;
    // 事件列表先就绪：先结束首屏加载让事件列表立即渲染，录像窗口在后台
    // 继续拉取，返回后时间轴自动填充，不再阻塞首屏关键路径。
    state = state.copyWith(dayLoading: false);
    await _loadInitialSegments(
      day: day,
      initialCenter: _initialSegmentsCenter(
        day: day,
        fallback: initialCenter,
        events: state.events,
      ),
      cancellation: cancellation,
    );
  }

  /// 拉取选中日事件首页（offset=0）并记录懒加载游标；失败保留现有语义。
  Future<void> _loadInitialEvents({
    required DateTime day,
    required RequestCancellation cancellation,
  }) async {
    // 本地日可能横跨两个 UTC 自然日：先并行拉取每个覆盖 UTC 日的首页，
    // 缩短串行等待；合并后按本地日过滤，避免时区边界把“最新事件”滤成
    // 空列表（如 UTC+8 时本地 0-8 点的事件落在前一个 UTC 日）。
    final all = <DeviceEventItem>[];
    final failed = <DateTime>{};
    DeviceFailure? firstFailure;
    final firstResults =
        await Future.wait(<Future<DeviceResult<DeviceEventPage>>>[
          for (final cursor in _eventCursors)
            _fetchEventPage(
              localDay: day,
              dateUtc: cursor.date,
              offset: cursor.offset,
              cancellation: cancellation,
            ),
        ]);
    if (_disposed || cancellation.isCancelled) return;
    for (var i = 0; i < _eventCursors.length; i++) {
      final cursor = _eventCursors[i];
      final result = firstResults[i];
      switch (result) {
        case DeviceSucceeded<DeviceEventPage>(:final value):
          final local = _filterEventsToDay(value.events, day);
          all.addAll(local);
          cursor.offset = value.offset + value.limit;
          cursor.hasMore =
              cursor.offset < value.total && value.events.isNotEmpty;
          cursor.total = value.total;
          // 首页可能全是本地日之外的事件（UTC 日与本地日存在时区偏移）：
          // 持续翻页直到筛出本地日事件或该日拉完，保证进入页面即定位/
          // 展示本地日最新事件。
          if (local.isEmpty && cursor.hasMore) {
            cursorLoop:
            while (cursor.hasMore) {
              final next = await _fetchEventPage(
                localDay: day,
                dateUtc: cursor.date,
                offset: cursor.offset,
                cancellation: cancellation,
              );
              if (_disposed || cancellation.isCancelled) return;
              switch (next) {
                case DeviceSucceeded<DeviceEventPage>(:final value):
                  final valueLocal = _filterEventsToDay(value.events, day);
                  all.addAll(valueLocal);
                  cursor.offset = value.offset + value.limit;
                  cursor.hasMore =
                      cursor.offset < value.total && value.events.isNotEmpty;
                  cursor.total = value.total;
                  if (valueLocal.isNotEmpty) break cursorLoop;
                case DeviceFailed<DeviceEventPage>(:final failure):
                  failed.add(
                    DateTime.utc(
                      cursor.date.year,
                      cursor.date.month,
                      cursor.date.day,
                    ),
                  );
                  firstFailure ??= failure;
                  break cursorLoop;
              }
            }
          }
        case DeviceFailed<DeviceEventPage>(:final failure):
          failed.add(
            DateTime.utc(cursor.date.year, cursor.date.month, cursor.date.day),
          );
          firstFailure ??= failure;
      }
    }
    state = state.copyWith(
      events: List<DeviceEventItem>.unmodifiable(_mergedEvents(all)),
      eventsMoreLoading: false,
      eventsHasMore: _eventCursors.any((c) => c.hasMore),
      eventsTotal: _eventCursors.fold<int>(0, (sum, c) => sum + c.total),
      eventsFailure: failed.isNotEmpty && all.isEmpty ? firstFailure : null,
      failedEventDatesUtc: Set<DateTime>.unmodifiable(failed),
    );
  }

  /// 与页面初始定位规则一致；无事件时回退调用方传入时刻或默认 08:00。
  DateTime _initialSegmentsCenter({
    required DateTime day,
    required DateTime? fallback,
    required List<DeviceEventItem>? events,
  }) {
    if (events != null && events.isNotEmpty) {
      return events.first.startUtc.toLocal();
    }
    return fallback ??
        DateTime(day.year, day.month, day.day, _defaultCenterHour);
  }

  /// 懒加载下一页事件：列表滚动到底部时触发；失败保留已加载列表并暴露失败。
  Future<void> loadMoreEvents() async {
    final current = state;
    final day = current.loadedDay;
    if (day == null || current.events == null || current.eventsMoreLoading) {
      return;
    }
    // 先翻最新 UTC 日的事件，翻完再翻更早的 UTC 日（覆盖本地日的事件）。
    _EventDayCursor? target;
    for (final cursor in _eventCursors) {
      if (cursor.hasMore) {
        target = cursor;
        break;
      }
    }
    if (target == null) return;
    final cancellation = _dayCancellation;
    if (cancellation == null || cancellation.isCancelled) return;
    state = state.copyWith(eventsMoreLoading: true, eventsFailure: null);
    final result = await _fetchEventPage(
      localDay: day,
      dateUtc: target.date,
      offset: target.offset,
      cancellation: cancellation,
    );
    if (_disposed || cancellation.isCancelled) return;
    switch (result) {
      case DeviceSucceeded<DeviceEventPage>(:final value):
        _applyEventPage(
          value: value,
          day: day,
          appendTo: [...?current.events],
          cursor: target,
        );
      case DeviceFailed<DeviceEventPage>(:final failure):
        state = state.copyWith(
          eventsMoreLoading: false,
          eventsFailure: failure,
        );
    }
  }

  void _applyEventPage({
    required DeviceEventPage value,
    required DateTime day,
    required List<DeviceEventItem> appendTo,
    required _EventDayCursor cursor,
  }) {
    final next = _filterEventsToDay(value.events, day);
    cursor.offset = value.offset + value.limit;
    cursor.hasMore = cursor.offset < value.total && value.events.isNotEmpty;
    cursor.total = value.total;
    state = state.copyWith(
      events: List<DeviceEventItem>.unmodifiable(
        _mergedEvents([...appendTo, ...next]),
      ),
      eventsMoreLoading: false,
      eventsHasMore: _eventCursors.any((c) => c.hasMore),
      eventsTotal: _eventCursors.fold<int>(0, (sum, c) => sum + c.total),
      eventsFailure: null,
      failedEventDatesUtc: const <DateTime>{},
    );
  }

  /// 拉取单个 UTC 自然日事件的一页；[localDay] 用于按本地日过滤（时区边界）。
  Future<DeviceResult<DeviceEventPage>> _fetchEventPage({
    required DateTime localDay,
    required DateTime dateUtc,
    required int offset,
    required RequestCancellation cancellation,
  }) async {
    _logRecord(
      'eventsPage dateUtc=${_dateKey(dateUtc)} offset=$offset '
      'limit=$_eventPageSize withCover=true',
    );
    return _repository.getDeviceEvents(
      license: args.license,
      cameraId: args.cameraId,
      dateUtc: dateUtc,
      offset: offset,
      limit: _eventPageSize,
      withCover: true,
      cancellation: cancellation,
    );
  }

  /// 覆盖本地日 [day] 的 UTC 自然日列表（倒序，最新日在前）。
  /// 本地日从本地零点到次日零点，转 UTC 后可能横跨两个 UTC 自然日。
  List<DateTime> _eventQueryUtcDays(DateTime localDay) {
    final startUtc = localDay.toUtc();
    final endUtc = localDay
        .add(const Duration(days: 1))
        .toUtc()
        .subtract(const Duration(milliseconds: 1));
    final days = <DateTime>{
      DateTime.utc(startUtc.year, startUtc.month, startUtc.day),
      DateTime.utc(endUtc.year, endUtc.month, endUtc.day),
    };
    final list = days.toList(growable: false);
    list.sort((a, b) => b.compareTo(a));
    return list;
  }

  /// 只保留落在本地日 [day] 内的事件（total 可能包含时区边界外的事件）。
  List<DeviceEventItem> _filterEventsToDay(
    Iterable<DeviceEventItem> events,
    DateTime day,
  ) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = DateTime(day.year, day.month, day.day + 1);
    return <DeviceEventItem>[
      for (final event in events)
        if (_localDayInRange(event.startUtc, dayStart, dayEnd)) event,
    ];
  }

  bool _localDayInRange(DateTime utc, DateTime dayStart, DateTime dayEnd) {
    final local = utc.toLocal();
    final localDayOnly = DateTime(local.year, local.month, local.day);
    return !localDayOnly.isBefore(dayStart) && localDayOnly.isBefore(dayEnd);
  }

  /// 拉取时间轴初始窗口（默认/选中时刻前后各 30 分钟）。
  Future<void> _loadInitialSegments({
    required DateTime day,
    required DateTime? initialCenter,
    required RequestCancellation cancellation,
  }) async {
    final center =
        initialCenter ??
        DateTime(day.year, day.month, day.day, _defaultCenterHour);
    final window = _clampedDayWindow(
      center.subtract(_initialWindowHalfSpan).toUtc(),
      center.add(_initialWindowHalfSpan).toUtc(),
      day,
    );
    if (window == null) {
      state = state.copyWith(
        segments: const <RecordSegment>[],
        segmentsMoreLoading: false,
        segmentsLoadingFromUtcMs: 0,
        segmentsLoadingToUtcMs: 0,
        loadedSegmentWindows: const <({int startUtcMs, int endUtcMs})>[],
      );
      return;
    }
    await _fetchSegmentWindow(
      window: window,
      day: day,
      cancellation: cancellation,
    );
  }

  /// 确保时间轴可视窗口 [fromUtc, toUtc] 的录像片段已加载。
  /// 只请求尚未覆盖的时间窗；已有请求在途时合并待拉窗口，避免请求风暴。
  void ensureSegmentsWindow(
    DateTime fromUtc,
    DateTime toUtc, {
    bool silent = false,
  }) {
    final day = state.loadedDay;
    if (day == null || args.license.trim().isEmpty) return;
    final cancellation = _dayCancellation;
    if (cancellation == null || cancellation.isCancelled || _disposed) return;
    final window = _clampedDayWindow(fromUtc, toUtc, day);
    if (window == null) return;
    final missing = _missingSegmentWindows(window.startUtcMs, window.endUtcMs);
    if (missing.isEmpty) return;
    final span = (
      startUtcMs: missing.first.startUtcMs,
      endUtcMs: missing.last.endUtcMs,
    );
    if (_segmentFetchingWindow != null) {
      _segmentPendingWindow = _unionSegmentWindows(_segmentPendingWindow, span);
      return;
    }
    unawaited(
      _fetchSegmentWindow(
        window: span,
        day: day,
        cancellation: cancellation,
        silent: silent,
      ),
    );
  }

  /// 播放位置接近当前已确认录像末端时，向前扩展一段新窗口。
  /// 设备持续录像：先前查询时还没录到的新数据，需要重新拉取末端之后的
  /// 区域；同时移除末端处已标记为“已尝试”的旧窗口（仅影响窗口书签，
  /// 不影响已合并的片段），让扩展请求能重新覆盖并发现新增录像。
  void extendSegmentsAhead(int positionUtcMs) {
    final day = state.loadedDay;
    if (day == null || args.license.trim().isEmpty) return;
    final cancellation = _dayCancellation;
    if (cancellation == null || cancellation.isCancelled || _disposed) return;
    final segments = state.segments;
    var frontierEndMs = 0;
    if (segments != null && segments.isNotEmpty) {
      for (final segment in segments) {
        final end = segment.endUtc.millisecondsSinceEpoch;
        if (end > frontierEndMs) frontierEndMs = end;
      }
    } else if (_loadedSegmentWindows.isNotEmpty) {
      frontierEndMs = _loadedSegmentWindows.last.endUtcMs;
    }
    if (frontierEndMs <= 0) return;
    final dayEndMs = DateTime(
      day.year,
      day.month,
      day.day + 1,
    ).toUtc().millisecondsSinceEpoch;
    if (frontierEndMs >= dayEndMs) return;
    // 游标尚未接近末端：等播放继续推进后再扩展，避免过早/过频拉取。
    if (positionUtcMs < frontierEndMs - _aheadFetchLeadMs) return;
    // 防抖：设备持续录像时片段 end 每次查询都略有增长，若每次都重拉末端
    // 窗口会形成「加载→重拉→加载」的请求风暴，时间轴一直转圈；限制最小间隔。
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (nowMs - _lastAheadExtendAtMs < _aheadExtendMinIntervalMs) return;
    _lastAheadExtendAtMs = nowMs;
    // 末端窗口可能已在早前查询中被标记为“已尝试”（当时设备还没录到
    // 那里）：移除末端之后的部分，让扩展请求能重新覆盖。
    final stale = <({int startUtcMs, int endUtcMs})>[];
    for (final window in _loadedSegmentWindows) {
      if (window.endUtcMs > frontierEndMs) stale.add(window);
    }
    if (stale.isNotEmpty) {
      for (final window in stale) {
        _loadedSegmentWindows.remove(window);
      }
      state = state.copyWith(
        loadedSegmentWindows:
            List<({int startUtcMs, int endUtcMs})>.unmodifiable(
              _loadedSegmentWindows,
            ),
      );
    }
    final toMs = math.min(
      frontierEndMs + _initialWindowHalfSpan.inMilliseconds,
      dayEndMs,
    );
    // 静默扩展：末端重拉不显示加载条，避免播放到实时末端时时间轴
    // 周期性闪加载。
    ensureSegmentsWindow(
      DateTime.fromMillisecondsSinceEpoch(frontierEndMs, isUtc: true),
      DateTime.fromMillisecondsSinceEpoch(toMs, isUtc: true),
      silent: true,
    );
  }

  /// 拉取一个录像片段窗口（窗口内游标续页）；成功后合并到已加载片段，
  /// 并继续处理合并后的待拉窗口。
  Future<void> _fetchSegmentWindow({
    required ({int startUtcMs, int endUtcMs}) window,
    required DateTime day,
    required RequestCancellation cancellation,
    bool silent = false,
  }) async {
    if (_disposed || cancellation.isCancelled) return;
    _segmentFetchingWindow = window;
    // 静默拉取（末端扩展）不置加载态，避免时间轴周期性闪加载。
    if (!silent) {
      state = state.copyWith(
        segmentsMoreLoading: true,
        segmentsLoadingFromUtcMs: window.startUtcMs,
        segmentsLoadingToUtcMs: window.endUtcMs,
        segmentsFailure: null,
      );
    }
    final fetched = <RecordSegment>[];
    // 首页游标从 0 开始（窗口起点只是查询窗口，不是游标）。
    var cursor = 0;
    DeviceFailure? fetchFailure;
    var done = false;
    while (!done && !_disposed && !cancellation.isCancelled) {
      _logRecord(
        'segmentsWindow startUtc=${_utcKey(window.startUtcMs)} '
        'endUtc=${_utcKey(window.endUtcMs)} cursorStartUtcMs=$cursor '
        'limit=$_segmentPageSize',
      );
      final result = await _repository.getRecordSegments(
        license: args.license,
        cameraId: args.cameraId,
        startUtc: DateTime.fromMillisecondsSinceEpoch(
          window.startUtcMs,
          isUtc: true,
        ),
        endUtc: DateTime.fromMillisecondsSinceEpoch(
          window.endUtcMs,
          isUtc: true,
        ),
        cursorStartUtcMs: cursor,
        limit: _segmentPageSize,
        cancellation: cancellation,
      );
      if (_disposed || cancellation.isCancelled) return;
      switch (result) {
        case DeviceSucceeded<RecordSegmentsPage>(:final value):
          fetched.addAll(value.segments);
          // 游标必须严格前进，否则视为已拉完，避免死循环。
          final hasMore =
              value.truncated &&
              value.nextStartUtcMs > cursor &&
              value.segments.isNotEmpty;
          if (!hasMore || value.nextStartUtcMs >= window.endUtcMs) {
            done = true;
          } else {
            cursor = value.nextStartUtcMs;
          }
        case DeviceFailed<RecordSegmentsPage>(:final failure):
          fetchFailure = failure;
          done = true;
      }
    }
    if (_disposed || cancellation.isCancelled) return;
    // 无论成败都把窗口标记为“已尝试”，避免可视区反复请求同一失败窗口；
    // 失败重试走页面错误横幅的 retryDay（整日重载）。
    _addLoadedSegmentWindow(window);
    final merged = _mergedSegments([...?state.segments, ...fetched]);
    final pending = _segmentPendingWindow;
    _segmentFetchingWindow = null;
    _segmentPendingWindow = null;
    // 排队窗口可能与刚拉取的窗口相同（同一可视窗口被重复触发）：先重算
    // 未覆盖部分，已被本次窗口覆盖时不再二次拉取，避免重复设备直查。
    ({int startUtcMs, int endUtcMs})? nextWindow;
    if (pending != null) {
      final stillMissing = _missingSegmentWindows(
        pending.startUtcMs,
        pending.endUtcMs,
      );
      if (stillMissing.isNotEmpty) {
        nextWindow = (
          startUtcMs: stillMissing.first.startUtcMs,
          endUtcMs: stillMissing.last.endUtcMs,
        );
      }
    }
    state = state.copyWith(
      segments: List<RecordSegment>.unmodifiable(merged),
      loadedSegmentWindows: List<({int startUtcMs, int endUtcMs})>.unmodifiable(
        _loadedSegmentWindows,
      ),
      segmentsFailure: fetchFailure,
      segmentsMoreLoading: nextWindow != null,
      segmentsLoadingFromUtcMs: nextWindow?.startUtcMs ?? 0,
      segmentsLoadingToUtcMs: nextWindow?.endUtcMs ?? 0,
    );
    if (nextWindow != null) {
      await _fetchSegmentWindow(
        window: nextWindow,
        day: day,
        cancellation: cancellation,
      );
    }
  }

  /// 合并事件并按 eventId 去重、按 startUtc 倒序。
  List<DeviceEventItem> _mergedEvents(Iterable<DeviceEventItem> events) {
    final byId = <int, DeviceEventItem>{};
    for (final event in events) {
      byId[event.eventId] = event;
    }
    final merged = byId.values.toList(growable: false);
    merged.sort((a, b) => b.startUtc.compareTo(a.startUtc));
    return merged;
  }

  /// 合并片段并按 seq 去重、按 startUtc 升序（时间轴色块按升序绘制）。
  List<RecordSegment> _mergedSegments(Iterable<RecordSegment> segments) {
    final bySeq = <int, RecordSegment>{};
    for (final segment in segments) {
      bySeq[segment.seq] = segment;
    }
    final merged = bySeq.values.toList(growable: false);
    merged.sort((a, b) => a.startUtc.compareTo(b.startUtc));
    return merged;
  }

  /// 把 [fromUtc, toUtc] 裁剪到本地日 [day] 的 UTC 窗口内；无交集返回 null。
  ({int startUtcMs, int endUtcMs})? _clampedDayWindow(
    DateTime fromUtc,
    DateTime toUtc,
    DateTime day,
  ) {
    final dayStartMs = DateTime(
      day.year,
      day.month,
      day.day,
    ).toUtc().millisecondsSinceEpoch;
    final dayEndMs = DateTime(
      day.year,
      day.month,
      day.day + 1,
    ).toUtc().millisecondsSinceEpoch;
    final start = math.max(fromUtc.toUtc().millisecondsSinceEpoch, dayStartMs);
    final end = math.min(toUtc.toUtc().millisecondsSinceEpoch, dayEndMs);
    if (start >= end) return null;
    return (startUtcMs: start, endUtcMs: end);
  }

  /// [fromMs, toMs] 内尚未被已加载窗口覆盖的间隙（升序）。
  List<({int startUtcMs, int endUtcMs})> _missingSegmentWindows(
    int fromMs,
    int toMs,
  ) {
    final missing = <({int startUtcMs, int endUtcMs})>[];
    var cursor = fromMs;
    for (final window in _loadedSegmentWindows) {
      if (window.endUtcMs <= cursor) continue;
      if (window.startUtcMs >= toMs) break;
      if (window.startUtcMs > cursor) {
        missing.add((
          startUtcMs: cursor,
          endUtcMs: math.min(window.startUtcMs, toMs),
        ));
      }
      cursor = math.max(cursor, window.endUtcMs);
      if (cursor >= toMs) break;
    }
    if (cursor < toMs) {
      missing.add((startUtcMs: cursor, endUtcMs: toMs));
    }
    return missing;
  }

  /// 把新窗口合并进已加载窗口集合（升序、互不重叠）。
  void _addLoadedSegmentWindow(({int startUtcMs, int endUtcMs}) window) {
    final merged = <({int startUtcMs, int endUtcMs})>[];
    var current = window;
    var inserted = false;
    for (final existing in _loadedSegmentWindows) {
      if (existing.endUtcMs < current.startUtcMs) {
        merged.add(existing);
        continue;
      }
      if (existing.startUtcMs > current.endUtcMs) {
        if (!inserted) {
          merged.add(current);
          inserted = true;
        }
        merged.add(existing);
        continue;
      }
      current = (
        startUtcMs: math.min(current.startUtcMs, existing.startUtcMs),
        endUtcMs: math.max(current.endUtcMs, existing.endUtcMs),
      );
    }
    if (!inserted) merged.add(current);
    _loadedSegmentWindows
      ..clear()
      ..addAll(merged);
  }

  ({int startUtcMs, int endUtcMs}) _unionSegmentWindows(
    ({int startUtcMs, int endUtcMs})? base,
    ({int startUtcMs, int endUtcMs}) next,
  ) {
    if (base == null) return next;
    return (
      startUtcMs: math.min(base.startUtcMs, next.startUtcMs),
      endUtcMs: math.max(base.endUtcMs, next.endUtcMs),
    );
  }

  String _utcKey(int utcMs) =>
      DateTime.fromMillisecondsSinceEpoch(utcMs, isUtc: true).toIso8601String();

  /// 仅重试失败的事件查询 UTC 日（从首页重新拉取；保留已加载片段与事件，
  /// 成功后恢复懒加载游标）。
  Future<void> retryEventDates() async {
    final current = state;
    final failed = current.failedEventDatesUtc;
    final day = current.loadedDay;
    if (failed.isEmpty || day == null || args.license.trim().isEmpty) return;
    _dayCancellation?.cancel();
    final cancellation = RequestCancellation();
    _dayCancellation = cancellation;
    final all = <DeviceEventItem>[...?current.events];
    final remainingFailed = <DateTime>{...failed};
    DeviceFailure? firstFailure;
    // 重置对应 UTC 日的游标（保留其他已成功日期的游标）。
    for (final cursor in _eventCursors) {
      if (failed.any(
        (d) =>
            d.year == cursor.date.year &&
            d.month == cursor.date.month &&
            d.day == cursor.date.day,
      )) {
        cursor.offset = 0;
        cursor.hasMore = false;
        cursor.total = 0;
      }
    }
    state = state.copyWith(
      eventsFailure: null,
      eventsMoreLoading: false,
      eventsTotal: _eventCursors.fold<int>(0, (sum, c) => sum + c.total),
      failedEventDatesUtc: const <DateTime>{},
    );
    for (final dateUtc in failed) {
      final cursor = _eventCursors.firstWhere(
        (c) =>
            c.date.year == dateUtc.year &&
            c.date.month == dateUtc.month &&
            c.date.day == dateUtc.day,
        orElse: () => _EventDayCursor(
          DateTime.utc(dateUtc.year, dateUtc.month, dateUtc.day),
        ),
      );
      final result = await _fetchEventPage(
        localDay: day,
        dateUtc: cursor.date,
        offset: 0,
        cancellation: cancellation,
      );
      if (_disposed || cancellation.isCancelled) return;
      switch (result) {
        case DeviceSucceeded<DeviceEventPage>(:final value):
          all.addAll(_filterEventsToDay(value.events, day));
          cursor.offset = value.offset + value.limit;
          cursor.hasMore =
              cursor.offset < value.total && value.events.isNotEmpty;
          cursor.total = value.total;
          remainingFailed.remove(dateUtc);
        case DeviceFailed<DeviceEventPage>(:final failure):
          remainingFailed.add(dateUtc);
          firstFailure ??= failure;
      }
      state = state.copyWith(
        events: List<DeviceEventItem>.unmodifiable(_mergedEvents(all)),
        eventsMoreLoading: false,
        eventsHasMore: _eventCursors.any((c) => c.hasMore),
        eventsTotal: _eventCursors.fold<int>(0, (sum, c) => sum + c.total),
        eventsFailure: firstFailure,
        failedEventDatesUtc: Set<DateTime>.unmodifiable(remainingFailed),
      );
    }
  }

  /// 页面错误重试：片段失败时整日重载；仅事件失败时按失败 UTC 日重试。
  Future<void> retryDay() async {
    final current = state;
    final day = current.loadedDay;
    if (current.segmentsFailure != null || current.segments == null) {
      if (day != null) await loadDay(day);
      return;
    }
    await retryEventDates();
  }

  ({Set<DateTime> days, DeviceFailure? failure}) _calendarPart(
    DeviceResult<RecordCalendarDays> result, {
    required DateTime monthStart,
    required DateTime nextMonthStart,
  }) {
    switch (result) {
      case DeviceSucceeded<RecordCalendarDays>(:final value):
        final days = <DateTime>{};
        for (final day in value.days) {
          final local = day.toLocal();
          final localDay = DateTime(local.year, local.month, local.day);
          if (!localDay.isBefore(monthStart) &&
              localDay.isBefore(nextMonthStart)) {
            days.add(day);
          }
        }
        return (days: Set<DateTime>.unmodifiable(days), failure: null);
      case DeviceFailed<RecordCalendarDays>(:final failure):
        return (days: const <DateTime>{}, failure: failure);
    }
  }
}

final cameraRecordStateProvider = NotifierProvider.autoDispose
    .family<
      CameraRecordControllerNotifier,
      CameraRecordState,
      CameraRecordArgs
    >(CameraRecordControllerNotifier.new);
