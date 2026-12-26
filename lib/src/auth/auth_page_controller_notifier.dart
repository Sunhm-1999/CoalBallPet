import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_client.dart';
import '../analytics/analytics_registry.dart';
import '../analytics/analytics_sampler.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/auth_config_providers.dart';
import '../app/providers/session_providers.dart';
import '../network/api_transport_types.dart';
import 'auth_messages.dart';
import 'auth_models.dart';
import 'auth_repository.dart';

const _unset = Object();

enum AuthFlowOutcomeKind { ignored, invalid, failed, succeeded, cancelled }

final class AuthFlowOutcome {
  const AuthFlowOutcome.ignored()
    : kind = AuthFlowOutcomeKind.ignored,
      generation = 0,
      toast = null,
      clearLoginCode = false;

  const AuthFlowOutcome.invalid([this.toast])
    : kind = AuthFlowOutcomeKind.invalid,
      generation = 0,
      clearLoginCode = false;

  const AuthFlowOutcome.failed([this.toast])
    : kind = AuthFlowOutcomeKind.failed,
      generation = 0,
      clearLoginCode = false;

  /// 失败且验证码已不可复用（错误码 / 过期限流 / 结果未知且重试用尽）：
  /// 页面据此清空验证码输入并重新聚焦。
  const AuthFlowOutcome.codeReset([this.toast])
    : kind = AuthFlowOutcomeKind.failed,
      generation = 0,
      clearLoginCode = true;

  const AuthFlowOutcome.succeeded(this.generation)
    : kind = AuthFlowOutcomeKind.succeeded,
      toast = null,
      clearLoginCode = false;

  const AuthFlowOutcome.cancelled()
    : kind = AuthFlowOutcomeKind.cancelled,
      generation = 0,
      toast = null,
      clearLoginCode = false;

  final AuthFlowOutcomeKind kind;
  final int generation;
  final String? toast;

  /// 页面是否需要清空验证码输入框并重新聚焦。
  final bool clearLoginCode;
}

enum AuthFlowValidationStatus { valid, invalid, ignored }

final class AuthFlowValidationResult {
  const AuthFlowValidationResult.valid()
    : status = AuthFlowValidationStatus.valid,
      toast = null;

  const AuthFlowValidationResult.invalid([this.toast])
    : status = AuthFlowValidationStatus.invalid;

  const AuthFlowValidationResult.ignored()
    : status = AuthFlowValidationStatus.ignored,
      toast = null;

  final AuthFlowValidationStatus status;
  final String? toast;
}

final class AuthPageState {
  const AuthPageState({
    required this.submitting,
    required this.sendingLoginCode,
    required this.loginCodeHasSent,
    required this.loginCodeSeconds,
    required this.loginCodeRateLimited,
    required this.acceptTerms,
    required this.loginCodeSubmitPhase,
    required this.loginPhoneError,
    required this.loginCodeError,
    required this.termsError,
    required this.errorPulse,
  });

  final bool submitting;
  final bool sendingLoginCode;
  final bool loginCodeHasSent;
  final int? loginCodeSeconds;

  /// 验证码登录被服务端 429 限流：倒计时期间禁止再次提交登录。
  final bool loginCodeRateLimited;
  final bool acceptTerms;
  final AuthSubmitPhase loginCodeSubmitPhase;
  final String? loginPhoneError;
  final String? loginCodeError;
  final String? termsError;
  final int errorPulse;

  static const initial = AuthPageState(
    submitting: false,
    sendingLoginCode: false,
    loginCodeHasSent: false,
    loginCodeSeconds: null,
    loginCodeRateLimited: false,
    acceptTerms: false,
    loginCodeSubmitPhase: AuthSubmitPhase.idle,
    loginPhoneError: null,
    loginCodeError: null,
    termsError: null,
    errorPulse: 0,
  );
}

/// 验证码场景的 60 秒重发倒计时。
///
/// 倒计时状态写回由调用方负责，定时器本身不碰 Riverpod。
final class _CodeCountdown {
  Timer? _timer;
  DateTime? _deadline;

  bool get isRunning => _deadline != null;

