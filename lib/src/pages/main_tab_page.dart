import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_client.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../app/providers/profile_providers.dart';
import '../app/providers/startup_timing_providers.dart';
import '../home/home_controller_notifier.dart';
import '../home/home_models.dart';
import '../profile/iap_reconcile_controller_notifier.dart';
import '../theme/pet_tokens.dart';
import '../widgets/content_scroll_activity.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_bottom_nav.dart';
import '../widgets/pet_glass_surface.dart';
import '../widgets/tab_shell_bridge.dart';
import '../health/presentation/pages/health_tab_page.dart';
import 'devices_page.dart';
import 'home_page.dart';
import 'profile_page.dart';

const _mainTabNavLabelFontSize =
    PetSizes.bottomNavigationLabelSize / PetType.fixedScale;

/// 主 Tab 外壳页：毛球小屋 / 健康 / 设备 / 我的。
///
/// 四个主 Tab 页面不再用路由 push 切换，而是作为 [PageView] 的三页内嵌在
/// 本外壳里；底部导航固定在外壳底部，**只允许点击底栏切换**——PageView 恒定
/// 使用 [NeverScrollableScrollPhysics]，手指左右滑动不再切页（内嵌页面自己的
/// 横向滚动/拖拽手势不受影响，反而不再被外壳抢走）。点击 Tab 时外壳把
/// [selectedTabProvider] 同步到 PageView。系统返回在非首页 Tab 上先回到
/// 毛球小屋，首页 Tab 上才允许 pop 路由。
///
/// 内嵌页面通过 [TabShellBridge] 把「滚动回顶 / 拦截返回 / 是否允许 pop」
/// 委托给外壳统一处理；不可见页面用 [TickerMode] 停掉 ticker。
class MainTabPage extends ConsumerStatefulWidget {
  const MainTabPage({
    this.navEntryIndex = 0,
    this.homeTabBuilder,
    this.showNavPetAvatar = true,
    super.key,
  });

  /// 进入外壳时的起始 Tab（当前所有入口均为 0）。
  final int navEntryIndex;

  /// 毛球小屋 Tab 的构造器；为空时用 [HomePage]。
  ///
  /// 无宠物入口（`/new-user-home`）用新手引导首页替换 [HomePage]，但**仍然挂在
  /// 本外壳里**：底栏固定在外壳底部，切 Tab 与其余三个 Tab 一样是 PageView 的
  /// 平滑切换，而不是让每个内嵌页各自 push 一整页路由把屏幕盖住。外壳创建
  /// [TabShellBridge] 并注入，内嵌页的返回/回顶/浮层让位语义与其余三个 Tab 一致。
  final Widget Function(TabShellBridge bridge)? homeTabBuilder;

  /// 底栏是否展示宠物头像。无宠物入口传 false：此时账号名下还没有任何宠物，
  /// 回退成演示宠物头像会让人误以为已经绑定了一只宠物。
  final bool showNavPetAvatar;

  @override
  ConsumerState<MainTabPage> createState() => _MainTabPageState();
}

class _MainTabPageState extends ConsumerState<MainTabPage> {
  late final PageController _pageController;
  late final List<TabShellBridge> _tabBridges;

  // 三个 Tab 页实例只在外壳 initState 构造一次并在 build 复用：
  // 切 Tab / 首页快照宠物变化 / 选中宠物变化导致外壳 rebuild 时，
  // PageView 收到的是同一 Widget 实例，Element 会短路更新，
  // 不再每次重建三页全新实例并全量重跑内嵌页 build
  // （TickerMode 只停 ticker，停不了 build 与 provider 通知）。
  late final Widget _homeTab;
  late final HealthTabPage _healthTab;
  late final DevicesPage _devicesTab;
  late final ProfilePage _profileTab;

  /// 外壳存活期等于会话期：登录后的 App Store 补单在 initState 取一次 notifier
  /// 并持有——`dispose` 里已不能再用 `ref.read`（widget 正在卸载，Riverpod 会抛
  /// 「Using ref when a widget is about to or has been unmounted is unsafe」）。
  late final IapReconcileControllerNotifier _iapReconcileNotifier;

  late int _reportedTab;

