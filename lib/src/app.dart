import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app_media_query.dart';
import 'app/external_link_consumer.dart';
import 'app/providers/analytics_providers.dart';
import 'app/providers/app_foreground_provider.dart';
import 'app/providers/app_providers.dart';
import 'app/providers/device_ui_providers.dart';
import 'app/providers/infrastructure_providers.dart';
import 'app/providers/new_user_registration_providers.dart';
import 'app/providers/navigation_providers.dart';
import 'app/providers/pet_archive_calendar_providers.dart';
import 'app/providers/pet_guide_providers.dart';
import 'app/providers/profile_providers.dart';
import 'app/providers/realtime_providers.dart';
import 'app/providers/session_providers.dart';
import 'app/providers/ui_preferences_bootstrap.dart';
import 'app/splash_gate.dart';
import 'analytics/analytics_client.dart';
import 'auth/authenticated_api_client.dart';
import 'config/app_log.dart';
import 'device/device_list_controller_notifier.dart';
import 'home/home_controller_notifier.dart';
import 'home/home_pet_interaction_reward.dart';
import 'home/home_pet_like_notifier.dart';
import 'home/home_models.dart';
import 'pages/auth_page.dart';
import 'pages/camera_playback_share_viewer_page.dart';
import 'l10n/generated/app_localizations.dart';
import 'pages/camera_share_viewer_page.dart';
import 'pages/device_data_isolation.dart';
import 'pages/devices_page.dart';
import 'pages/main_tab_page.dart';
import 'pages/new_user_home_page.dart';
import 'pages/care_calendar_page.dart';
import 'pages/profile_page.dart';
import 'pet_archive_calendar/care_archive_notifications.dart';
import 'perf/frame_timing_logger.dart';
import 'realtime/pet_motion_realtime_models.dart';
import 'theme/pet_page_transitions.dart';
import 'theme/pet_theme.dart';
import 'theme/pet_miuix_theme.dart';
import 'webrtc/webrtc_share_models.dart';
import 'widgets/furball_toast.dart';
import 'widgets/network_offline_gate.dart';
import 'widgets/pet_illustration_background.dart';
import 'widgets/pet_tap_effect.dart';
import 'widgets/session_expired_dialog.dart';

class FurballHomeApp extends ConsumerStatefulWidget {
  const FurballHomeApp({super.key});

  @override
  ConsumerState<FurballHomeApp> createState() => _FurballHomeAppState();
}

final class NewUserHomeRouteArguments {
  const NewUserHomeRouteArguments({this.petShareInvitationCode});

  final String? petShareInvitationCode;
}

