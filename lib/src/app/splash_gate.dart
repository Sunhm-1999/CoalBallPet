import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_page_view.dart';
import '../analytics/analytics_registry.dart';
import '../analytics/analytics_sampler.dart';
import '../auth/auth_background.dart';
import '../auth/auth_messages.dart';
import '../home/home_image_preloader.dart';
import '../home/home_models.dart';
import '../home/pet_idle_animations.dart';
import '../network/api_transport_types.dart';
import '../payments/service_agreement_link.dart';
import '../pages/auth_page.dart';
import '../pages/main_tab_page.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/splash_to_home_route.dart';
import 'providers/analytics_providers.dart';
import 'providers/app_exit_providers.dart';
import 'providers/app_providers.dart';
import 'providers/navigation_providers.dart';
import 'providers/new_user_registration_providers.dart';
import 'providers/pet_animation_providers.dart';
import 'providers/profile_providers.dart';
import 'providers/realtime_providers.dart';
import 'providers/infrastructure_providers.dart';
import 'providers/splash_providers.dart';
import 'providers/startup_timing_providers.dart';

import '../theme/pet_typography.dart';

class SplashGate extends ConsumerStatefulWidget {
  const SplashGate({this.authMessages, this.onStartupReady, super.key});

  final AuthMessageCatalog? authMessages;
  final VoidCallback? onStartupReady;

  @override
  ConsumerState<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends ConsumerState<SplashGate> {
  static const _homeImagePreloadTimeout = Duration(milliseconds: 800);

  HomeImagePreloader? _homeImagePreloader;
  RequestCancellation? _homeImagePreloadCancellation;

  /// 第一阶段（pets 列表）预取结果；图片预取在跳转后后台进行（§7.1）。
  Future<List<HomePet>?>? _homePetsPreload;
  bool _homeImagePreloadStarted = false;

  /// 首页 pets 预取计时（`onboard_startup.home_pets_preload_result.costMs`）：
  /// 从预取发起到 800ms 预算用完（或被取消）为止。
  Stopwatch? _homePetsPreloadWatch;

  /// 本次启动的预取结果是否已经上报（成功 / 超时 / 取消只报一条）。
  bool _homePetsPreloadReported = false;

  bool _destinationHandled = false;
  bool _startupReadyNotified = false;
  bool _privacyDialogVisible = false;
  bool _privacyDialogRevealScheduled = false;

  @override
  void initState() {
    super.initState();
    final notifier = ref.read(splashGateStateProvider.notifier);
    notifier.attachHost(
      SplashGateHost(
        startHomeImagePreload: _startHomeImagePreload,
        cancelHomeImagePreload: _cancelHomeImagePreload,
      ),
    );
    unawaited(notifier.loadPrivacyConsent());
  }

  @override
  void dispose() {
    _homeImagePreloadCancellation?.cancel();
    _homeImagePreloadCancellation = null;
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final homeRepository = ref.watch(homeRepositoryProvider);
    if (homeRepository != null &&
        _homeImagePreloader?.repository != homeRepository) {
      _homeImagePreloader = HomeImagePreloader(
        homeRepository,
        timeout: _homeImagePreloadTimeout,
        warmIdleAssets: _warmIdleAssets,
      );
    }
  }

  void _startHomeImagePreload() {
    if (_homeImagePreloadStarted ||
        !ref.read(splashGateStateProvider).privacyConsentAccepted) {
      return;
    }
    final preloader = _homeImagePreloader;
    if (preloader == null) return;
    _homeImagePreloadStarted = true;
    final cancellation = RequestCancellation();
    _homeImagePreloadCancellation = cancellation;
    final watch = Stopwatch()..start();
    _homePetsPreloadWatch = watch;
    // §7.1：Splash 只等「pets 列表」这一阶段（路由先推），图片预取在跳转后
    // 后台继续（结果只影响图片缓存，不影响跳转时机）。
    final preload = preloader.fetchPets(cancellation: cancellation);
    _homePetsPreload = preload;
    // 计时停在「预取真正落定」那一刻，而不是调用方来取结果时：会话恢复可能比
    // pets 预取慢，按取结果时刻算会把等待会话的时间也算进预取耗时。
    unawaited(
      preload
          .then<void>((_) => watch.stop())
          .catchError((Object _) => watch.stop()),
    );
  }

  void _cancelHomeImagePreload() {
    _homeImagePreloadCancellation?.cancel();
    _homeImagePreloadCancellation = null;
  }

  /// 埋点：`onboard_startup.home_pets_preload_result`（04-A §1）。
  ///
  /// 只在「启动分派到首页、800ms 预算用完」这一个出口上报（成功 / 超时 / 失败都算）。
  /// 去登录页 / 无宠物小屋的启动不报：那条路没有首页首屏要归因，报了只会把
  /// 「预取失败率」的分母撑大。
  /// `dashboardOk` 不上报：dashboard 预取结果由首页 initialize 在自己的预算内消费，
  /// 启动页拿不到结论，填假值反而会污染失败率。
  void _reportHomePetsPreloadResult({
    required List<HomePet>? pets,
    required bool cancelled,
    bool timedOut = false,
  }) {
    if (!mounted || _homePetsPreloadReported) return;
    final Stopwatch? watch = _homePetsPreloadWatch;
    if (watch == null) return;
    _homePetsPreloadReported = true;
    final bool ok = pets != null && pets.isNotEmpty && !cancelled;
    final String failureCode = timedOut
        ? AnalyticsClientCodes.timeout
        : cancelled
        ? AnalyticsClientCodes.canceled
        : AnalyticsClientCodes.unknown;
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.homePetsPreloadResult,
          etype: AnalyticsEtype.result,
          pageId: AnalyticsPageId.onboardSplash,
          flowId: AnalyticsFlowId.onboardStartup,
          params: <String, Object?>{
            'ok': ok,
            'costMs': watch.elapsedMilliseconds,
            'petsCount': pets?.length ?? 0,
            if (!ok) 'code': failureCode,
          },
        );
  }

