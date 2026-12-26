// 毛球摄像机「全能 AI」总结报告控制器。
//
// 负责总结报告列表、今日生成次数、生成调度状态与生成轮询；
// `build()` 只做初始状态与 dispose 清理，生成后通过 3 秒轮询直到完成/失败。

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_foreground_provider.dart';
import '../app/providers/app_providers.dart';
import '../device/camera_ai_models.dart';
import '../device/camera_ai_repository.dart';
import '../device/camera_preview_sources.dart';
import '../device/device_repository.dart';
import '../network/api_transport_types.dart';

/// 触发生成结果的页面提示分类。
///
/// 可预期的业务失败（无消息/次数用尽/已有生成中/未开通）由页面按分类展示合理提示，
/// 不再落入 [CameraAiSummaryState.failure]，避免页面错误块把生成失败误报为加载失败。
enum AiSummaryGenerateOutcome {
  /// 任务已提交，进入生成中轮询。
  started,

  /// 当天没有可总结的消息。
  noMessages,

  /// 今日成功生成次数已用完。
  quotaExhausted,

  /// 已有正在生成的总结任务。
  inProgress,

  /// 设备未开通全能 AI。
  notEntitled,
}

final class CameraAiSummaryState {
  const CameraAiSummaryState({
    this.selectedDate,
    this.summaries = const <AiDailySummary>[],
    this.quota,
    this.generating = false,
    this.loading = false,
    this.failure,
    this.reportDaysUtc = const <DateTime>{},
  });

  /// 当前选中的本地日期；首次加载前为 null。
  final DateTime? selectedDate;
  final List<AiDailySummary> summaries;

  /// 今日剩余生成次数；未查询或非今日为 null。
  final int? quota;
  final bool generating;
  final bool loading;
  final DeviceFailure? failure;

  /// 有 AI 总结报告的 UTC 自然日（日历标记；供日历日期格打点）。
  final Set<DateTime> reportDaysUtc;

  CameraAiSummaryState copyWith({
    Object? selectedDate = _unset,
    List<AiDailySummary>? summaries,
    Object? quota = _unset,
    bool? generating,
    bool? loading,
    Object? failure = _unset,
    Object? reportDaysUtc = _unset,
  }) {
    return CameraAiSummaryState(
      selectedDate: identical(selectedDate, _unset)
          ? this.selectedDate
          : selectedDate as DateTime?,
      summaries: summaries == null
          ? this.summaries
          : List<AiDailySummary>.unmodifiable(summaries),
      quota: identical(quota, _unset) ? this.quota : quota as int?,
      generating: generating ?? this.generating,
      loading: loading ?? this.loading,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as DeviceFailure?,
      reportDaysUtc: identical(reportDaysUtc, _unset)
          ? this.reportDaysUtc
          : Set<DateTime>.unmodifiable(reportDaysUtc as Set<DateTime>),
    );
  }

  static const Object _unset = Object();
}

