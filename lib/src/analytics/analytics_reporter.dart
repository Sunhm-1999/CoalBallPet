import 'dart:async';

import '../config/app_log.dart';
import 'analytics_api.dart';
import 'analytics_app_context.dart';
import 'analytics_event_id.dart';
import 'analytics_models.dart';

/// 埋点上报插件对业务侧暴露的唯一接口。
///
/// 调用约定：点位触发时直接调用，**不 await、不关心结果**——上报失败只写
/// 调试日志，绝不把异常抛回业务链路（埋点不得影响业务）。
abstract interface class AnalyticsReporter {
  /// 上报一个事件。
  ///
  /// **上报口径：流程 ID 与事件 ID 必须同时具备**——只有其中一个时直接丢弃、
  /// 不发请求（只写调试日志），因为上行的 `eventId` 是「流程 ID + 事件 ID」
  /// 的组合串，缺任一半都拼不出有效 ID。
  ///
  /// 流程前缀按以下优先级解析：
  /// 1. [flowIds] / [flowId]（两者同时给出时取并集去重；显式传了空列表即视为
  ///    无流程，不再回退到下面的上下文）；
  /// 2. [enterFlow] / [enterFlows] 记下的当前流程。
  ///
  /// 命中 N 个流程就拼出 N 条事件，在**一次请求**里一起上行
  /// （见 [AnalyticsEventReport]）。
  void track(
    String eventId, {
    String? flowId,
    Iterable<String>? flowIds,
    Map<String, Object?> params = const <String, Object?>{},
  });

  /// 进入单个流程：后续未显式传流程的 [track] 自动带上该前缀。
  void enterFlow(String flowId);

  /// 进入多个流程：后续未显式传流程的 [track] 会按每个流程各拼一条事件。
  void enterFlows(Iterable<String> flowIds);

  /// 退出当前流程；退出后未显式传流程的 [track] 因缺流程 ID 不再上报。
  void exitFlow();
}

/// 空实现：预览与 widget 测试默认装配；`FURBALL_ANALYTICS_ENABLED=false` 也用它。
final class NoOpAnalyticsReporter implements AnalyticsReporter {
  const NoOpAnalyticsReporter();

  @override
  void track(
    String eventId, {
    String? flowId,
    Iterable<String>? flowIds,
    Map<String, Object?> params = const <String, Object?>{},
  }) {}

  @override
  void enterFlow(String flowId) {}

  @override
  void enterFlows(Iterable<String> flowIds) {}

  @override
  void exitFlow() {}
}

/// 默认实现：拼事件 ID → 采集 App 属性 → POST 上报。
///
/// 事件 ID 与触发时刻在 [track] 里**同步**采样，异步只发生在属性采集与网络
/// 请求上：点位调用不被网络阻塞，上报耗时也不会污染事件发生时间。
final class RemoteAnalyticsReporter implements AnalyticsReporter {
  RemoteAnalyticsReporter(
    this._uploader,
    this._appContextSource, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AnalyticsEventUploader _uploader;
  final AnalyticsAppContextSource _appContextSource;
  final DateTime Function() _clock;

  /// 当前活动流程 ID（已归一化去重）；空表示无流程上下文。
  List<String> _activeFlowIds = const <String>[];

  /// 进程内的触发序号，用于拼出唯一的 [AnalyticsEventReport.triggerId]。
  int _triggerSequence = 0;

  /// 当前活动流程快照（调试与测试用）。
  List<String> get activeFlowIds => List<String>.unmodifiable(_activeFlowIds);

  @override
  void enterFlow(String flowId) => enterFlows(<String>[flowId]);

  @override
  void enterFlows(Iterable<String> flowIds) {
    _activeFlowIds = _normalizeFlowIds(flowIds);
  }

  @override
  void exitFlow() {
    _activeFlowIds = const <String>[];
  }

  @override
  void track(
    String eventId, {
    String? flowId,
    Iterable<String>? flowIds,
    Map<String, Object?> params = const <String, Object?>{},
  }) {
    final eventKey = normalizeAnalyticsEventKey(eventId);
    if (eventKey.isEmpty) {
      // 只有流程 ID、没有事件 ID：拼不出组合 ID，不上报。
      appLog('[analytics] 丢弃埋点（缺事件 ID）：flowId=$flowId');
      return;
    }

    // 显式流程参数优先于上下文；显式传了参数（哪怕空列表）就不再回退上下文。
    final hasExplicitFlows = flowId != null || flowIds != null;
    final requestedFlows = hasExplicitFlows
        ? _normalizeFlowIds(<String>[?flowId, ...?flowIds])
        : _activeFlowIds;

    if (requestedFlows.isEmpty) {
      // 只有事件 ID、没有流程 ID：同样拼不出组合 ID，不上报。
      appLog('[analytics] 丢弃埋点（缺流程 ID）：eventId=$eventId');
      return;
    }

    final entries = <AnalyticsEventEntry>[];
    for (final requestedFlowId in requestedFlows) {
      try {
        entries.add(
          AnalyticsEventEntry(
            eventId: composeAnalyticsEventId(
              flowId: requestedFlowId,
              eventId: eventKey,
            ),
            eventKey: eventKey,
            flowId: requestedFlowId,
          ),
        );
      } on Object catch (error) {
        appLog('[analytics] 跳过非法流程 ID：$requestedFlowId（$error）');
      }
    }

    if (entries.isEmpty) {
      // 请求的流程全部非法：整次丢弃，不退化成「无前缀事件」——否则会把
      // 某个流程的点位记成全局点位，污染报表。
      appLog('[analytics] 整次触发丢弃（流程 ID 均非法）：$eventId');
      return;
    }

    final occurredAt = _clock();
    unawaited(
      _upload(
        triggerId:
            '${occurredAt.toUtc().microsecondsSinceEpoch}-${_triggerSequence++}',
        entries: List<AnalyticsEventEntry>.unmodifiable(entries),
        params: params,
        occurredAt: occurredAt,
      ),
    );
  }

  /// 归一化流程 ID 列表：去空白与首尾分隔符、丢空值、按出现顺序去重。
  static List<String> _normalizeFlowIds(Iterable<String> flowIds) {
    final normalized = <String>[];
    for (final flowId in flowIds) {
      final value = normalizeAnalyticsFlowId(flowId);
      if (value.isEmpty || normalized.contains(value)) continue;
      normalized.add(value);
    }
    return List<String>.unmodifiable(normalized);
  }

  Future<void> _upload({
    required String triggerId,
    required List<AnalyticsEventEntry> entries,
    required Map<String, Object?> params,
    required DateTime occurredAt,
  }) async {
    var app = AnalyticsAppContext.empty;
    try {
      app = await _appContextSource.read();
    } on Object catch (error) {
      appLog('[analytics] 采集 App 属性失败，按空属性上报：$triggerId（$error）');
    }
    try {
      await _uploader.upload(
        AnalyticsEventReport(
          triggerId: triggerId,
          events: entries,
          app: app,
          occurredAt: occurredAt,
          params: params,
        ),
      );
    } on Object catch (error) {
      appLog('[analytics] 上报失败（已忽略）：$triggerId（$error）');
    }
  }
}