  void start({
    required DateTime Function() now,
    required void Function(int seconds) onTick,
    required void Function() onFinished,
    int seconds = 60,
  }) {
    _timer?.cancel();
    _deadline = now().add(Duration(seconds: seconds));
    onTick(seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final deadline = _deadline;
      final remaining = deadline == null
          ? 0
          : (deadline.difference(now()).inMilliseconds / 1000).ceil();
      if (remaining <= 0) {
        timer.cancel();
        _timer = null;
        _deadline = null;
        onFinished();
      } else {
        onTick(remaining);
      }
    });
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    _deadline = null;
  }
}

final class AuthPageControllerNotifier extends Notifier<AuthPageState> {
  RequestCancellation? _authCancellation;
  RequestCancellation? _loginCodeCancellation;
  final _loginCodeCountdown = _CodeCountdown();
  int _authRequestGeneration = 0;
  int _loginCodeRequestGeneration = 0;
  bool _disposed = false;

  /// 验证码登录结果未知（超时 / 连接中断 / 响应不可解析）后，是否已经用掉
  /// 「手动重试一次」的额度。第二次仍未知时清空验证码并引导重新获取。
  bool _codeLoginUncertain = false;

  /// 上一次「结果未知」对应的验证码；用户改成另一枚码时重置重试额度。
  String? _codeLoginUncertainCode;

  /// 同页第几次点「登录」（埋点 `login_submit.attemptIndex`，见 04-A §5）。
  int _loginAttempt = 0;

  /// 埋点入口（`docs/埋点方案/04` 的 auth_login 流程）。
  AnalyticsClient get _analytics => ref.read(analyticsClientProvider);

  /// 失败机器码：优先服务端机器码，客户端侧失败回落到 `CLIENT_*`。
  static String _failureCode(AuthFailure failure) =>
      failure.serverCode ?? _clientCode(failure.kind);

  static String _clientCode(AuthFailureKind kind) => switch (kind) {
    AuthFailureKind.cancelled => AnalyticsClientCodes.canceled,
    AuthFailureKind.timeout => AnalyticsClientCodes.timeout,
    AuthFailureKind.connection => AnalyticsClientCodes.offline,
    AuthFailureKind.contract => AnalyticsClientCodes.contract,
    AuthFailureKind.unsupportedPlatform => AnalyticsClientCodes.unsupported,
    _ => AnalyticsClientCodes.unknown,
  };

  @override
  AuthPageState build() {
    ref.onDispose(_dispose);
    return AuthPageState.initial;
  }

  void openSheet() {
    _cancelLoginCodeRequest();
    state = _copy(
      submitting: false,
      sendingLoginCode: false,
      loginCodeSubmitPhase: AuthSubmitPhase.idle,
      loginPhoneError: null,
      loginCodeError: null,
      termsError: null,
      errorPulse: state.errorPulse + 1,
    );
  }

  void closeSheet() {
    _cancelAuthRequest();
    _cancelLoginCodeRequest();
    state = _copy(
      submitting: false,
      sendingLoginCode: state.loginCodeSeconds != null,
      loginCodeSubmitPhase: AuthSubmitPhase.idle,
      loginPhoneError: null,
      loginCodeError: null,
      termsError: null,
      errorPulse: state.errorPulse + 1,
    );
  }

  void cancelAllRequests() {
    _cancelAuthRequest();
    _cancelLoginCodeRequest();
    _loginCodeCountdown.cancel();
  }

  /// 部署身份（手机号 / 邮箱）发生变化：取消登录取码请求与倒计时，清掉按旧形态
  /// 产生的验证码状态。身份输入本身由页面清空。
  void resetForIdentityTypeChange() {
    _cancelLoginCodeRequest();
    _loginCodeCountdown.cancel();
    _codeLoginUncertain = false;
    _codeLoginUncertainCode = null;
    state = _copy(
      sendingLoginCode: false,
      loginCodeHasSent: false,
      loginCodeSeconds: null,
      loginCodeRateLimited: false,
      loginCodeSubmitPhase: AuthSubmitPhase.idle,
      loginCodeError: null,
      loginPhoneError: null,
    );
  }

  bool isAuthCurrent(int generation) =>
      !_disposed && generation == _authRequestGeneration;
  bool isLoginCodeCurrent(int generation) =>
      !_disposed && generation == _loginCodeRequestGeneration;

