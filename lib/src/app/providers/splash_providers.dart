import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/session_restorer.dart';
import '../../network/api_transport_types.dart';
import 'analytics_providers.dart';
import 'app_providers.dart';
import 'auth_config_providers.dart';
import 'infrastructure_providers.dart';
import 'session_providers.dart';

const _unset = Object();

enum SplashStartupDestination { none, auth, authenticatedHome, newUserHome }

final class SplashGateState {
  const SplashGateState({
    this.privacyConsentLoaded = false,
    this.privacyConsentAccepted = false,
    this.acceptingPrivacyConsent = false,
    this.sessionResolved = false,
    this.sessionStatus = SessionRestoreState.noSession,
    this.showAuth = false,
    this.destination = SplashStartupDestination.none,
  });

  final bool privacyConsentLoaded;
  final bool privacyConsentAccepted;
  final bool acceptingPrivacyConsent;
  final bool sessionResolved;
  final SessionRestoreState sessionStatus;
  final bool showAuth;
  final SplashStartupDestination destination;

  bool get needsPrivacyConsent =>
      privacyConsentLoaded && !privacyConsentAccepted;

  bool get hasAuthenticatedSession =>
      sessionStatus == SessionRestoreState.authenticated ||
      sessionStatus == SessionRestoreState.authenticatedWithoutPets;

  bool get showPrivacyDialog => needsPrivacyConsent;

  bool get playWelcomeEntry => privacyConsentLoaded && !needsPrivacyConsent;

  SplashGateState copyWith({
    Object? privacyConsentLoaded = _unset,
    Object? privacyConsentAccepted = _unset,
    Object? acceptingPrivacyConsent = _unset,
    Object? sessionResolved = _unset,
    Object? sessionStatus = _unset,
    Object? showAuth = _unset,
    Object? destination = _unset,
  }) {
    return SplashGateState(
      privacyConsentLoaded: identical(privacyConsentLoaded, _unset)
          ? this.privacyConsentLoaded
          : privacyConsentLoaded as bool,
      privacyConsentAccepted: identical(privacyConsentAccepted, _unset)
          ? this.privacyConsentAccepted
          : privacyConsentAccepted as bool,
      acceptingPrivacyConsent: identical(acceptingPrivacyConsent, _unset)
          ? this.acceptingPrivacyConsent
          : acceptingPrivacyConsent as bool,
      sessionResolved: identical(sessionResolved, _unset)
          ? this.sessionResolved
          : sessionResolved as bool,
      sessionStatus: identical(sessionStatus, _unset)
          ? this.sessionStatus
          : sessionStatus as SessionRestoreState,
      showAuth: identical(showAuth, _unset) ? this.showAuth : showAuth as bool,
      destination: identical(destination, _unset)
          ? this.destination
          : destination as SplashStartupDestination,
    );
  }
}

final class SplashGateHost {
  const SplashGateHost({
    required this.startHomeImagePreload,
    required this.cancelHomeImagePreload,
  });

  final void Function() startHomeImagePreload;
  final void Function() cancelHomeImagePreload;
}

final class SplashGateNotifier extends Notifier<SplashGateState> {
  SplashGateHost? _host;
  final Completer<String?> _homePetId = Completer<String?>();
  RequestCancellation? _sessionCancellation;
  bool _sessionRestoreStarted = false;
  bool _destinationHandled = false;

  /// 首启网络权限预热（见 `network/startup_network_warmup.dart`）。
  RequestCancellation? _networkWarmupCancellation;
  bool _networkWarmupStarted = false;

  Future<String?> get homePetId => _homePetId.future;

  @override
  SplashGateState build() {
    ref.onDispose(() {
      _sessionCancellation?.cancel();
      _sessionCancellation = null;
      _networkWarmupCancellation?.cancel();
      _networkWarmupCancellation = null;
      if (!_homePetId.isCompleted) _homePetId.complete(null);
      _host = null;
    });
    return const SplashGateState();
  }

  void attachHost(SplashGateHost host) {
    _host = host;
  }

  /// 首启网络权限预热：隐私政策同意后**立刻**打一枪公开连通性接口。
  ///
  /// iOS（中国区）首次联网时系统弹「允许…使用数据？」，且该弹窗会掐断当次请求；
  /// 原先首装无会话时启动链路一个请求都不发，弹窗落到了首次业务请求（发验证码 /
  /// 登录）上——那一次必然失败并报网络错误。提前到启动阶段发这一枪，
  /// 业务请求就能一次成功。失败静默、不阻塞启动（见 warmup 实现）。
  void warmUpStartupNetwork() {
    if (_networkWarmupStarted) return;
    _networkWarmupStarted = true;
    final cancellation = RequestCancellation();
    _networkWarmupCancellation = cancellation;
    unawaited(
      ref.read(startupNetworkWarmupProvider).warmUp(cancellation: cancellation),
    );
  }

