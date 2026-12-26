import 'package:flutter/foundation.dart';

import 'analytics_app_context.dart';

/// 拼好的一条事件：流程 ID 与事件 ID 合成的整串。
@immutable
final class AnalyticsEventEntry {
  const AnalyticsEventEntry({
    required this.eventId,
    required this.eventKey,
    required this.flowId,
  }) : assert(flowId != '', '上报事件必须带流程 ID（流程 ID + 事件 ID 组合口径）。');

  /// 最终上报 ID：流程 ID 与事件 ID 拼好的整串（`01_login_begin`）。
  final String eventId;

  /// 调用方传入的原始事件片段（`login_begin`），便于报表按事件聚合。
  final String eventKey;

  /// 归一化后的流程 ID（`01`）。上报口径要求必有值，不会为空串。
  final String flowId;

  Map<String, Object?> toJson() => <String, Object?>{
    'eventId': eventId,
    'eventKey': eventKey,
    'flowId': flowId,
  };
}

/// 一次点位触发的上报载荷。
///
/// 同一个触发点可以同时归属多个流程：此时 [events] 里装的是同一事件片段按
/// 各流程拼出的多条事件，共用同一个 [triggerId]，后端据此知道它们来自同一次
/// 触发（单流程时 [events] 长度为 1，形态统一）。
@immutable
final class AnalyticsEventReport {
  const AnalyticsEventReport({
    required this.triggerId,
    required this.events,
    required this.app,
    required this.occurredAt,
    this.params = const <String, Object?>{},
  });

  /// 同一次触发的关联 ID，形如 `微秒时间戳-触发序号`。
  final String triggerId;

  /// 本次触发命中的事件（至少一条）。
  final List<AnalyticsEventEntry> events;

  /// 上报时的 App 属性快照。
  final AnalyticsAppContext app;

  /// 点位触发时刻（网络耗时不影响该时间）。
  final DateTime occurredAt;

  /// 调用方附带的业务参数，原样上行（同一次触发的所有事件共用）。
  final Map<String, Object?> params;

  Map<String, Object?> toJson() => <String, Object?>{
    'triggerId': triggerId,
    'occurredAt': occurredAt.toUtc().millisecondsSinceEpoch,
    'app': app.toJson(),
    'params': params,
    'events': <Map<String, Object?>>[
      for (final event in events) event.toJson(),
    ],
  };
}
