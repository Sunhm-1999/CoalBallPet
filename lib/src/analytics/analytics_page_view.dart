import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/analytics_providers.dart';
import 'analytics_client.dart';

/// 页面曝光包裹组件：没有路由名的页面（Tab 页、内层页、业务弹层）用它上报曝光。
///
/// 用法：
/// ```dart
/// AnalyticsPageView(pageId: AnalyticsPageId.homeMain, child: const HomePage());
/// ```
/// 行为：页面可见时上报 `page_view`，不可见 / 销毁时上报 `page_leave`（带停留时长），
/// 并把页面压入页面栈以推导后续页面的 `from`。
///
/// [routeAware] 为 true 时用于「路由页」：由 [ModalRoute.isCurrent] 判断可见性，
/// 被其他页面或弹层盖住时暂停计时，重新回到栈顶时再补一次 `page_view`。
/// 这样停留时长不会把被盖住的时间算进去，返回页面也不会漏曝光。
final class AnalyticsPageView extends ConsumerStatefulWidget {
  const AnalyticsPageView({
    super.key,
    required this.pageId,
    required this.child,
    this.flowId,
    this.entry,
    this.referrer,
    this.tabPage = false,
    this.leaveReason = 'back',
    this.routeAware = false,
  });

  /// 页面 ID（必须是注册表里的 pageId）。
  final String pageId;

  /// 被包裹的页面内容。
  final Widget child;

  /// 该页面默认归属的流程；为空时按注册表 `page → 默认流程` 兜底。
  final String? flowId;

  /// 进入方式：`tab` / `push` / `cold_start` / `deeplink` / `dialog`。
  final String? entry;

  /// 业务来源标识（如 `home.task_card`）。
  final String? referrer;

  /// 是否为常驻 Tab 页（应用 1 s 节流）。
  final bool tabPage;

  /// 离开方式：`back` / `tab` / `push` / `background` / `app_exit`。
  final String leaveReason;

  /// 是否跟随路由可见性自动暂停 / 恢复。
  ///
  /// 路由级包装（`analyticsPageViewFor`）传 true；页面内已有的手写包装保持 false，
  /// 避免同一个页面被路由级和页面级各订阅一次可见性。
  final bool routeAware;

  @override
  ConsumerState<AnalyticsPageView> createState() => _AnalyticsPageViewState();
}

class _AnalyticsPageViewState extends ConsumerState<AnalyticsPageView> {
  AnalyticsClient? _client;
  bool _visible = false;
  bool _reported = false;
  bool _everReported = false;

  @override
  void initState() {
    super.initState();
    if (!widget.routeAware) {
      // 页面内手写包装：在首帧后上报，保证公共属性（屏幕尺寸）已经稳定。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _reportView(entry: widget.entry ?? 'push');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.routeAware) return widget.child;
    // 依赖 ModalRoute：路由被盖住 / 重新回到栈顶时，InheritedModel 会触发重建。
    final bool current = ModalRoute.of(context)?.isCurrent ?? true;
    if (current != _visible) {
      _visible = current;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _visible != current) return;
        if (current) {
          _reportView(entry: _everReported ? 'back' : (widget.entry ?? 'push'));
        } else {
          _reportLeave('push');
        }
      });
    }
    return widget.child;
  }

  /// 上报一次可见；`_reported` 防止同一段可见期重复入栈。
  void _reportView({required String entry}) {
    if (_reported) return;
    final AnalyticsClient client = _client ?? ref.read(analyticsClientProvider);
    _client = client;
    if (widget.flowId != null) client.enterFlow(widget.flowId!);
    client.pageView(
      widget.pageId,
      entry: entry,
      referrer: widget.referrer,
      tabPage: widget.tabPage,
      flowId: widget.flowId,
    );
    _reported = true;
    _everReported = true;
  }

  /// 上报一次离开；没有配对曝光时直接忽略（页面被节流合并或重复离开）。
  void _reportLeave(String leave) {
    if (!_reported) return;
    final AnalyticsClient? client = _client;
    if (client != null) {
      client.pageLeave(widget.pageId, leave: leave);
      if (widget.flowId != null) client.exitFlow(widget.flowId);
    }
    _reported = false;
  }

  @override
  void dispose() {
    if (widget.routeAware) {
      // 正常 pop 时 route 已经不可见，dispose 只做兜底；被 remove 时这里负责收尾。
      _reportLeave(widget.leaveReason);
    } else {
      final AnalyticsClient? client = _client;
      if (client != null) {
        client.pageLeave(widget.pageId, leave: widget.leaveReason);
        if (widget.flowId != null) client.exitFlow(widget.flowId);
      }
    }
    super.dispose();
  }
}
