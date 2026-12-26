import 'package:flutter/material.dart';

import '../analytics/analytics_page_scope.dart';
import 'pet_tokens.dart';

/// 全局页面转场：新页面从右侧推入、旧页面轻微左移（parallax）；
/// 返回时当前页向右退出、下层页面从左侧推入。
///
/// 通过 `ThemeData.pageTransitionsTheme` 应用到所有 `MaterialPageRoute` 与
/// 具名路由；显式构造的 `PageRouteBuilder` 跳转统一走 [petSlideRoute]，
/// 保证全部页面跳转使用同一套转场。遵循 `MediaQuery.disableAnimationsOf`。
class PetPageTransitionsBuilder extends PageTransitionsBuilder {
  const PetPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // 所有 MaterialPageRoute / 命名路由都从这里过：按页面组件类型补一次自动曝光，
    // 页面被盖住 / 重新可见时由 AnalyticsPageView 自己暂停 / 恢复计时。
    final Widget tracked = analyticsPageViewFor(
      child,
      entry: route.isFirst ? 'cold_start' : 'push',
    );
    return buildPetSlideTransition(
      context,
      animation,
      secondaryAnimation,
      tracked,
    );
  }
}

/// 显式构造页面路由（原 `PageRouteBuilder(transitionDuration: Duration.zero)`）
/// 统一改用该工厂，获得与全局转场一致的左右推入/推出动画。
///
/// [animate] 为 false 时保持瞬时切换；[slideFromRight] 为 false 时新页面从
/// 左侧推入（下层页面向右让位），用于底部 Tab 向左切换，pop 反向退出。
PageRouteBuilder<T> petSlideRoute<T>({
  required WidgetBuilder pageBuilder,
  bool opaque = true,
  Color? barrierColor,
  RouteSettings? settings,
  bool animate = true,
  bool slideFromRight = true,
  // 页面组件类无法唯一确定 pageId 时（例如 pageBuilder 返回通用 Scope 包装），
  // 由调用方显式指定；绝大多数跳转留空即可按组件类型自动解析。
  String? pageId,
}) {
  return PageRouteBuilder<T>(
    settings: settings,
    opaque: opaque,
    barrierColor: barrierColor,
    transitionDuration: animate ? PetMotion.slow : Duration.zero,
    reverseTransitionDuration: animate ? PetMotion.normal : Duration.zero,
    pageBuilder: (context, _, _) =>
        analyticsPageViewFor(pageBuilder(context), pageId: pageId),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        animate
        ? buildPetSlideTransition(
            context,
            animation,
            secondaryAnimation,
            child,
            slideFromRight: slideFromRight,
          )
        : child,
  );
}

/// 沉浸式播放页专用路由：**淡入淡出**，不走左右推入。
///
/// 2026-10-27 用户口径（逐字）：「有时候从视频播放页返回，会整个页面闪一下黑色」——
/// 播放页是整屏黑底 + 平台视频层（`PetVideoSurface` 默认 `platformView`，华为 / 荣耀
/// 上是独立原生图层），左右推入时那整块黑会横扫过屏幕、返回时更容易闪一帧黑。
/// 改成淡出：返回时黑底整体淡掉、下层页面渐显，不会有黑色横扫的中间态。
PageRouteBuilder<T> petFadeRoute<T>({
  required WidgetBuilder pageBuilder,
  RouteSettings? settings,
  String? pageId,
}) {
  return PageRouteBuilder<T>(
    settings: settings,
    opaque: true,
    transitionDuration: PetMotion.normal,
    reverseTransitionDuration: PetMotion.fast,
    pageBuilder: (context, _, _) =>
        analyticsPageViewFor(pageBuilder(context), pageId: pageId),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      );
    },
  );
}

/// 「就地接续」型转场：**淡入 + 轻微放大**（[fromScale] → 100%），不做左右推入。
///
/// 2026-11-12 用户口径（专属形象）：付款成功后进「生成过程」页，原来的左右推入读起来
/// 像"**又打开了一个页面**"；这一档希望像同一块内容就地展开。于是新页原地淡入、从
/// 97% 轻轻放大到 100%，下层页面不参与视差；返回时反向淡出（比入场更快一档）。
///
/// 只给"点完按钮、内容就地接着跑"的接管页用（目前只有专属形象的生成过程页）；
/// 常规页面跳转仍走 [petSlideRoute]，保持全 App 一套转场口径。
PageRouteBuilder<T> petFadeScaleRoute<T>({
  required WidgetBuilder pageBuilder,
  RouteSettings? settings,
  double fromScale = 0.97,
  String? pageId,
}) {
  return PageRouteBuilder<T>(
    settings: settings,
    opaque: true,
    // 淡入比左右推入更快一档：一段 220ms 的交叉溶解读到的是"内容就地变了"，
    // 拖到 320ms 反而会看清楚"两层页面在叠着换"。
    transitionDuration: PetMotion.normal,
    reverseTransitionDuration: PetMotion.fast,
    pageBuilder: (context, _, _) =>
        analyticsPageViewFor(pageBuilder(context), pageId: pageId),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      // 与 [petSlideRoute] 同一条：整页包一层 `RepaintBoundary`，淡入 / 放大只搬一张
      // 已缓存的位图，转场期间不跟着重绘整页内容（插画底、网格、图片都很重）。
      return RepaintBoundary(
        child: FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: fromScale, end: 1).animate(curved),
            child: child,
          ),
        ),
      );
    },
  );
}

/// 左右推入/推出转场主体（push 从右进、下层左移；pop 反向）。
///
/// [slideFromRight] 为 false 时新页面从左侧推入、下层页面向右让位，
/// 用于底部 Tab 向左切换，保证推入方向与 Tab 移动方向一致。
Widget buildPetSlideTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child, {
  bool slideFromRight = true,
}) {
  if (MediaQuery.disableAnimationsOf(context)) return child;
  final incoming = CurvedAnimation(
    parent: animation,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  final outgoing = CurvedAnimation(
    parent: secondaryAnimation,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  final direction = slideFromRight ? 1.0 : -1.0;
  // 2026-10-27 用户口径：「这种页面进入切换就很流畅，把 app 内所有的这种左滑效果切换都用
  // 这种」——全 App 的左滑转场本来就是这一份实现，差别在**转场期间是否重绘**：页面里
  // 有插画模糊底、列表、图片，平移时若每帧重绘整页，就会掉帧、看着发顿。
  // 这里给整页包一层 `RepaintBoundary`：平移只搬一张已缓存的位图，转场因此和
  // 「搭配餐详情页」那条一样顺。内容自身在转场中仍会正常重绘（滚动、淡入都不受影响）。
  return RepaintBoundary(
    child: SlideTransition(
      position: Tween<Offset>(
        begin: Offset(direction, 0),
        end: Offset.zero,
      ).animate(incoming),
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Offset.zero,
          end: Offset(-direction * 0.25, 0),
        ).animate(outgoing),
        child: child,
      ),
    ),
  );
}
