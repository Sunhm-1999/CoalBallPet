import '../config/app_config.dart';
import 'auth_models.dart';
import 'auth_repository.dart';

final class AuthFailurePresentation {
  const AuthFailurePresentation({
    required this.message,
    this.field = AuthFailureField.none,
    this.showToast = true,
  });

  final String message;
  final AuthFailureField field;
  final bool showToast;
}

/// 登录提交按钮的**显式状态**。
///
/// 以前提交按钮靠「拿 state 里的展示文案去比较」判断加载态与成功态
/// （`auth_page_submit.dart` 里的 `label == '正在登录…'`），一旦文案按语言
/// 变化，两侧口径就会分叉。这里改成显式枚举：状态不再从文案推断，
/// 文案只由 [AuthMessageCatalog] 按语言生成。
enum AuthSubmitPhase { idle, submitting, succeeded }

final class AuthMessageCatalog {
  const AuthMessageCatalog(this.language);
  const AuthMessageCatalog.chinese() : language = AppLanguage.chinese;
  const AuthMessageCatalog.english() : language = AppLanguage.english;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  String get invalidPhone =>
      _english ? 'Enter a valid 11-digit phone number' : '请输入正确的 11 位手机号码';
  String get invalidRegistrationPassword => _english
      ? 'Use 6–32 characters without control characters'
      : '密码需为 6–32 位且不能包含控制字符';
  String get invalidVerificationCode =>
      _english ? 'Enter the 6-digit verification code' : '请输入 6 位数字验证码';
  // 服务端拒绝验证码（AUTH_VERIFICATION_CODE_INVALID）时使用：客户端已先校验格式，
  // 走到这里只可能是验证码不匹配、已过期或失败次数耗尽，提示不能再是“请输入 6 位数字验证码”。
  String get verificationCodeIncorrect =>
      _english ? 'The verification code is incorrect' : '您的验证码填写不正确';

  // ---------------------------------------------------------------------------
  // 账号前置条件不满足时的提示文案
  // ---------------------------------------------------------------------------

  /// 手机号未注册提示文案；同时作为该失败在手机号字段上的短文案。
  String get phoneNotRegisteredTitle =>
      _english ? 'Phone number not registered' : '手机号未注册';

  String get emailNotRegisteredTitle =>
      _english ? 'Email not registered' : '邮箱未注册';

  /// 按当前部署身份取账号未注册文案。
  String identityNotRegisteredTitle(AuthIdentityType identityType) =>
      identityType == AuthIdentityType.email
      ? emailNotRegisteredTitle
      : phoneNotRegisteredTitle;
  String get termsRequired => _english
      ? 'Agree to the Terms and Privacy Policy first'
      : '请先阅读并同意用户协议和隐私协议';
  String get termsDialogTitle =>
      _english ? 'Read and accept first' : '请阅读并同意协议';
  String get termsDialogBody =>
      _english ? 'User Agreement and Privacy Policy' : '《用户协议》和《隐私协议》';
  String get termsDialogConfirm => _english ? 'OK' : '确定';
  String get termsDialogCancel => _english ? 'Cancel' : '取消';

  /// 协议弹窗遮罩的无障碍标签（`showGeneralDialog` 的 `barrierLabel` 是必填项）。
  String get termsDialogBarrierLabel =>
      _english ? 'Dismiss the agreement prompt' : '关闭协议提示';
  String get loginValidationToast =>
      _english ? 'Check the highlighted fields' : '请检查输入内容';
  String get phoneValidationToast => _english
      ? 'A valid phone number is required for a code'
      : '手机号填写正确后才能获取验证码';
  // 2026-11-19 用户口径（逐字）：「提示不对吧，应该是验证码已发送，请输入 6 位验证码」
  // ——原先的「已受理」是在描述服务端接收请求，用户读到的是"码还没到"，改成**已发送**；
  // 同时点明 6 位。整句 15 字符 ≈ 250dp（含图标与内边距），在 toast 卡片 280dp 内单行。
  String get codeAcceptedToast =>
      _english ? 'Code sent. Enter the 6-digit code' : '验证码已发送，请输入 6 位验证码';
  String get nicknameUpdated => _english ? 'Nickname updated' : '昵称已更新';
  String get feedbackRequired =>
      _english ? 'Enter your feedback first' : '请先填写反馈内容';
  String get feedbackSubmitted => _english
      ? 'Feedback submitted. Thank you for your suggestion'
      : '反馈已提交，感谢你的建议';
  // 账号与安全页取码沿用同一句（同日用户口径：提示说「已发送」「6 位」，而不是「已受理」）。
  String get accountCodeAccepted =>
      _english ? 'Code sent. Enter the 6-digit code' : '验证码已发送，请输入 6 位验证码';
  String get passwordMismatch =>
      _english ? 'The passwords do not match' : '两次输入的密码不一致';
  // ---------------------------------------------------------------------------
  // 登录表单（`pages/auth_page_*.dart`）
  // ---------------------------------------------------------------------------