class _FurballHomeAppState extends ConsumerState<FurballHomeApp>
    with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  /// 根 ScaffoldMessenger 的 key：路由切换时由 toast observer 顺手收起旧 SnackBar。
  final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();

  /// 路由变化收口：旧页面的 toast 不跨到新页面；旧 SnackBar 一并收起。
  late final FurballToastRouteObserver _toastRouteObserver =
      FurballToastRouteObserver(
        onRouteChanged: () =>
            _scaffoldMessengerKey.currentState?.hideCurrentSnackBar(),
      );

  late final List<NavigatorObserver> _navigatorObservers = <NavigatorObserver>[
    _toastRouteObserver,
  ];
  SessionExpirationNotifier? _sessionExpirationNotifier;
  bool _sessionExpiredDialogVisible = false;
  bool _startupReady = false;
  bool _wasInBackground = false;

  /// 退后台时是否已评估过本次前台会话的挂起（paused/hidden/detached 会连续回调）。
  ///
  /// **只用来避免重复评估断开**：回前台能否恢复建连不看这个标志，而是看会话自身
  /// 状态（见 [_resumeRealtimeFromBackground]）——会话也可能是在后台期间断链/失败的。
  bool _backgroundRealtimeSuspendHandled = false;

  /// 宠物清单的署名（petId + 名字）。只在清单真的变化时重排照护提醒，
  /// 避免首页状态每次刷新都触发一次通知队列重建。
  String _carePetSignature = '';

  @override
  void initState() {
    super.initState();
    // 帧耗时探针：只在 debug / profile 包生效（release 编译期短路），用来判定
    // 掉帧到底是 UI 线程（build/layout）还是 Raster 线程（离屏模糊 / 大图层）。
    // 判读口径见 `perf/frame_timing_logger.dart` 文件头；装一次即可（幂等）。
    FrameTimingLogger.install();
    final notifier = ref.read(sessionExpirationNotifierProvider);
    _sessionExpirationNotifier = notifier;
    notifier.addListener(_handleSessionExpired);
    WidgetsBinding.instance.addObserver(this);
    // 埋点：初始化 SDK（同意门之后才生成安装 ID）并上报一次 app_launch。
    // 必须早于首帧业务请求，否则冷启动指标会漏掉「装完打不开」的那部分样本。
    unawaited(_bootstrapAnalytics());
    unawaited(_restoreUiPreferences());
    unawaited(_consumeExternalLinks());
    unawaited(_initializeCareNotifications());
    // 退出登录/会话失效把 SessionState 重置后主动断开前台 MQTT；
    // 登录成功后的建连由 AuthPage/SplashGate 的首页跳转触发，避免依赖
    // SessionState 在登录路径上是否同步更新。
    ref.listenManual<SessionState>(sessionStateProvider, (previous, next) {
      final wasAuthenticated = previous?.isAuthenticated ?? false;
      if (wasAuthenticated && !next.isAuthenticated) {
        unawaited(
          ref.read(petMotionRealtimeStateProvider.notifier).disconnect(),
        );
        unawaited(_handleSignedOut());
        return;
      }
      if (!wasAuthenticated && next.isAuthenticated) {
        _openPendingCareNotificationIfReady();
        unawaited(_resumeCareReminders());
        // 埋点账号归因：把本机 clientId 绑定到当前账号（失败静默，下次登录再试）。
        unawaited(_bindAnalyticsClient());
      }
    });
    ref.listenManual<CareNotificationLink?>(careNotificationLinkProvider, (
      previous,
      next,
    ) {
      if (next == null) return;
      _openPendingCareNotificationIfReady();
    });
    ref.listenManual<AsyncValue<String?>>(careArchiveAccountIdProvider, (
      previous,
      next,
    ) {
      if (next.isLoading || next.hasError || !next.hasValue) return;
      final accountId = next.value;
      if (accountId == null || accountId.isEmpty) return;
      unawaited(_resumeCareReminders());
      _openPendingCareNotificationIfReady();
    });
    // 本地照护提醒点击可能在冷启动时先于宠物清单到达：清单写回后再尝试打开。
    ref.listenManual<HomePageState>(homePageStateProvider, (previous, next) {
      final signature = next.pets
          .map((pet) => '${pet.petId}:${pet.name}')
          .join('|');
      if (signature != _carePetSignature) {
        _carePetSignature = signature;
        if (next.pets.isNotEmpty) unawaited(_resumeCareReminders());
      }
      if (next.pets.isEmpty) return;
      _openPendingCareNotificationIfReady();
    });
  }

  @override
  void dispose() {
    _sessionExpirationNotifier?.removeListener(_handleSessionExpired);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused ||
          AppLifecycleState.hidden ||
          AppLifecycleState.detached:
        _wasInBackground = true;
        _setAppForeground(false);
        // 退后台立即补发埋点：进程可能被系统直接回收，15 s 定时器等不到下一次。
        ref.read(analyticsClientProvider).appBackground();
        // paused/hidden/detached 可能连续回调：只评估一次断开。
        if (!_backgroundRealtimeSuspendHandled) {
          _backgroundRealtimeSuspendHandled = true;
          _suspendRealtimeForBackground();
        }
      case AppLifecycleState.resumed:
        if (_wasInBackground) {
          _wasInBackground = false;
          _backgroundRealtimeSuspendHandled = false;
          _setAppForeground(true);
          // 回前台重置会话 ID：跨会话的停留时长不能累加（docs/埋点方案/08 §4.8）。
          ref.read(analyticsClientProvider).appForeground();
          ref.invalidate(careNotificationStatusProvider);
          unawaited(_resumeCareReminders());
          _resumeRealtimeFromBackground();
        }
      case AppLifecycleState.inactive:
        break;
    }
  }

  /// 初始化埋点 SDK 并上报一次启动事件。
  ///
  /// 为什么放在 App 外壳而不是 main()：安装 ID 必须等用户同意隐私协议之后才生成，
  /// 而同意动作发生在外壳（启动页弹层）里；外壳初始化可以在同意后再次重试。
  Future<void> _bootstrapAnalytics() async {
    final AnalyticsClient client = ref.read(analyticsClientProvider);
    await client.initialize();
    client.appLaunch();
  }

  /// 把本机 clientId 绑定到当前账号，供服务端把匿名明细归因到 userId。
  ///
  /// 失败静默：归因只影响报表口径，绝不能影响登录后流程；下次登录会再次尝试。
  Future<void> _bindAnalyticsClient() async {
    final AnalyticsClient client = ref.read(analyticsClientProvider);
    if (!client.isInitialized || client.clientId.isEmpty) {
      // 同意门还没过（极少见）：先初始化再绑定，失败直接返回。
      await client.initialize();
      if (client.clientId.isEmpty) return;
    }
    try {
      final app = await ref.read(analyticsAppContextSourceProvider).read();
      await ref.read(apiClientProvider).postJson(
        '/furball_home/users/analytics/client_binding',
        <String, Object?>{
          'clientId': client.clientId,
          'platform': app.platform,
          'appVersion': app.versionName,
        },
      );
    } on Object catch (error) {
      appLog('[analytics] 账号归因绑定失败（忽略）：$error');
    }
  }

  /// §4 P1-1 统一前台门：退后台置 false，回前台置 true；值不变不通知。
  void _setAppForeground(bool foreground) {
    ref.read(appForegroundProvider.notifier).setForeground(foreground);
  }

  /// §7.1 prefs 后置：首帧不再等待 shared_preferences，挂载后异步把本地 UI
  /// 偏好写回内存态 Provider（默认值先上屏，恢复不落盘、不覆盖用户操作）。
  Future<void> _restoreUiPreferences() => restoreUiPreferences(
    preferences: ref.read(sharedPreferencesProvider),
    borderStyle: ref.read(cameraCardBorderStyleProvider.notifier),
    petLikeStats: ref.read(homePetLikeStatsProvider.notifier),
    interactionReward: ref.read(homePetInteractionRewardProvider.notifier),
    registrationGuide: ref.read(newUserRegistrationGuideSeenProvider.notifier),
    accountPhone: ref.read(accountPhoneProvider.notifier),
    petGuideSeen: ref.read(petGuideSeenProvider.notifier),
  );

  /// 退后台：前台 MQTT 会话断开（幂等；未连接则不动作），保持登录/会话语义。
  ///
  /// 这里**不再记录「必须由我恢复」**：会话是否需要在回前台重连由会话自身状态
  /// 决定，因为它也可能是退后台期间断链/重试失败的那一个。
  void _suspendRealtimeForBackground() {
    final realtime = ref.read(petMotionRealtimeStateProvider);
    final active =
        realtime.isConnected ||
        realtime.state == PetMotionRealtimeConnectionState.connecting;
    if (!active) return;
    unawaited(ref.read(petMotionRealtimeStateProvider.notifier).disconnect());
  }

  /// 回前台：登录会话仍有效时确保实时会话在线。
  ///
  /// `connect()` 自带幂等（connecting/connected 直接返回）与 generation 防护，
  /// 因此这里不做前置判断也不会重复建连；反过来，`failed`/`disconnected` 的会话
  /// 会被重新拉起并**重置退避计数**，等于把退后台期间被前台门推迟的那次重试补上。
  ///
  /// 前置条件从「退后台时已连接」放宽为「只要不是已连接」是刻意的：收窄条件会让
  /// 在后台期间失败/被掐断的会话在本进程内永久沉默——用户新绑定项圈后收不到设备
  /// MQTT 事件、首页宠物卡不联动，只能大退重启（见 `realtime/pet_motion_realtime_notifier.dart`
  /// 的重试语义）。
  void _resumeRealtimeFromBackground() {
    if (!ref.read(sessionStateProvider).isAuthenticated) return;
    unawaited(ref.read(petMotionRealtimeStateProvider.notifier).connect());
  }

  /// 退出登录 / 会话失效：清空本机缓存与会话内状态。
  Future<void> _handleSignedOut() async {
    if (!mounted) return;
    // 直播分享深链不能跨账号保留：上一条会话的设备可能已经解绑/换绑。
    ref.read(pendingWebRtcShareProvider.notifier).set(null);
    // 账号边界变化：清掉所有按设备缓存的数据与图片，避免下个账号闪出旧内容。
    invalidateDeviceDataCaches(
      ProviderScope.containerOf(context, listen: false),
    );
    // 照护日历的本地提醒不属于推送通道，必须由本功能显式取消；数据仍按账号
    // 留在本机，下一次登录同一账号时会按当前数据重新排程。
    unawaited(ref.read(careArchiveNotificationSchedulerProvider).cancelAll());
    ref.read(careNotificationLinkProvider.notifier).take();
    ref.invalidate(careArchiveAccountIdProvider);
    ref.invalidate(careArchiveProvider);
    ref.invalidate(careNotificationStatusProvider);
  }

  void _handleSessionExpired() {
    if (_sessionExpiredDialogVisible || !mounted) return;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    _sessionExpiredDialogVisible = true;
    unawaited(
      showSessionExpiredDialog(
        context: navigator.context,
        onRelogin: () => _returnToAuth(navigator),
      ).whenComplete(() {
        if (mounted) _sessionExpiredDialogVisible = false;
      }),
    );
  }

  /// 读取并监听外部深链（邀请 `furball-home://invite?code=`、直播/点播分享），
  /// 按类型分别暂存给对应流程消费。
  ///
  /// 外部链接共用一条通道（原生 `furball_home/invite_link`），客户端只维护
  /// 这一份「外部深链 → 页面」的分发逻辑。
  ///
  /// 顺序与去重交给 [ExternalLinkConsumer]：冷启动时原生可能早于 Dart 注册
  /// handler 就投递事件，必须**先监听再补读初始链接**。
  Future<void> _consumeExternalLinks() async {
    await ExternalLinkConsumer(
      ref.read(appLinkSourceProvider),
      _handleExternalLink,
    ).start();
  }

  /// 处理直播/点播分享深链：暂存后等路由与登录就绪再打开。
  void _handleShareLink(String raw) {
    final live = WebRtcLiveSharePayload.tryParse(raw);
    if (live != null) {
      if (!mounted) return;
      ref
          .read(pendingWebRtcShareProvider.notifier)
          .set(PendingWebRtcLiveShare(live));
      _openPendingShareIfReady();
      return;
    }
    final playback = WebRtcPlaybackSharePayload.tryParse(raw);
    if (playback != null) {
      if (!mounted) return;
      ref
          .read(pendingWebRtcShareProvider.notifier)
          .set(PendingWebRtcPlaybackShare(playback));
      _openPendingShareIfReady();
      return;
    }
    _openPendingShareIfReady();
  }

  /// 分享深链打开条件：启动就绪、已登录、Navigator 可用。
  void _openPendingShareIfReady() {
    if (!_startupReady || !mounted) return;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    final pending = ref.read(pendingWebRtcShareProvider);
    if (pending == null) return;
    if (!ref.read(sessionStateProvider).isAuthenticated) return;
    ref.read(pendingWebRtcShareProvider.notifier).set(null);
    switch (pending) {
      case PendingWebRtcLiveShare(:final payload):
        unawaited(
          navigator.pushNamed('/camera-share-viewer', arguments: payload),
        );
      case PendingWebRtcPlaybackShare(:final payload):
        unawaited(
          navigator.pushNamed(
            '/camera-playback-share-viewer',
            arguments: payload,
          ),
        );
    }
  }

  void _handleExternalLink(String raw) {
    _handleShareLink(raw);
  }

  void _handleStartupReady() {
    _startupReady = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openPendingShareIfReady();
      if (!mounted) return;
      if (ref.read(sessionStateProvider).isAuthenticated) {
        unawaited(_resumeCareReminders());
      }
      _openPendingCareNotificationIfReady();
    });
  }

  Future<void> _initializeCareNotifications() async {
    try {
      await ref
          .read(careArchiveNotificationSchedulerProvider)
          .initialize(
            onLinkTap: (link) {
              if (!mounted) return;
              ref.read(careNotificationLinkProvider.notifier).set(link);
              _openPendingCareNotificationIfReady();
            },
          );
    } on Object catch (error) {
      appLog('Care notification shell initialization failed: $error');
    }
  }

  /// 启动 / 回前台 / 登录后：补排近期场次，按当前时区重新计算本地通知。
  Future<void> _resumeCareReminders() async {
    if (!mounted) return;
    try {
      // 登录成功会把新会话写进安全存储；本工程的登录页不重建 SessionState，
      // 所以这里以会话存储对应的账号 id 为准，等它解析完再补排通知。
      await ref.read(careArchiveAccountIdProvider.future);
      if (!mounted) return;
      // 账号切换后 account id 的变化会让 careArchiveProvider 变脏；先强制一次
      // 读取触发其 build，再让 onAppResumed 去 await 对应的本机加载。
      ref.read(careArchiveProvider);
      await ref.read(careArchiveProvider.notifier).onAppResumed();
    } on Object catch (error) {
      appLog('Care reminders resume failed: $error');
    }
    if (!mounted) return;
    ref.invalidate(careNotificationStatusProvider);
  }

  /// 点击本地提醒：登录、启动与宠物清单就绪后，打开对应日期与宠物的照护日历。
  void _openPendingCareNotificationIfReady() {
    if (!mounted || !_startupReady) return;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    final link = ref.read(careNotificationLinkProvider);
    if (link == null) return;
    final accountId = ref.read(careArchiveAccountIdProvider).value;
    if (accountId == null) return;
    if (accountId != link.accountId) {
      ref.read(careNotificationLinkProvider.notifier).take();
      return;
    }
    final homeState = ref.read(homePageStateProvider);
    if (homeState.pets.isEmpty) {
      if (homeState.phase == HomePagePhase.initialLoading ||
          homeState.phase == HomePagePhase.switching) {
        return;
      }
      ref.read(careNotificationLinkProvider.notifier).take();
      return;
    }
    HomePet? target;
    for (final pet in homeState.pets) {
      if (pet.petId == link.petId) {
        target = pet;
        break;
      }
    }
    if (target == null) {
      ref.read(careNotificationLinkProvider.notifier).take();
      return;
    }
    ref.read(careNotificationLinkProvider.notifier).take();
    ref
        .read(profileSelectedPetProvider.notifier)
        .set(petDemoProfileFromHomePet(target));
    unawaited(
      navigator.push<void>(
        petSlideRoute<void>(
          pageBuilder: (_) => CareCalendarPage(initialDate: link.date),
        ),
      ),
    );
  }

  void _returnToAuth(NavigatorState navigator) {
    _sessionExpiredDialogVisible = false;
    // 先**同步**清会话，再清栈跳登录页（用户口径 2026-10-22：「点击那个重新登录，
    // 应该直接进入登录页面呀」）。
    //
    // 原来把清会话交给 `_resetSessionState` 的 post-frame 回调：登录页 push 完成后才
    // 清，中间有一帧仍带着旧登录态，读会话的监听会把它顶回去，用户看到的就是
    // 「点了重新登录却没进登录页」。这里在点击回调里直接同步 reset（不在 build 中，
    // 安全），账号手机号一并作废，避免下一个账号沿用上一账号的本地记录。
    final container = ProviderScope.containerOf(
      navigator.context,
      listen: false,
    );
    container.read(sessionStateProvider.notifier).reset();
    container.read(accountPhoneProvider.notifier).set(null);
    unawaited(navigator.pushNamedAndRemoveUntil('/auth', (_) => false));
  }

  @override
  Widget build(BuildContext context) {
    return _buildAppTree();
  }

  Widget _buildAppTree() {
    final language = ref.watch(appLanguageProvider);
    return MiuixTheme(
      data: petMiuixThemeData(),
      child: MaterialApp(
        navigatorKey: _navigatorKey,
        navigatorObservers: _navigatorObservers,
        scaffoldMessengerKey: _scaffoldMessengerKey,
        title: ref.watch(commonMessagesProvider).appTitle,
        debugShowCheckedModeBanner: false,
        // 中文优先：MaterialApp 不配 supportedLocales 时默认 en_US，
        // 相册选择器等插件会跟着显示英文（用户 2026-09-22 反馈）。
        //
        // `locale` 显式跟随 App 语言（`FURBALL_LANGUAGE`）：Flutter 自带的 Material /
        // Cupertino 文案（日期选择器、文本选择菜单、对话框按钮）与所有读
        // `Localizations.localeOf(context)` 的插件都按它取语言。不传的话会按**系统
        // 语言**解析，于是「系统英文 + App 中文」这类组合下自带控件与 App 文案会串味
        // （国际化补齐 2026-10-08）。
        locale: language.locale,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('zh'), Locale('en')],
        theme: PetTheme.light,
        builder: (context, child) {
          // 全 App 兜底文案样式：`MaterialApp` 交给 `WidgetsApp.textStyle` 的是框架的
          // `_errorTextStyle`（红字 + 纯黄 #FFFF00 + `TextDecorationStyle.double` +
          // monospace）。凡是「文案头顶没有 `Material`」的页面 / 浮层，`Text` 只给了
          // 颜色/字号/字重时就会把这份下划线一起继承下来——真机上就是每条文案下面
          // 两条黄线（地图页的定位气泡与右侧按钮文案，用户 2026-10-19 截图）。
          //
          // 在 Navigator 之上补一层与 `Material` 默认文案同口径（主题 `bodyMedium`）
          // 的 `DefaultTextStyle`：有 `Material` 的页面仍由 `Material` 自己的
          // `DefaultTextStyle` 覆盖，视觉零变化；只有原本会掉进 `_errorTextStyle` 的
          // 文案改回正常正文字体 / 颜色，且样式本身不带任何下划线。
          final defaultTextStyle =
              Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
          return MediaQuery(
            // `petAppMediaQueryData`：文字缩放（既有行为）+ 关闭 iOS 系统上下文菜单，
            // 让输入框长按菜单的文案跟随 App 语言而不是系统语言（详见该文件注释）。
            data: petAppMediaQueryData(context),
            child: DefaultTextStyle(
              style: defaultTextStyle,
              // 画布底色垫在 Navigator 之下：左右推入转场时下层页面左移露出的
              // 区域显示画布色而非窗口默认黑色。
              //
              // 点击涟漪层（`PetTapEffectLayer`）垫在 Navigator **之上**：全 App 任意点击
              // 都在落点荡开一圈很淡的圆环 + 光晕（用户口径 2026-10-08）。放在这一层是为了
              // 点击触发跳转时涟漪不被路由切走——它只观察指针、不吃事件，路由栈语义不变。
              child: ColoredBox(
                // 全局页面底：草坪插画 + 模糊（用户口径 2026-10-26：「统一成图片➕模糊
                // 效果的那种统一的页面背景」）。透明 Scaffold 的页面直接透出这一层；
                // 显式指定过背景的页面（相机黑底、相册查看器等）保持自己的底。
                color: Colors.transparent,
                // 整页断网接管垫在点击涟漪层**之下**、Navigator **之上**：断网时涟漪
                // 层还在观察指针（接管页不放行手势），但页面内容已被接管页整块盖住，
                // 且这一层包着整个 Navigator，所有页面与二级路由都自动覆盖（用户口径
                // 2026-11-02：手机没有网络时整页只显示「网络连接失败，请检查网络后重试」）。
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const PetIllustrationBackground(),
                    PetTapEffectLayer(child: NetworkOfflineGate(child: child!)),
                  ],
                ),
              ),
            ),
          );
        },
        home: SplashGate(onStartupReady: _handleStartupReady),
        routes: {
          '/home': (context) {
            // 路由 build 期间不能同步修改 Riverpod 状态，否则会抛
            //「Tried to modify a provider while the widget tree was building」
            //（整页停在红屏）。一次性初始宠物改由跳转方在导航前写入
            // `homeInitialPetProvider`（首页 `HomePage.initState` 同步读取它，
            // 见 `new_user_home_page.dart` 的 `_openHomeWithInitialPet`）。
            // 这里只把 MQTT connect() 推迟到本帧结束后触发，与 SplashGate
            // 登录态恢复路径保持一致。
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!context.mounted) return;
              unawaited(
                ref.read(petMotionRealtimeStateProvider.notifier).connect(),
              );
            });
            return const MainTabPage();
          },
          '/new-user-home': (context) {
            // builder 会随路由 rebuild 反复执行（底部弹窗 / 键盘 / 转场都会让
            // `_ModalScope` 重新 buildPage）；这里只在**首次构建**时失效一次，
            // 否则会在用户操作中途清空权益列表与设备清单（见 Once 的注释）。
            _invalidateSessionControllersOnce(context);
            final arguments = ModalRoute.of(context)?.settings.arguments;
            final routeArguments = arguments is NewUserHomeRouteArguments
                ? arguments
                : null;
            // 无宠物账号的「毛球小屋」也挂进主 Tab 外壳：四个 Tab 由外壳的
            // PageView 承载，底栏固定在外壳底部，切 Tab 是平滑的横向切换，
            // 而不是让内嵌页各自 push 一整页路由把屏幕（含底栏）盖住。
            // 账号此时还没有宠物，底栏不展示宠物头像。
            return MainTabPage(
              showNavPetAvatar: false,
              homeTabBuilder: (bridge) => NewUserHomePage(
                registrationEntry: true,
                sharedPetInvitationCode: routeArguments?.petShareInvitationCode,
                tabShellBridge: bridge,
              ),
            );
          },
          '/camera-share-viewer': (context) {
            final arguments = ModalRoute.of(context)?.settings.arguments;
            return CameraShareViewerPage(
              payload: arguments is WebRtcLiveSharePayload ? arguments : null,
            );
          },
          '/camera-playback-share-viewer': (context) {
            final arguments = ModalRoute.of(context)?.settings.arguments;
            return CameraPlaybackShareViewerPage(
              payload: arguments is WebRtcPlaybackSharePayload
                  ? arguments
                  : null,
            );
          },
          '/devices': (context) => const DevicesPage(),
          '/profile': (context) {
            // 同上：隐私/用户协议入口的一次性文档由跳转方在导航前写入
            // `profileInitialLegalDocumentProvider`（`ProfilePage.initState`
            // 同步读取它，见 `splash_gate.dart` / `auth_page.dart` 的
            // `_openLegalDocument`），路由 build 期间不写 provider。
            return const ProfilePage();
          },
          '/auth': (context) {
            // 与 /new-user-home 同理：builder 会随键盘 / 转场反复执行，只清一次；
            // 重复清会把图片缓存和登录页依赖的列表反复打空。
            _invalidateSessionControllersOnce(context);
            _resetSessionState(context);
            _clearProfileSnapshotState(context);
            unawaited(
              ProviderScope.containerOf(
                context,
                listen: false,
              ).read(petMotionRealtimeStateProvider.notifier).disconnect(),
            );
            return const AuthPage();
          },
        },
      ),
    );
  }
}