final class CameraAiSummaryControllerNotifier
    extends Notifier<CameraAiSummaryState> {
  CameraAiSummaryControllerNotifier(this.args);

  final CameraAiSummaryArgs args;

  String get license => args.license;

  static const _pollingInterval = Duration(seconds: 3);

  RequestCancellation? _cancellation;
  Timer? _pollingTimer;
  bool _disposed = false;
  int _generation = 0;

  /// 调度轮询的在飞守卫（见 [_startPolling]）。
  bool _polling = false;

  CameraAiRepository get _repository =>
      args.preview?.ai ??
      ref.read(cameraAiSummaryRepositoryProvider) ??
      ref.read(cameraAiRepositoryProvider) ??
      MockCameraAiRepository(language: ref.read(appLanguageProvider));

  @override
  CameraAiSummaryState build() {
    // 与 furball_benefit_controller_notifier / home_controller_notifier 同因：
    // invalidate 重建会复用同一 Notifier 实例并重跑 build()，必须复位上一次
    // 生命周期遗留的 `_disposed`，否则重建后 load() 的写入会被永久丢弃。
    // `_generation` 保持单调递增（不归零），避免与在飞请求 generation 撞号。
    _disposed = false;
    _polling = false;
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
      _pollingTimer?.cancel();
      _cancellation?.cancel();
    });
    return const CameraAiSummaryState();
  }

  /// 加载选中日总结报告；今日同时加载剩余次数与生成状态。
  Future<void> load({required DateTime date}) async {
    final day = DateTime(date.year, date.month, date.day);
    final generation = ++_generation;
    final isToday = _sameDay(day, DateTime.now());
    state = state.copyWith(loading: true, failure: null, selectedDate: day);
    final summaryResult = await _repository.querySummaries(
      license: license,
      date: day,
      cancellation: _cancellation,
    );
    if (_disposed || generation != _generation) return;
    int? quota;
    var generating = false;
    if (isToday) {
      final quotaResult = await _repository.querySummaryQuota(
        license: license,
        cancellation: _cancellation,
      );
      if (_disposed || generation != _generation) return;
      if (quotaResult is DeviceSucceeded<AiSummaryQuota>) {
        quota = quotaResult.value.remaining;
      }
      final scheduleResult = await _repository.querySummarySchedule(
        license: license,
        cancellation: _cancellation,
      );
      if (_disposed || generation != _generation) return;
      if (scheduleResult is DeviceSucceeded<AiSummarySchedule>) {
        generating =
            scheduleResult.value.status == AiSummaryTaskStatus.generating;
      }
    }
    switch (summaryResult) {
      case DeviceSucceeded<List<AiDailySummary>>(:final value):
        // 成功加载到报告的日期即时并入日历标记，保证刚生成的报告当天有点；
        // 其余标记来自 [loadReportDays] 拉取的近一年窗口。
        // 按查询的本地日标签（day）并入：8.18.6 days 为该标签的 UTC 零点，
        // 与日历格 DateTime.utc(y,m,d) 一一对应，不能从报告 dateUtc
        // （业务日起点，东八区会落在前一天 UTC）反推。
        final reportDays = <DateTime>{...state.reportDaysUtc};
        if (value.isNotEmpty) {
          reportDays.add(DateTime.utc(day.year, day.month, day.day));
        }
        state = CameraAiSummaryState(
          selectedDate: day,
          summaries: value,
          quota: quota,
          generating: generating,
          reportDaysUtc: Set<DateTime>.unmodifiable(reportDays),
        );
        if (generating) {
          _startPolling();
        } else {
          _stopPolling();
        }
      case DeviceFailed<List<AiDailySummary>>(:final failure):
        if (failure.kind == DeviceFailureKind.cancelled) return;
        state = state.copyWith(loading: false, failure: failure);
    }
  }

  /// 拉取有 AI 总结报告的 UTC 自然日（日历标记；近一年窗口）。
  Future<void> loadReportDays() async {
    final now = DateTime.now().toUtc();
    final end = DateTime.utc(now.year, now.month, now.day);
    final start = end.subtract(const Duration(days: 365));
    final result = await _repository.getSummaryReportDays(
      license: license,
      startDateUtc: start,
      endDateUtc: end,
      cancellation: _cancellation,
    );
    if (_disposed) return;
    switch (result) {
      case DeviceSucceeded<AiSummaryReportDays>(:final value):
        state = state.copyWith(reportDaysUtc: value.days.toSet());
      case DeviceFailed<AiSummaryReportDays>():
        break;
    }
  }

  /// 触发今日总结生成；生成中轮询调度状态直到完成/失败。
  ///
  /// 返回页面提示分类：可预期的业务失败（无消息/次数用尽/已有生成中/未开通）不写入
  /// [CameraAiSummaryState.failure]，避免页面把生成失败渲染成「报告加载失败」错误块；
  /// 未知失败仍写入 failure 由页面错误块兜底展示。请求被取消或页面已销毁时返回 null。
  Future<AiSummaryGenerateOutcome?> generate() async {
    final selected = state.selectedDate;
    if (selected == null || !_sameDay(selected, DateTime.now())) return null;
    if (state.generating) return null;
    final generation = ++_generation;
    final result = await _repository.triggerSummary(
      license: license,
      cancellation: _cancellation,
    );
    if (_disposed || generation != _generation) return null;
    if (result is DeviceSucceeded<AiSummarySchedule>) {
      state = state.copyWith(generating: true);
      _startPolling();
      await _refreshQuota();
      return AiSummaryGenerateOutcome.started;
    }
    if (result is DeviceFailed<AiSummarySchedule>) {
      final failure = result.failure;
      if (failure.kind == DeviceFailureKind.cancelled) return null;
      final outcome = _generateOutcome(failure.serverCode);
      if (outcome != null) return outcome;
      // 未知失败保持原行为：写入页面错误状态，由错误块兜底展示。
      state = state.copyWith(failure: failure);
    }
    return null;
  }

  /// 把生成接口的可预期业务码映射为页面提示分类；未知业务码返回 null。
  AiSummaryGenerateOutcome? _generateOutcome(String? serverCode) {
    return switch (serverCode) {
      'AI_SUMMARY_NO_MESSAGES' => AiSummaryGenerateOutcome.noMessages,
      'AI_SUMMARY_QUOTA_EXHAUSTED' => AiSummaryGenerateOutcome.quotaExhausted,
      'AI_SUMMARY_IN_PROGRESS' => AiSummaryGenerateOutcome.inProgress,
      'AI_SUMMARY_NOT_ENTITLED' => AiSummaryGenerateOutcome.notEntitled,
      _ => null,
    };
  }

  Future<void> _refreshQuota() async {
    final generation = _generation;
    final result = await _repository.querySummaryQuota(
      license: license,
      cancellation: _cancellation,
    );
    if (_disposed || generation != _generation) return;
    if (result is DeviceSucceeded<AiSummaryQuota>) {
      state = state.copyWith(quota: result.value.remaining);
    }
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(_pollingInterval, (_) {
      // §4 P1-1 前台门：退后台期间跳过调度轮询（不发 HTTP），
      // 回前台后下一 tick 自动恢复，周期语义不变。
      if (!ref.read(appForegroundProvider)) return;
      // 在飞守卫：调度接口耗时可能超过 3s 轮询间隔（超时窗口 ≥5s），
      // 无守卫时同一时间最多会有 5 个并发在飞（§7.4）。
      if (_polling) return;
      _polling = true;
      unawaited(_pollSchedule().whenComplete(() => _polling = false));
    });
  }

  void _stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  Future<void> _pollSchedule() async {
    final generation = _generation;
    final result = await _repository.querySummarySchedule(
      license: license,
      cancellation: _cancellation,
    );
    if (_disposed || generation != _generation) return;
    if (result is! DeviceSucceeded<AiSummarySchedule>) return;
    final status = result.value.status;
    if (status == AiSummaryTaskStatus.generating) return;
    _stopPolling();
    state = state.copyWith(generating: false);
    if (status == AiSummaryTaskStatus.completed && state.selectedDate != null) {
      await load(date: state.selectedDate!);
    } else if (status == AiSummaryTaskStatus.failed) {
      await _refreshQuota();
    }
  }

  bool _sameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}