  /// 「云端品种待机素材」的**下载 + 校验预热**（见 [HomeImagePreloader.warmIdleAssets]）。
  ///
  /// 与首页 `PetIdleCloudImage` 走**同一条解析链**（`resolveIdleForRendering`）：冷启动
  /// 第一次进首页时，那张宠物卡要么直接同步命中刚落盘的文件，要么至少不必从零开始下载。
  /// 判据与渲染层同一份：没有素材集 id、或这套素材还没上云（现网＝全部猫的品种形象，
  /// 走包内 assets，没有可预热的远程件）就直接跳过。
  ///
  /// 用户口径 2026-10-16：「冷启动进入 app 毛球小屋，启动页完成进入毛球小屋的时候有点卡」
  /// —— 只有冷启动第一次出现，正是"进首页后才开始下这几 MB"的表现。
  void _warmIdleAssets(HomePet pet, {required bool reduceMotion}) {
    final setId = pet.homeAnimationSetId?.trim() ?? '';
    if (setId.isEmpty || petIdleAnimationUsesBundledAssets(setId)) return;
    final cache = ref.read(petAnimationCacheProvider);
    // 回调只要副作用（下载 + 落盘 + 填缓存表），路径由渲染层自己再同步取一次。
    unawaited(
      cache
          .resolveIdleForRendering(
            setId,
            reduceMotion: reduceMotion,
            onPaths: (_, _) {},
          )
          .catchError((Object _) => null),
    );
  }

