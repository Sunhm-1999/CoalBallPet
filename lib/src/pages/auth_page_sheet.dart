import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../auth/auth_messages.dart';
import '../auth/auth_models.dart';
import 'auth_page_fields.dart';
import 'auth_page_motion.dart';
import 'auth_page_submit.dart';

import '../theme/pet_tokens.dart';

class AuthSheetContentClipper extends CustomClipper<Rect> {
  const AuthSheetContentClipper();

  // Let the validation shake render into the sheet's side padding without
  // allowing vertically scrolled fields to escape the viewport.
  static const _horizontalOverflow = 6.0;

  @override
  Rect getClip(Size size) {
    return Rect.fromLTRB(
      -_horizontalOverflow,
      0,
      size.width + _horizontalOverflow,
      size.height,
    );
  }

  @override
  bool shouldReclip(AuthSheetContentClipper oldClipper) => false;
}

class AuthSheet extends StatelessWidget {
  const AuthSheet({
    required this.keyboardOpen,
    required this.safeBottom,
    required this.authTransition,
    required this.errorPulse,
    required this.submitting,
    required this.sendingLoginCode,
    required this.loginCodeSubmitPhase,
    required this.identityType,
    required this.loginCodeSeconds,
    required this.loginCodeRateLimited,
    required this.loginCodeLabel,
    required this.acceptTerms,
    required this.loginPhone,
    required this.loginCode,
    required this.loginCodeFocus,
    required this.loginPhoneError,
    required this.loginCodeError,
    required this.termsError,
    required this.onAcceptTerms,
    required this.onOpenUserAgreement,
    required this.onOpenPrivacyPolicy,
    required this.onSendLoginCode,
    required this.onSubmitCodeLogin,
    required this.messages,
    required this.fieldSideInset,
    super.key,
  });

  final bool keyboardOpen;
  final double safeBottom;
  final Animation<double> authTransition;
  final int errorPulse;
  final bool submitting;
  final bool sendingLoginCode;
  final AuthSubmitPhase loginCodeSubmitPhase;
  final AuthIdentityType identityType;
  final int? loginCodeSeconds;
  final bool loginCodeRateLimited;
  final String loginCodeLabel;
  final bool acceptTerms;
  final TextEditingController loginPhone;
  final TextEditingController loginCode;
  final FocusNode loginCodeFocus;
  final String? loginPhoneError;
  final String? loginCodeError;
  final String? termsError;
  final VoidCallback onAcceptTerms;
  final VoidCallback onOpenUserAgreement;
  final VoidCallback onOpenPrivacyPolicy;
  final VoidCallback onSendLoginCode;
  final VoidCallback onSubmitCodeLogin;
  final AuthMessageCatalog messages;