  void toggleAcceptTerms() {
    final accepted = !state.acceptTerms;
    state = _copy(
      acceptTerms: accepted,
      termsError: accepted ? null : state.termsError,
      errorPulse: accepted ? state.errorPulse + 1 : state.errorPulse,
    );
  }

  /// 用户在「请先同意协议」弹窗中确认后，幂等地把协议置为已勾选。
  void acceptTerms() {
    if (state.acceptTerms) return;
    state = _copy(
      acceptTerms: true,
      termsError: null,
      errorPulse: state.errorPulse + 1,
    );
  }

  void clearLoginPhoneError() => _clearFieldError(
    current: state.loginPhoneError,
    update: (value) => _copy(loginPhoneError: value),
  );

  void clearLoginCodeError() => _clearFieldError(
    current: state.loginCodeError,
    update: (value) => _copy(loginCodeError: value),
  );

  AuthFlowValidationResult validateSendLoginCode({
    required String identity,
    required AuthIdentityType identityType,
    required AuthMessageCatalog messages,
  }) {
    if (state.sendingLoginCode) {
      return const AuthFlowValidationResult.ignored();
    }
    state = _copy(loginPhoneError: null, loginCodeError: null);
    if (!AuthInputRules.isValidIdentity(identityType, identity)) {
      state = _copy(
        loginPhoneError: messages.invalidIdentity(identityType),
        errorPulse: state.errorPulse + 1,
      );
      return AuthFlowValidationResult.invalid(
        messages.identityValidationToast(identityType),
      );
    }
    if (state.loginCodeSeconds != null) {
      return const AuthFlowValidationResult.ignored();
    }
    return const AuthFlowValidationResult.valid();
  }

  Future<AuthFlowOutcome> sendLoginCode({
    required String identity,
    required AuthIdentityType identityType,
    required AuthMessageCatalog messages,
    required DateTime Function() now,
  }) async {
    if (state.sendingLoginCode || state.loginCodeSeconds != null) {
      return const AuthFlowOutcome.ignored();
    }
    final repository = ref.read(authRepositoryProvider);
    if (repository == null) {
      return AuthFlowOutcome.failed(
        messages
            .present(const AuthFailure(kind: AuthFailureKind.unknown))
            .message,
      );
    }
    final generation = _beginLoginCodeRequest();
    state = _copy(
      sendingLoginCode: true,
      loginCodeSeconds: null,
      loginCodeRateLimited: false,
      loginCodeError: null,
    );
    _codeLoginUncertain = false;
    final result = identityType == AuthIdentityType.email
        ? await repository.sendEmailVerificationCode(
            identity,
            scene: VerificationCodeScene.loginOrRegister,
            cancellation: _loginCodeCancellation,
          )
        : await repository.sendPhoneVerificationCode(
            identity,
            scene: VerificationCodeScene.loginOrRegister,
            cancellation: _loginCodeCancellation,
          );
    if (!isLoginCodeCurrent(generation)) {
      return const AuthFlowOutcome.cancelled();
    }
    _loginCodeCancellation = null;
    if (result case AuthActionFailed(:final failure)) {
      state = _copy(sendingLoginCode: false);
      // 身份类型配错：静默刷新 auth_config 后纠正，不向用户提示重试。
      if (failure.kind == AuthFailureKind.identityTypeInvalid) {
        unawaited(ref.read(authConfigProvider.notifier).reload());
        return const AuthFlowOutcome.ignored();
      }
      if (failure.kind == AuthFailureKind.rateLimited) {
        _startLoginCodeCountdown(now, rateLimited: false);
        return AuthFlowOutcome.failed(messages.loginCodeRateLimited);
      }
      final toast = _presentAuthFailure(
        failure,
        messages: messages,
        identityType: identityType,
      );
      return AuthFlowOutcome.failed(toast);
    }
    _codeLoginUncertain = false;
    _codeLoginUncertainCode = null;
    _startLoginCodeCountdown(now, rateLimited: false);
    state = _copy(loginCodeHasSent: true);
    return AuthFlowOutcome.succeeded(generation);
  }

