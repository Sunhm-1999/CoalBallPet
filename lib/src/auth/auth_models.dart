import 'dart:convert';

/// 手机号里的非数字字符（[AuthInputRules.normalizeNationalPhone] 归一化用）。
///
/// `RegExp` 无可变状态、构造即编译：提到顶层 `final` 后每次调用复用同一实例，
/// `replaceAll` 的结果逐字不变。
final RegExp _nonDigitsPattern = RegExp(r'[^0-9]');

enum AuthIdentityType {
  phone('IDENTITY_TYPE_PHONE'),
  email('IDENTITY_TYPE_EMAIL');

  const AuthIdentityType(this.wireValue);

  final String wireValue;

  /// 服务端 `GetAuthConfig` 返回的枚举名转客户端枚举；未知值回落到 [fallback]。
  ///
  /// 默认回落手机号：旧服务端没有 `auth_config` 接口、或响应异常时，仍按国内
  /// 手机号部署进入旧流程。真实部署身份只能由 `auth_config` 决定，不能按用户
  /// 输入内容猜测（见 `auth_config_providers.dart`）。
  static AuthIdentityType fromWireValue(
    String? value, {
    AuthIdentityType fallback = AuthIdentityType.phone,
  }) {
    return switch (value) {
      'IDENTITY_TYPE_EMAIL' => AuthIdentityType.email,
      'IDENTITY_TYPE_PHONE' => AuthIdentityType.phone,
      _ => fallback,
    };
  }
}

enum VerificationCodeScene {
  /// 登录或自动注册：服务端不校验账号是否存在。
  ///
  /// 该场景必须与 `POST /furball_home/public/login/code_or_register` 成对使用；
  /// 验证码跨场景隔离，不能与其他场景签发的验证码混用。
  loginOrRegister('VERIFICATION_CODE_SCENE_LOGIN_OR_REGISTER');

  const VerificationCodeScene(this.wireValue);

  final String wireValue;
}

/// 当前部署的公开认证配置。
///
/// 服务端按部署只返回一种身份：国内版 `phone`（手机号 + 短信），海外版
/// `email`（邮箱 + 邮件）。登录页据此显示手机号或邮箱输入框。
final class AuthConfig {
  const AuthConfig({required this.identityType});

  /// 旧服务端 / 拉取失败时的兼容口径（与改造前一致）。
  static const phone = AuthConfig(identityType: AuthIdentityType.phone);

  final AuthIdentityType identityType;

  factory AuthConfig.fromJson(Map<String, Object?> json) {
    final value = json['identityType'];
    return AuthConfig(
      identityType: AuthIdentityType.fromWireValue(
        value is String ? value : null,
      ),
    );
  }
}

final class AuthInputRules {
  const AuthInputRules._();

  static bool isMainlandChinaPhone(String value) {
    return RegExp(r'^1\d{10}$').hasMatch(value);
  }

  static String toChinaE164(String nationalPhone) => '+86$nationalPhone';