  String get phoneFieldLabel => _english ? 'Phone number' : '手机号码';
  String get phoneFieldHint => _english ? 'Enter your phone number' : '请输入手机号码';

  // ---------------------------------------------------------------------------
  // 按部署身份切换的登录输入（手机号 / 邮箱）
  // ---------------------------------------------------------------------------

  String get emailFieldLabel => _english ? 'Email' : '邮箱';
  String get emailFieldHint => _english ? 'Enter your email' : '请输入邮箱';
  String get invalidEmail =>
      _english ? 'Enter a valid email address' : '请输入正确的邮箱地址';

  /// 登录页身份输入框的标签 / 提示，按登录身份类型取对应文案。
  String identityFieldLabel(AuthIdentityType identityType) =>
      identityType == AuthIdentityType.email
      ? emailFieldLabel
      : phoneFieldLabel;
  String identityFieldHint(AuthIdentityType identityType) =>
      identityType == AuthIdentityType.email ? emailFieldHint : phoneFieldHint;
  String invalidIdentity(AuthIdentityType identityType) =>
      identityType == AuthIdentityType.email ? invalidEmail : invalidPhone;
  String identityValidationToast(AuthIdentityType identityType) =>
      identityType == AuthIdentityType.email
      ? (_english ? 'A valid email is required for a code' : '邮箱填写正确后才能获取验证码')
      : phoneValidationToast;
  String get setPasswordLabel => _english ? 'Set a password' : '设置密码';
  String get setPasswordHint => _english ? 'Enter a login password' : '请输入登录密码';
  String get confirmPasswordLabel => _english ? 'Confirm password' : '确认密码';
  String get confirmPasswordHint =>
      _english ? 'Enter the password again' : '请再次输入密码';
  String get codeFieldLabel => _english ? 'Code' : '验证码';
  String get codeFieldHint =>
      _english ? 'Enter the 6-digit code' : '请输入 6 位验证码';

  /// 输入框右侧「一键清除」按钮的读屏文案。
  String clearFieldSemantic(String label) =>
      _english ? 'Clear $label' : '清除$label';

  /// 密码框右侧眼睛按钮的读屏文案。
  String get hidePasswordSemantic => _english ? 'Hide password' : '隐藏密码';
  String get showPasswordSemantic => _english ? 'Show password' : '显示密码';

  /// 协议勾选行：对齐 QQ 的「已阅读并同意服务协议和隐私政策」。
  /// 三个词直接拼接，不在中文里插入空格或书名号。
  String get termsAgreePrefix =>
      _english ? 'I have read and agree to the ' : '已阅读并同意';
  String get termsConjunction => _english ? ' and ' : '和';

  /// 协议句里的两个链接词；文档页标题仍用 [userAgreementDocTitle] /
  /// [privacyPolicyDocTitle]，不受 QQ 对齐影响。
  String get termsServiceAgreementLabel =>
      _english ? 'Service Agreement' : '服务协议';
  String get termsPrivacyPolicyLabel => _english ? 'Privacy Policy' : '隐私政策';
  String get userAgreementDocTitle => _english ? 'User Agreement' : '《用户协议》';
  String get privacyPolicyDocTitle => _english ? 'Privacy Policy' : '《隐私协议》';

  /// 验证码按钮的四种状态文案。
  String get codeSendingLabel => _english ? 'Sending…' : '发送中…';
  String get codeResendLabel => _english ? 'Resend' : '重新获取';
  String get codeRequestLabel => _english ? 'Get code' : '获取验证码';

  // ---------------------------------------------------------------------------
  // 验证码登录
  // ---------------------------------------------------------------------------

  String get loginCodeResentToast =>
      _english ? 'New code sent. Use the latest code' : '新验证码已发送，请使用新验证码';
  String get loginVerificationCodeInvalid =>
      _english ? 'The code is incorrect or expired' : '验证码不正确或已过期';
  String get loginCodeUncertain => _english
      ? 'Sign-in result unknown. Try again; if it still fails, request a new code'
      : '登录结果未知，请重试；若仍失败，请重新获取验证码';
  String get loginCodeUncertainFinal => _english
      ? 'Sign-in result unknown. Request a new code'
      : '登录结果未知，请重新获取验证码';
  String get loginCodeRateLimited =>
      _english ? 'Too many attempts. Try again later' : '操作过于频繁，请稍后再试';