  AuthFlowValidationResult validateCodeLogin({
    required String identity,
    required AuthIdentityType identityType,
    required String verificationCode,
    required bool acceptTerms,
    required AuthMessageCatalog messages,
  }) {
    if (state.submitting || state.loginCodeRateLimited) {
      return const AuthFlowValidationResult.ignored();
    }
    var valid = true;
    String? identityError;
    String? codeError;
    String? termsError;
    if (!AuthInputRules.isValidIdentity(identityType, identity)) {
      identityError = messages.invalidIdentity(identityType);
      valid = false;
    }
    if (!AuthInputRules.isVerificationCode(verificationCode)) {
      codeError = messages.invalidVerificationCode;
      valid = false;
    }
    if (!acceptTerms) {
      termsError = messages.termsRequired;
      valid = false;
    }
    state = _copy(
      loginPhoneError: identityError,
      loginCodeError: codeError,
      termsError: termsError,
      errorPulse: state.errorPulse + 1,
    );
    return valid
        ? const AuthFlowValidationResult.valid()
        : AuthFlowValidationResult.invalid(messages.loginValidationToast);
  }

  Future<AuthFlowOutcome> submitCodeLogin({
    required String identity,
    required AuthIdentityType identityType,
    required String verificationCode,
    required bool acceptTerms,
    required AuthMessageCatalog messages,
    required DateTime Function() now,
  }) async {
    if (state.submitting) return const AuthFlowOutcome.ignored();
    // 用户换了一枚验证码再提交时，上一次「结果未知」的重试额度不应继续占用。
    if (_codeLoginUncertain && _codeLoginUncertainCode != verificationCode) {
      _codeLoginUncertain = false;
      _codeLoginUncertainCode = null;
    }
    final validation = validateCodeLogin(
      identity: identity,
      identityType: identityType,
      verificationCode: verificationCode,
      acceptTerms: acceptTerms,
      messages: messages,
    );
    if (validation.status != AuthFlowValidationStatus.valid) {
      return validation.status == AuthFlowValidationStatus.ignored
          ? const AuthFlowOutcome.ignored()
          : AuthFlowOutcome.invalid(validation.toast);
    }
    final repository = ref.read(authRepositoryProvider);
    if (repository == null) {
      return AuthFlowOutcome.failed(
        messages
            .present(const AuthFailure(kind: AuthFailureKind.unknown))
            .message,
      );
    }
    final generation = _beginAuthRequest();
    state = _copy(
      submitting: true,
      loginCodeSubmitPhase: AuthSubmitPhase.submitting,
    );
    final int attemptIndex = ++_loginAttempt;
    final AnalyticsOperation analyticsOp = _analytics.begin(
      AnalyticsEventKey.loginSubmit,
      pageId: AnalyticsPageId.authLogin,
      flowId: AnalyticsFlowId.authLogin,
      params: <String, Object?>{
        'method': 'code',
        'hasTerms': acceptTerms,
        'attemptIndex': attemptIndex,
        'identityType': identityType.wireValue,
      },
    );
    final result = await repository.loginOrRegister(
      identityType: identityType,
      identity: identity,
      verificationCode: verificationCode,
      cancellation: _authCancellation,
    );
    if (!isAuthCurrent(generation)) {
      analyticsOp.cancel(
        extra: <String, Object?>{'attemptIndex': attemptIndex},
      );
      return const AuthFlowOutcome.cancelled();
    }
    _authCancellation = null;
    switch (result) {
      case AuthActionSucceeded(:final userId):
        // 登录结果在账号归因绑定完成前就会上报；带上 userId 让服务端把这条
        // login_result 归到真实账号，而不是退化成按 clientId 统计。
        analyticsOp.ok(
          extra: <String, Object?>{
            'attemptIndex': attemptIndex,
            if (userId.isNotEmpty) 'userId': userId,
          },
        );
        _codeLoginUncertain = false;
        _codeLoginUncertainCode = null;
        ref
            .read(accountPhoneProvider.notifier)
            .set(identityType == AuthIdentityType.phone ? identity : null);
        state = _copy(loginCodeSubmitPhase: AuthSubmitPhase.succeeded);
        return AuthFlowOutcome.succeeded(generation);
      case AuthActionFailed(:final failure):
        analyticsOp.fail(
          code: _failureCode(failure),
          extra: <String, Object?>{'attemptIndex': attemptIndex},
        );
        if (failure.kind == AuthFailureKind.identityTypeInvalid) {
          unawaited(ref.read(authConfigProvider.notifier).reload());
          _resetCodeLoginFailureState();
          _codeLoginUncertain = false;
          _codeLoginUncertainCode = null;
          return const AuthFlowOutcome.ignored();
        }
        if (failure.kind == AuthFailureKind.rateLimited) {
          _resetCodeLoginFailureState();
          _codeLoginUncertain = false;
          _codeLoginUncertainCode = null;
          _startLoginCodeCountdown(now, rateLimited: true);
          return AuthFlowOutcome.failed(messages.loginCodeRateLimited);
        }
        if (failure.kind == AuthFailureKind.invalidVerificationCode) {
          _codeLoginUncertain = false;
          _codeLoginUncertainCode = null;
          _resetCodeLoginFailureState();
          return AuthFlowOutcome.codeReset(
            messages.loginVerificationCodeInvalid,
          );
        }
        if (_isCodeLoginUncertain(failure) ||
            failure.kind == AuthFailureKind.sessionStorage) {
          return _handleCodeLoginUncertain(
            failure,
            messages,
            verificationCode: verificationCode,
          );
        }
        final toast = _presentAuthFailure(
          failure,
          messages: messages,
          identityType: identityType,
        );
        return AuthFlowOutcome.failed(toast);
    }
  }

