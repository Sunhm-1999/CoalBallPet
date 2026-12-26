import 'package:flutter/foundation.dart';

/// 页面栈与停留计时（docs/埋点方案/06 §5）。
///
/// 职责：
///   - 维护页面栈，推导 `page_view` 的 `from`；
///   - 用 `Stopwatch` 计停留时长（墙钟差值会被用户改系统时间污染）；
///   - 同一页面 300 ms 内的重复曝光合并、Tab 页 1 s 内不重复上报；
///   - 给每次曝光分配 `visitIndex`，与随后的 `page_leave` 配对。
final class AnalyticsPageTracker {
  AnalyticsPageTracker({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  /// 同一页面去重窗口：页面重建会在极短时间内重复触发曝光。
  static const Duration duplicateWindow = Duration(milliseconds: 300);

  /// Tab 页最短重复曝光间隔。
  static const Duration tabWindow = Duration(seconds: 1);

  final DateTime Function() _clock;

  final List<_PageEntry> _stack = <_PageEntry>[];
  final Map<String, int> _visitCounters = <String, int>{};
  final Map<String, DateTime> _lastViewAt = <String, DateTime>{};

  /// 当前页面 ID；栈空时返回 null。
  String? get currentPageId => _stack.isEmpty ? null : _stack.last.pageId;

  /// 上一个页面 ID（`from` 的来源）。
  String? get previousPageId =>
      _stack.length < 2 ? null : _stack[_stack.length - 2].pageId;

  /// 开始一次页面曝光，返回本次访问序号；被去重时返回 0。
  ///
  /// [tabPage] 为 true 时额外应用 1 s 节流（Tab 快速来回切不重复计数）。
  int enter(String pageId, {String? flowId, bool tabPage = false}) {
    final String value = pageId.trim();
    if (value.isEmpty) return 0;
    final DateTime now = _clock();
    final DateTime? last = _lastViewAt[value];
    final Duration window = tabPage ? tabWindow : duplicateWindow;
    if (last != null && now.difference(last) < window) {
      return 0;
    }
    _lastViewAt[value] = now;
    final int visitIndex = (_visitCounters[value] ?? 0) + 1;
    _visitCounters[value] = visitIndex;
    _stack.add(
      _PageEntry(
        pageId: value,
        flowId: flowId,
        visitIndex: visitIndex,
        viewedAtMs: now.millisecondsSinceEpoch,
        watch: Stopwatch()..start(),
      ),
    );
    return visitIndex;
  }

  /// 结束一次页面曝光，返回停留时长；页面不在栈内时返回 null（视为重复离开）。
  AnalyticsPageLeave? leave(String pageId, {String? leaveReason}) {
    final String value = pageId.trim();
    final int index = _stack.lastIndexWhere(
      (_PageEntry entry) => entry.pageId == value,
    );
    if (index < 0) return null;
    final _PageEntry entry = _stack.removeAt(index);
    entry.watch.stop();
    return AnalyticsPageLeave(
      pageId: value,
      durationMs: entry.watch.elapsedMilliseconds,
      visitIndex: entry.visitIndex,
      viewedAtMs: entry.viewedAtMs,
      leave: leaveReason,
    );
  }

  /// 退出栈顶页面（路由 pop 时使用）。
  AnalyticsPageLeave? leaveTop({String? leaveReason}) {
    if (_stack.isEmpty) return null;
    final _PageEntry entry = _stack.removeLast();
    entry.watch.stop();
    return AnalyticsPageLeave(
      pageId: entry.pageId,
      durationMs: entry.watch.elapsedMilliseconds,
      visitIndex: entry.visitIndex,
      viewedAtMs: entry.viewedAtMs,
      leave: leaveReason,
    );
  }

  /// 当前栈内正在计时的页面数（调试面板用）。
  int get depth => _stack.length;

  /// 清空页面栈（会话失效、进程退出）。
  void clear() {
    for (final _PageEntry entry in _stack) {
      entry.watch.stop();
    }
    _stack.clear();
    _lastViewAt.clear();
  }

  /// 页面栈快照（`from` 推导与调试使用）。
  List<String> get stackPageIds =>
      List<String>.unmodifiable(_stack.map((_PageEntry entry) => entry.pageId));

  /// 栈顶页面的流程（页面曝光归因用）。
  String? get currentFlowId => _stack.isEmpty ? null : _stack.last.flowId;
}

/// 一次页面离开的结果。
@immutable
final class AnalyticsPageLeave {
  const AnalyticsPageLeave({
    required this.pageId,
    required this.durationMs,
    required this.visitIndex,
    required this.viewedAtMs,
    this.leave,
  });

  /// 页面 ID。
  final String pageId;

  /// 停留时长（毫秒，单调时钟）。
  final int durationMs;

  /// 与 `page_view` 配对的访问序号。
  final int visitIndex;

  /// 本次曝光开始时的客户端墙钟毫秒。
  ///
  /// 仅用于服务端把跨 UTC 日离开的停留归到「曝光日」；聚合分区仍以 received_at 为准，
  /// 服务端会校验它与接收时刻的偏差，避免用户改系统时间把历史数据打乱。
  final int viewedAtMs;

  /// 离开方式：`back` / `push` / `tab` / `background` / `app_exit`。
  final String? leave;
}

/// 页面栈条目。
final class _PageEntry {
  _PageEntry({
    required this.pageId,
    required this.flowId,
    required this.visitIndex,
    required this.viewedAtMs,
    required this.watch,
  });

  final String pageId;
  final String? flowId;
  final int visitIndex;
  final int viewedAtMs;
  final Stopwatch watch;
}