  /// 验证码登录取码按钮的倒计时文案。
  String loginCodeRetryInSeconds(int seconds) =>
      _english ? 'Resend in ${seconds}s' : '$seconds 秒后重发';

  // ---------------------------------------------------------------------------
  // 登录欢迎页 / 品牌区（`pages/auth_page_welcome.dart`）
  // ---------------------------------------------------------------------------

  String get signInLabel => _english ? 'Sign in' : '登录';

  /// 当前登录方式对应的页头标题。句式对齐 QQ 的「手机号密码登录」，但本页
  /// 只有验证码登录，所以写实际方式，避免标题和「验证码」输入框对不上。
  String loginHeaderTitleFor(AuthIdentityType identityType) =>
      identityType == AuthIdentityType.email
      ? (_english ? 'Email code sign-in' : '邮箱验证码登录')
      : (_english ? 'Phone code sign-in' : '手机号短信登录');

  /// QQ 的提示文案是「未注册手机号验证通过后将自动注册」；手机号按原文，
  /// 邮箱按同一句式换主语。
  String loginAutoRegisterHintFor(AuthIdentityType identityType) =>
      identityType == AuthIdentityType.email
      ? (_english
            ? 'An unregistered email address will be registered automatically after verification'
            : '未注册邮箱验证通过后将自动注册')
      : (_english
            ? 'An unregistered phone number will be registered automatically after verification'
            : '未注册手机号验证通过后将自动注册');
  String get backToAuthHomeSemantic => _english ? 'Back to sign in' : '返回登录主页';
  String get brandName => _english ? 'Meiqiu Pet' : '煤球宠物';
  String get brandTagline =>
      _english ? 'Live well with your Furball' : '陪毛球好好生活';
  String get authWelcomeSummary => _english
      ? 'Focused on pet health, caring for your Furball every day'
      : '专注宠物健康，守护毛球的每一天';
  String get authWelcomeTitle =>
      _english ? 'Welcome to Meiqiu Pet' : '欢迎来到煤球宠物';
  String get brandIconSemantic =>
      _english ? 'Meiqiu Pet app icon' : '煤球宠物 app 图标';

  // ---------------------------------------------------------------------------
  // 提交按钮：展示文案按状态与语言生成
  // ---------------------------------------------------------------------------

  String loginSubmitLabel(AuthSubmitPhase phase) => switch (phase) {
    AuthSubmitPhase.idle => signInLabel,
    AuthSubmitPhase.submitting => _english ? 'Signing in…' : '正在登录…',
    AuthSubmitPhase.succeeded => _english ? 'Signed in' : '登录成功',
  };

  /// 提交按钮的**稳定标识 token**：只用于 `ValueKey('auth-$token-submit')`
  /// 与加载/成功态判定，**不随语言变化**，不要拿它当展示文案——展示走
  /// [loginSubmitLabel]。
  String submitKeyToken(AuthSubmitPhase phase) => switch (phase) {
    AuthSubmitPhase.idle => '登录',
    AuthSubmitPhase.submitting => '正在登录…',
    AuthSubmitPhase.succeeded => '登录成功',
  };

  // ---------------------------------------------------------------------------
  // 启动隐私同意弹窗（`app/splash_gate.dart`）
  // ---------------------------------------------------------------------------

  String get privacyConsentTitle =>
      _english ? 'Welcome to Meiqiu Pet' : '欢迎使用煤球宠物';
  String get privacyConsentAccept => _english ? 'Agree and continue' : '同意并继续';
  String get privacyConsentAccepting => _english ? 'Continuing…' : '正在继续…';
  String get privacyConsentDecline => _english ? 'Decline and exit' : '不同意并退出';
  String get privacyConsentIntro => _english
      ? 'We care about your privacy. Before using Meiqiu Pet, please read the'
      : '我们重视您的个人信息和隐私保护。使用煤球宠物前，请阅读';
  String get privacyConsentAnd => _english ? 'and' : '与';
  String get privacyConsentBody => _english
      ? ' and understand every term, including but not limited to:\n'
            '1. We collect your phone number and device info as needed, and ask for camera, album and Bluetooth permissions.\n'
            '2. Declining or revoking a permission may affect that feature, but not the others.\n'
            '3. Without your consent, we will not obtain or provide your personal information to third parties, unless required by law.\n'
            'Tap “Agree and continue” to accept these terms and start using Meiqiu Pet.'
      : '，请您务必谨慎阅读并充分理解各条款，包括但不限于：\n'
            '1. 我们会按功能需要收集手机号、设备信息，并申请相机、相册、蓝牙等权限。\n'
            '2. 拒绝或撤回授权可能影响对应功能，但不影响其他功能。\n'
            '3. 未经同意，我们不会向第三方获取或提供您的个人信息，法律法规另有规定除外。\n'
            '点击「同意并继续」即表示您同意以上协议并开始使用煤球宠物。';

