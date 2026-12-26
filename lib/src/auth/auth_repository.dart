import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'auth_account_api.dart';
import 'auth_api.dart';
import 'auth_models.dart';
import 'session_store.dart';

enum AuthFailureKind {
  invalidProfileField,
  invalidFeedbackContent,
  invalidIdentity,
  identityTypeInvalid,
  identityNotRegistered,
  passwordWeak,
  passwordMismatch,
  invalidVerificationCode,
  verificationCodeSendFailed,
  termsNotAccepted,
  identityExists,
  invalidCredentials,
  refreshTokenInvalid,
  unauthenticated,
  permissionDenied,
  rateLimited,
  cancelled,
  timeout,
  connection,
  serviceUnavailable,
  contract,
  unsupportedPlatform,
  sessionStorage,
  unknown,
}

enum AuthFailureField {
  identity,
  password,
  passwordConfirmation,
  verificationCode,
  terms,
  none,
}

final class AuthFailure {
  const AuthFailure({
    required this.kind,
    this.field = AuthFailureField.none,
    this.serverCode,
    this.statusCode,
    this.cause,
    this.stackTrace,
  });

  final AuthFailureKind kind;
  final AuthFailureField field;
  final String? serverCode;

  /// HTTP 状态码（仅 [ApiServerFailure] 有值）。
  final int? statusCode;
  final Object? cause;
  final StackTrace? stackTrace;
}

sealed class AuthActionResult {
  const AuthActionResult();
}

final class AuthActionSucceeded extends AuthActionResult {
  /// [userId] 只在登录成功的会话链路里存在，供埋点把 `login_result`
  /// 归因到账号；其它动作成功时为空。
  const AuthActionSucceeded([this.userId = '']);

  final String userId;
}

final class AuthActionFailed extends AuthActionResult {
  const AuthActionFailed(this.failure);

  final AuthFailure failure;
}

sealed class AuthConfigResult {
  const AuthConfigResult();
}

final class AuthConfigSucceeded extends AuthConfigResult {
  const AuthConfigSucceeded(this.config);

  final AuthConfig config;
}

final class AuthConfigFailed extends AuthConfigResult {
  const AuthConfigFailed(this.failure);

  final AuthFailure failure;
}

sealed class UserProfileResult {
  const UserProfileResult();
}

final class UserProfileSucceeded extends UserProfileResult {
  const UserProfileSucceeded(this.profile);

  final UserProfile profile;
}

final class UserProfileFailed extends UserProfileResult {
  const UserProfileFailed(this.failure);

  final AuthFailure failure;
}

sealed class FeedbackSubmissionResult {
  const FeedbackSubmissionResult();
}

final class FeedbackSubmissionSucceeded extends FeedbackSubmissionResult {
  const FeedbackSubmissionSucceeded(this.submission);

  final FeedbackSubmission submission;
}

final class FeedbackSubmissionFailed extends FeedbackSubmissionResult {
  const FeedbackSubmissionFailed(this.failure);

  final AuthFailure failure;
}

abstract interface class AuthRepository {
  Future<UserProfileResult> getUserProfile({RequestCancellation? cancellation});

  Future<UserProfileResult> updateDisplayName(
    String displayName, {
    RequestCancellation? cancellation,
  });

  Future<AuthActionResult> sendCurrentPasswordVerificationCode({
    RequestCancellation? cancellation,
  });

  Future<AuthActionResult> resetCurrentPassword({
    required String verificationCode,
    required String newPassword,
    RequestCancellation? cancellation,
  });

  Future<FeedbackSubmissionResult> submitFeedback(
    String content, {
    RequestCancellation? cancellation,
  });

  Future<AuthActionResult> sendPhoneVerificationCode(
    String nationalPhone, {
    required VerificationCodeScene scene,
    RequestCancellation? cancellation,
  });

  Future<AuthConfigResult> fetchAuthConfig({RequestCancellation? cancellation});