  /// 三个主 Tab 对应的 pageId（顺序与 `_tabBridges` 一致，口径见 appendix-A）。
  ///
  /// 无宠物入口（`/new-user-home`）的首个 Tab 是新手引导首页，不是 `room.home`：
  /// 如果继续沿用 `room.home`，页面分析会把新手首页的曝光算到毛球小屋头上。
  late final List<String> _tabPageIds;

  /// 外壳持有的埋点客户端：dispose 时不能再 `ref.read`，提前取一次。
  late final AnalyticsClient _analyticsClient;

  /// 当前路由是否在栈顶：被二级页 / 弹层盖住时暂停 Tab 页计时，返回时重新曝光。
  bool _routeCurrent = true;
  bool _tabListenerAttached = false;
  bool _entryTabSynced = false;
  bool _petSyncListenerAttached = false;
  bool _iapReconcileStarted = false;

  /// 切 Tab 动画进行中（同时是底栏玻璃降档、四页 ticker 的开关）：
  ///
  /// 用 [ValueNotifier] 而不是 `setState` —— 外壳 build 里只有底栏那个
  /// `AnimatedBuilder` 与 `PageView` 外面那个 `ValueListenableBuilder` 听它，
  /// 动画开始/结束各重建一次底栏与四页的 `TickerMode` 包装层，不牵动内嵌页本身。
  ///
  /// 为什么要这个开关：底栏是压在 `PageView` 之上的一层 `BackdropFilter`，切 Tab
  /// 动画里页面每帧都在它下面滑动，实时模糊每帧都要重新采样重算（整条栏全宽离屏
  /// 模糊），是「点底栏切换时卡」的主要来源。动画期间把玻璃退成静态面（blurSigma 0），
  /// 动画结束恢复——静止时底栏玻璃的观感一行未改（用户口径 2026-11-05）。
  ///
  /// 2026-11-24 起它还有第二个消费者：`PageView` 的 `TickerMode` 也等它落回
  /// false 才放行（见 [build] 里那段说明）——滑动那 220ms 里，目标页不恢复任何
  /// ticker 动效，落位后再一起启动。
  final ValueNotifier<bool> _tabAnimating = ValueNotifier<bool>(false);

  /// 内容正在滚动（底栏玻璃降档的**第二路**开关）。
  ///
  /// 与 [_tabAnimating] 完全同一口径：底栏是压在 `PageView` 之上的全宽
  /// `BackdropFilter`（σ18），而滚动期间它背后的内容**每帧都在变** ⇒ 实时模糊
  /// 每帧重新采样重算，是四个 Tab 共同的「滚动税」（首页没有余量付它）。
  /// 滚动那几秒把玻璃退成静态面（`blurSigma: 0`），停止滚动 160ms 后恢复；
  /// 静止时玻璃观感与改前逐项一致。
  ///
  /// 用 [ValueNotifier] 而不是 `setState`（与 [_tabAnimating] 同一范式）：外壳
  /// build 里只有底栏那一个 `AnimatedBuilder` 听它，滚动开始/结束各重建一次
  /// 底栏，**不牵动四页与外壳本身**。
  final ValueNotifier<bool> _contentScrolling = ValueNotifier<bool>(false);

  /// 滚动停止后的恢复延时：立刻恢复会在「手刚离开屏幕」那一刻闪一下玻璃强度，
  /// 等一拍再恢复，观感上就是「滚动时清透、停下后自然变回磨砂」。
  Timer? _scrollSettle;

  /// 滚动停止后多久把底栏玻璃降档撤掉。
  static const Duration _scrollSettleDelay = Duration(milliseconds: 160);

  /// 动画进行中又收到新的目标 Tab 时暂存，等当前动画结束后再执行，
  /// 避免「返回首页 select(0) 被进行中的切 Tab 动画吞掉」造成外壳停错页。
  int? _pendingTab;

