import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/analytics_providers.dart';
import 'analytics_page_registry.dart';
import 'analytics_page_view.dart';

/// 路由页自动曝光：按页面组件类型解析 pageId，并把页面包成「跟随路由可见性」的曝光。
///
/// 为什么放在路由层而不是每个页面里手写：
///   - App 有 140+ 个登记页面，逐页手写 `AnalyticsPageView` 既容易漏，也会让业务页
///     到处依赖埋点组件；
///   - `petSlideRoute` / `MaterialPageRoute` 都经过这里，新增页面只要在
///     `tool/analytics_pages.json` 登记组件类就能自动统计。
///
/// 解析不到组件类时退化成一次 `app_unmapped_route`（按组件类型名），
/// 便于从「未映射路由 Top」发现漏登记的页面；同一个类型只报一次。
Widget analyticsPageViewFor(
  Widget page, {
  String entry = 'push',
  String? pageId,
}) {
  final String? resolved = pageId ?? analyticsPageIdForWidget(page);
  if (resolved == null) {
    return _AnalyticsUnmappedPageProbe(page: page);
  }
  return AnalyticsPageView(
    pageId: resolved,
    entry: entry,
    routeAware: true,
    child: page,
  );
}

/// 未登记组件的兜底探针：只上报一次未映射路由，不产生 page_view。
final class _AnalyticsUnmappedPageProbe extends ConsumerStatefulWidget {
  const _AnalyticsUnmappedPageProbe({required this.page});

  final Widget page;

  @override
  ConsumerState<_AnalyticsUnmappedPageProbe> createState() =>
      _AnalyticsUnmappedPageProbeState();
}

class _AnalyticsUnmappedPageProbeState
    extends ConsumerState<_AnalyticsUnmappedPageProbe> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(analyticsClientProvider)
          .markUnmappedRoute('unnamed:${widget.page.runtimeType}');
    });
  }

  @override
  Widget build(BuildContext context) => widget.page;
}
