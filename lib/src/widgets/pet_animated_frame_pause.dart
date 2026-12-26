import 'dart:async';

import 'package:flutter/widgets.dart';

import '../theme/pet_tokens.dart';
import 'viewport_visibility.dart';

/// 「动图看不见时改画静态首帧」的共用开关（全工程唯一一份实现）。
///
/// ## 它解决什么
///
/// 引擎播动画 WebP 走的是 `MultiFrameImageStreamCompleter`：**只要 `Image` 还挂在
/// 树上、还持有监听者，它就按素材自己的帧率一帧一帧解下去**，并且在收到每一帧时
/// 让 `Image` 热更新（`Image` 内部每帧 `setState`，见 `painting/image_stream.dart`
/// 的 `_handleAppFrame`：`!hasListeners` 才 return）。这一整条链路**不受
/// `TickerMode` 管**——`TickerMode` 静音的只是 `AnimationController` / `Ticker`。
///
/// 于是「人已经不在这一页」的这几档全都在后台白烧 CPU：
/// * 主 Tab 切到别的页：`main_tab_page.dart` 用 `TickerMode(enabled: 当前 Tab)` 把
///   另外三页的控制器静音，但四页都是 `wantKeepAlive`（`PageView` 保活、页面不重建），
///   宠物卡的待机动图仍按素材帧率持续解码；
/// * 首页被二级页 / 不透明浮层盖住：`Overlay` 把下面那条 entry 的 `TickerMode` 关掉
///   （见 `home_auto_advance.dart` 同名注释），同样只能静音控制器、停不下动图解码；
/// * **切到别的 App**：页面在 `inactive` 那一刻起就已经看不见，但 `TickerMode` 不
///   会因为它变化（Tab 还是那个 Tab、路由还是那个路由）。这一档由本组件自己按
///   `AppLifecycleState` 判（见状态类里的 `_appVisible`），否则切 App 的那段过渡
///   里动图仍在逐帧解码 + 热更新，和系统过渡动画抢同一份资源；
/// * **滚到屏幕外很远**：卡片本身还挂在树上（首页宠物卡保活，见
///   `pages/home_page.dart` 的 `_HomePetCardScope`），这一段同样按素材帧率解码。
///   这一档由外层 `ViewportVisibility` 判，余量取
///   [PetSizes.homePetCardPauseMargin]（240dp）。
///
/// ## 「按视口暂停」两轮口径（别再来回改）
///
/// * **2026-11-23 回退过一次**：当时的判定余量只有 24dp，换层恰好发生在卡片**重新
///   进屏的那一帧**，看到的是「静态首帧 → 动图当前帧」的姿态跳变，用户口径就是
///   「滑到下面再回到宠物卡，宠物又重新加载了」。回退时把这一档整个去掉了。
/// * **2026-11-24 真机定位后恢复**：真机上滑到列表下方再回来，日志里
///   `pet_animation idle asset …` 整块重打、`care_service_records` 又发了一次
///   —— 真正的根因不是换层，而是**卡片被惰性列表回收后重建**（全新 State 会重跑
///   云端素材解析、重发护理提醒、把姿态与气泡清零）。现在卡片保活、不再销毁，
///   视口判定的余量放大到 240dp（远在一屏之外）：换层只发生在完全离屏处，
///   屏幕上一个像素都还没画到卡片，所以既省掉离屏解码，也看不到姿态跳变。
///
/// 待机动图单支是 300~480 见方、29~62 帧，13~24fps 解下去就是持续的 CPU 占用与
/// 逐帧 `setState`（真机表现＝手机发烫、别的页面滚动时被这些帧抢帧）。而这段时间
/// 画面**本来就看不见**，解码没有任何产出。用户 2026-11 反馈的「页面时间长了以后
/// 滑动有点卡、手机还有点发烫」就是这一路后台解码叠出来的。
///
/// ## 为什么晚一拍才换（[settleDelay]）
///
/// `TickerMode` 在**路由推入那一刻**就关了（`PageRoute.opaque` 恒为 true，
/// `Overlay` 立刻把它下面的 entry 置成 `tickerEnabled: false`），而转场还要走
/// 200~300ms。若立刻换成静态首帧，就能看到宠物在转场期间「姿势跳一下」。
/// 这里等转场走完再换：转场那一段照旧播动图（观感与改动前逐字一致），
/// 之后长时间被盖住的阶段才真的停下来。
///
/// 反过来「重新可见」是**立刻**恢复动图（不等）：那一帧本来就要重建，多等一拍
/// 只会让用户看到一帧静止的宠物。已解出的帧还在 `ImageCache` 里，恢复是同步的。
///
/// ## 怎么用
///
/// * `animated`：真正那支动图（`Image.file` / `Image.asset` 都行）；
/// * `still`：**同一支素材的静态首帧**（现网每支待机素材都配了静态首帧，也就是
///   「减少动效」与「动图解码前打底」用的同一支），暂停时改画它。
///
/// 只在**有静态首帧可换**的调用点挂这个开关（`PetCloudIdleFrames` 与 `HomeImage`
/// 的待机主体那一档）：没有静态首帧时宁可不暂停，也不要把画面换成空白或占位——
/// 那会在切走 / 切回时闪一下，比持续解码更伤观感。
///
/// ## 为什么不连 `ImageCache` 一起清
///
/// 暂停只摘监听者（`Image` 卸载时自己摘），解码随之停止；**已解出的帧仍留在
/// `ImageCache` 里**。这既是切回来时「同步就绪、不闪灰毛球」的原因，也意味着暂停
/// 不回收内存——多帧动图在 `ImageCache` 里只按**一帧**记账（详见
/// `pet_idle_cloud_image.dart` 里 `evictCloudIdleImage` 的注释），内存回收由
/// 「换宠物 / 换素材集」那条既有链路（`_resetCloudIdleAsset`）负责，本开关不掺和。
class PetAnimatedFramePause extends StatefulWidget {
  const PetAnimatedFramePause({
    required this.animated,
    required this.still,
    super.key,
  });