  /// 验证码登录结果未知：第一次保留验证码让用户手动重试一次；第二次仍未知
  /// 则清空验证码并引导重新获取。会话落盘失败时验证码已被服务端消费，直接清空。
  AuthFlowOutcome _handleCodeLoginUncertain(
    AuthFailure failure,
    AuthMessageCatalog messages, {
    required String verificationCode,
  }) {
    _resetCodeLoginFailureState();
    if (failure.kind == AuthFailureKind.sessionStorage) {
      _codeLoginUncertain = false;
      _codeLoginUncertainCode = null;
      return AuthFlowOutcome.codeReset(messages.loginCodeUncertainFinal);
    }
    if (_codeLoginUncertain) {
      _codeLoginUncertain = false;
      _codeLoginUncertainCode = null;
      return AuthFlowOutcome.codeReset(messages.loginCodeUncertainFinal);
    }
    _codeLoginUncertain = true;
    _codeLoginUncertainCode = verificationCode;
    return AuthFlowOutcome.failed(messages.loginCodeUncertain);
  }

  bool _isCodeLoginUncertain(AuthFailure failure) => switch (failure.kind) {
    AuthFailureKind.timeout ||
    AuthFailureKind.connection ||
    AuthFailureKind.contract => true,
    _ => false,
  };

  void _resetCodeLoginFailureState() {
    state = _copy(
      submitting: false,
      sendingLoginCode: false,
      loginCodeSubmitPhase: AuthSubmitPhase.idle,
    );
  }

  String? _presentAuthFailure(
    AuthFailure failure, {
    required AuthMessageCatalog messages,
    AuthIdentityType identityType = AuthIdentityType.phone,
  }) {
    var presentation = messages.present(failure);
    // 身份校验失败 / 未注册的文案按部署身份取手机号或邮箱版本。
    if (failure.kind == AuthFailureKind.invalidIdentity) {
      presentation = AuthFailurePresentation(
        message: messages.invalidIdentity(identityType),
        field: presentation.field,
        showToast: presentation.showToast,
      );
    } else if (failure.kind == AuthFailureKind.identityNotRegistered) {
      presentation = AuthFailurePresentation(
        message: messages.identityNotRegisteredTitle(identityType),
        field: presentation.field,
        showToast: presentation.showToast,
      );
    }
    Object? loginPhoneError = _unset;
    Object? loginCodeError = _unset;
    Object? termsError = _unset;
    switch (presentation.field) {
      case AuthFailureField.identity:
        loginPhoneError = presentation.message;
        break;
      case AuthFailureField.verificationCode:
        loginCodeError = presentation.message;
        break;
      case AuthFailureField.terms:
        termsError = presentation.message;
        break;
      case AuthFailureField.password:
      case AuthFailureField.passwordConfirmation:
      case AuthFailureField.none:
        break;
    }
    state = _copy(
      submitting: false,
      sendingLoginCode: false,
      loginCodeSubmitPhase: AuthSubmitPhase.idle,
      loginPhoneError: loginPhoneError,
      loginCodeError: loginCodeError,
      termsError: termsError,
      errorPulse: state.errorPulse + 1,
    );
    return presentation.showToast && presentation.message.isNotEmpty
        ? presentation.message
        : null;
  }