  void _handleDestination(SplashStartupDestination destination) {
    if (_destinationHandled || destination == SplashStartupDestination.none) {
      return;
    }
    _destinationHandled = true;
    // 埋点：启动分派完成（`onboard_startup.startup_destination`，漏斗「启动中断率」分子）。
    _reportStartupDestination(destination);
    switch (destination) {
      case SplashStartupDestination.auth:
        _notifyStartupReady();
        break;
      case SplashStartupDestination.newUserHome:
        // 会话恢复落到无宠物毛球小屋：不是刚注册落进来的，注册礼引导不弹。
        ref.read(ordinaryLoginEntryProvider.notifier).set(true);
        // 冷启动漏斗收尾：首帧同样由主界面（`MainTabPage`）上报，这里只是登记
        // 「首帧落在无宠物小屋」这条线索；无宠物时不预取 pets，`preloaded=false`。
        ref
            .read(startupHomeFirstFrameProvider.notifier)
            .markPending(
              toPage: AnalyticsPageId.onboardNewUserHome,
              preloaded: false,
            );
        unawaited(
          Navigator.of(
            context,
          ).pushNamedAndRemoveUntil('/new-user-home', (_) => false),
        );
        _notifyStartupReady();
        break;
      case SplashStartupDestination.authenticatedHome:
        unawaited(_openAuthenticatedHome());
        break;
      case SplashStartupDestination.none:
        break;
    }
  }

