import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'auth_models.dart';

final class AuthApi {
  const AuthApi(this._client);

  static const phoneVerificationCodesPath =
      '/furball_home/public/phone_verification_codes';
  static const emailVerificationCodesPath =
      '/furball_home/public/email_verification_codes';
  static const authConfigPath = '/furball_home/public/auth_config';
  static const loginOrRegisterPath =
      '/furball_home/public/login/code_or_register';
  static const refreshPath = '/furball_home/public/token/refresh';

  /// 登录前连通性探测（`POST /furball_home/public/ping`，无鉴权、无副作用）。
  static const pingPath = '/furball_home/public/ping';

  final ApiClient _client;

  /// 打一枪公开连通性接口，只关心「请求真的发出去了」。
  ///
  /// 服务「首启网络权限预热」：iOS（中国区）首次联网由系统弹
  /// 「允许…使用数据？」，该弹窗会阻断当次请求；提前在启动阶段发这一枪，
  /// 系统弹窗就不会落在首次业务请求（发验证码 / 登录）上。
  /// 响应内容不参与业务，因此这里不解析成功字段。
  Future<void> ping({
    RequestCancellation? cancellation,
    Duration? timeout,
  }) async {
    await _client.postJson(
      pingPath,
      const <String, Object?>{'ping': 'ping'},
      cancellation: cancellation,
      timeout: timeout,
    );
  }

  Future<void> sendPhoneVerificationCode(
    PhoneVerificationCodeRequestDto request, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      phoneVerificationCodesPath,
      request.toJson(),
      cancellation: cancellation,
    );
    _requireEmptySuccess(response, 'Verification code request');
  }

  /// 邮箱部署取码。服务端会按部署身份拒绝另一渠道的调用。
  Future<void> sendEmailVerificationCode(
    EmailVerificationCodeRequestDto request, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      emailVerificationCodesPath,
      request.toJson(),
      cancellation: cancellation,
    );
    _requireEmptySuccess(response, 'Email verification code request');
  }

  /// 读取当前部署支持的登录身份（无鉴权、无副作用）。
  Future<AuthConfig> fetchAuthConfig({
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      authConfigPath,
      cancellation: cancellation,
    );
    return AuthConfig.fromJson(response);
  }

  /// 验证码登录或自动注册：成功响应统一按 [AuthSessionDto] 解析。
  ///
  /// 未注册身份验证通过后由服务端自动建号并返回同一份会话。
  Future<AuthSessionDto> loginOrRegister(
    CodeLoginRequestDto request, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      loginOrRegisterPath,
      request.toJson(),
      cancellation: cancellation,
    );
    return AuthSessionDto.fromJson(response);
  }

  Future<AuthSessionDto> refresh(
    RefreshTokenRequestDto request, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      refreshPath,
      request.toJson(),
      cancellation: cancellation,
    );
    return AuthSessionDto.fromJson(response);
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