/// 「AI 总结报告」状态 provider 参数。
///
/// [preview] 非空表示「虚拟体验」预览态（未接入摄像机时的模拟消息链路）：
/// 报告列表 / 生成次数 / 日历打点走注入的 Mock 数据源，不请求真实接口。
typedef CameraAiSummaryArgs = ({String license, CameraPreviewSources? preview});

/// 按 license 区分的 AI 总结报告状态。
final cameraAiSummaryStateProvider = NotifierProvider.autoDispose
    .family<
      CameraAiSummaryControllerNotifier,
      CameraAiSummaryState,
      CameraAiSummaryArgs
    >(CameraAiSummaryControllerNotifier.new);

typedef AiPrimaryMessagesArgs = ({
  String license,
  String summaryId,
  String paragraph,
  CameraPreviewSources? preview,
});

/// 总结报告某个「重点关注」段落的关键事件（FutureProvider 直连仓库）。
final cameraAiPrimaryMessagesProvider = FutureProvider.autoDispose
    .family<List<AiMessageEvent>, AiPrimaryMessagesArgs>((ref, args) async {
      final repository =
          args.preview?.ai ??
          ref.watch(cameraAiSummaryRepositoryProvider) ??
          ref.watch(cameraAiRepositoryProvider) ??
          MockCameraAiRepository(language: ref.watch(appLanguageProvider));
      final result = await repository.queryPrimaryMessages(
        license: args.license,
        summaryId: args.summaryId,
        paragraph: args.paragraph,
      );
      switch (result) {
        case DeviceSucceeded<List<AiMessageEvent>>(:final value):
          return value;
        case DeviceFailed<List<AiMessageEvent>>(:final failure):
          throw failure;
      }
    });

/// 摄像机「消息」页顶部 AI 总结报告入口卡参数。
///
/// [preview] 非空表示「虚拟体验」预览态：总结文案走注入的 Mock 数据源，
/// 不请求真实接口。
typedef CameraAiLatestSummaryArgs = ({
  String license,
  CameraPreviewSources? preview,
});

/// 摄像机「消息」页顶部 AI 总结报告入口卡：当天最新报告的 short_content。
///
/// 当天还没有生成过总结报告时返回空字符串，客户端展示「暂无AI报告，快去生成吧~」。
final cameraAiLatestSummaryProvider = FutureProvider.autoDispose
    .family<String, CameraAiLatestSummaryArgs>((ref, args) async {
      final repository =
          args.preview?.ai ??
          ref.watch(cameraAiSummaryRepositoryProvider) ??
          ref.watch(cameraAiRepositoryProvider) ??
          MockCameraAiRepository(language: ref.watch(appLanguageProvider));
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final result = await repository.querySummaries(
        license: args.license,
        date: today,
      );
      switch (result) {
        case DeviceSucceeded<List<AiDailySummary>>(:final value):
          if (value.isEmpty) return '';
          return value.first.shortContent;
        case DeviceFailed<List<AiDailySummary>>():
          return '';
      }
    });