  /// 海外部署邮箱输入的客户端预校验：与服务端 `auth.NormalizeEmail` 保持同一
  /// 宽松口径——只拦明显非法（空白、控制字符、缺少本地部分/域名/点），最终以
  /// 服务端校验为准。
  static bool isEmail(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty ||
        trimmed.length > 254 ||
        _containsControlCharacter(trimmed)) {
      return false;
    }
    final match = RegExp(
      r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$",
    ).hasMatch(trimmed);
    if (!match) return false;
    final local = trimmed.split('@').first;
    return !local.startsWith('.') &&
        !local.endsWith('.') &&
        !local.contains('..');
  }

  /// 邮箱线上取值：先去首尾空白，再统一转小写（服务端同名规则）。
  static String normalizeEmail(String value) => value.trim().toLowerCase();

  /// 按部署身份把用户输入转成线上 `identity` 字段：
  /// 手机号补 `+86` 转 E.164，邮箱 trim + 小写。
  ///
  /// 这是验证码登录与密码登录共用的唯一一份身份规范化出口，避免两个入口各自
  /// 拼装出不一致的请求。当前 App 只支持大陆 `+86` 手机号（现有输入框没有
  /// 多国家码选择器）；将来接入国家码选择时，只需改这一处。
  static String toWireIdentity(AuthIdentityType type, String value) {
    return switch (type) {
      AuthIdentityType.phone => toChinaE164(normalizeNationalPhone(value)),
      AuthIdentityType.email => normalizeEmail(value),
    };
  }

  static bool isValidIdentity(AuthIdentityType type, String value) {
    return switch (type) {
      AuthIdentityType.phone => isMainlandChinaPhone(value.trim()),
      AuthIdentityType.email => isEmail(value),
    };
  }

  /// 把用户填写的手机号归一化成 11 位大陆裸号：只保留数字，并去掉 E.164 的
  /// `86` 国家码。
  ///
  /// 这是全 App **唯一**一份手机号归一化规则（AGENTS §57/§59）：登录侧的本机账号
  /// 记录（`normalizeAccountPhone`）与账号类接口入参的 E.164 转换
  /// （[toE164IfPhone]）都从这里取判定。
  static String normalizeNationalPhone(String? value) {
    final digits = (value ?? '').replaceAll(_nonDigitsPattern, '');
    if (digits.length > 11 && digits.startsWith('86')) {
      return digits.substring(2);
    }
    return digits;
  }

  /// 账号类接口入参的线上取值：能认出是大陆手机号就转成 E.164，否则原样返回。
  ///
  /// 契约（`codex/api/service_gateway_api.md` §6.1.1）要求 `account` 支持 UUID v7
  /// 用户 ID 或 **E.164** 手机号；账号库里的手机号正是登录/注册时按 E.164 写入的
  /// （`AuthInputRules.toChinaE164`）。所以 11 位大陆裸号必须在这里补上 `+86`
  /// 国家码——裸号上送服务端按 E.164 查不到人（`DEVICE_RESOURCE_NOT_FOUND`），
  /// 分享页只能提示「没有找到该毛球账号」。`+86` / `86` / 带空格与短横线的写法
  /// 一并归一；账号 ID 等其余入参只 trim，逐字上送。
  static String toE164IfPhone(String value) {
    final trimmed = value.trim();
    final national = normalizeNationalPhone(trimmed);
    if (isMainlandChinaPhone(national)) {
      return toChinaE164(national);
    }
    return trimmed;
  }

  static bool isVerificationCode(String value) {
    return RegExp(r'^\d{6}$').hasMatch(value);
  }

  /// 6–32 位格式规则：当前用于已登录账号的「修改密码」。
  static bool isRegistrationPasswordValid(String value) {
    final characters = value.runes.length;
    return characters >= 6 &&
        characters <= 32 &&
        utf8.encode(value).length <= 72 &&
        !_containsControlCharacter(value);
  }

  static bool _containsControlCharacter(String value) {
    return value.runes.any(
      (rune) => rune <= 0x1f || (rune >= 0x7f && rune <= 0x9f),
    );
  }
}

final class PhoneVerificationCodeRequestDto {
  const PhoneVerificationCodeRequestDto({
    required this.phone,
    required this.scene,
  });

  /// E.164 国际格式手机号（例如 +8613800138000），与服务端
  /// `SendPhoneVerificationCodeRequest.phone` 契约一致。
  final String phone;
  final VerificationCodeScene scene;

  Map<String, Object?> toJson() => <String, Object?>{
    'phone': phone,
    'scene': scene.wireValue,
  };
}

/// 海外部署的邮箱验证码请求；邮箱必须先 trim 再转小写。
final class EmailVerificationCodeRequestDto {
  const EmailVerificationCodeRequestDto({
    required this.email,
    required this.scene,
  });

  final String email;
  final VerificationCodeScene scene;

  Map<String, Object?> toJson() => <String, Object?>{
    'email': email,
    'scene': scene.wireValue,
  };
}

/// 验证码登录或自动注册请求。
///
/// `verificationCode` 必须是 JSON 字符串（保留前导 0），不要转成整数。
final class CodeLoginRequestDto {
  const CodeLoginRequestDto({
    required this.identityType,
    required this.identity,
    required this.verificationCode,
  });