void _invalidateSessionControllers(BuildContext context) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final container = ProviderScope.containerOf(context, listen: false);
    container.invalidate(homePageStateProvider);
    container.invalidate(deviceListStateProvider);
    // 设备数据按 license 缓存；换账号后同一台设备必须重新按当前关系拉取。
    invalidateDeviceDataCaches(container);
  });
}

/// 已执行过会话控制器失效的路由（[Expando] 弱引用，路由销毁后自动释放）。
///
/// 为什么需要按路由去重：`routes` 里的 builder 就是 `ModalRoute` 的 `pageBuilder`，
/// 而 `_ModalScope` 会随 `secondaryAnimation`（打开底部弹窗 / 键盘 / 页面转场）
/// 逐帧 rebuild，`buildPage` 每次都重跑 builder。若在 builder 里**无条件**调用
/// [_invalidateSessionControllers]，用户在同一次会话里正常操作——例如点「我的资产」
/// 的「待使用」弹出「使用权益」弹窗——就会把已加载好的设备清单与权益列表
/// invalidate 成初始空态（2026-11-19 用户口径：「弹窗一出现我的资产列表就消失，
/// 从选择设备页返回后仍是空白」；日志同时显示没有任何权益列表请求、只有设备清单
/// 被重新拉取）。
///
/// 按路由实例去重后：同一次进入只失效一次，与「登出 / 换账号 / 无宠物首登」的
/// 清空语义一致；再次进入（新建路由实例）仍会正常清理。
final Expando<bool> _sessionControllersInvalidated = Expando<bool>(
  'sessionControllersInvalidated',
);

