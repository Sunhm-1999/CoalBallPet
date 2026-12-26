import 'package:flutter/widgets.dart';

/// 主 Tab 外壳（[MainTabPage]）与内嵌页面之间的协作桥。
///
/// 内嵌到外壳里的四个 Tab 页面不再渲染自己的底部导航与 [PopScope]，
/// 而是通过本桥把三件事委托给外壳统一处理：
///
/// - [scrollToTop]：点击当前 Tab 时把该页滚动回顶（与原有「点击当前 Tab 回顶」
///   行为一致）；
/// - [routePopAllowed]：当前页面是否允许系统返回直接 pop 路由（页面内部还有
///   浮层/二级面时返回 false，由 [handleBack] 先关闭浮层）；
/// - [handleBack]：页面内部返回处理（关闭详情浮层、退回二级面等）。
///
/// 桥由外壳创建，随页面 Widget 注入；页面 State 在 [State.initState] 注册、
/// [State.dispose] 注销。外壳只会在页面仍存活时读取回调。
final class TabShellBridge {
  VoidCallback? scrollToTop;
  VoidCallback? handleBack;
  bool Function()? routePopAllowed;

  /// 内嵌页当前是否有需要让主 Tab 底部导航让位的浮层/详情页。
  ///
  /// 为 true 时外壳把页面底部的主导航隐藏（Offstage），由内嵌页自身的
  /// 底层导航（如摄像机详情的 设备/语音/云台/功能 Tab）接管屏幕底部；
  /// 与独立路由模式下各页面自己 `Offstage(offstage: hasOverlay)` 隐藏导航栏
  /// 的行为保持一致。
  final ValueNotifier<bool> overlayOpen = ValueNotifier<bool>(false);

  /// 内嵌页当前是否有「**只压暗、不让位**」的浮层（注册引导的三段聚光灯）。
  ///
  /// 与 [overlayOpen] 的区别：那个是**隐藏**底栏（整页接管的宠物档案 / 配网流程）；这个让
  /// 底栏**留在原地**被压暗（`PetColors.coachSpotlightScrim`）——于是底部既不会出现一块
  /// 「空灰」，也不会出现一条亮着的导航栏压在浮层上（用户口径 2026-10-10）。
  ///
  /// 压暗由外壳在底栏**原位**盖一层同色 `coachSpotlightScrim` 实现（`main_tab_page.dart`，
  /// 裁到栏面自身的圆角形状）：页面内的满铺遮罩已经压暗过整块页面背景，底栏圆角之外必须
  /// 原样透出它，不能再盖一块矩形色（用户口径 2026-10-10 第二轮：底栏上方左右出现偏黑的
  /// 边）。**不要**再改回 `ColorFiltered` + `BlendMode.srcATop`——玻璃底栏里的
  /// `BackdropFilter` 叠加 ColorFilterLayer 在真机（Impeller）上属于不可靠组合，
  /// 可能把整条底栏画不出来（2026-10-27）。
  final ValueNotifier<bool> navDimmed = ValueNotifier<bool>(false);

  /// 由内嵌页面在 [State.initState] 调用注册回调。
  void attach({
    VoidCallback? scrollToTop,
    VoidCallback? handleBack,
    bool Function()? routePopAllowed,
  }) {
    this.scrollToTop = scrollToTop;
    this.handleBack = handleBack;
    this.routePopAllowed = routePopAllowed;
  }

  /// 内嵌页面在浮层/详情开关时设置主 Tab 导航是否让位。
  void setOverlayOpen(bool value) => overlayOpen.value = value;

  /// 内嵌页面在聚光灯浮层开关时设置主 Tab 导航是否**只压暗**（不让位）。
  void setNavDimmed(bool value) => navDimmed.value = value;

  /// 由内嵌页面在 [State.dispose] 调用注销回调。
  void detach() {
    scrollToTop = null;
    handleBack = null;
    routePopAllowed = null;
    overlayOpen.value = false;
    navDimmed.value = false;
  }
}
