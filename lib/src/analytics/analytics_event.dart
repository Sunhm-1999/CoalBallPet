import 'package:flutter/foundation.dart';

import 'analytics_app_context.dart';

/// 埋点事件分型（docs/埋点方案/02 §2）。
enum AnalyticsEtype {
  /// 页面曝光。
  page('page'),

  /// 元素曝光。
  view('view'),

  /// 点击。
  click('click'),

  /// 发起请求（会等待结果）。
  submit('submit'),

  /// 请求/任务结果，与 submit 配对。
  result('result'),

  /// 流程阶段推进。
  step('step');

  const AnalyticsEtype(this.wireName);

  /// 上报用的字符串值（与服务端契约一致的小写枚举）。
  final String wireName;
}

/// 一次上报里的事件条目（信封里的 `events[]`）。
@immutable
final class AnalyticsEventPayload {
  const AnalyticsEventPayload({
    required this.flowId,
    required this.eventKey,
    required this.etype,
    this.pageId,
    this.params = const <String, Object?>{},
  });

  /// 流程 ID（全局唯一）。
  final String flowId;

  /// 事件 ID（流程内唯一）。
  final String eventKey;

  /// 事件分型。
  final AnalyticsEtype etype;

  /// 页面 ID；无页面上下文时为空。
  final String? pageId;

  /// 事件级业务参数（只装业务属性，结构性字段走信封）。
  final Map<String, Object?> params;

  /// 上报整串 ID：`flowId_eventKey`（沿用既有拼装口径）。
  String get eventId => '${flowId}_$eventKey';

  Map<String, Object?> toJson() => <String, Object?>{
    'eventId': eventId,
    'flowId': flowId,
    'eventKey': eventKey,
    'etype': etype.wireName,
    if (pageId != null && pageId!.isNotEmpty) 'pageId': pageId,
    if (params.isNotEmpty) 'params': params,
  };
}

/// 一次触发的上报单元（信封里的 `reports[]`）。
///
/// 一次触发命中的多条事件共享同一个 [triggerId]：服务端按它做幂等与双写去重。
@immutable
final class AnalyticsReportPayload {
  const AnalyticsReportPayload({
    required this.triggerId,
    required this.occurredAtMs,
    required this.events,
    this.params = const <String, Object?>{},
  });

  /// 触发关联 ID（微秒时间戳-进程序号）。
  final String triggerId;

  /// 触发发生的墙钟时刻（Unix 毫秒，仅作展示维度）。
  final int occurredAtMs;

  /// 本次触发命中的事件（至少一条）。
  final List<AnalyticsEventPayload> events;

  /// 报告级共享参数（可选）。
  final Map<String, Object?> params;

  Map<String, Object?> toJson() => <String, Object?>{
    'triggerId': triggerId,
    'occurredAt': occurredAtMs,
    if (params.isNotEmpty) 'params': params,
    'events': <Map<String, Object?>>[
      for (final AnalyticsEventPayload event in events) event.toJson(),
    ],
  };

  /// 序列化为可落盘的一行 JSON（读取时用它回放）。
  Map<String, Object?> toEnvelopeJson() => toJson();
}

/// v2 上报信封（docs/埋点方案/07 §2.1）。
@immutable
final class AnalyticsBatchPayload {
  const AnalyticsBatchPayload({
    required this.clientId,
    required this.sessionId,
    required this.app,
    required this.common,
    required this.reports,
  });

  /// 契约版本常量：当前唯一实现是 v2。
  static const int apiVersion = 2;

  /// 埋点 SDK 版本（独立于 App 版本，便于服务端按 SDK 排查字段问题）。
  static const String sdkVersion = '2.0.0';

  /// 客户端安装 ID。
  final String clientId;

  /// 一次前台会话 ID。
  final String sessionId;

  /// App 与环境属性。
  final AnalyticsAppContext app;

  /// 公共属性（locale / timezone / screen / network / channel …）。
  final Map<String, Object?> common;

  /// 本批次的全部触发。
  final List<AnalyticsReportPayload> reports;

  /// 本批次事件总数（用于队列上限与日志）。
  int get eventCount => reports.fold(
    0,
    (int sum, AnalyticsReportPayload report) => sum + report.events.length,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'apiVersion': apiVersion,
    'sdkVersion': sdkVersion,
    'clientId': clientId,
    'sessionId': sessionId,
    'app': app.toJson(),
    'common': common,
    'reports': <Map<String, Object?>>[
      for (final AnalyticsReportPayload report in reports) report.toJson(),
    ],
  };
}