  /// 上报一次启动分派结论（每个启动页实例最多一条）。
  void _reportStartupDestination(SplashStartupDestination destination) {
    final String? wireValue = switch (destination) {
      SplashStartupDestination.auth => 'auth',
      SplashStartupDestination.authenticatedHome => 'authenticatedHome',
      SplashStartupDestination.newUserHome => 'newUserHome',
      SplashStartupDestination.none => null,
    };
    if (wireValue == null) return;
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.startupDestination,
          etype: AnalyticsEtype.step,
          pageId: AnalyticsPageId.onboardSplash,
          flowId: AnalyticsFlowId.onboardStartup,
          params: <String, Object?>{'destination': wireValue},
        );
  }

  Future<void> _openAuthenticatedHome() async {
    HomePet? preloadedPet;
    List<HomePet>? preloadedPets;
    final preloader = _homeImagePreloader;
    final cancellation = _homeImagePreloadCancellation;
    // §7.1 路由先推：只等 pets 列表这一阶段（带与原实现一致的 800ms 预算），
    // 图片预取改为跳转后台继续（不再阻塞进入首页）。
    var petsPreloadTimedOut = false;
    if (_homePetsPreload case final preload?) {
      try {
        preloadedPets = await preload.timeout(_homeImagePreloadTimeout);
      } on TimeoutException {
        petsPreloadTimedOut = true;
        preloadedPets = null;
      } on Object {
        preloadedPets = null;
      }
    }
    if (!mounted) return;
    // 埋点：pets 预取结束（800ms 预算用完 / 失败各算一次结束，只报一条）。
    _reportHomePetsPreloadResult(
      pets: preloadedPets,
      cancelled: cancellation?.isCancelled ?? false,
      timedOut: petsPreloadTimedOut,
    );
    if (preloader != null &&
        preloadedPets != null &&
        preloadedPets.isNotEmpty &&
        !(cancellation?.isCancelled ?? false)) {
      final preferredPetId = await ref
          .read(splashGateStateProvider.notifier)
          .homePetId;
      if (!mounted) return;
      preloadedPet = preloader.preferredPetOf(preloadedPets, preferredPetId);
      ref.read(homePreloadedPetProvider.notifier).set(preloadedPet);
      // 冷启动 seed：首页 initialize 直接用这份列表，跳过重复拉取 pets。
      ref.read(homePreloadedPetsProvider.notifier).set(preloadedPets);
      final selectedPet = preloadedPet;
      if (selectedPet != null) {
        // §7.1：pets 就绪即并行发起 dashboard 预取（首页 initialize 在 800ms
        // 预算内复用结果，把「进首页后才开始的 3~4 个 RTT」提前到 splash 期间）。
        final dashboardPreload = preloader.repository.getDashboard(
          pet: selectedPet,
          localDate: ref.read(appClockProvider)(),
        );
        ref.read(homePreloadedDashboardProvider.notifier).set(dashboardPreload);
        // 图片预取后台继续：结果只影响图片缓存，不影响跳转时机；失败静默
        // （首页走自身图片加载回退）。
        if (context.mounted) {
          unawaited(
            preloader
                .precacheFor(
                  context: context,
                  pet: selectedPet,
                  cancellation: cancellation,
                )
                .catchError((Object _) {}),
          );
        }
      }
    } else {
      ref.read(homePreloadedPetProvider.notifier).set(null);
    }
    unawaited(ref.read(petMotionRealtimeStateProvider.notifier).connect());
    // 冷启动漏斗收尾：登记待上报的首帧，由主界面（`MainTabPage`）首帧渲染完成后
    // 才上报 `home_first_frame`（含 `coldStartMs`）——push 之后的那一帧才是真的首帧。
    ref
        .read(startupHomeFirstFrameProvider.notifier)
        .markPending(
          toPage: AnalyticsPageId.roomHome,
          preloaded: preloadedPets != null && preloadedPets.isNotEmpty,
        );
    Navigator.of(context).pushReplacement<void, void>(
      SplashToHomeRoute(
        page: const MainTabPage(),
        animate: !MediaQuery.disableAnimationsOf(context),
      ),
    );
    _notifyStartupReady();
  }

  void _notifyStartupReady() {
    if (_startupReadyNotified) return;
    _startupReadyNotified = true;
    widget.onStartupReady?.call();
  }

  void _declinePrivacyConsent() {
    // 退出方式按平台分派：`SystemNavigator.pop()` 在 iOS 上不会结束进程
    // （只 pop/dismiss 一层 Flutter 视图控制器，对 root 是空操作），
    // 见 `app_exit_providers.dart`。
    unawaited(ref.read(appExitProvider)());
  }

  void _openLegalDocument(ProfileLegalDocument document) {
    // 2026-11-19 用户口径（逐字）：「我用线上的了，请你把登录、注册和我的页面的所有
    // 客户端写死的协议页面改为调用线上的这两个h5」——首屏隐私弹窗里的两个协议名与
    // 登录注册页、「我的」页走同一份线上 H5；不再写一次性 provider 跳 `/profile`
    // 去渲染客户端内置长文本。
    final AuthMessageCatalog messages =
        widget.authMessages ?? ref.read(authMessagesProvider);
    final userAgreement = document == ProfileLegalDocument.userAgreement;
    unawaited(
      openClientLegalH5(
        context,
        userAgreement: userAgreement,
        title: userAgreement
            ? messages.userAgreementDocTitle
            : messages.privacyPolicyDocTitle,
        language: messages.language,
      ),
    );
  }

  void _revealPrivacyDialogAfterWelcomeFrame() {
    if (_privacyDialogVisible || _privacyDialogRevealScheduled) return;
    _privacyDialogRevealScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _privacyDialogRevealScheduled = false;
      if (!mounted || !ref.read(splashGateStateProvider).showPrivacyDialog) {
        return;
      }
      setState(() => _privacyDialogVisible = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(splashGateStateProvider);
    ref.listen<SplashGateState>(splashGateStateProvider, (previous, next) {
      if (previous?.destination != next.destination) {
        _handleDestination(next.destination);
      }
    });
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final AuthMessageCatalog authMessages =
        widget.authMessages ?? ref.watch(authMessagesProvider);
    if (state.showPrivacyDialog) {
      _revealPrivacyDialogAfterWelcomeFrame();
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        // 首开不再展示猫头像启动页与「正在进入煤球宠物」过渡页：读完隐私状态并恢复
        // 会话后直接进入登录欢迎页或首页；等待判断的短暂间隙只铺同一张进入页背景。
        if (state.showAuth)
          AuthPage(
            key: const ValueKey('auth'),
            // 首启「隐私同意」弹窗期间由 `playWelcomeEntry` 控制欢迎内容的入场：
            // 未同意时不播，同意后按原时序放出去。
            animateWelcomeEntry: !reduceMotion,
            playWelcomeEntry: state.playWelcomeEntry,
            messages: authMessages,
            onOpenLegalDocument: _openLegalDocument,
          )
        else
          const Positioned.fill(child: AuthBackground()),
        if (state.showPrivacyDialog && _privacyDialogVisible)
          AnalyticsPageView(
            pageId: AnalyticsPageId.onboardConsent,
            entry: 'dialog',
            child: _PrivacyConsentOverlay(
              accepting: state.acceptingPrivacyConsent,
              messages: authMessages,
              onAccept: () => unawaited(
                ref
                    .read(splashGateStateProvider.notifier)
                    .acceptPrivacyConsent(),
              ),
              onDecline: _declinePrivacyConsent,
              onOpenLegalDocument: _openLegalDocument,
              // 从底部升起（用户口径 2026-10-15）；系统开了「减弱动态效果」时直接就位。
              animate: !reduceMotion,
            ),
          ),
      ],
    );
  }
}

