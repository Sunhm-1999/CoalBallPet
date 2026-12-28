import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../auth/auth_messages.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'auth_page_motion.dart';

/// 登录表单的输入框。
///
/// 2026-12-24 去卡通化；2026-12-25 再对齐 QQ 登录页：正常态改为白底无描边 + 柔影，
/// 错误态仍用危险色描边作为校验提示，不再把整块底色染红。
class AuthField extends StatelessWidget {
  const AuthField({
    required this.fieldKey,
    required this.label,
    required this.controller,
    required this.hint,
    this.error,
    this.maxLength,
    this.keyboardType,
    this.obscureText = false,
    this.compact = false,
    this.clearable = false,
    this.focusNode,
    this.inputFormatters,
    this.trailing,
    this.motionIndex,
    this.showErrorText = true,
    this.footer,
    this.inputKey,
    this.onChanged,
    this.messages = const AuthMessageCatalog.chinese(),
    super.key,
  });

  final String fieldKey;
  final String label;
  final TextEditingController controller;
  final String hint;
  final String? error;
  final int? maxLength;
  final TextInputType? keyboardType;
  final bool obscureText;
  final bool compact;
  final bool clearable;
  final FocusNode? focusNode;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? trailing;
  final int? motionIndex;
  final bool showErrorText;
  final Widget? footer;

  /// 显式覆盖输入框自身的 key；为空时沿用 `auth-$fieldKey-input`。
  final Key? inputKey;

  /// 输入变化的回调；为 null 时保持原行为。
  final ValueChanged<String>? onChanged;

  /// 一键清除按钮的读屏文案来源。
  final AuthMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final hasError = error != null && error!.isNotEmpty;
    final showInlineError = hasError && showErrorText;
    final motionScope = AuthMotionScope.maybeOf(context);

    return AuthMotionScope.wrap(
      context,
      motionIndex,
      Padding(
        padding: EdgeInsets.only(
          bottom: showInlineError
              ? 0
              : (footer == null
                    ? AuthCleanStyle.fieldGap
                    : AuthCleanStyle.fieldGap / 2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthErrorPulse(
              token: motionScope?.errorPulse ?? 0,
              enabled: hasError,
              horizontalShift: 4,
              child: Container(
                key: ValueKey('auth-$fieldKey-input-wrap'),
                height: AuthCleanStyle.fieldHeight,
                decoration: BoxDecoration(
                  color: PetColors.surface,
                  borderRadius: BorderRadius.circular(
                    AuthCleanStyle.fieldRadius,
                  ),
                  border: hasError ? Border.all(color: PetColors.danger) : null,
                  boxShadow: AuthCleanStyle.fieldShadow,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(
                    AuthCleanStyle.fieldRadius,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: AuthCleanStyle.fieldHeight,
                          child: Semantics(
                            label: label,
                            child: TextField(
                              key: inputKey ?? ValueKey('auth-$fieldKey-input'),
                              controller: controller,
                              focusNode: focusNode,
                              onChanged: onChanged,
                              keyboardType: keyboardType,
                              obscureText: obscureText,
                              maxLines: 1,
                              maxLength: maxLength,
                              inputFormatters: inputFormatters,
                              cursorColor: PetColors.coral,
                              cursorHeight: 20,
                              textAlignVertical: TextAlignVertical.center,
                              scrollPadding: EdgeInsets.zero,
                              style: const TextStyle(
                                color: PetColors.text,
                                fontSize: AuthCleanStyle.fieldTextSize,
                                height: AuthCleanStyle.fieldTextHeight,
                                fontWeight: PetTextWeight.regular,
                                fontFamily: PetFonts.sans,
                              ),
                              decoration: InputDecoration(
                                counterText: '',
                                isCollapsed: false,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal:
                                      AuthCleanStyle.fieldHorizontalPadding,
                                  vertical: AuthCleanStyle.fieldVerticalPadding,
                                ),
                                hintText: hint,
                                hintStyle: const TextStyle(
                                  color: PetColors.textTertiary,
                                  fontSize: AuthCleanStyle.fieldTextSize,
                                  height: AuthCleanStyle.fieldTextHeight,
                                  fontWeight: PetTextWeight.regular,
                                  fontFamily: PetFonts.sans,
                                ),
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (clearable)
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: controller,
                          builder: (context, value, child) {
                            if (value.text.isEmpty) {
                              return const SizedBox.shrink();
                            }
                            return AuthClearButton(
                              fieldKey: fieldKey,
                              label: messages.clearFieldSemantic(label),
                              onTap: controller.clear,
                            );
                          },
                        ),
                      ?trailing,
                    ],
                  ),
                ),
              ),
            ),
            ?footer,
            if (showInlineError)
              SizedBox(
                key: ValueKey('auth-$fieldKey-error-box'),
                height: 16,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 2, top: 3),
                    child: Text(
                      error!,
                      key: ValueKey('auth-$fieldKey-error-text'),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: PetColors.danger,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.regular,
                        fontFamily: PetFonts.sans,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class AuthClearButton extends StatelessWidget {
  const AuthClearButton({
    required this.fieldKey,
    required this.label,
    required this.onTap,
    super.key,
  });

  final String fieldKey;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: IconButton(
        key: ValueKey('auth-$fieldKey-clear-button'),
        padding: EdgeInsets.zero,
        tooltip: label,
        onPressed: onTap,
        style: IconButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AuthCleanStyle.controlRadius),
          ),
        ),
        icon: const Icon(
          LucideIcons.x,
          size: PetIconSize.small,
          color: PetColors.textTertiary,
        ),
      ),
    );
  }
}

class AuthEyeButton extends StatelessWidget {
  const AuthEyeButton({
    required this.showing,
    required this.onTap,
    this.messages = const AuthMessageCatalog.chinese(),
    super.key,
  });

