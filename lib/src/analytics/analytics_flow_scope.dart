import 'analytics_registry.dart';

/// 可嵌套的流程栈（docs/埋点方案/02 §1 归属规则）。
///
/// 一条流程可能跨 3~5 个页面（绑定、下单、形象生成），平铺的「当前流程」无法表达；
/// 这里用栈：最近进入且未退出的流程在最顶，[current] 即栈顶。
/// 同一条流程重复进入不重复压栈（幂等），避免页面重建把栈撑爆。
final class AnalyticsFlowScope {
  final List<String> _stack = <String>[];

  /// 栈顶流程 ID；栈空时返回 null。
  String? get current => _stack.isEmpty ? null : _stack.last;

  /// 当前栈快照（自底向顶）。
  List<String> get snapshot => List<String>.unmodifiable(_stack);

  /// 进入一条流程。
  void enter(String flowId) {
    final String value = flowId.trim();
    if (value.isEmpty) return;
    if (_stack.isNotEmpty && _stack.last == value) return;
    _stack.add(value);
  }

  /// 退出栈顶流程；[flowId] 给出时只在栈顶匹配时退出，避免误弹。
  void exit([String? flowId]) {
    if (_stack.isEmpty) return;
    final String? target = flowId?.trim();
    if (target == null || target.isEmpty) {
      _stack.removeLast();
      return;
    }
    final int index = _stack.lastIndexOf(target);
    if (index >= 0) {
      _stack.removeAt(index);
    }
  }

  /// 清空栈（登录态切换、退出 App 时使用）。
  void clear() => _stack.clear();

  /// 页面事件的兜底流程：栈顶优先，其次页面默认流程。
  String? resolveForPage(String? pageId) {
    final String? top = current;
    if (top != null && top.isNotEmpty) return top;
    if (pageId == null || pageId.isEmpty) return null;
    return analyticsDefaultFlowByPageId[pageId];
  }
}

/// 流程栈的调试文本（日志用，不含业务参数）。
String describeAnalyticsFlows(List<String> flows) => flows.join('>');