  // ---------------------------------------------------------------------------
  // 会话过期弹窗（`widgets/session_expired_dialog.dart`）
  // ---------------------------------------------------------------------------

  String get sessionExpiredTitle => _english ? 'Session expired' : '登录已过期';
  String get sessionExpiredBody =>
      _english ? 'Sign in again to continue.' : '请重新登录后使用。';
  String get sessionExpiredSemantic => _english
      ? 'Your session expired. Sign in again to continue.'
      : '登录已过期，请重新登录后使用。';
  String get reloginLabel => _english ? 'Sign in again' : '重新登录';

  AuthFailurePresentation present(AuthFailure failure) {
    final message = switch (failure.kind) {
      AuthFailureKind.invalidProfileField =>
        _english ? 'Enter a nickname of 1–12 characters' : '昵称需为 1–12 个字符',
      AuthFailureKind.invalidFeedbackContent =>
        _english
            ? 'Enter feedback between 1 and 300 characters'
            : '反馈内容需为 1–300 个字符',
      AuthFailureKind.invalidIdentity => invalidPhone,
      // 当前构建的登录身份与服务端部署不匹配：给用户可见提示，避免静默失败。
      AuthFailureKind.identityTypeInvalid =>
        _english
            ? 'This sign-in method is unavailable. Update the app and try again'
            : '当前登录方式不可用，请升级 App 后重试',
      // 手机号本身格式合法，只是没有有效账号：字段文案与提示标题一致。
      AuthFailureKind.identityNotRegistered => phoneNotRegisteredTitle,
      AuthFailureKind.passwordWeak => invalidRegistrationPassword,
      AuthFailureKind.passwordMismatch => passwordMismatch,
      AuthFailureKind.invalidVerificationCode => verificationCodeIncorrect,
      AuthFailureKind.verificationCodeSendFailed =>
        _english
            ? 'The verification code could not be sent. Try again later'
            : '验证码发送失败，请稍后重试',
      AuthFailureKind.termsNotAccepted => termsRequired,
      AuthFailureKind.identityExists =>
        _english ? 'This phone number is already registered' : '该手机号已注册',
      AuthFailureKind.invalidCredentials =>
        _english ? 'The phone number or password is incorrect' : '手机号或密码不正确',
      AuthFailureKind.refreshTokenInvalid || AuthFailureKind.unauthenticated =>
        _english ? 'Your session has expired. Sign in again' : '登录状态已失效，请重新登录',
      AuthFailureKind.permissionDenied =>
        _english ? 'You do not have permission for this action' : '当前账号无权执行此操作',
      AuthFailureKind.rateLimited =>
        _english ? 'Too many requests. Try again later' : '操作过于频繁，请稍后再试',
      AuthFailureKind.timeout =>
        _english ? 'The request timed out. Try again' : '请求超时，请重试',
      AuthFailureKind.connection =>
        _english ? 'Unable to connect. Check your network' : '网络连接失败，请检查网络后重试',
      AuthFailureKind.serviceUnavailable =>
        _english ? 'The service is temporarily unavailable' : '服务暂时不可用，请稍后再试',
      AuthFailureKind.contract =>
        _english
            ? 'The service response could not be processed'
            : '服务响应异常，请稍后再试',
      AuthFailureKind.unsupportedPlatform =>
        _english
            ? 'Authentication is unavailable on this platform'
            : '当前平台暂不支持账号认证',
      AuthFailureKind.sessionStorage =>
        _english
            ? 'Your secure session could not be updated'
            : '无法安全更新登录状态，请重试',
      AuthFailureKind.cancelled => '',
      AuthFailureKind.unknown =>
        _english ? 'Something went wrong. Try again' : '操作失败，请稍后再试',
    };
    return AuthFailurePresentation(
      message: message,
      field: failure.field,
      showToast: failure.kind != AuthFailureKind.cancelled,
    );
  }
}