  final bool showing;
  final VoidCallback onTap;
  final AuthMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: IconButton(
        padding: EdgeInsets.zero,
        tooltip: showing
            ? messages.hidePasswordSemantic
            : messages.showPasswordSemantic,
        onPressed: onTap,
        style: IconButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AuthCleanStyle.controlRadius),
          ),
        ),
        icon: Icon(
          showing ? LucideIcons.eyeOff : LucideIcons.eye,
          size: 20,
          color: PetColors.textSecondary,
        ),
      ),
    );
  }
}

class AuthCodeButton extends StatelessWidget {
  const AuthCodeButton({
    required this.buttonKey,
    required this.label,
    required this.enabled,
    required this.onTap,
    this.width = 92,
    this.height = 46,
    super.key,
  });

  final String buttonKey;
  final String label;
  final bool enabled;
  final VoidCallback onTap;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: TextButton(
        key: ValueKey('auth-$buttonKey-code-button'),
        onPressed: enabled ? onTap : null,
        style: TextButton.styleFrom(
          minimumSize: Size(width, height),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          foregroundColor: PetColors.coral,
          disabledForegroundColor: PetColors.textTertiary,
          textStyle: const TextStyle(
            fontSize: AuthCleanStyle.codeActionSize,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.bold,
            fontFamily: PetFonts.sans,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AuthCleanStyle.controlRadius),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, maxLines: 1, softWrap: false),
        ),
      ),
    );
  }
}

class AuthTermsRow extends StatelessWidget {
  const AuthTermsRow({
    required this.value,
    required this.error,
    required this.onTap,
    required this.onOpenUserAgreement,
    required this.onOpenPrivacyPolicy,
    this.messages = const AuthMessageCatalog.chinese(),
    super.key,
  });