  final AuthIdentityType identityType;
  final String identity;
  final String verificationCode;

  Map<String, Object?> toJson() => <String, Object?>{
    'identityType': identityType.wireValue,
    'identity': identity,
    'verificationCode': verificationCode,
  };
}

final class UpdateUserProfileRequestDto {
  const UpdateUserProfileRequestDto({required this.displayName});

  final String displayName;

  Map<String, Object?> toJson() => <String, Object?>{
    'displayName': displayName,
  };
}

final class CurrentAccountPasswordResetRequestDto {
  const CurrentAccountPasswordResetRequestDto({
    required this.verificationCode,
    required this.newPassword,
  });

  final String verificationCode;
  final String newPassword;

  Map<String, Object?> toJson() => <String, Object?>{
    'verificationCode': verificationCode,
    'newPassword': newPassword,
  };
}

final class SubmitFeedbackRequestDto {
  const SubmitFeedbackRequestDto({required this.content});

  final String content;

  Map<String, Object?> toJson() => <String, Object?>{'content': content};
}

final class FeedbackSubmissionDto {
  const FeedbackSubmissionDto({
    required this.submissionId,
    required this.submittedAtMillis,
  });

  final String submissionId;
  final int submittedAtMillis;

  factory FeedbackSubmissionDto.fromJson(Map<String, Object?> json) {
    final submissionId = _requiredString(json, 'submissionId');
    if (!_isCanonicalUuid(submissionId)) {
      throw const FormatException('submissionId has an invalid format.');
    }
    return FeedbackSubmissionDto(
      submissionId: submissionId,
      submittedAtMillis: _requiredUnixMillis(json, 'submittedAt'),
    );
  }

  FeedbackSubmission toDomain() => FeedbackSubmission(
    submissionId: submissionId,
    submittedAt: DateTime.fromMillisecondsSinceEpoch(
      submittedAtMillis,
      isUtc: true,
    ),
  );
}

final class FeedbackSubmission {
  const FeedbackSubmission({
    required this.submissionId,
    required this.submittedAt,
  });

  final String submissionId;
  final DateTime submittedAt;
}

final class UserProfileDto {
  const UserProfileDto({
    required this.userId,
    required this.displayName,
    required this.avatarUrl,
    required this.maskedPhone,
    required this.currentPetId,
    required this.petCount,
  });

  final String userId;
  final String displayName;
  final String avatarUrl;
  final String maskedPhone;
  final String currentPetId;
  final int petCount;

  factory UserProfileDto.fromJson(Map<String, Object?> json) {
    final userId = _requiredString(json, 'userId');
    final displayName = _requiredString(json, 'displayName');
    final currentPetId = _requiredString(json, 'currentPetId');
    if (!_isCanonicalUuid(userId)) {
      throw const FormatException('userId has an invalid format.');
    }
    if (displayName.isEmpty || displayName.runes.length > 12) {
      throw const FormatException(
        'displayName must contain 1 to 12 characters.',
      );
    }
    if (currentPetId.isNotEmpty && !_isCanonicalUuid(currentPetId)) {
      throw const FormatException('currentPetId has an invalid format.');
    }
    final maskedPhone = _requiredString(json, 'maskedPhone');
    if (maskedPhone.isEmpty) {
      throw const FormatException('maskedPhone must not be empty.');
    }
    return UserProfileDto(
      userId: userId,
      displayName: displayName,
      avatarUrl: _requiredString(json, 'avatarUrl'),
      maskedPhone: maskedPhone,
      currentPetId: currentPetId,
      petCount: _requiredNonNegativeInt(json, 'petCount'),
    );
  }

  UserProfile toDomain() => UserProfile(
    userId: userId,
    displayName: displayName,
    avatarUrl: avatarUrl,
    maskedPhone: maskedPhone,
    currentPetId: currentPetId.isEmpty ? null : currentPetId,
    petCount: petCount,
  );
}

final class UpdateUserProfileResponseDto {
  const UpdateUserProfileResponseDto({
    required this.profile,
    required this.updatedAtMillis,
  });

  final UserProfileDto profile;
  final int updatedAtMillis;