  Future<void> loadPrivacyConsent() async {
    final accepted = await ref.read(privacyConsentStoreProvider).hasAccepted();
    if (!ref.mounted) return;
    state = state.copyWith(
      privacyConsentLoaded: true,
      privacyConsentAccepted: accepted,
      // 未同意时在鉴权页上叠隐私弹层；已同意则等会话恢复后再决定去欢迎页还是首页。
      showAuth: !accepted,
    );
    if (accepted) {
      // 已同意隐私协议：初始化埋点 SDK（生成/读取安装 ID 并回放本地队列）。
      unawaited(ref.read(analyticsClientProvider).initialize());
      warmUpStartupNetwork();
      _host?.startHomeImagePreload();
      await startSessionRestore();
    }
    if (!ref.mounted) return;
    _handleStartupDestination();
  }

  Future<void> startSessionRestore() {
    if (!ref.mounted ||
        !state.privacyConsentAccepted ||
        _sessionRestoreStarted) {
      return Future<void>.value();
    }
    _sessionRestoreStarted = true;
    // 服务端功能开关是启动链路旁路：隐私政策同意后立刻拉一次，失败静默。
    // 地图能力默认关、失败关，因此这里不能阻塞启动；地图页面在拉到 true 前只显示占位。
    unawaited(ref.read(remoteFeatureFlagsProvider.notifier).load());
    // 部署登录身份（手机号 / 邮箱）同样走启动旁路预取：登录页首帧就按正确形态
    // 渲染，不让 email 部署先闪一下手机号输入框；失败回落手机号，不阻塞启动。
    unawaited(ref.read(authConfigProvider.notifier).load());
    final cancellation = RequestCancellation();
    _sessionCancellation = cancellation;
    return _restoreSession(cancellation);
  }

  Future<void> _restoreSession(RequestCancellation cancellation) async {
    final status = await ref
        .read(sessionStateProvider.notifier)
        .restore(cancellation: cancellation);
    if (!ref.mounted || cancellation.isCancelled) return;
    final isHomeSession = status == SessionRestoreState.authenticated;
    final hasSession =
        isHomeSession || status == SessionRestoreState.authenticatedWithoutPets;
    state = state.copyWith(
      sessionResolved: true,
      sessionStatus: status,
      showAuth: !hasSession,
    );
    if (!_homePetId.isCompleted) {
      _homePetId.complete(
        isHomeSession
            ? ref.read(sessionStateProvider).profile?.currentPetId
            : null,
      );
    }
    if (!isHomeSession) _host?.cancelHomeImagePreload();
    _handleStartupDestination();
  }

  Future<void> acceptPrivacyConsent() async {
    if (state.acceptingPrivacyConsent) return;
    state = state.copyWith(acceptingPrivacyConsent: true);
    await ref.read(privacyConsentStoreProvider).accept();
    if (!ref.mounted) return;
    state = state.copyWith(
      privacyConsentAccepted: true,
      acceptingPrivacyConsent: false,
      showAuth: true,
    );
    // 同意的那一刻就联网（触发系统网络权限弹窗），别等用户点登录。
    // 同时初始化埋点 SDK：同意门是生成安装 ID 的唯一前置条件。
    unawaited(ref.read(analyticsClientProvider).initialize());
    warmUpStartupNetwork();
    _host?.startHomeImagePreload();
    unawaited(startSessionRestore());
    _handleStartupDestination();
  }

  void _handleStartupDestination() {
    final current = state;
    if (_destinationHandled ||
        !current.sessionResolved ||
        !current.privacyConsentLoaded ||
        current.needsPrivacyConsent) {
      return;
    }
    _destinationHandled = true;
    if (current.hasAuthenticatedSession) {
      state = current.copyWith(
        destination: current.sessionStatus == SessionRestoreState.authenticated
            ? SplashStartupDestination.authenticatedHome
            : SplashStartupDestination.newUserHome,
      );
      return;
    }
    state = current.copyWith(
      destination: SplashStartupDestination.auth,
      showAuth: true,
    );
  }
}

final splashGateStateProvider =
    NotifierProvider.autoDispose<SplashGateNotifier, SplashGateState>(
      SplashGateNotifier.new,
    );