  /// 输入框 / 登录按钮在页面左右留白之外额外收窄的量，见
  /// [AuthCleanStyle.fieldSideInsetFor]。
  final double fieldSideInset;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: const ValueKey('auth-login-sheet'),
      color: Colors.transparent,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Padding(
              // 键盘弹起时底部内边距归零：原来留的 (16|18)+safeBottom 会在
              // 键盘上方露出一行页面背景（表单外框透明），用户 2026-09-23 反馈。
              padding: EdgeInsets.fromLTRB(
                AuthCleanStyle.pagePadding,
                24,
                AuthCleanStyle.pagePadding,
                keyboardOpen ? 0 : 32 + safeBottom,
              ),
              child: ClipRect(
                clipper: const AuthSheetContentClipper(),
                child: SingleChildScrollView(
                  clipBehavior: Clip.none,
                  padding: EdgeInsets.zero,
                  physics: const ClampingScrollPhysics(),
                  child: AuthMotionScope(
                    animation: authTransition,
                    errorPulse: errorPulse,
                    submitIndex: 2,
                    termsIndex: 3,
                    child: AuthLoginCodePanel(
                      submitting: submitting,
                      submitPhase: loginCodeSubmitPhase,
                      sendingCode: sendingLoginCode,
                      codeLabel: loginCodeLabel,
                      codeSeconds: loginCodeSeconds,
                      rateLimited: loginCodeRateLimited,
                      identityType: identityType,
                      identity: loginPhone,
                      code: loginCode,
                      codeFocus: loginCodeFocus,
                      identityError: loginPhoneError,
                      codeError: loginCodeError,
                      termsError: termsError,
                      acceptTerms: acceptTerms,
                      onAcceptTerms: onAcceptTerms,
                      onOpenUserAgreement: onOpenUserAgreement,
                      onOpenPrivacyPolicy: onOpenPrivacyPolicy,
                      onSendCode: onSendLoginCode,
                      onSubmit: onSubmitCodeLogin,
                      messages: messages,
                      fieldSideInset: fieldSideInset,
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

/// 验证码登录面板：身份 → 取码 / 验证码 → 登录。
class AuthLoginCodePanel extends StatelessWidget {
  const AuthLoginCodePanel({
    required this.submitting,
    required this.submitPhase,
    required this.sendingCode,
    required this.codeLabel,
    required this.codeSeconds,
    required this.rateLimited,
    required this.identityType,
    required this.identity,
    required this.code,
    required this.codeFocus,
    required this.identityError,
    required this.codeError,
    required this.termsError,
    required this.acceptTerms,
    required this.onAcceptTerms,
    required this.onOpenUserAgreement,
    required this.onOpenPrivacyPolicy,
    required this.onSendCode,
    required this.onSubmit,
    required this.messages,
    required this.fieldSideInset,
    super.key,
  });

  final bool submitting;
  final AuthSubmitPhase submitPhase;
  final bool sendingCode;
  final String codeLabel;
  final int? codeSeconds;
  final bool rateLimited;
  final AuthIdentityType identityType;
  final TextEditingController identity;
  final TextEditingController code;
  final FocusNode codeFocus;
  final String? identityError;
  final String? codeError;
  final String? termsError;
  final bool acceptTerms;
  final VoidCallback onAcceptTerms;
  final VoidCallback onOpenUserAgreement;
  final VoidCallback onOpenPrivacyPolicy;
  final VoidCallback onSendCode;
  final VoidCallback onSubmit;
  final AuthMessageCatalog messages;

  /// 输入框、登录按钮与协议行共用的横向收窄量。
  final double fieldSideInset;

  @override
  Widget build(BuildContext context) {
    // 倒计时 / 取码请求在途 / 登录提交在途时禁用取码按钮；429 登录限流时
    // 提交按钮也禁用，避免旧码与新码互相踩踏。
    final codeButtonEnabled =
        !sendingCode && !submitting && codeSeconds == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          // 2026-12-25 对齐 QQ：输入框与登录按钮比页面正文窄一圈；
          // 协议行的圆环起点跟输入框左缘对齐，文字再从圆环右侧排开。
          padding: EdgeInsets.symmetric(horizontal: fieldSideInset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _LoginIdentityField(
                identityType: identityType,
                controller: identity,
                error: identityError,
                messages: messages,
              ),
              AuthField(
                fieldKey: 'login-code',
                motionIndex: 1,
                showErrorText: false,
                label: messages.codeFieldLabel,
                controller: code,
                focusNode: codeFocus,
                hint: messages.codeFieldHint,
                error: codeError,
                maxLength: 6,
                keyboardType: TextInputType.number,
                messages: messages,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                trailing: AuthCodeButton(
                  buttonKey: 'login-code',
                  label: codeLabel,
                  width: 108,
                  enabled: codeButtonEnabled,
                  onTap: onSendCode,
                ),
              ),
              AuthSubmitButton(
                label: messages.submitKeyToken(submitPhase),
                displayLabel: messages.loginSubmitLabel(submitPhase),
                enabled: !submitting && !sendingCode && !rateLimited,
                onTap: onSubmit,
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.only(
            top: AuthCleanStyle.termsTopGap,
            left: fieldSideInset + AuthCleanStyle.termsLeadingInset,
          ),
          child: AuthTermsRow(
            value: acceptTerms,
            error: termsError,
            onTap: onAcceptTerms,
            onOpenUserAgreement: onOpenUserAgreement,
            onOpenPrivacyPolicy: onOpenPrivacyPolicy,
            messages: messages,
          ),
        ),
      ],
    );
  }
}

/// 登录身份输入：按 `auth_config` 在手机号 / 邮箱两种形态间切换。
class _LoginIdentityField extends StatelessWidget {
  const _LoginIdentityField({
    required this.identityType,
    required this.controller,
    required this.error,
    required this.messages,
  });

  final AuthIdentityType identityType;
  final TextEditingController controller;
  final String? error;
  final AuthMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final isEmail = identityType == AuthIdentityType.email;
    return AuthField(
      fieldKey: 'login-phone',
      motionIndex: 0,
      // UI-only: the prototype hides inline field-error copy. Restore it by
      // removing showErrorText: false from the login fields below.
      showErrorText: false,
      label: messages.identityFieldLabel(identityType),
      controller: controller,
      hint: messages.identityFieldHint(identityType),
      error: error,
      maxLength: isEmail ? 254 : 11,
      keyboardType: isEmail ? TextInputType.emailAddress : TextInputType.phone,
      clearable: true,
      messages: messages,
      inputFormatters: isEmail
          ? null
          : [FilteringTextInputFormatter.digitsOnly],
    );
  }
}