  factory UpdateUserProfileResponseDto.fromJson(Map<String, Object?> json) {
    return UpdateUserProfileResponseDto(
      profile: UserProfileDto.fromJson(_requiredObject(json, 'profile')),
      updatedAtMillis: _requiredUnixMillis(json, 'updatedAt'),
    );
  }
}

final class UserProfile {
  const UserProfile({
    required this.userId,
    required this.displayName,
    required this.avatarUrl,
    required this.maskedPhone,
    required this.currentPetId,
    required this.petCount,
  });

  final String userId;
  final String displayName;
  final String avatarUrl;
  final String maskedPhone;
  final String? currentPetId;
  final int petCount;
}

final class DeactivateAccountRequestDto {
  const DeactivateAccountRequestDto({required this.confirmed});

  final bool confirmed;

  Map<String, Object?> toJson() => <String, Object?>{'confirmed': confirmed};
}

final class RefreshTokenRequestDto {
  const RefreshTokenRequestDto(this.refreshToken);

  final String refreshToken;

  Map<String, Object?> toJson() => <String, Object?>{
    'refreshToken': refreshToken,
  };
}

final class AuthSessionDto {
  const AuthSessionDto({
    required this.userId,
    required this.accessToken,
    required this.refreshToken,
    required this.tokenType,
    required this.accessExpiresAtMillis,
    required this.refreshExpiresAtMillis,
  });

  final String userId;
  final String accessToken;
  final String refreshToken;
  final String tokenType;
  final int accessExpiresAtMillis;
  final int refreshExpiresAtMillis;

  factory AuthSessionDto.fromJson(Map<String, Object?> json) {
    final user = _requiredObject(json, 'user');
    final tokens = _requiredObject(json, 'tokens');
    final userId = _requiredString(user, 'userId');
    if (!_isCanonicalUuid(userId)) {
      throw const FormatException('user.userId has an invalid format.');
    }
    final accessToken = _requiredString(tokens, 'accessToken');
    final refreshToken = _requiredString(tokens, 'refreshToken');
    final tokenType = _requiredString(tokens, 'tokenType');
    if (accessToken.isEmpty || refreshToken.isEmpty || tokenType != 'Bearer') {
      throw const FormatException('Authentication tokens are invalid.');
    }
    final accessExpiresAt = _requiredUnixMillis(tokens, 'accessExpiresAtMs');
    final refreshExpiresAt = _requiredUnixMillis(tokens, 'refreshExpiresAtMs');
    if (refreshExpiresAt <= accessExpiresAt) {
      throw const FormatException(
        'refreshExpiresAtMs must be after accessExpiresAtMs.',
      );
    }
    return AuthSessionDto(
      userId: userId,
      accessToken: accessToken,
      refreshToken: refreshToken,
      tokenType: tokenType,
      accessExpiresAtMillis: accessExpiresAt,
      refreshExpiresAtMillis: refreshExpiresAt,
    );
  }

  AuthSession toDomain() => AuthSession(
    userId: userId,
    accessToken: accessToken,
    refreshToken: refreshToken,
    tokenType: tokenType,
    accessExpiresAt: DateTime.fromMillisecondsSinceEpoch(
      accessExpiresAtMillis,
      isUtc: true,
    ),
    refreshExpiresAt: DateTime.fromMillisecondsSinceEpoch(
      refreshExpiresAtMillis,
      isUtc: true,
    ),
  );
}

final class AuthSession {
  const AuthSession({
    required this.userId,
    required this.accessToken,
    required this.refreshToken,
    required this.tokenType,
    required this.accessExpiresAt,
    required this.refreshExpiresAt,
  });

  final String userId;
  final String accessToken;
  final String refreshToken;
  final String tokenType;
  final DateTime accessExpiresAt;
  final DateTime refreshExpiresAt;

  Map<String, Object?> toStorageJson() => <String, Object?>{
    'userId': userId,
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'tokenType': tokenType,
    'accessExpiresAtMs': accessExpiresAt.toUtc().millisecondsSinceEpoch,
    'refreshExpiresAtMs': refreshExpiresAt.toUtc().millisecondsSinceEpoch,
  };