  Future<AuthActionResult> sendEmailVerificationCode(
    String email, {
    required VerificationCodeScene scene,
    RequestCancellation? cancellation,
  });

  /// 验证码登录；未注册身份由服务端自动建号后签发会话。
  Future<AuthActionResult> loginOrRegister({
    required AuthIdentityType identityType,
    required String identity,
    required String verificationCode,
    RequestCancellation? cancellation,
  });

  Future<AuthActionResult> logout({RequestCancellation? cancellation});

  Future<AuthActionResult> deactivateAccount({
    RequestCancellation? cancellation,
  });
}

final class RemoteAuthRepository implements AuthRepository {
  const RemoteAuthRepository(this._api, this._accountApi, this._store);

  final AuthApi _api;
  final AuthAccountApi _accountApi;
  final SessionStore _store;

  @override
  Future<UserProfileResult> getUserProfile({
    RequestCancellation? cancellation,
  }) {
    return _profileRequest(
      request: () => _accountApi.getProfile(cancellation: cancellation),
    );
  }

  @override
  Future<UserProfileResult> updateDisplayName(
    String displayName, {
    RequestCancellation? cancellation,
  }) {
    return _profileRequest(
      request: () => _accountApi.updateProfile(
        UpdateUserProfileRequestDto(displayName: displayName),
        cancellation: cancellation,
      ),
    );
  }

  @override
  Future<AuthActionResult> sendCurrentPasswordVerificationCode({
    RequestCancellation? cancellation,
  }) {
    return _accountAction(
      request: () => _accountApi.sendCurrentPasswordVerificationCode(
        cancellation: cancellation,
      ),
    );
  }