  void _clearFieldError({
    required String? current,
    required AuthPageState Function(String?) update,
  }) {
    if (current == null) return;
    state = update(null);
    state = _copy(errorPulse: state.errorPulse + 1);
  }

  /// 登录验证码倒计时。成功取码与 429 限流共用同一枚 60 秒倒计时：
  /// * [rateLimited] = false：正常重发冷却，只禁用取码按钮；
  /// * [rateLimited] = true：登录被限流，倒计时期间同时禁用提交按钮。
  void _startLoginCodeCountdown(
    DateTime Function() now, {
    required bool rateLimited,
  }) {
    state = _copy(sendingLoginCode: false, loginCodeRateLimited: rateLimited);
    _loginCodeCountdown.start(
      now: now,
      onTick: (seconds) {
        if (_disposed) return;
        state = _copy(loginCodeSeconds: seconds, sendingLoginCode: false);
      },
      onFinished: () {
        if (_disposed) return;
        state = _copy(
          loginCodeSeconds: null,
          sendingLoginCode: false,
          loginCodeRateLimited: false,
        );
      },
    );
  }

  void _cancelAuthRequest() {
    _authRequestGeneration += 1;
    _authCancellation?.cancel();
    _authCancellation = null;
  }

  void _cancelLoginCodeRequest() {
    _loginCodeRequestGeneration += 1;
    _loginCodeCancellation?.cancel();
    _loginCodeCancellation = null;
  }

  int _beginAuthRequest() {
    _authCancellation?.cancel();
    _authCancellation = RequestCancellation();
    _authRequestGeneration += 1;
    return _authRequestGeneration;
  }

  int _beginLoginCodeRequest() {
    _loginCodeCountdown.cancel();
    _cancelLoginCodeRequest();
    _loginCodeCancellation = RequestCancellation();
    _loginCodeRequestGeneration += 1;
    return _loginCodeRequestGeneration;
  }

  void _dispose() {
    _disposed = true;
    cancelAllRequests();
  }

  AuthPageState _copy({
    bool? submitting,
    bool? sendingLoginCode,
    bool? loginCodeHasSent,
    Object? loginCodeSeconds = _unset,
    bool? loginCodeRateLimited,
    bool? acceptTerms,
    AuthSubmitPhase? loginCodeSubmitPhase,
    Object? loginPhoneError = _unset,
    Object? loginCodeError = _unset,
    Object? termsError = _unset,
    int? errorPulse,
  }) {
    return AuthPageState(
      submitting: submitting ?? state.submitting,
      sendingLoginCode: sendingLoginCode ?? state.sendingLoginCode,
      loginCodeHasSent: loginCodeHasSent ?? state.loginCodeHasSent,
      loginCodeSeconds: identical(loginCodeSeconds, _unset)
          ? state.loginCodeSeconds
          : loginCodeSeconds as int?,
      loginCodeRateLimited: loginCodeRateLimited ?? state.loginCodeRateLimited,
      acceptTerms: acceptTerms ?? state.acceptTerms,
      loginCodeSubmitPhase: loginCodeSubmitPhase ?? state.loginCodeSubmitPhase,
      loginPhoneError: identical(loginPhoneError, _unset)
          ? state.loginPhoneError
          : loginPhoneError as String?,
      loginCodeError: identical(loginCodeError, _unset)
          ? state.loginCodeError
          : loginCodeError as String?,
      termsError: identical(termsError, _unset)
          ? state.termsError
          : termsError as String?,
      errorPulse: errorPulse ?? state.errorPulse,
    );
  }
}

final authPageStateProvider =
    NotifierProvider.autoDispose<AuthPageControllerNotifier, AuthPageState>(
      AuthPageControllerNotifier.new,
    );