  factory AuthSession.fromStorageJson(Map<String, Object?> json) {
    final userId = _storedUserId(json);
    final accessToken = _requiredString(json, 'accessToken');
    final refreshToken = _requiredString(json, 'refreshToken');
    final tokenType = _requiredString(json, 'tokenType');
    final accessExpiresAt = _storedUnixMillis(
      json,
      millisKey: 'accessExpiresAtMs',
      legacySecondsKey: 'accessExpiresAt',
    );
    final refreshExpiresAt = _storedUnixMillis(
      json,
      millisKey: 'refreshExpiresAtMs',
      legacySecondsKey: 'refreshExpiresAt',
    );
    if (!_isCanonicalUuid(userId) ||
        accessToken.isEmpty ||
        refreshToken.isEmpty ||
        tokenType != 'Bearer' ||
        refreshExpiresAt <= accessExpiresAt) {
      throw const FormatException('Stored authentication session is invalid.');
    }
    return AuthSession(
      userId: userId,
      accessToken: accessToken,
      refreshToken: refreshToken,
      tokenType: tokenType,
      accessExpiresAt: DateTime.fromMillisecondsSinceEpoch(
        accessExpiresAt,
        isUtc: true,
      ),
      refreshExpiresAt: DateTime.fromMillisecondsSinceEpoch(
        refreshExpiresAt,
        isUtc: true,
      ),
    );
  }
}

Map<String, Object?> _requiredObject(Map<String, Object?> source, String key) {
  final value = source[key];
  if (value is! Map) {
    throw FormatException('$key must be a JSON object.');
  }
  final result = <String, Object?>{};
  for (final entry in value.entries) {
    final nestedKey = entry.key;
    if (nestedKey is! String) {
      throw FormatException('$key contains a non-string key.');
    }
    result[nestedKey] = entry.value;
  }
  return result;
}

String _requiredString(Map<String, Object?> source, String key) {
  final value = source[key];
  if (value is! String) {
    throw FormatException('$key must be a string.');
  }
  return value;
}

int _requiredInt(Map<String, Object?> source, String key) {
  final value = source[key];
  if (value is! int) {
    throw FormatException('$key must be an integer.');
  }
  if (value <= 0) {
    throw FormatException('$key must be positive.');
  }
  return value;
}

int _requiredNonNegativeInt(Map<String, Object?> source, String key) {
  final value = source[key];
  if (value is! int || value < 0) {
    throw FormatException('$key must be a non-negative integer.');
  }
  return value;
}

int _requiredUnixMillis(Map<String, Object?> source, String key) {
  final value = source[key];
  // 服务端既有契约把毫秒时间戳序列化成字符串（避免 int64 精度问题），但部分
  // 网关 / 验证码登录响应会直接下发数字。两种形态都接受，语义完全等价：
  // 新客户端统一按 `accessExpiresAtMs` / `refreshExpiresAtMs` 读取。
  final millis = switch (value) {
    final int value => value,
    final double value => value.toInt(),
    final String value => int.tryParse(value),
    _ => null,
  };
  if (millis == null || millis <= 0) {
    throw FormatException('$key must be a positive Unix timestamp.');
  }
  return millis;
}

bool _isCanonicalUuid(String value) {
  return RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  ).hasMatch(value);
}

String _storedUserId(Map<String, Object?> json) {
  final current = json['userId'];
  if (current is String) return current;
  final legacy = _requiredString(json, 'userUid');
  if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(legacy)) {
    throw const FormatException('Stored userUid has an invalid format.');
  }
  return '${legacy.substring(0, 8)}-'
      '${legacy.substring(8, 12)}-'
      '${legacy.substring(12, 16)}-'
      '${legacy.substring(16, 20)}-'
      '${legacy.substring(20)}';
}

int _storedUnixMillis(
  Map<String, Object?> json, {
  required String millisKey,
  required String legacySecondsKey,
}) {
  final millis = json[millisKey];
  if (millis != null) {
    if (millis is! int || millis <= 0) {
      throw FormatException('$millisKey must be a positive integer.');
    }
    return millis;
  }
  return _requiredInt(json, legacySecondsKey) * 1000;
}