/// 首启隐私同意弹层：**居中的「萌宠探头奶油卡片」弹窗**。
///
/// 用户口径 2026-10-16：「这个弹窗还是不要从底部弹出来了，就从中间，这样这个弹窗就能够
/// 好好使用了」——面板从「贴底的整宽卡片」改回**居中弹窗**：卡片宽 = 屏宽 − 两侧边距
/// （上限 [_cardMaxWidth]），高按素材的可见比例（卡面下沿落在卡片底边），内容左右与顶部
/// 避开素材透明边与探头猫狗；内容超高时**只有正文区滚动**，两枚按钮始终钉在卡面底部。
/// 入场是遮罩淡入 + 卡片轻微放大到位，`animate == false`（系统开了「减弱动态效果」）时
/// 直接就位。
class _PrivacyConsentOverlay extends StatefulWidget {
  const _PrivacyConsentOverlay({
    required this.accepting,
    required this.messages,
    required this.onAccept,
    required this.onDecline,
    required this.onOpenLegalDocument,
    required this.animate,
  });

  final bool accepting;
  final AuthMessageCatalog messages;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final ValueChanged<ProfileLegalDocument> onOpenLegalDocument;

  /// 是否播放「从底部升起」的入场；`false` 时直接就位。
  final bool animate;

  @override
  State<_PrivacyConsentOverlay> createState() => _PrivacyConsentOverlayState();
}