  final bool value;
  final String? error;
  final VoidCallback onTap;
  final VoidCallback onOpenUserAgreement;
  final VoidCallback onOpenPrivacyPolicy;
  final AuthMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final motionScope = AuthMotionScope.maybeOf(context);
    // 行高固定为 1.5 时，默认的 proportional leading 会把 MiSans 字形压向
    // 行盒下缘；改为 even 后，文字才真正与圆环共享同一条视觉中线。
    const textStyle = TextStyle(
      color: AuthCleanStyle.agreementText,
      fontSize: AuthCleanStyle.termsSize,
      height: PetTextHeight.body,
      leadingDistribution: TextLeadingDistribution.even,
      fontWeight: PetTextWeight.regular,
      fontFamily: PetFonts.miSans,
      letterSpacing: 0,
    );
    final linkStyle = textStyle.copyWith(color: AuthCleanStyle.agreementLink);
    final termsLineHeight =
        MediaQuery.textScalerOf(context).scale(AuthCleanStyle.termsSize) *
        PetTextHeight.body;
    final firstLineHeight = termsLineHeight > AuthCleanStyle.termsTouchTarget
        ? termsLineHeight
        : AuthCleanStyle.termsTouchTarget;
    final termsTextTop = (firstLineHeight - termsLineHeight) / 2;
    return AuthMotionScope.wrap(
      context,
      motionScope?.termsIndex,
      AuthErrorPulse(
        token: motionScope?.errorPulse ?? 0,
        enabled: error != null,
        horizontalShift: 4,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: SizedBox(
            width: double.infinity,
            child: Stack(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: AuthCleanStyle.termsIndicatorSize,
                      height: firstLineHeight,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _AuthTermsIndicator(checked: value),
                      ),
                    ),
                    const SizedBox(width: AuthCleanStyle.termsIndicatorGap),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(top: termsTextTop),
                        child: Text.rich(
                          TextSpan(
                            style: textStyle,
                            children: [
                              TextSpan(text: messages.termsAgreePrefix),
                              WidgetSpan(
                                alignment: PlaceholderAlignment.baseline,
                                baseline: TextBaseline.alphabetic,
                                child: GestureDetector(
                                  key: const ValueKey(
                                    'auth-user-agreement-link',
                                  ),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: onOpenUserAgreement,
                                  child: Text(
                                    messages.termsServiceAgreementLabel,
                                    style: linkStyle,
                                  ),
                                ),
                              ),
                              TextSpan(text: messages.termsConjunction),
                              WidgetSpan(
                                alignment: PlaceholderAlignment.baseline,
                                baseline: TextBaseline.alphabetic,
                                child: GestureDetector(
                                  key: const ValueKey(
                                    'auth-privacy-policy-link',
                                  ),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: onOpenPrivacyPolicy,
                                  child: Text(
                                    messages.termsPrivacyPolicyLabel,
                                    style: linkStyle,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          maxLines: 2,
                          softWrap: true,
                          overflow: TextOverflow.visible,
                        ),
                      ),
                    ),
                  ],
                ),
                // 圆环与文案在同一个 Row 中，共用首行的垂直中线（文案换行时仍
                // 对齐第一行）。至少 44×44dp 的热区只扩大点击范围，不参与视觉定位。
                Positioned(
                  left: 0,
                  top: 0,
                  width: AuthCleanStyle.termsTouchTarget,
                  height: firstLineHeight,
                  child: GestureDetector(
                    key: const ValueKey('auth-terms-toggle'),
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: onTap,
                    child: Semantics(
                      label: messages.termsAgreePrefix,
                      checked: value,
                      button: true,
                      onTap: onTap,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 协议句左侧的圆形勾选标记：未选中是细圆环，选中是品牌蓝实心圆 + 白色勾。
class _AuthTermsIndicator extends StatelessWidget {
  const _AuthTermsIndicator({required this.checked});

  final bool checked;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size.square(AuthCleanStyle.termsIndicatorSize),
      painter: _AuthTermsIndicatorPainter(checked: checked),
    );
  }
}

class _AuthTermsIndicatorPainter extends CustomPainter {
  const _AuthTermsIndicatorPainter({required this.checked});

  final bool checked;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;

    if (!checked) {
      const strokeWidth = AuthCleanStyle.termsIndicatorStrokeWidth;
      canvas.drawCircle(
        center,
        radius - strokeWidth / 2,
        Paint()
          ..color = AuthCleanStyle.termsIndicatorBorder
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth,
      );
      return;
    }

    canvas.drawCircle(center, radius, Paint()..color = PetColors.coral);
    final width = size.width;
    final checkPath = Path()
      ..moveTo(width * 0.26, width * 0.50)
      ..lineTo(width * 0.43, width * 0.67)
      ..lineTo(width * 0.70, width * 0.36);
    canvas.drawPath(
      checkPath,
      Paint()
        ..color = PetColors.onCoral
        ..style = PaintingStyle.stroke
        ..strokeWidth = AuthCleanStyle.termsIndicatorCheckStroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_AuthTermsIndicatorPainter oldDelegate) {
    return checked != oldDelegate.checked;
  }
}

class AuthTextAction extends StatelessWidget {
  const AuthTextAction({required this.label, required this.onTap, super.key});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 81,
        height: 44,
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: const TextStyle(
              color: PetColors.coralDeep,
              fontSize: AuthCleanStyle.linkSize,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
              fontFamily: PetFonts.sans,
            ),
          ),
        ),
      ),
    );
  }
}
