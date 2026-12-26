import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'authenticated_api_client.dart';
import 'auth_models.dart';

final class AuthAccountApi {
  const AuthAccountApi(this._client);

  static const logoutPath = '/furball_home/users/session/logout';

  /// 进入「结束会话」阶段（退出登录 / 注销账号）：期间 401 不再上报会话失效。
  void markSessionEnding() => _client.markSessionEnding();

  /// 新会话已建立（登录 / 注册成功）：解除「结束会话」阶段。
  void markSessionStarted() => _client.markSessionStarted();
  static const deactivatePath = '/furball_home/users/account/deactivate';
  static const profilePath = '/furball_home/users/profile';
  static const passwordVerificationCodesPath =
      '/furball_home/users/account/password_verification_codes';
  static const currentPasswordResetPath =
      '/furball_home/users/account/password/reset';
  static const feedbackPath = '/furball_home/users/feedback';

  final AuthenticatedApiClient _client;

  Future<UserProfile> validateSession({
    RequestCancellation? cancellation,
  }) async => (await getProfile(cancellation: cancellation)).toDomain();

  Future<UserProfileDto> getProfile({RequestCancellation? cancellation}) async {
    final response = await _client.getJson(
      profilePath,
      cancellation: cancellation,
    );
    return UserProfileDto.fromJson(response);
  }

  Future<UserProfileDto> updateProfile(
    UpdateUserProfileRequestDto request, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      profilePath,
      request.toJson(),
      cancellation: cancellation,
    );
    return UpdateUserProfileResponseDto.fromJson(response).profile;
  }

  Future<void> sendCurrentPasswordVerificationCode({
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      passwordVerificationCodesPath,
      const <String, Object?>{},
      cancellation: cancellation,
    );
    _requireEmptySuccess(response, 'Password verification code');
  }

  Future<void> resetCurrentPassword(
    CurrentAccountPasswordResetRequestDto request, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      currentPasswordResetPath,
      request.toJson(),
      cancellation: cancellation,
    );
    _requireEmptySuccess(response, 'Current account password reset');
  }

  Future<FeedbackSubmissionDto> submitFeedback(
    SubmitFeedbackRequestDto request, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      feedbackPath,
      request.toJson(),
      cancellation: cancellation,
    );
    return FeedbackSubmissionDto.fromJson(response);
  }

  Future<void> logout({RequestCancellation? cancellation}) async {
    // 会话结束类请求：401 由上层按「已经退出」处理，不走刷新/会话失效上报。
    final response = await _client.postJsonEndingSession(
      logoutPath,
      const <String, Object?>{},
      cancellation: cancellation,
    );
    _requireEmptySuccess(response, 'Logout');
  }

  Future<void> deactivateAccount(
    DeactivateAccountRequestDto request, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJsonEndingSession(
      deactivatePath,
      request.toJson(),
      cancellation: cancellation,
    );
    _requireEmptySuccess(response, 'Account deactivation');
  }

  void _requireEmptySuccess(Map<String, Object?> response, String operation) {
    if (response.isNotEmpty) {
      throw ApiException(
        ApiContractFailure(
          '$operation success response must be an empty object.',
        ),
      );
    }
  }
}