class _PrivacyConsentOverlayState extends State<_PrivacyConsentOverlay>
    with SingleTickerProviderStateMixin {
  /// 入场时长与曲线：卡片是**弹出来**的（用户口径 2026-10-15：「应该是…弹上去的，要 Q 弹」）。
  ///
  /// `easeOutBack` 放到缩放上会先过冲一点再收回，读起来就是"嘭"地弹到位；时长给到 520ms，
  /// 让这段弹跳看得清。
  static const _entryDuration = Duration(milliseconds: 520);

  /// 卡片宽度上限（与签到弹窗那类模版卡同档）。
  static const _cardMaxWidth = 430.0;

  /// 卡片左右与屏幕边的距离（居中弹窗，不贴边）。
  static const _cardSideMargin = 12.0;

  /// 内容在「卡面内沿」之外再补的留白（素材卡面本身左右各内缩约 7.7%）。
  ///
  /// 2026-10-19 由 **12 加到 26**：用户口径「隐私的文字够小了，但是两边距离卡片边缘太近了，
  /// 同意并继续的按钮也是」——原先内衬只比卡面内沿多 12，在圆角卡面上读起来像贴着边；
  /// 标题、正文滚动区、两枚按钮共用这一处变量，改一处三处同步内缩。
  static const _cardContentSideExtra = 26.0;

  /// 卡片最高占屏高：再高就把遮罩后面的欢迎页压得看不见了。
  static const _panelMaxHeightRatio = 0.88;

  /// 卡片底部给按钮留的最小净空（与 `safeBottom` 取较大者）。
  ///
  /// 卡片底边就是**卡面下沿**（见 `PetPeekCardStyle.visibleAspect`），而卡面下沿有一圈
  /// 半径 ≈ 卡宽 × `100 / 940` 的圆角：按钮贴到底会"骑"在圆角上显得出框。
  /// 2026-10-16 由 30 收到 **16**：用户口径「弹窗里，同意并继续和不同意并退出稍微往下面
  /// 移动一些」——两枚按钮整体下移，卡面底部留白随之变窄。
  static const _cardBottomInset = 16.0;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _entryDuration,
    value: widget.animate ? 0 : 1,
  );
  late final CurvedAnimation _curve = CurvedAnimation(
    parent: _controller,
    // 回弹感来自这里的过冲（见 `_entryDuration` 的说明）。
    curve: Curves.easeOutBack,
  );
  late final Animation<double> _scale = Tween<double>(
    begin: 0.92,
    end: 1,
  ).animate(_curve);
  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOut,
  );

  @override
  void initState() {
    super.initState();
    // 刻意不 await：入场动画的 Future 只在页面被销毁时收尾，这里没有后续动作。
    if (widget.animate) unawaited(_controller.forward());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    final mediaSize = MediaQuery.sizeOf(context);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final maxHeight = mediaSize.height * _panelMaxHeightRatio;
    // 「萌宠探头奶油卡片」弹窗的几何（用户口径 2026-10-16：「这个弹窗…就从中间」）：
    // 卡片**居中**、宽 = 屏宽 − 两侧边距（上限 [_cardMaxWidth]），高按素材的**可见比例**
    // 取（卡面下沿落在卡片底边），再被屏高上限夹住；内容左右 / 顶部避开素材透明边与探头
    // 猫狗（比例只写在 `PetPeekCardStyle` 一份）。
    final cardWidth = (mediaSize.width - _cardSideMargin * 2).clamp(
      0.0,
      _cardMaxWidth,
    );
    final cardHeight = (cardWidth * PetPeekCardStyle.visibleAspect).clamp(
      0.0,
      maxHeight,
    );
    final cardSideInset =
        cardWidth * PetPeekCardStyle.sideFraction + _cardContentSideExtra;
    final cardTopInset = cardHeight * PetPeekCardStyle.topFraction;
    final cardBottomInset = safeBottom < _cardBottomInset
        ? _cardBottomInset
        : safeBottom;
    return Positioned.fill(
      key: const ValueKey('privacy-consent-overlay'),
      child: Stack(
        children: [
          Positioned.fill(
            child: FadeTransition(
              opacity: _fade,
              // 遮罩 60% 黑（用户口径 2026-10-15：「为啥弹出来的时候，遮罩那么黑呢」）。
              child: const ColoredBox(color: Color(0x99000000)),
            ),
          ),
          // 卡片**居中**（用户口径 2026-10-16：「这个弹窗还是不要从底部弹出来了，就从中间」）。
          Center(
            child: FadeTransition(
              opacity: _fade,
              child: ScaleTransition(
                scale: _scale,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxHeight),
                  // 卡面里的内容（含正文滚动）**只能出现在卡面内**，所以裁切显式做：
                  // ① `Container` 的 `clipBehavior` 依赖 `decoration` 的形状 —— 纯色透明底时
                  // 它既不裁切、还会让整块卡面（图 + 文案 + 按钮）完全不画，屏幕只剩那层遮罩，
                  // 就是先前"一大块纯灰"的根因（用户口径 2026-10-16：「怎么还是纯灰色的」）；
                  // ② 正文区是 `SingleChildScrollView`，没有这层 `ClipRect` 时滚动内容会滑到
                  // 卡片外面（同日再一条：「里面的文字滑动应该在卡片内滑动呀，怎么都滑动到卡片
                  // 外面了」）。卡片形状、圆角与探头猫狗仍全部由素材提供。
                  child: ClipRect(
                    child: SizedBox(
                      width: cardWidth,
                      height: cardHeight,
                      child: Stack(
                        children: [
                          // 底图：按卡片宽等比铺满、顶部对齐，底部那段透明区被裁掉。
                          Positioned.fill(
                            child: Image.asset(
                              PetPeekCardStyle.asset,
                              fit: BoxFit.fitWidth,
                              alignment: Alignment.topCenter,
                              // 卡面只作装饰，读屏听的是正文与按钮。
                              excludeFromSemantics: true,
                            ),
                          ),
                          Positioned.fill(
                            child: PetType.withFixedTextScaling(
                              context: context,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // 标题**固定**在卡面顶部，不参与滚动（用户口径 2026-10-16：
                                  // 「应该标题，欢迎使用煤球宠物是不动，可以滑动下面的」）——
                                  // 原先标题和正文一起塞在滚动区里，一滑就跟着跑到卡面上沿之外、
                                  // 压在上方探头的猫狗身上。
                                  //
                                  // 标题居中（用户口径 2026-10-15：「欢迎使用煤球宠物」文案要居中）。
                                  Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      cardSideInset,
                                      cardTopInset,
                                      cardSideInset,
                                      0,
                                    ),
                                    child: SizedBox(
                                      width: double.infinity,
                                      child: Text(
                                        messages.privacyConsentTitle,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Color(0xFF1F1B18),
                                          decoration: TextDecoration.none,
                                          fontSize: PetTextSize.pageTitle,
                                          height: PetTextHeight.title,
                                          fontWeight: PetTextWeight.heavy,
                                          letterSpacing: 0,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  // 正文区：**只有这一块滚动**，可视范围被 `Flexible` 夹在
                                  // 「标题下方 → 按钮上方」之间，因此怎么滑都不会离开卡面；
                                  // 下面两枚按钮始终留在卡面底部。
                                  Flexible(
                                    child: SingleChildScrollView(
                                      padding: EdgeInsets.fromLTRB(
                                        cardSideInset,
                                        0,
                                        cardSideInset,
                                        6,
                                      ),
                                      child: _PrivacyConsentCopy(
                                        messages: messages,
                                        onOpenUserAgreement: () =>
                                            widget.onOpenLegalDocument(
                                              ProfileLegalDocument
                                                  .userAgreement,
                                            ),
                                        onOpenPrivacyPolicy: () =>
                                            widget.onOpenLegalDocument(
                                              ProfileLegalDocument
                                                  .privacyPolicy,
                                            ),
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      cardSideInset,
                                      18,
                                      cardSideInset,
                                      cardBottomInset,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        // 2026-11-23 用户口径（逐字）：「首次启动的欢迎使用
                                        // 煤球宠物的协议提示框里，同意并继续的按钮好像并没有
                                        // 使用 app 里通用的红色带阴影的按钮」——原本是手写的
                                        // 纯色 coral 容器（0xFFEF7861 + 单层 boxShadow），与全
                                        // App 唯一的主行动按钮材质不一致，整块换成
                                        // [PetPrimaryActionButton]（珊瑚渐变 + 3D 底座 +
                                        // 阳光投影 + 白字）；几何沿用调用方原值（高 51 /
                                        // 圆角 17 / 字号 section），accepting 期间保持主行动
                                        // 面片，只把点击关掉。
                                        PetPrimaryActionButton(
                                          faceKey: const ValueKey(
                                            'privacy-consent-accept',
                                          ),
                                          label: widget.accepting
                                              ? messages.privacyConsentAccepting
                                              : messages.privacyConsentAccept,
                                          onTap: widget.accepting
                                              ? null
                                              : widget.onAccept,
                                          height: 51,
                                          radius: 17,
                                          fontSize: PetTextSize.section,
                                          keepPrimaryFaceWhenDisabled: true,
                                        ),
                                        const SizedBox(height: 4),
                                        TextButton(
                                          key: const ValueKey(
                                            'privacy-consent-decline',
                                          ),
                                          onPressed: widget.accepting
                                              ? null
                                              : widget.onDecline,
                                          style: TextButton.styleFrom(
                                            foregroundColor: const Color(
                                              0xFF8A7C74,
                                            ),
                                            textStyle: const TextStyle(
                                              decoration: TextDecoration.none,
                                              fontSize: PetTextSize.bodyLarge,
                                              height: PetTextHeight.fixed,
                                              fontWeight: PetTextWeight.bold,
                                              letterSpacing: 0,
                                            ),
                                          ),
                                          child: Text(
                                            messages.privacyConsentDecline,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrivacyConsentCopy extends StatefulWidget {
  const _PrivacyConsentCopy({
    required this.messages,
    required this.onOpenUserAgreement,
    required this.onOpenPrivacyPolicy,
  });

  final AuthMessageCatalog messages;
  final VoidCallback onOpenUserAgreement;
  final VoidCallback onOpenPrivacyPolicy;

  @override
  State<_PrivacyConsentCopy> createState() => _PrivacyConsentCopyState();
}

class _PrivacyConsentCopyState extends State<_PrivacyConsentCopy> {
  @override
  Widget build(BuildContext context) {
    // 正文是条款型长文案，字号与行高都比按钮文案小一档（用户口径 2026-10-19：
    // 「标题下面可以滑动区域的文案那么大」）——原文 15 / 1.72 在窄卡里一行只容得下
    // 十几个字，观感偏大且把滚动区撑得很长。这里收到 13 / 1.62，链接与正文同档同步收，
    // 否则混排时同一行会因行高不同而抖动。
    const baseStyle = TextStyle(
      color: Color(0xFF5F574F),
      decoration: TextDecoration.none,
      fontSize: PetTextSize.label,
      height: PetTextHeight.body,
      fontWeight: PetTextWeight.medium,
      letterSpacing: 0,
    );
    const linkStyle = TextStyle(
      color: Color(0xFFD5776C),
      decoration: TextDecoration.none,
      fontSize: PetTextSize.label,
      height: PetTextHeight.body,
      fontWeight: PetTextWeight.heavy,
      letterSpacing: 0,
    );
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          TextSpan(text: widget.messages.privacyConsentIntro),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: GestureDetector(
              key: const ValueKey('privacy-consent-privacy-link'),
              behavior: HitTestBehavior.opaque,
              onTap: widget.onOpenPrivacyPolicy,
              child: Text(
                widget.messages.privacyPolicyDocTitle,
                style: linkStyle,
              ),
            ),
          ),
          // 中文全角字体里一个空格≈一个汉字宽，看着空隙很大；换成 3dp 精确间隔。
          const WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: SizedBox(width: 3, height: 12),
          ),
          TextSpan(text: widget.messages.privacyConsentAnd),
          const WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: SizedBox(width: 3, height: 12),
          ),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: GestureDetector(
              key: const ValueKey('privacy-consent-user-link'),
              behavior: HitTestBehavior.opaque,
              onTap: widget.onOpenUserAgreement,
              child: Text(
                widget.messages.userAgreementDocTitle,
                style: linkStyle,
              ),
            ),
          ),
          TextSpan(text: widget.messages.privacyConsentBody),
        ],
      ),
      textAlign: TextAlign.left,
      textScaler: PetType.fixedTextScaler,
    );
  }
}