/// 只在**当前路由首次构建**时失效一次会话控制器（见上面 Expando 的说明）。
void _invalidateSessionControllersOnce(BuildContext context) {
  final route = ModalRoute.of(context);
  if (route != null) {
    if (_sessionControllersInvalidated[route] == true) return;
    _sessionControllersInvalidated[route] = true;
  }
  _invalidateSessionControllers(context);
}

void _resetSessionState(BuildContext context) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final container = ProviderScope.containerOf(context, listen: false);
    container.read(sessionStateProvider.notifier).reset();
    // 退出登录/会话失效都会回到 `/auth`：账号手机号与本次会话一起作废，
    // 否则下一个账号会沿用上一账号的本地记录（首页按设备隐藏卡片的判定）。
    container.read(accountPhoneProvider.notifier).set(null);
    // 所有回到 `/auth` 的路径（主动退出、会话失效、首次未登录）都收口照护提醒：
    // 取消本机通知并丢弃内存里的账号/档案状态，数据仍按账号留在本机。
    container.read(careNotificationLinkProvider.notifier).take();
    container.invalidate(careArchiveAccountIdProvider);
    container.invalidate(careArchiveProvider);
    container.invalidate(careNotificationStatusProvider);
    unawaited(
      container.read(careArchiveNotificationSchedulerProvider).cancelAll(),
    );
  });
}

void _clearProfileSnapshotState(BuildContext context) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final container = ProviderScope.containerOf(context, listen: false);
    container.read(profileSnapshotStateProvider.notifier).clear();
  });
}