  @override
  Future<AuthActionResult> resetCurrentPassword({
    required String verificationCode,
    required String newPassword,
    RequestCancellation? cancellation,
  }) async {
    try {
      await _accountApi.resetCurrentPassword(
        CurrentAccountPasswordResetRequestDto(
          verificationCode: verificationCode,
          newPassword: newPassword,
        ),
        cancellation: cancellation,
      );
      // 改密码会让服务端会话失效，收尾口径与退出登录一致：**清空本地会话之前**
      // 必须先把会话标记成「结束中」（同 `_endSession`）。
      //
      // 否则 `_store.clear()` 之后的窗口里，别处的在途请求与页面自愈补拉会命中
      // 鉴权层「本地已无会话」那条分支，被上报成 401 `AUTH_UNAUTHENTICATED`：
      // 设备页会把它落成整页「登录状态已失效，请重新登录」，并作为**跨会话的
      // 陈旧失败态**留到重新登录之后（用户 2026-10-10 真机复现：改密码 → 重新
      // 登录 → 进设备页看到该提示，点重试才恢复）。标记之后同一窗口按「已取消」
      // 静默丢弃，也不会再弹「登录已过期」把这次的「密码已修改」告知顶掉。
      _accountApi.markSessionEnding();
      await _store.clear();
      return const AuthActionSucceeded();
    } on ApiException catch (error, stackTrace) {
      return AuthActionFailed(_mapApiFailure(error, stackTrace));
    } on SessionStoreException catch (error) {
      return AuthActionFailed(
        AuthFailure(
          kind: AuthFailureKind.sessionStorage,
          cause: error.cause,
          stackTrace: error.stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return AuthActionFailed(
        AuthFailure(
          kind: AuthFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  @override
  Future<FeedbackSubmissionResult> submitFeedback(
    String content, {
    RequestCancellation? cancellation,
  }) async {
    try {
      final submission = await _accountApi.submitFeedback(
        SubmitFeedbackRequestDto(content: content.trim()),
        cancellation: cancellation,
      );
      return FeedbackSubmissionSucceeded(submission.toDomain());
    } on ApiException catch (error, stackTrace) {
      return FeedbackSubmissionFailed(
        _mapApiFailure(
          error,
          stackTrace,
          userRequestFieldKind: AuthFailureKind.invalidFeedbackContent,
        ),
      );
    } on FormatException catch (error, stackTrace) {
      return FeedbackSubmissionFailed(
        AuthFailure(
          kind: AuthFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return FeedbackSubmissionFailed(
        AuthFailure(
          kind: AuthFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  @override
  Future<AuthActionResult> sendPhoneVerificationCode(
    String nationalPhone, {
    required VerificationCodeScene scene,
    RequestCancellation? cancellation,
  }) async {
    try {
      await _api.sendPhoneVerificationCode(
        PhoneVerificationCodeRequestDto(
          // 与验证码登录共用同一个身份规范化出口：11 位裸号补 +86，
          // 已带 +86 的写法也会先归一化再补，不会拼出 ++86。
          phone: AuthInputRules.toWireIdentity(
            AuthIdentityType.phone,
            nationalPhone,
          ),
          scene: scene,
        ),
        cancellation: cancellation,
      );
      return const AuthActionSucceeded();
    } on ApiException catch (error, stackTrace) {
      return AuthActionFailed(_mapApiFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return AuthActionFailed(
        AuthFailure(
          kind: AuthFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return AuthActionFailed(
        AuthFailure(
          kind: AuthFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  @override
  Future<AuthActionResult> loginOrRegister({
    required AuthIdentityType identityType,
    required String identity,
    required String verificationCode,
    RequestCancellation? cancellation,
  }) async {
    return _authenticate(
      request: () => _api.loginOrRegister(
        CodeLoginRequestDto(
          identityType: identityType,
          identity: AuthInputRules.toWireIdentity(identityType, identity),
          verificationCode: verificationCode,
        ),
        cancellation: cancellation,
      ),
    );
  }

  @override
  Future<AuthConfigResult> fetchAuthConfig({
    RequestCancellation? cancellation,
  }) async {
    try {
      return AuthConfigSucceeded(
        await _api.fetchAuthConfig(cancellation: cancellation),
      );
    } on ApiException catch (error, stackTrace) {
      return AuthConfigFailed(_mapApiFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return AuthConfigFailed(
        AuthFailure(
          kind: AuthFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return AuthConfigFailed(
        AuthFailure(
          kind: AuthFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  @override
  Future<AuthActionResult> sendEmailVerificationCode(
    String email, {
    required VerificationCodeScene scene,
    RequestCancellation? cancellation,
  }) async {
    try {
      await _api.sendEmailVerificationCode(
        EmailVerificationCodeRequestDto(
          email: AuthInputRules.normalizeEmail(email),
          scene: scene,
        ),
        cancellation: cancellation,
      );
      return const AuthActionSucceeded();
    } on ApiException catch (error, stackTrace) {
      return AuthActionFailed(_mapApiFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return AuthActionFailed(
        AuthFailure(
          kind: AuthFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return AuthActionFailed(
        AuthFailure(
          kind: AuthFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  @override
  Future<AuthActionResult> logout({RequestCancellation? cancellation}) {
    return _endSession(
      request: () => _accountApi.logout(cancellation: cancellation),
    );
  }

  @override
  Future<AuthActionResult> deactivateAccount({
    RequestCancellation? cancellation,
  }) {
    return _endSession(
      request: () => _accountApi.deactivateAccount(
        const DeactivateAccountRequestDto(confirmed: true),
        cancellation: cancellation,
      ),
    );
  }

  Future<AuthActionResult> _endSession({
    required Future<void> Function() request,
  }) async {
    // 先标记「正在结束会话」：退出请求在途期间，别处在途请求的 401 不会再被
    // 当成「登录已失效」弹提示（用户 2026-09-23：退出到登录页后弹该提示）。
    _accountApi.markSessionEnding();
    try {
      await request();
    } on ApiException catch (error, stackTrace) {
      if (!_isAlreadySignedOut(error)) {
        return AuthActionFailed(_mapApiFailure(error, stackTrace));
      }
    } on SessionStoreException catch (error) {
      return AuthActionFailed(
        AuthFailure(
          kind: AuthFailureKind.sessionStorage,
          cause: error.cause,
          stackTrace: error.stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return AuthActionFailed(
        AuthFailure(
          kind: AuthFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }

    try {
      await _store.clear();
      return const AuthActionSucceeded();
    } on SessionStoreException catch (error) {
      return AuthActionFailed(
        AuthFailure(
          kind: AuthFailureKind.sessionStorage,
          cause: error.cause,
          stackTrace: error.stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return AuthActionFailed(
        AuthFailure(
          kind: AuthFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  Future<UserProfileResult> _profileRequest({
    required Future<UserProfileDto> Function() request,
  }) async {
    try {
      return UserProfileSucceeded((await request()).toDomain());
    } on ApiException catch (error, stackTrace) {
      return UserProfileFailed(_mapApiFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return UserProfileFailed(
        AuthFailure(
          kind: AuthFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return UserProfileFailed(
        AuthFailure(
          kind: AuthFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  Future<AuthActionResult> _accountAction({
    required Future<void> Function() request,
  }) async {
    try {
      await request();
      return const AuthActionSucceeded();
    } on ApiException catch (error, stackTrace) {
      return AuthActionFailed(_mapApiFailure(error, stackTrace));
    } on Object catch (error, stackTrace) {
      return AuthActionFailed(
        AuthFailure(
          kind: AuthFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  bool _isAlreadySignedOut(ApiException exception) {
    return switch (exception.failure) {
      ApiServerFailure(:final statusCode, :final code) =>
        statusCode == 401 &&
            (code == 'AUTH_UNAUTHENTICATED' ||
                code == 'AUTH_REFRESH_TOKEN_INVALID' ||
                code == 'COMMON_UNAUTHENTICATED'),
      _ => false,
    };
  }

  Future<AuthActionResult> _authenticate({
    required Future<AuthSessionDto> Function() request,
  }) async {
    try {
      final session = (await request()).toDomain();
      await _store.write(session);
      // 新会话已建立：解除上一次退出登录留下的「结束会话」阶段，否则本进程里
      // 真正过期的会话会被当成退出收尾静默丢弃（见 AuthenticatedApiClient）。
      _accountApi.markSessionStarted();
      return AuthActionSucceeded(session.userId);
    } on ApiException catch (error, stackTrace) {
      return AuthActionFailed(_mapApiFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return AuthActionFailed(
        AuthFailure(
          kind: AuthFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on SessionStoreException catch (error) {
      return AuthActionFailed(
        AuthFailure(
          kind: AuthFailureKind.sessionStorage,
          cause: error.cause,
          stackTrace: error.stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return AuthActionFailed(
        AuthFailure(
          kind: AuthFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  AuthFailure _mapApiFailure(
    ApiException exception,
    StackTrace stackTrace, {
    AuthFailureKind? userRequestFieldKind,
  }) {
    final failure = exception.failure;
    return switch (failure) {
      ApiCancelledFailure() => const AuthFailure(
        kind: AuthFailureKind.cancelled,
      ),
      ApiTimeoutFailure() => AuthFailure(
        kind: AuthFailureKind.timeout,
        cause: exception,
        stackTrace: stackTrace,
      ),
      ApiConnectionFailure() => AuthFailure(
        kind: AuthFailureKind.connection,
        cause: exception,
        stackTrace: stackTrace,
      ),
      ApiUnsupportedFailure() => AuthFailure(
        kind: AuthFailureKind.unsupportedPlatform,
        cause: exception,
        stackTrace: stackTrace,
      ),
      ApiContractFailure() => AuthFailure(
        kind: AuthFailureKind.contract,
        cause: exception,
        stackTrace: stackTrace,
      ),
      ApiServerFailure(:final statusCode, :final code) => _mapServerFailure(
        statusCode,
        code,
        exception,
        stackTrace,
        userRequestFieldKind: userRequestFieldKind,
      ),
    };
  }

  AuthFailure _mapServerFailure(
    int statusCode,
    String? code,
    Object cause,
    StackTrace stackTrace, {
    AuthFailureKind? userRequestFieldKind,
  }) {
    final common = switch (code) {
      'USER_REQUEST_FIELD_INVALID' =>
        userRequestFieldKind ?? AuthFailureKind.invalidProfileField,
      // 部署身份与请求身份不一致：属于客户端配置错误（auth_config 过期 /
      // 请求拼错），不提示用户重试，由控制器静默刷新 auth_config 后纠正。
      'AUTH_IDENTITY_TYPE_INVALID' => AuthFailureKind.identityTypeInvalid,
      'AUTH_IDENTITY_INVALID' => AuthFailureKind.invalidIdentity,
      // 登录接口把「身份没有有效账号」作为独立失败码上送；注册已由登录接口的
      // 自动建号承载，客户端只需按失败码展示文案。
      'AUTH_IDENTITY_NOT_REGISTERED' => AuthFailureKind.identityNotRegistered,
      'AUTH_PASSWORD_WEAK' => AuthFailureKind.passwordWeak,
      'AUTH_PASSWORD_MISMATCH' => AuthFailureKind.passwordMismatch,
      'AUTH_VERIFICATION_CODE_INVALID' =>
        AuthFailureKind.invalidVerificationCode,
      'AUTH_VERIFICATION_CODE_SEND_FAILED' =>
        AuthFailureKind.verificationCodeSendFailed,
      'AUTH_TERMS_NOT_ACCEPTED' => AuthFailureKind.termsNotAccepted,
      'AUTH_IDENTITY_EXISTS' => AuthFailureKind.identityExists,
      'AUTH_INVALID_CREDENTIALS' => AuthFailureKind.invalidCredentials,
      'AUTH_REFRESH_TOKEN_INVALID' => AuthFailureKind.refreshTokenInvalid,
      'AUTH_UNAUTHENTICATED' ||
      'COMMON_UNAUTHENTICATED' => AuthFailureKind.unauthenticated,
      'AUTH_PERMISSION_DENIED' => AuthFailureKind.permissionDenied,
      'AUTH_RATE_LIMITED' || 'RATE_LIMITED' => AuthFailureKind.rateLimited,
      'UPSTREAM_UNAVAILABLE' ||
      'USER_DEPENDENCY_FAILED' ||
      'AUTH_SERVICE_UNAVAILABLE' ||
      'AUTH_INTERNAL' ||
      'INTERNAL_ERROR' => AuthFailureKind.serviceUnavailable,
      'UPSTREAM_TIMEOUT' => AuthFailureKind.timeout,
      'REQUEST_CANCELED' => AuthFailureKind.cancelled,
      'REQUEST_INVALID' => AuthFailureKind.contract,
      _ =>
        statusCode == 429
            ? AuthFailureKind.rateLimited
            : statusCode >= 500
            ? AuthFailureKind.serviceUnavailable
            : AuthFailureKind.unknown,
    };
    final field = switch (common) {
      AuthFailureKind.invalidIdentity ||
      AuthFailureKind.identityExists ||
      AuthFailureKind.identityNotRegistered => AuthFailureField.identity,
      AuthFailureKind.passwordWeak ||
      AuthFailureKind.invalidCredentials => AuthFailureField.password,
      AuthFailureKind.passwordMismatch => AuthFailureField.passwordConfirmation,
      AuthFailureKind.invalidVerificationCode =>
        AuthFailureField.verificationCode,
      AuthFailureKind.termsNotAccepted => AuthFailureField.terms,
      _ => AuthFailureField.none,
    };
    return AuthFailure(
      kind: common,
      field: field,
      serverCode: code,
      statusCode: statusCode,
      cause: cause,
      stackTrace: stackTrace,
    );
  }
}
