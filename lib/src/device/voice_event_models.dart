// 项圈声音事件（`GET .../pets/{petId}/voice_events`）的领域模型。
//
// 本期只服务「宠物声音 · 音频列表」：按宠物拉最近 7 天的声音事件、听原声。
// 翻译 / 解锁 / 扣费 / 收藏 / 实时推送都不在范围内，响应里即使带了这些字段也
// 不解析、不缓存。
//
// 契约口径（service_gateway）：
// - `occurredAt` / `audioUrlExpiresAt` 是 protobuf int64 的 Unix 毫秒；
//   服务端可能按标准输出十进制字符串，也可能输出 number，客户端两种都认；
// - `audioUrl` 是 COS 短期签名地址（约 1 小时），**不持久化**；
// - `audioExpired=true` 表示服务端已过保留期，客户端据此禁用播放；
// - 零值字段会被 proto3 省略，缺失按空串 / 0 / false 处理。

/// 声音事件的状态机器码：采集成功（本期不展示）。
const String voiceEventStateCollected = 'VOICE_EVENT_STATE_COLLECTED';

/// 声音事件的状态机器码：没听清（本期只用于灰字文案）。
const String voiceEventStateInvalid = 'VOICE_EVENT_STATE_INVALID';

/// 一条项圈声音事件。
final class VoiceEvent {
  const VoiceEvent({
    required this.eventId,
    required this.occurredAtMs,
    required this.durationMs,
    required this.state,
    required this.audioUrl,
    required this.audioUrlExpiresAtMs,
    required this.audioExpired,
  });

  /// 列表 key、播放去重键（UUID v7）。
  final String eventId;

  /// 事件发生时刻（Unix 毫秒）；按本地自然日分组。
  final int occurredAtMs;

  /// 音频时长（毫秒）。
  final int durationMs;

  /// 服务端状态机器码（本期只判断 [voiceEventStateInvalid]）。
  final String state;

  /// 原声签名地址；为空串表示本次没有可播地址。
  final String audioUrl;

  /// 签名失效时刻（Unix 毫秒）；0 = 服务端没有下发。
  final int audioUrlExpiresAtMs;

  /// 服务端是否已过保留期。
  final bool audioExpired;

  /// 事件发生时刻（本地时区，用于分组与 `HH:mm` 展示）。
  DateTime get occurredAt => DateTime.fromMillisecondsSinceEpoch(occurredAtMs);

  /// 是否为「没听清」。
  bool get isInvalid => state == voiceEventStateInvalid || state == 'INVALID';

  /// 是否有可播地址（不判断是否过期）。
  bool get hasAudioUrl => audioUrl.trim().isNotEmpty;

  /// 在 [now] 时刻这条原声是否已不可播。
  ///
  /// 服务端的 [audioExpired] 优先；否则看签名失效时刻。签名失效时刻缺失（0）
  /// 时只认 [audioExpired]。
  bool isAudioExpiredAt(DateTime now) {
    if (audioExpired) return true;
    if (audioUrlExpiresAtMs <= 0) return false;
    return now.millisecondsSinceEpoch >= audioUrlExpiresAtMs;
  }
}

/// 一页声音事件（服务端已按 `occurredAt` 倒序）。
final class VoiceEventPage {
  VoiceEventPage({
    required List<VoiceEvent> items,
    required this.nextCursorOccurredAtMs,
    required this.nextCursorEventId,
    required this.hasMore,
  }) : items = List<VoiceEvent>.unmodifiable(items);

  final List<VoiceEvent> items;

  /// 下一页游标：原样回传给 `cursorOccurredAtMs`。
  final int nextCursorOccurredAtMs;

  /// 下一页游标：原样回传给 `cursorEventId`；空串 = 没有。
  final String nextCursorEventId;

  final bool hasMore;
}
