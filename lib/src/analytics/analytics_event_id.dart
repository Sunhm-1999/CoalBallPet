/// 埋点事件 ID 的拼装规则：`流程 ID + 分隔符 + 事件 ID`。
///
/// 点位上报只关心「流程」和「事件」两个片段，最终交给上报器的是拼好的整串：
/// 流程 `01` + 事件 `login_begin` → `01_login_begin`。
///
/// 片段允许调用方按书写习惯带上首尾分隔符（`01_` / `_login_begin`），拼装前
/// 会统一归一化，避免出现 `01__login_begin` 这类由书写习惯造成的脏 ID。
library;

/// 流程 ID 与事件 ID 之间的分隔符。
const String analyticsEventIdSeparator = '_';

/// 片段允许的字符集：字母、数字、下划线、点、短横线。
final RegExp _segmentPattern = RegExp(r'^[A-Za-z0-9_.-]+$');

/// `_` 的 UTF-16 码元，用于零分配地裁剪首尾分隔符。
const int _separatorUnit = 0x5F;

/// 归一化流程 ID：去掉首尾空白与首尾分隔符，返回空串表示「无流程」。
String normalizeAnalyticsFlowId(String? flowId) =>
    _trimSeparators((flowId ?? '').trim());

/// 归一化事件 ID 片段。
String normalizeAnalyticsEventKey(String? eventId) =>
    _trimSeparators((eventId ?? '').trim());

/// 拼装最终上报的事件 ID。
///
/// - [flowId] 为空（或只有分隔符）时只返回 [eventId]，不补前导分隔符；
/// - [eventId] 归一化后为空、或任一片段含非法字符时抛 [ArgumentError]：
///   上报器会兜住该异常并丢弃这条事件，避免脏 ID 静默写进报表。
String composeAnalyticsEventId({
  required String? flowId,
  required String eventId,
}) {
  final eventKey = normalizeAnalyticsEventKey(eventId);
  if (eventKey.isEmpty) {
    throw ArgumentError.value(eventId, 'eventId', '埋点事件 ID 不能为空。');
  }
  _ensureValidSegment(eventKey, name: 'eventId', raw: eventId);
  final normalizedFlowId = normalizeAnalyticsFlowId(flowId);
  if (normalizedFlowId.isEmpty) return eventKey;
  _ensureValidSegment(normalizedFlowId, name: 'flowId', raw: flowId);
  return '$normalizedFlowId$analyticsEventIdSeparator$eventKey';
}

void _ensureValidSegment(
  String segment, {
  required String name,
  required Object? raw,
}) {
  if (!_segmentPattern.hasMatch(segment)) {
    throw ArgumentError.value(raw, name, '埋点 ID 片段只允许字母、数字、下划线、点和短横线。');
  }
}

String _trimSeparators(String value) {
  var start = 0;
  var end = value.length;
  while (start < end && value.codeUnitAt(start) == _separatorUnit) {
    start++;
  }
  while (end > start && value.codeUnitAt(end - 1) == _separatorUnit) {
    end--;
  }
  if (start == 0 && end == value.length) return value;
  return value.substring(start, end);
}