  /// 切入「看不见」后等多久才真的换成静态首帧。
  ///
  /// 取 `PetMotion.slow`——正好是本工程**推入路由**的转场时长（见
  /// `pet_page_transitions.dart` 的 `petSlideRoute`：`transitionDuration` 就是它；
  /// 切 Tab 是更短的 `PetMotion.normal`）。转场走完那一刻，被盖住的页面已经完全
  /// 不可见，这时再换既不会在转场期间看到姿势跳一下，也不多等。
  static const Duration settleDelay = PetMotion.slow;

  /// 动图本体（`TickerMode` 打开时画的这一层）。
  final Widget animated;

  /// 暂停时改画的静态首帧（必须与 [animated] 是同一支素材的首帧）。
  final Widget still;

  @override
  State<PetAnimatedFramePause> createState() => _PetAnimatedFramePauseState();
}

class _PetAnimatedFramePauseState extends State<PetAnimatedFramePause>
    with WidgetsBindingObserver {
  Timer? _settleTimer;

  /// 最近一次读到的 `TickerMode`（定时器回调里不能再读 `TickerMode`——那是
  /// 「建立依赖」的读法，只能在 `didChangeDependencies` / `build` 里用）。
  bool _tickerEnabled = true;

  /// App 是否在前台（`resumed`）。
  ///
  /// 改前本组件只看 `TickerMode`：切到别的 App 的那段过渡里（`inactive`）页面
  /// 早已看不见，动图却仍按素材帧率解码 + 逐帧热更新，和系统过渡动画抢同一份
  /// GPU/CPU——用户口径「从毛球小屋切到其它 App 时明显卡顿」就落在这一档。这里
  /// 把「看不见」扩成「`TickerMode` 关 **或** 不在前台」两道判据，仍然只有这一
  /// 份实现（AGENTS §57）：视觉语义不变，只是更早停、回前台立刻恢复。
  bool _appVisible = true;

  /// 是否还在视口附近（由外层 `ViewportVisibility` 提供；没有那层包裹时恒为 `true`）。
  ///
  /// 判据只影响**解码**：可见性一翻转，`InheritedNotifier` 会让本 State 重走
  /// `didChangeDependencies`，于是同一套 [_syncPaused] 逻辑照旧生效（可见立刻恢复、
  /// 不可见等 `settleDelay`）。余量见 [PetSizes.homePetCardPauseMargin]。
  bool _viewportVisible = true;

  /// 是否已经真的停在静态首帧上。
  bool _paused = false;

  /// 「看得见」= 子树可动 **且** App 在前台 **且** 没滚到屏幕外很远。
  ///
  /// 视口这一档的余量取 [PetSizes.homePetCardPauseMargin]（240dp）：换层只发生在
  /// 卡片**完全离屏**的位置，屏幕上不会看到「静态首帧 → 动图当前帧」的姿态跳变
  /// （两轮口径见类注释）。
  bool get _visible => _tickerEnabled && _appVisible && _viewportVisible;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // `valuesOf` 会建立对 `TickerMode` 的依赖（与已过时的 `TickerMode.of` 等价）：
    // 主 Tab 选中态 / 顶层路由不透明性一变，本 State 就会先被回调、再重建。
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    _appVisible = _isForeground(WidgetsBinding.instance.lifecycleState);
    _viewportVisible = ViewportVisibilityScope.maybeVisibleOf(context) ?? true;
    _syncPaused(duringBuild: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    final visible = _isForeground(state);
    if (visible == _appVisible) return;
    _appVisible = visible;
    _syncPaused();
  }

  /// `resumed` 之外的任何档都按「看不见」处理；首帧还没收到生命周期事件时按
  /// 「看得见」处理（否则 App 起来那一刻会先停一拍再恢复）。
  static bool _isForeground(AppLifecycleState? state) =>
      state == null || state == AppLifecycleState.resumed;

  /// 按 [_visible] 决定「继续播动图」还是「排一个 [PetAnimatedFramePause.settleDelay]
  /// 之后换静态首帧」。
  ///
  /// [duringBuild] 为真时来自 `didChangeDependencies`（本次 build 紧接着就会把
  /// 动图换回来），这时改字段即可；否则（生命周期回调）必须 `setState`。
  void _syncPaused({bool duringBuild = false}) {
    _settleTimer?.cancel();
    _settleTimer = null;
    if (_visible) {
      // 重新可见：立刻恢复动图。已解出的帧还在 `ImageCache` 里，恢复是同步的。
      if (!_paused) return;
      if (duringBuild) {
        _paused = false;
      } else {
        setState(() => _paused = false);
      }
      return;
    }
    if (_paused) return; // 已经停了，不必再排一次。
    _settleTimer = Timer(PetAnimatedFramePause.settleDelay, () {
      if (!mounted || _visible) return;
      setState(() => _paused = true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _settleTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _paused ? widget.still : widget.animated;
}
