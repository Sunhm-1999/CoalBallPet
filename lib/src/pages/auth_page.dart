import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_client.dart';
import '../analytics/analytics_event.dart';
import '../analytics/analytics_page_view.dart';
import '../analytics/analytics_registry.dart';
import '../analytics/analytics_sampler.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/auth_config_providers.dart';
import '../app/providers/new_user_registration_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../app/providers/pet_archive_calendar_providers.dart';
import '../app/providers/profile_providers.dart';
import '../auth/auth_background.dart';
import '../auth/auth_models.dart';
import '../auth/auth_page_controller_notifier.dart';
import '../home/home_models.dart';
import '../home/home_repository.dart';
import '../payments/service_agreement_link.dart';
import '../auth/auth_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_toast.dart';
import '../widgets/auth_terms_prompt_dialog.dart';
import 'auth_page_sheet.dart';
import 'auth_page_welcome.dart';

class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({
    this.animateWelcomeEntry = false,
    this.playWelcomeEntry = true,
    this.messages,
    this.now = DateTime.now,
    this.onOpenLegalDocument,
    super.key,
  });

  final bool animateWelcomeEntry;
  final bool playWelcomeEntry;
  final AuthMessageCatalog? messages;
  final DateTime Function() now;
  final ValueChanged<ProfileLegalDocument>? onOpenLegalDocument;

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage>
    with TickerProviderStateMixin {
  static const _sheetOpenDuration = Duration(milliseconds: 420);
  static const _sheetReturnDuration = Duration(milliseconds: 180);

  AuthMessageCatalog get _messages =>
      widget.messages ?? ref.read(authMessagesProvider);

  late bool _sheetOpen;
  double _sheetDragOffset = 0;
  bool _sheetDragging = false;
  bool _sheetSettlingDrag = false;
  bool _heroPrecached = false;
  late final AnimationController _welcomeEntry;
  late final AnimationController _welcomeReturn;
  late final AnimationController _authTransition;
  bool _welcomeEntryStarted = false;
  late final AuthPageControllerNotifier _authFlowController;

  final _loginPhone = TextEditingController();
  final _loginCode = TextEditingController();
  final _loginCodeFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _authFlowController = ref.read(authPageStateProvider.notifier);
    // 部署身份走启动旁路预取；这里再兜底一次（幂等），保证直接进入登录页时
    // 也能拿到 auth_config，而不是永远停在默认手机号。
    unawaited(ref.read(authConfigProvider.notifier).load());
    _sheetOpen = false;
    _welcomeEntry = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
      value: widget.animateWelcomeEntry ? 0 : 1,
    );
    _welcomeReturn = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
      value: 1,
    );
    _authTransition = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
      value: 1,
    );
    _loginPhone.addListener(_clearLoginPhoneError);
    _loginCode.addListener(_clearLoginCodeError);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_heroPrecached) return;
    _heroPrecached = true;
    // 预取 key 必须与展示侧解码尺寸一致，否则解出来的缓存永远不会被读取：
    // - 新用户宠物立绘：`pet_create_hero.dart` 用 cacheWidth 144 绘制；
    // - 登录页宠物 idle：`auth_page_welcome.dart` 用 cacheWidth 256 绘制。
    unawaited(
      precacheImage(
        ResizeImage.resizeIfNeeded(
          144,
          null,
          const AssetImage(PetAssets.newUserNavPets),
        ),
        context,
      ),
    );
    _maybeStartWelcomeEntry();
  }

  @override
  void didUpdateWidget(covariant AuthPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playWelcomeEntry && !oldWidget.playWelcomeEntry) {
      _maybeStartWelcomeEntry();
    }
  }

  void _maybeStartWelcomeEntry() {
    if (!widget.animateWelcomeEntry ||
        !widget.playWelcomeEntry ||
        _welcomeEntryStarted) {
      return;
    }
    _welcomeEntryStarted = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _welcomeEntry.value = 1;
      return;
    }
    // 用户点「同意并继续」的那一帧，要同时拆掉首启隐私弹层、铺欢迎页首帧、准备品牌块的圆体
    // 子集字形，再叠上三处带高斯模糊的入场 —— 全挤在同一帧上，读起来就是"有点卡"（用户口径
    // 2026-10-16）。把入场挪到**下一帧**再起：让出一帧相位，它就能在干净的一帧里跑。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_welcomeEntryStarted) return;
      unawaited(_welcomeEntry.forward());
    });
  }

  @override
  void dispose() {
    _authFlowController.cancelAllRequests();
    _loginPhone.dispose();
    _loginCode.dispose();
    _loginCodeFocus.dispose();
    _welcomeEntry.dispose();
    _welcomeReturn.dispose();
    _authTransition.dispose();
    super.dispose();
  }

  void _prepareAuthTransition() {
    _authTransition
      ..stop()
      ..value = MediaQuery.disableAnimationsOf(context) ? 1 : 0;
  }

  void _playAuthTransition() {
    if (_authTransition.value < 1) {
      unawaited(_authTransition.forward());
    }
  }

  void _prepareWelcomeReturn() {
    _welcomeReturn
      ..stop()
      ..value = MediaQuery.disableAnimationsOf(context) ? 1 : 0;
  }

  void _playWelcomeReturn() {
    if (_welcomeReturn.value < 1) {
      unawaited(_welcomeReturn.forward());
    }
  }

  /// 打开登录面板；从欢迎页进入时保留上次输入。
  void _openSheet() {
    FocusScope.of(context).unfocus();
    // 埋点：登录面板打开（04-A §5 `panel_open`）。登录默认验证码方式。
    final AnalyticsClient analytics = ref.read(analyticsClientProvider);
    analytics.track(
      AnalyticsEventKey.panelOpen,
      etype: AnalyticsEtype.click,
      pageId: AnalyticsPageId.authLogin,
      flowId: AnalyticsFlowId.authLogin,
      params: const <String, Object?>{'mode': 'code'},
    );
    _welcomeReturn
      ..stop()
      ..value = 1;
    _prepareAuthTransition();
    ref.read(authPageStateProvider.notifier).openSheet();
    setState(() {
      _sheetOpen = true;
      _sheetDragOffset = 0;
      _sheetDragging = false;
      _sheetSettlingDrag = false;
    });
    _playAuthTransition();
  }

  void _openLegalDocument(ProfileLegalDocument document) {
    // 宿主显式接管时（首屏 `SplashGate` 会传自己的实现，走同一份 H5）不再自己导航。
    final callback = widget.onOpenLegalDocument;
    if (callback != null) {
      callback(document);
      return;
    }
    // 协议页面统一走线上 H5，不本地渲染长文本。
    final userAgreement = document == ProfileLegalDocument.userAgreement;
    unawaited(
      openClientLegalH5(
        context,
        userAgreement: userAgreement,
        title: userAgreement
            ? _messages.userAgreementDocTitle
            : _messages.privacyPolicyDocTitle,
        language: _messages.language,
      ),
    );
  }

  void _closeSheet() {
    FocusScope.of(context).unfocus();
    ref.read(authPageStateProvider.notifier).closeSheet();
    _prepareWelcomeReturn();
    setState(() {
      _sheetOpen = false;
      _sheetDragOffset = 0;
      _sheetDragging = false;
      _sheetSettlingDrag = false;
    });
    _playWelcomeReturn();
  }

  void _clearLoginPhoneError() {
    if (mounted) {
      ref.read(authPageStateProvider.notifier).clearLoginPhoneError();
    }
  }

  void _clearLoginCodeError() {
    if (mounted) {
      ref.read(authPageStateProvider.notifier).clearLoginCodeError();
    }
  }

  void _showToast(String message) {
    showFurballToast(
      context,
      message: message,
      duration: const Duration(milliseconds: 2300),
    );
  }

  /// 未勾选协议时，先弹窗提示阅读并同意协议；用户点「确定」后自动勾选，
  /// 由用户再次点击提交按钮继续原操作。返回是否需要继续本次操作。
  ///
  /// 弹窗用 `showGeneralDialog` + **零转场直出**（用户口径 2026-10-10：不要滑入 / 缩放，
  /// 直接出现）。`barrierColor` 必须显式给 [PetColors.modalBarrier] —— 它与 `showDialog`
  /// 的默认遮罩同值；零转场下不传就会**没有遮罩**（同款手法见
  /// `widgets/instant_scrim_bottom_sheet.dart`）。
  Future<bool> _ensureTermsAccepted() async {
    final controller = ref.read(authPageStateProvider.notifier);
    if (ref.read(authPageStateProvider).acceptTerms) return true;
    // 键盘还在下落时就弹窗，弹窗关闭时系统会把键盘重新顶出来。先等键盘收完再弹。
    FocusScope.of(context).unfocus();
    await Future<void>.delayed(const Duration(milliseconds: 180));
    if (!mounted) return false;
    // 埋点：未勾协议就提交 → 弹窗，本次提交被吞（04-A §5 `terms_prompt_shown`）。
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.termsPromptShown,
          etype: AnalyticsEtype.view,
          pageId: AnalyticsPageId.authLogin,
          flowId: AnalyticsFlowId.authLogin,
        );
    final accepted = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: _messages.termsDialogBarrierLabel,
      barrierColor: PetColors.modalBarrier,
      transitionDuration: Duration.zero,
      transitionBuilder: (_, _, _, child) => child,
      // 去掉键盘的底部 inset 再建弹窗，避免弹窗跟着 viewInsets 从被顶起的位置落下。
      pageBuilder: (dialogContext, _, _) => MediaQuery.removeViewInsets(
        context: dialogContext,
        removeBottom: true,
        child: AuthTermsPromptDialog(
          messages: _messages,
          onTapDocument: (name) =>
              _openLegalDocument(_legalDocumentForName(name)),
        ),
      ),
    );
    // 弹窗关闭时 Flutter 会把焦点还给打开前的输入框，这里同步收一次 + 下一帧再收一次。
    if (mounted) {
      FocusManager.instance.primaryFocus?.unfocus();
      unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.hide'));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        FocusManager.instance.primaryFocus?.unfocus();
        unawaited(
          SystemChannels.textInput.invokeMethod<void>('TextInput.hide'),
        );
      });
    }
    if (accepted != true || !mounted) return false;
    controller.acceptTerms();
    return true;
  }

  /// 协议弹窗正文里的书名号名字 → 协议文档。
  ProfileLegalDocument _legalDocumentForName(String name) {
    final normalized = name.toLowerCase();
    return name.contains('用户协议') || normalized.contains('terms')
        ? ProfileLegalDocument.userAgreement
        : ProfileLegalDocument.privacyPolicy;
  }

  String get _loginCodeLabel {
    final (seconds, sending, hasSent) = ref.watch(
      authPageStateProvider.select(
        (s) => (s.loginCodeSeconds, s.sendingLoginCode, s.loginCodeHasSent),
      ),
    );
    if (seconds != null) return _messages.loginCodeRetryInSeconds(seconds);
    if (sending) return _messages.codeSendingLabel;
    return hasSent ? _messages.codeResendLabel : _messages.codeRequestLabel;
  }

  /// 登录成功后的统一落点。
  ///
  /// 与「登录成功」那 720ms 动画**并行**探一次这个账号的宠物列表，再决定进哪个
  /// 入口：有宠物 → `/home`（探测结果顺带作为首页 pets seed，首页不再重复拉取）；
  /// 没有宠物 → 直接进无宠物入口。这样既不给登录加时延，也不会出现「先进首页、
  /// 闪一下加载占位宠物卡（内置萨摩耶立绘）、再重定向到无宠物入口」。
  /// 探测失败 / 没注入仓库 → null＝不确定，按老路进首页。
  Future<void> _completeLoginSuccess({
    required AuthFlowOutcome outcome,
    required AuthPageControllerNotifier controller,
    required Stopwatch loginWatch,
  }) async {
    final petsProbe = _probeAccountPets();
    await Future<void>.delayed(const Duration(milliseconds: 720));
    if (!mounted || !controller.isAuthCurrent(outcome.generation)) return;
    // 照护日历的账号隔离读取安全会话存储里的 userId；登录后立即刷新账号 id 并
    // 按新账号补排本机提醒（登录页成功后不重建 SessionState，不能等它触发）。
    unawaited(_resumeCareArchiveAfterLogin());
    final pets = await petsProbe;
    if (!mounted || !controller.isAuthCurrent(outcome.generation)) return;
    // 普通登录：注册礼引导不弹。
    ref.read(ordinaryLoginEntryProvider.notifier).set(true);
    if (pets != null && pets.isEmpty) {
      _trackLoginDone(loginWatch, destination: 'new_user_home');
      Navigator.of(
        context,
      ).pushNamedAndRemoveUntil('/new-user-home', (_) => false);
      return;
    }
    if (pets != null) {
      // 交给首页当 seed：`HomePage.initialize` 直接复用，跳过重复拉取。
      ref.read(homePreloadedPetsProvider.notifier).set(pets);
    }
    _trackLoginDone(loginWatch, destination: 'home');
    Navigator.of(context).pushNamedAndRemoveUntil('/home', (_) => false);
  }

  Future<void> _resumeCareArchiveAfterLogin() async {
    ref.invalidate(careArchiveAccountIdProvider);
    try {
      await ref.read(careArchiveAccountIdProvider.future);
      if (!mounted) return;
      // 若是换账号登录（而不是冷启动），先清掉旧账号可能仍挂在通知栏里的提醒。
      await ref.read(careArchiveNotificationSchedulerProvider).cancelAll();
      ref.invalidate(careArchiveProvider);
      ref.read(careArchiveProvider);
      await ref.read(careArchiveProvider.notifier).onAppResumed();
    } on Object {
      // 登录后的照护提醒恢复失败不影响登录本身；下次回前台会再试。
    }
  }

  Future<void> _sendLoginCode() async {
    final identityType = ref.read(authConfigProvider).identityType;
    final identity = _loginPhone.text.trim();
    final controller = ref.read(authPageStateProvider.notifier);
    final validation = controller.validateSendLoginCode(
      identity: identity,
      identityType: identityType,
      messages: _messages,
    );
    if (!mounted) return;
    switch (validation.status) {
      case AuthFlowValidationStatus.ignored:
        return;
      case AuthFlowValidationStatus.invalid:
        final toast = validation.toast;
        if (toast != null && toast.isNotEmpty) _showToast(toast);
        return;
      case AuthFlowValidationStatus.valid:
        break;
    }
    final wasSent = ref.read(authPageStateProvider).loginCodeHasSent;
    final outcome = await controller.sendLoginCode(
      identity: identity,
      identityType: identityType,
      messages: _messages,
      now: widget.now,
    );
    if (!mounted) return;
    switch (outcome.kind) {
      case AuthFlowOutcomeKind.ignored:
      case AuthFlowOutcomeKind.cancelled:
        return;
      case AuthFlowOutcomeKind.invalid:
        return;
      case AuthFlowOutcomeKind.failed:
        final toast = outcome.toast;
        if (toast != null && toast.isNotEmpty) _showToast(toast);
        return;
      case AuthFlowOutcomeKind.succeeded:
        // 取码 / 重新取码成功：旧码立即失效，清空输入、聚焦验证码框。
        _loginCode.clear();
        _loginCodeFocus.requestFocus();
        _showToast(
          wasSent
              ? _messages.loginCodeResentToast
              : _messages.codeAcceptedToast,
        );
        return;
    }
  }

  Future<void> _submitCodeLogin() async {
    FocusScope.of(context).unfocus();
    if (!await _ensureTermsAccepted()) return;
    final Stopwatch loginWatch = Stopwatch()..start();
    final controller = ref.read(authPageStateProvider.notifier);
    final identityType = ref.read(authConfigProvider).identityType;
    final identity = _loginPhone.text.trim();
    final outcome = await controller.submitCodeLogin(
      identity: identity,
      identityType: identityType,
      verificationCode: _loginCode.text,
      acceptTerms: ref.read(authPageStateProvider).acceptTerms,
      messages: _messages,
      now: widget.now,
    );
    if (!mounted) return;
    if (outcome.clearLoginCode) {
      _loginCode.clear();
      _loginCodeFocus.requestFocus();
    }
    switch (outcome.kind) {
      case AuthFlowOutcomeKind.ignored:
      case AuthFlowOutcomeKind.cancelled:
        return;
      case AuthFlowOutcomeKind.invalid:
        _showToast(outcome.toast ?? _messages.loginValidationToast);
        return;
      case AuthFlowOutcomeKind.failed:
        final toast = outcome.toast;
        if (toast != null && toast.isNotEmpty) _showToast(toast);
        return;
      case AuthFlowOutcomeKind.succeeded:
        await _completeLoginSuccess(
          outcome: outcome,
          controller: controller,
          loginWatch: loginWatch,
        );
        return;
    }
  }

  /// 上报 `auth_login.login_done`：整段登录耗时 + 最终去向（04-A §5）。
  void _trackLoginDone(Stopwatch watch, {required String destination}) {
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.loginDone,
          etype: AnalyticsEtype.step,
          pageId: AnalyticsPageId.authLogin,
          flowId: AnalyticsFlowId.authLogin,
          params: <String, Object?>{
            'costMs': watch.elapsedMilliseconds,
            'destination': destination,
          },
        );
  }

  /// 探一次当前账号的宠物列表（判断登录后进首页还是无宠物入口）。
  ///
  /// 与登录成功动画并行跑，预算 900ms：失败 / 取消 / 没注入仓库都返回 null
  /// （＝不确定，调用方按既有路径进首页）。
  Future<List<HomePet>?> _probeAccountPets() async {
    final AnalyticsClient analytics = ref.read(analyticsClientProvider);
    final Stopwatch watch = Stopwatch()..start();
    void report({required bool ok, int? petsCount, String? code}) {
      analytics.track(
        AnalyticsEventKey.petsProbeResult,
        etype: AnalyticsEtype.result,
        pageId: AnalyticsPageId.authLogin,
        flowId: AnalyticsFlowId.authLogin,
        params: <String, Object?>{
          'ok': ok,
          'petsCount': ?petsCount,
          'code': ?code,
          'costMs': watch.elapsedMilliseconds,
        },
      );
    }

    final repository = ref.read(homeRepositoryProvider);
    if (repository == null) return null;
    try {
      final result = await repository.getPets().timeout(
        const Duration(milliseconds: 900),
      );
      switch (result) {
        case HomeSucceeded<List<HomePet>>(:final value):
          report(ok: true, petsCount: value.length);
          return value;
        case HomeFailed<List<HomePet>>():
          // 失败/取消不细分机器码：这一步只决定「去 home 还是 new_user_home」，
          // 客户端拿不到可用的服务端码时统一按 CLIENT_UNKNOWN 记。
          report(ok: false, code: AnalyticsClientCodes.unknown);
          return null;
      }
    } on Object {
      return null;
    }
  }

  double _sheetHeightFor({
    required double canvasHeight,
    required EdgeInsets safe,
    required double keyboardInset,
  }) {
    final keyboardOpen = keyboardInset > 0;
    // The inline auth sheet keeps its top edge fixed when the keyboard opens;
    // only the bottom edge shrinks to the keyboard boundary.
    //
    // 2026-12-25 对齐 QQ：顶栏动作区 48dp，标题 / 16dp 说明都居中；
    // [AuthCleanStyle.headerBottomOffset] 已包含 24 号标题 + 16 号说明的页头块
    // 以及它到表单的留白，表单从这里往下排。
    final authTop = safe.top + AuthCleanStyle.headerBottomOffset;
    return (keyboardOpen
            ? canvasHeight - keyboardInset - authTop
            : canvasHeight - authTop)
        .clamp(0.0, canvasHeight)
        .toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final safe = MediaQuery.paddingOf(context);
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final keyboardOpen = keyboardInset > 0;
    final identityType = ref.watch(
      authConfigProvider.select((s) => s.identityType),
    );
    // 部署身份在首屏预取回来后可能从默认手机号切到邮箱：清掉按旧形态输入的
    // 手机号 / 验证码，避免把手机号当邮箱提交。
    ref.listen<AuthIdentityType>(
      authConfigProvider.select((s) => s.identityType),
      (previous, next) {
        if (!mounted || previous == null || previous == next) return;
        _loginPhone.clear();
        _loginCode.clear();
        _loginCodeFocus.unfocus();
        ref.read(authPageStateProvider.notifier).resetForIdentityTypeChange();
      },
    );
    final flow = ref.watch(
      authPageStateProvider.select(
        (s) => (
          errorPulse: s.errorPulse,
          submitting: s.submitting,
          sendingLoginCode: s.sendingLoginCode,
          loginCodeSubmitPhase: s.loginCodeSubmitPhase,
          loginCodeSeconds: s.loginCodeSeconds,
          loginCodeRateLimited: s.loginCodeRateLimited,
          acceptTerms: s.acceptTerms,
          loginPhoneError: s.loginPhoneError,
          loginCodeError: s.loginCodeError,
          termsError: s.termsError,
        ),
      ),
    );
    return AnalyticsPageView(
      pageId: AnalyticsPageId.authLogin,
      flowId: AnalyticsFlowId.authLogin,
      child: PopScope(
        canPop: !_sheetOpen,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && _sheetOpen) {
            _closeSheet();
          }
        },
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
            systemNavigationBarColor: AuthCleanStyle.backdropBase,
            systemNavigationBarIconBrightness: Brightness.dark,
          ),
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            // 与背景图解码前的兜底色一致：超宽屏锁 390 居中时两侧不出现色差条。
            backgroundColor: AuthCleanStyle.backdropBase,
            body: Center(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // 手机一律铺满屏宽：≥600 的超宽屏仍锁设计稿 390 宽居中。
                  final canvasWidth = constraints.maxWidth >= 600
                      ? 390.0
                      : constraints.maxWidth;
                  final canvasHeight = constraints.maxHeight;
                  final scaleX = canvasWidth / 390;
                  final scaleY = canvasHeight / 844;
                  final layoutScale = math.min(scaleX, scaleY);
                  final sheetHeight = _sheetHeightFor(
                    canvasHeight: canvasHeight,
                    safe: safe,
                    keyboardInset: keyboardInset,
                  );
                  final sheetDragFraction = sheetHeight <= 0
                      ? 0.0
                      : (_sheetDragOffset / sheetHeight)
                            .clamp(0.0, 1.04)
                            .toDouble();
                  final sheetSlideOffset = _sheetOpen
                      ? Offset(0, sheetDragFraction)
                      : Offset.zero;
                  final sheetSlideDuration =
                      reduceMotion ||
                          _sheetDragging ||
                          (_sheetOpen && _authTransition.isAnimating)
                      ? Duration.zero
                      : (!_sheetOpen
                            ? Duration.zero
                            : (_sheetSettlingDrag
                                  ? _sheetReturnDuration
                                  : _sheetOpenDuration));
                  return SizedBox(
                    key: const ValueKey('auth-canvas'),
                    width: canvasWidth,
                    height: canvasHeight,
                    child: ClipRect(
                      child: Stack(
                        children: [
                          // 欢迎页与登录 / 注册表单页共用这一张进入 App 的背景图。
                          const Positioned.fill(child: AuthBackground()),
                          PetType.withFixedTextScaling(
                            context: context,
                            child: WelcomeReturnEffect(
                              animation: _welcomeReturn,
                              child: AuthWelcomeView(
                                safeTop: safe.top,
                                safeBottom: safe.bottom,
                                scale: layoutScale,
                                authMode: _sheetOpen,
                                authTransition: _authTransition,
                                identityType: identityType,
                                messages: _messages,
                                onLogin: _openSheet,
                                onBack: _closeSheet,
                                entryAnimation: _welcomeEntry,
                              ),
                            ),
                          ),
                          if (_sheetOpen)
                            Positioned(
                              key: const ValueKey('auth-sheet-position'),
                              left: 0,
                              right: 0,
                              bottom: keyboardOpen ? keyboardInset : 0,
                              height: sheetHeight,
                              child: AnimatedSlide(
                                key: const ValueKey('auth-sheet-slide'),
                                offset: sheetSlideOffset,
                                duration: sheetSlideDuration,
                                curve: const Cubic(0.22, 0.8, 0.22, 1),
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {},
                                  child: AuthSheet(
                                    keyboardOpen: keyboardOpen,
                                    safeBottom: safe.bottom,
                                    authTransition: _authTransition,
                                    errorPulse: flow.errorPulse,
                                    submitting: flow.submitting,
                                    sendingLoginCode: flow.sendingLoginCode,
                                    loginCodeSubmitPhase:
                                        flow.loginCodeSubmitPhase,
                                    identityType: identityType,
                                    loginCodeSeconds: flow.loginCodeSeconds,
                                    loginCodeRateLimited:
                                        flow.loginCodeRateLimited,
                                    loginCodeLabel: _loginCodeLabel,
                                    acceptTerms: flow.acceptTerms,
                                    loginPhone: _loginPhone,
                                    loginCode: _loginCode,
                                    loginCodeFocus: _loginCodeFocus,
                                    loginPhoneError: flow.loginPhoneError,
                                    loginCodeError: flow.loginCodeError,
                                    termsError: flow.termsError,
                                    onAcceptTerms: () {
                                      // 埋点：勾选协议（04-A §5 `terms_toggle.checked`）。
                                      final bool checked = !ref
                                          .read(authPageStateProvider)
                                          .acceptTerms;
                                      ref
                                          .read(analyticsClientProvider)
                                          .track(
                                            AnalyticsEventKey.termsToggle,
                                            etype: AnalyticsEtype.click,
                                            pageId: AnalyticsPageId.authLogin,
                                            flowId: AnalyticsFlowId.authLogin,
                                            params: <String, Object?>{
                                              'checked': checked,
                                            },
                                          );
                                      ref
                                          .read(authPageStateProvider.notifier)
                                          .toggleAcceptTerms();
                                    },
                                    onOpenUserAgreement: () =>
                                        _openLegalDocument(
                                          ProfileLegalDocument.userAgreement,
                                        ),
                                    onOpenPrivacyPolicy: () =>
                                        _openLegalDocument(
                                          ProfileLegalDocument.privacyPolicy,
                                        ),
                                    onSendLoginCode: _sendLoginCode,
                                    onSubmitCodeLogin: _submitCodeLogin,
                                    messages: _messages,
                                    fieldSideInset:
                                        AuthCleanStyle.fieldSideInsetFor(
                                          canvasWidth,
                                        ),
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
          ),
        ),
      ),
    );
  }
}