  @override
  void initState() {
    super.initState();
    _reportedTab = widget.navEntryIndex;
    _analyticsClient = ref.read(analyticsClientProvider);
    _tabPageIds = <String>[
      widget.homeTabBuilder == null
          ? AnalyticsPageId.roomHome
          : AnalyticsPageId.onboardNewUserHome,
      AnalyticsPageId.healthCenter,
      AnalyticsPageId.deviceList,
      AnalyticsPageId.meCenter,
    ];
    _iapReconcileNotifier = ref.read(iapReconcileStateProvider.notifier);
    _pageController = PageController(initialPage: widget.navEntryIndex);
    _tabBridges = List<TabShellBridge>.generate(
      MainTabIndex.count,
      (_) => TabShellBridge(),
    );
    _homeTab =
        widget.homeTabBuilder?.call(_tabBridges[0]) ??
        HomePage(tabShellBridge: _tabBridges[0]);
    _healthTab = HealthTabPage(tabShellBridge: _tabBridges[1]);
    _devicesTab = DevicesPage(tabShellBridge: _tabBridges[2]);
    _profileTab = ProfilePage(tabShellBridge: _tabBridges[3]);
    // 主 Tab 是内嵌 PageView（不走 Navigator）：首个 Tab 的页面曝光在这里补报一次，
    // 后续切换由 [_handleSelectedTabChanged] 用 tabChanged 成对上报 leave/view。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _analyticsClient.pageView(
        _tabPageIds[widget.navEntryIndex],
        entry: 'cold_start',
        tabPage: true,
      );
      // 冷启动漏斗收尾：主界面首帧真正渲染完成，才上报 `home_first_frame`（带
      // `coldStartMs`）。只有从启动页分派进来的那一次有 pending；登录后再进首页、
      // 用户从后台回前台都不会重复（后者是 `app_foreground`）。
      ref.read(startupHomeFirstFrameProvider.notifier).reportIfPending();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_tabListenerAttached) {
      _tabListenerAttached = true;
      ref.listenManual<int>(selectedTabProvider, _handleSelectedTabChanged);
    }
    if (!_petSyncListenerAttached) {
      _petSyncListenerAttached = true;
      // 内嵌的设备/福利/我的页取 profileSelectedPetProvider 作为当前宠物；
      // 首页快照到达/切换宠物后同步一次，保证与其他 Tab 展示同一只宠物。
      ref.listenManual<HomePet?>(
        homePageStateProvider.select((s) => s.snapshot?.pet),
        (previous, next) {
          if (next == null) return;
          // 首页「刚创建 / 刚加入」的宠物交接：快照已经换成同一只，交接收尾。
          // 放在外壳这一层是兜底（首页实例随时可能先销毁，交接状态不能留在全局）。
          final handoff = ref.read(petHandoffProvider);
          if (handoff != null && handoff.petId == next.petId) {
            ref.read(petHandoffProvider.notifier).set(null);
          }
          final current = ref.read(profileSelectedPetProvider);
          if (current?.petId == next.petId && current?.name == next.name) {
            return;
          }
          ref
              .read(profileSelectedPetProvider.notifier)
              .set(petDemoProfileFromHomePet(next));
        },
      );
    }
    if (!_entryTabSynced) {
      _entryTabSynced = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(selectedTabProvider.notifier).select(widget.navEntryIndex);
        }
      });
    }
    if (!_iapReconcileStarted) {
      _iapReconcileStarted = true;
      // 冷启动已登录与登录页登录都汇聚到本外壳；外壳存活期等于会话期，
      // 在这里启动 iOS App Store 补单（startObserving + pending 上送），
      // 外壳销毁（登出/会话过期）时在 dispose 停止监听。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_iapReconcileNotifier.start());
        }
      });
    }
  }

  @override
  void dispose() {
    // 外壳被销毁时收尾当前 Tab 的停留计时（正常 pop 时已由页面可见性回调结束）。
    _analyticsClient.pageLeave(_tabPageIds[_reportedTab], leave: 'back');
    unawaited(_iapReconcileNotifier.stop());
    _scrollSettle?.cancel();
    _contentScrolling.dispose();
    _tabAnimating.dispose();
    _pageController.dispose();
    super.dispose();
  }

  /// 跟随外壳路由的可见性暂停 / 恢复当前 Tab 的曝光计时。
  ///
  /// 二级页或业务弹层盖住外壳时，Tab 页实际不可见；如果继续计时，
  /// 页面分析里的平均停留会把用户在二级页的时间算进来。
  void _syncRouteVisibility(bool current) {
    if (current == _routeCurrent) return;
    _routeCurrent = current;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _routeCurrent != current) return;
      if (current) {
        _analyticsClient.pageView(
          _tabPageIds[_reportedTab],
          entry: 'back',
          tabPage: true,
        );
      } else {
        _analyticsClient.pageLeave(_tabPageIds[_reportedTab], leave: 'push');
      }
    });
  }

  /// 内嵌页的滚动通知（`ScrollNotification` 从内嵌页的 `Scrollable` 一路冒泡到这里）。
  ///
  /// 只关心「开始 / 结束」两端：开始 ⇒ 立刻降档；结束 ⇒ 等 [_scrollSettleDelay]
  /// 再恢复。中间过程不碰任何状态（不 `setState`、不重建页面）。
  ///
  /// 返回 `false` 让通知继续冒泡（下拉刷新等既有消费者不受影响）。
  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification) {
      _scrollSettle?.cancel();
      _scrollSettle = null;
      if (!_contentScrolling.value) _contentScrolling.value = true;
    } else if (notification is ScrollEndNotification) {
      _scrollSettle?.cancel();
      _scrollSettle = Timer(_scrollSettleDelay, () {
        if (!mounted) return;
        _contentScrolling.value = false;
      });
    }
    return false;
  }

  void _handleSelectedTabChanged(int? previous, int next) {
    if (!mounted || next == _reportedTab) return;
    // 主 Tab 是同一个路由里的 PageView：切 Tab 不是路由变化，路由 observer 收不到；
    // 这里显式收掉上一个 Tab 的 toast，避免它盖在新 Tab 上（AGENTS §56 同族反馈）。
    hideFurballToast();
    if (!_pageController.hasClients) return;
    // 埋点：Tab 切换成对上报（旧 Tab 的 page_leave + 新 Tab 的 page_view，间隔 1 s 节流）。
    final int fromTab = _reportedTab;
    if (fromTab >= 0 &&
        fromTab < _tabPageIds.length &&
        next >= 0 &&
        next < _tabPageIds.length) {
      _analyticsClient.tabChanged(_tabPageIds[fromTab], _tabPageIds[next]);
    }
    if (_tabAnimating.value) {
      // 已在切 Tab 动画中：记下最新目标，动画结束后再补执行，不静默丢弃。
      _pendingTab = next;
      return;
    }
    _animateToTab(next);
  }

  /// 把外壳 PageView 切到 [index]，动画结束后补执行动画期间暂存的目标 Tab。
  void _animateToTab(int index) {
    if (!_pageController.hasClients) {
      _reportedTab = index;
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _reportedTab = index;
      _pageController.jumpToPage(index);
      return;
    }
    _reportedTab = index;
    _setTabAnimating(true);
    unawaited(
      _pageController
          .animateToPage(
            index,
            duration: PetMotion.normal,
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
            final pending = _pendingTab;
            _pendingTab = null;
            if (pending != null && pending != _reportedTab && mounted) {
              // 直接驱动 PageView，而不是再 select 一次：暂存目标那次 select 已经
              // 把 provider 置成同一个值，再 select 不会触发监听（state 相同不通知），
              // 兜底会被吞掉——底栏高亮读 provider 已经变了、可见页却停在原 Tab。
              //
              // 紧接着还有下一段动画：保持玻璃降档，不要在两次动画之间闪回一次。
              _animateToTab(pending);
              return;
            }
            _setTabAnimating(false);
          }),
    );
  }

  /// 切 Tab 动画开关：只驱动底栏玻璃降档/恢复（见 [_tabAnimating]）。
  ///
  /// `mounted` 守卫：外壳被销毁（登出 / 会话过期）时若动画仍在飞，`whenComplete`
  /// 会在 `dispose` 之后回来，这时不能再写已释放的 [ValueNotifier]。
  void _setTabAnimating(bool value) {
    if (!mounted || _tabAnimating.value == value) return;
    _tabAnimating.value = value;
  }

  void _handlePageChanged(int index) {
    _reportedTab = index;
    if (ref.read(selectedTabProvider) != index) {
      ref.read(selectedTabProvider.notifier).select(index);
    }
  }

  void _onNavSelected(int index) {
    if (index == ref.read(selectedTabProvider)) {
      _tabBridges[index].scrollToTop?.call();
      return;
    }
    ref.read(selectedTabProvider.notifier).select(index);
  }

  bool _currentPageAllowsPop() {
    return _tabBridges[_reportedTab].routePopAllowed?.call() ?? true;
  }

  void _handleSystemBack() {
    final bridge = _tabBridges[_reportedTab];
    if (bridge.routePopAllowed?.call() == false) {
      bridge.handleBack?.call();
      return;
    }
    if (_reportedTab != 0) {
      ref.read(selectedTabProvider.notifier).select(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    // 依赖 ModalRoute：被二级页 / 弹层盖住时 isCurrent 变 false，触发本页重建，
    // 由 [_syncRouteVisibility] 暂停 / 恢复当前 Tab 的停留计时。
    _syncRouteVisibility(ModalRoute.of(context)?.isCurrent ?? true);
    final selectedTab = ref.watch(selectedTabProvider);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    // 底部导航的宠物头像来源：与设备详情底栏共用同一份口径（`navPetProvider`）。
    final navPet = ref.watch(navPetProvider);
    // 三页复用 State 字段实例；`TickerMode` 在 PageView 里按当前 Tab 动态开关，
    // 包一层轻量 wrapper 不触发内嵌页重建（相同实例 Element 短路更新）。
    final tabPages = <Widget>[_homeTab, _healthTab, _devicesTab, _profileTab];
    // 系统返回的 `canPop` 必须跟着当前 Tab 的浮层状态走：外壳只在自身状态
    // （选中 Tab / 首页快照宠物 / 选中宠物）变化时重建，而「当前页有没有浮层」
    // 是内嵌页的事，只写桥上的 ValueNotifier。不监听这一路，`canPop` 会一直停在
    // 首帧算出来的值——新手引导、设备详情、商品详情这些满铺浮层期间按返回，会
    // 直接把整个外壳退掉（回到启动页/退出 App），而不是逐层关闭浮层。
    return ValueListenableBuilder<bool>(
      valueListenable: _tabBridges[selectedTab].overlayOpen,
      builder: (context, overlayOpen, child) => PopScope(
        canPop: _reportedTab == 0 && !overlayOpen && _currentPageAllowsPop(),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _handleSystemBack();
        },
        child: child!,
      ),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemStatusBarContrastEnforced: false,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.dark,
          systemNavigationBarContrastEnforced: false,
        ),
        child: Scaffold(
          extendBody: true,
          extendBodyBehindAppBar: true,
          // 主 Tab 外壳**不随键盘收窄 body**（2026-10-23）：登录成功那一下键盘还在
          // 下落动画里，首帧 `viewInsets.bottom` 仍大于 0；默认的
          // `resizeToAvoidBottomInset: true` 会把 body 整体压矮，底栏（Stack 里
          // `bottom: 0`）就跟着被顶到键盘上方，等键盘收完再落回屏底——用户看到
          // 的就是「刚进 App 底栏被顶上去、随后又恢复」。
          // 四个内嵌 Tab 主页面都没有输入框（输入都在各有独立 Scaffold 的二级页 /
          // 浮层里），关掉 resize 不会挡到输入；键盘弹出时底栏被键盘自然遮住。
          resizeToAvoidBottomInset: false,
          backgroundColor: Colors.transparent,
          body: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
                  // 这里**不再铺壳层页底**（2026-11-17）：四个内嵌 Tab（毛球小屋 /
                  // 设备 / 福利中心 / 我的）每一页都自带一张 `Positioned.fill` 的
                  // 插画模糊底，且都是不透明的——壳层那张永远被盖住，却照样要走一次
                  // 整屏 `ImageFiltered` 离屏模糊。删掉它，主 Tab 每页从「壳 + 页 +
                  // 顶部实面」三张模糊降到**一张**，观感逐像素不变。
                  Positioned.fill(
                    // 主 Tab 恒定禁用手指左右滑动切页（用户口径：毛球小屋 /
                    // 设备 / 福利中心 / 我的 只能点底栏切换）。原先只在当前 Tab
                    // 打开浮层/二级页时临时禁用滑动、浮层关闭后恢复左右滑动，
                    // 现在任何情况下都不认领横向拖拽。
                    //
                    // `physics` 只约束用户手势，不约束程序化滚动：底栏点击
                    // （[_animateToTab]）、`jumpToPage` 与内嵌页里的
                    // `selectedTabProvider.select(...)` 照旧生效，切 Tab 动画
                    // 保持不变。
                    //
                    // 顺带把手势完整还给内嵌内容：设备设置页、项圈运动轨迹、
                    // 实时定位等原生地图页，以及页面内的横向滚动卡，都不会再被
                    // 外壳的 PageView 抢先认领（地图拖不动 / 误滑切 Tab）。
                    //
                    // 外面这层 `NotificationListener` 只用来收「内容正在滚动」这个
                    // 信号（底栏玻璃降档 + 页面内的装饰动效冻结，见
                    // [_contentScrolling]）：`PageView` 恒为
                    // `NeverScrollableScrollPhysics`，自身不产生拖动通知，所以不必
                    // 按 `depth` 过滤；内嵌页的竖向 / 横向滚动这里都算「内容在动」。
                    //
                    // `ContentScrollActivityScope` 把同一个 `ValueNotifier` 往下提供给
                    // 四个内嵌页（`widgets/content_scroll_activity.dart`）：页面里的星点 /
                    // 礼包漂浮在滚动期冻结，不再各写一份滚动监听（AGENTS §57）。
                    child: NotificationListener<ScrollNotification>(
                      onNotification: _handleScrollNotification,
                      child: ContentScrollActivityScope(
                        scrolling: _contentScrolling,
                        // 切页动画期间四页的 ticker **一律关着**，落位后再一起放行。
                        //
                        // 2026-11-24（用户口径「切到毛球小屋明显感觉卡顿，切到其它
                        // 菜单没有」）：原先 `enabled` 只看 `selectedTab`，点下去那
                        // 一刻目标页的所有动效就恢复了——而这几百毫秒正好是 PageView
                        // 把整页「推」进视口、栅格成本最高的时段（首页宠物卡的 σ22
                        // 极光 + 3 次 mask blur 玻璃边会在这些帧里被重新栅格化）。
                        // 真机实测：切到毛球小屋的那个 2s 窗口 10~14% 的帧超预算
                        // （正好覆盖整段 220ms 动画），切到其余三个 Tab 只有 4~5%。
                        // 把「能不能动」拆成「是不是目标页」×「动画落位了没有」：
                        // 滑动那 220ms 只画静态页，落位后动效再从当前相位一起启动
                        // ——视觉上滑动中的页面本来就糊，看不出晚起播。
                        child: ValueListenableBuilder<bool>(
                          valueListenable: _tabAnimating,
                          builder: (context, tabAnimating, _) {
                            return PageView(
                              key: const ValueKey('main-tab-page-view'),
                              controller: _pageController,
                              onPageChanged: _handlePageChanged,
                              physics: const NeverScrollableScrollPhysics(),
                              children: <Widget>[
                                for (
                                  var index = 0;
                                  index < tabPages.length;
                                  index++
                                )
                                  TickerMode(
                                    enabled:
                                        !tabAnimating && selectedTab == index,
                                    child: tabPages[index],
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: AnimatedBuilder(
                      // 四个开关都要听：**让位**（隐藏底栏）、**只压暗**（底栏留下）、
                      // **切 Tab 动画中**与**内容滚动中**（后两者是玻璃降档，见
                      // [_tabAnimating] / [_contentScrolling]）。
                      animation: Listenable.merge([
                        _tabBridges[selectedTab].overlayOpen,
                        _tabBridges[selectedTab].navDimmed,
                        _tabAnimating,
                        _contentScrolling,
                      ]),
                      builder: (context, _) {
                        final bridge = _tabBridges[selectedTab];
                        // 底栏在 builder 里构建（不再走 `child:`）：玻璃降档要按
                        // [_tabAnimating] / [_contentScrolling] 逐次给值。四个开关
                        // 都是低频通知（动画开始/结束各一次、滚动开始/结束各一次、
                        // 浮层开关各一次），不是每帧 tick，所以这里不会跟着动画每帧
                        // 重建底栏；`key` 不变，底栏 State（含选中态动画进度）照旧保留。
                        final nav = PetBottomNav(
                          key: const ValueKey('main-tab-bottom-nav'),
                          entryIndex: widget.navEntryIndex,
                          petName: navPet.name,
                          petImage: navPet.image,
                          petImageUrl: navPet.networkImageUrl,
                          htmlHomeStyle: true,
                          dockedStyle: true,
                          pairAvatarStyle: true,
                          showAvatar: false,
                          htmlLabelFontSize: _mainTabNavLabelFontSize,
                          selectedIndex: selectedTab,
                          onSelected: _onNavSelected,
                          // 用户口径 2026-11-05：切 Tab 动画期间底栏玻璃退成
                          // 静态面（不做每帧离屏模糊），动画结束恢复默认强度；
                          // 静止时的玻璃观感与改前逐项一致。
                          //
                          // 2026-11-21（首页卡顿优化 P1-1）：滚动期间走**同一档**
                          // 降档——底栏背后每帧都在变的时候，σ18 实时模糊是纯浪费；
                          // 这一项对四个 Tab 都生效（设备 / 福利中心 / 我的滚动也
                          // 更稳），静止时仍然恢复默认强度。
                          glassBlurSigma:
                              _tabAnimating.value || _contentScrolling.value
                              ? 0
                              : PetGlassSurface.defaultBlurSigma,
                        );
                        // 内嵌页有浮层/详情（如摄像机详情的设备/语音/云台/功能底层 Tab）时
                        // 隐藏主 Tab 导航，让内嵌页自身接管屏幕底部；用 Offstage 保留导航
                        // 选中态与入场动画进度，返回列表时不再重放。
                        //
                        // 注册引导的聚光灯：全部阶段（毛球飞入 / 积分 / 宠物）都**不让位**，
                        // 底栏留在原地被压暗（用户口径 2026-10-10；2026-10-26 用户口径
                        // 「提示出来后，底部的导航栏没有呀」把「宠物」这一段也并了回来——
                        // 该段气泡底沿在底栏上界之上，不再需要让位）。
                        // 压暗期间底栏不可点（模态引导不该被切 Tab 打断）。
                        //
                        // 压暗**不是**在底栏矩形上盖一块矩形色（用户口径 2026-10-10 第二轮：
                        // 「遮罩有问题，底部导航栏上面的左右偏黑，不是页面背景」）：底栏画在
                        // 页面**之上**，而页面内的浮层遮罩（`NewUserRegistrationCoachOverlay`
                        // 的满铺 scrim）已经把那整块页面背景压暗过一次；底栏矩形里又有大片
                        // **没画东西**的地方（贴底栏顶部两个圆角之外）。在这些透明处再盖一块
                        // 矩形色，同一块背景就被压了两次，实测 (84,79,76) vs 页面
                        // (134,129,126)——肉眼就是两条偏黑的边。
                        //
                        // 2026-10-27：原先用 `ColorFiltered` + `BlendMode.srcATop` 按子树 alpha
                        // 染色。widget test（Skia）里一切正常，但底栏是**玻璃面**——树里有
                        // `BackdropFilter`，再套一层 ColorFilterLayer 属于真机（Impeller）上不可靠
                        // 的渲染组合，用户正是在这一步复现了「介绍创建宠物和添加分享宠物的时候，
                        // 底部导航栏没有显示出来」。这里改成最朴素的两层，不再依赖任何滤镜：
                        //   ① 底栏本体原样绘制；
                        //   ② 一层与页面**同色**的 `coachSpotlightScrim` 裁到**栏面自身的
                        //      圆角形状**再盖上去。
                        // 栏面圆角之外不受影响（那里透出的仍是页面那层已压暗的背景，不会
                        // 二次压暗），栏面之内就是「被遮罩盖着」的同色压暗；不再依赖任何
                        // ColorFilter / BlendMode，哪种渲染后端都能画出来。
                        return Offstage(
                          key: const ValueKey('main-tab-nav-offstage'),
                          offstage: bridge.overlayOpen.value,
                          child: !bridge.navDimmed.value
                              ? nav
                              : AbsorbPointer(
                                  key: const ValueKey('main-tab-nav-dimmed'),
                                  child: Stack(
                                    // 底栏那圈落影画在栏面矩形之外，不能被裁掉。
                                    clipBehavior: Clip.none,
                                    children: [
                                      nav,
                                      Positioned.fill(
                                        child: Padding(
                                          padding: EdgeInsets.only(
                                            left: PetSizes
                                                .bottomNavigationFloatingHorizontalInset,
                                            right: PetSizes
                                                .bottomNavigationFloatingHorizontalInset,
                                            bottom:
                                                safeBottom +
                                                PetSizes
                                                    .bottomNavigationFloatingBottomInset,
                                          ),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              PetNavSolidSurface
                                                  .dockedCornerRadius,
                                            ),
                                            child: const ColoredBox(
                                              color:
                                                  PetColors.coachSpotlightScrim,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
