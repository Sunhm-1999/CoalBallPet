import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_background.dart';
import '../auth/auth_messages.dart';
import '../home/home_image_preloader.dart';
import '../home/home_models.dart';
import '../network/api_transport_types.dart';
import '../pages/auth_page.dart';
import '../pages/client_legal_document_page.dart';
import '../pages/main_tab_page.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/splash_to_home_route.dart';
import 'providers/app_exit_providers.dart';
import 'providers/app_providers.dart';
import 'providers/navigation_providers.dart';
import 'providers/profile_providers.dart';
import 'providers/realtime_providers.dart';
import 'providers/infrastructure_providers.dart';
import 'providers/splash_providers.dart';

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
    // §7.1：Splash 只等「pets 列表」这一阶段（路由先推），图片预取在跳转后
    // 后台继续（结果只影响图片缓存，不影响跳转时机）。
    final preload = preloader.fetchPets(cancellation: cancellation);
    _homePetsPreload = preload;
  }

  void _cancelHomeImagePreload() {
    _homeImagePreloadCancellation?.cancel();
    _homeImagePreloadCancellation = null;
  }

  void _handleDestination(SplashStartupDestination destination) {
    if (_destinationHandled || destination == SplashStartupDestination.none) {
      return;
    }
    _destinationHandled = true;
    switch (destination) {
      case SplashStartupDestination.auth:
        _notifyStartupReady();
        break;
      case SplashStartupDestination.newUserHome:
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

  Future<void> _openAuthenticatedHome() async {
    HomePet? preloadedPet;
    List<HomePet>? preloadedPets;
    final preloader = _homeImagePreloader;
    final cancellation = _homeImagePreloadCancellation;
    // §7.1 路由先推：只等 pets 列表这一阶段（带与原实现一致的 800ms 预算），
    // 图片预取改为跳转后台继续（不再阻塞进入首页）。
    if (_homePetsPreload case final preload?) {
      try {
        preloadedPets = await preload.timeout(_homeImagePreloadTimeout);
      } on TimeoutException {
        preloadedPets = null;
      } on Object {
        preloadedPets = null;
      }
    }
    if (!mounted) return;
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
    // 协议正文以 App 内置的南京煤球版本为准，不再打开旧域名上的线上 H5。
    final AuthMessageCatalog messages =
        widget.authMessages ?? ref.read(authMessagesProvider);
    final userAgreement = document == ProfileLegalDocument.userAgreement;
    unawaited(
      openClientLegalDocument(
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
          _PrivacyConsentOverlay(
            accepting: state.acceptingPrivacyConsent,
            messages: authMessages,
            onAccept: () => unawaited(
              ref.read(splashGateStateProvider.notifier).acceptPrivacyConsent(),
            ),
            onDecline: _declinePrivacyConsent,
            onOpenLegalDocument: _openLegalDocument,
            // 从底部升起（用户口径 2026-10-15）；系统开了「减弱动态效果」时直接就位。
            animate: !reduceMotion,
          ),
      ],
    );
  }
}

/// 首启隐私同意弹层：**居中的奶油白卡片弹窗**。
///
/// 卡片宽 = 屏宽 − 两侧边距（上限 [_cardMaxWidth]），高度按内容自适应并由
/// [_panelMaxHeightRatio] 限制；内容超高时**只有正文区滚动**，两枚按钮始终钉在
/// 卡片底部。弹层不再使用任何探头插画底图，卡片底色、圆角与阴影均由原生布局绘制。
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

  /// 卡片最高占屏高：再高就把遮罩后面的欢迎页压得看不见了。
  static const _panelMaxHeightRatio = 0.88;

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
    // 弹窗卡片的几何（用户口径 2026-10-16：「这个弹窗…就从中间」）：
    // 卡片**居中**、宽 = 屏宽 − 两侧边距（上限 [_cardMaxWidth]），高度随内容自适应，
    // 并由屏高上限夹住；内容超高时只有正文区滚动。
    final cardWidth = (mediaSize.width - _cardSideMargin * 2).clamp(
      0.0,
      _cardMaxWidth,
    );
    final cardBottomInset = safeBottom > PetSpacing.s4
        ? safeBottom
        : PetSpacing.s4;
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
                  // 卡片是纯原生布局：底色、圆角、阴影都写在这里，不再依赖任何
                  // 背景图片素材。正文负责滚动，按钮固定贴在卡片底部。
                  child: Container(
                    width: cardWidth,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: PetColors.surface,
                      borderRadius: BorderRadius.circular(PetRadius.feature),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x29000000),
                          blurRadius: 28,
                          offset: Offset(0, 12),
                        ),
                      ],
                    ),
                    child: PetType.withFixedTextScaling(
                      context: context,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              PetSpacing.s6,
                              PetSpacing.s6,
                              PetSpacing.s6,
                              0,
                            ),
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
                          const SizedBox(height: PetSpacing.s3),
                          // 正文区：**只有这一块滚动**，可视范围被 `Flexible` 夹在
                          // 「标题下方 → 按钮上方」之间，因此怎么滑都不会离开卡片；
                          // 下面两枚按钮始终留在卡片底部。
                          Flexible(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(
                                PetSpacing.s6,
                                0,
                                PetSpacing.s6,
                                PetSpacing.s2,
                              ),
                              child: _PrivacyConsentCopy(
                                messages: messages,
                                onOpenUserAgreement: () =>
                                    widget.onOpenLegalDocument(
                                      ProfileLegalDocument.userAgreement,
                                    ),
                                onOpenPrivacyPolicy: () =>
                                    widget.onOpenLegalDocument(
                                      ProfileLegalDocument.privacyPolicy,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              PetSpacing.s6,
                              PetSpacing.s4,
                              PetSpacing.s6,
                              cardBottomInset,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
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
                                    foregroundColor: const Color(0xFF8A7C74),
                                    textStyle: const TextStyle(
                                      decoration: TextDecoration.none,
                                      fontSize: PetTextSize.bodyLarge,
                                      height: PetTextHeight.fixed,
                                      fontWeight: PetTextWeight.bold,
                                      letterSpacing: 0,
                                    ),
                                  ),
                                  child: Text(messages.privacyConsentDecline),
                                ),
                              ],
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
