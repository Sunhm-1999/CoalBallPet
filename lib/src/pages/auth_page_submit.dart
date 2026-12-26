import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'auth_page_motion.dart';

/// 登录表单的提交按钮。
///
/// 2026-12-24 去卡通化：不再使用 3D 底座、渐变面与爪印，改为与 v2 登录一致的
/// 纯色、无阴影、等高主按钮。状态与 key 全部保留，加载 / 成功分别有自己的语义。
class AuthSubmitButton extends StatelessWidget {
  const AuthSubmitButton({
    required this.label,
    required this.enabled,
    required this.onTap,
    this.top = 5,
    this.displayLabel,
    super.key,
  });

  /// 按钮的稳定标识 token（中文原文，用于 `ValueKey('auth-$label-submit')` 与
  /// 加载 / 成功态判定）；展示文案走 [displayLabel]。
  final String label;
  final String? displayLabel;
  final bool enabled;
  final VoidCallback onTap;
  final double top;

  @override
  Widget build(BuildContext context) {
    final effectiveIndex = AuthMotionScope.maybeOf(context)?.submitIndex;
    final loading = label == '正在登录…';
    final success = label == '登录成功';
    const loadingSpinnerKey = ValueKey('auth-login-loading-spinner');
    const successCheckKey = ValueKey('auth-login-success-check');

    final Widget content;
    if (loading) {
      content = const SizedBox.square(
        key: loadingSpinnerKey,
        dimension: 19,
        child: CircularProgressIndicator(
          strokeWidth: 2.2,
          color: PetColors.onCoral,
        ),
      );
    } else if (success) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            LucideIcons.circleCheck,
            key: successCheckKey,
            size: 20,
            color: PetColors.onCoral,
          ),
          const SizedBox(width: 7),
          Text(displayLabel ?? label),
        ],
      );
    } else {
      content = Text(displayLabel ?? label);
    }

    return AuthMotionScope.wrap(
      context,
      effectiveIndex,
      Padding(
        padding: EdgeInsets.only(top: top),
        child: Opacity(
          opacity: enabled || loading || success ? 1 : 0.48,
          child: SizedBox(
            key: ValueKey('auth-$label-submit'),
            width: double.infinity,
            height: AuthCleanStyle.actionHeight,
            child: FilledButton(
              onPressed: enabled ? onTap : null,
              style: FilledButton.styleFrom(
                backgroundColor: success ? PetColors.success : PetColors.coral,
                foregroundColor: PetColors.onCoral,
                disabledBackgroundColor: PetColors.coral,
                disabledForegroundColor: PetColors.onCoral,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                minimumSize: const Size.fromHeight(AuthCleanStyle.actionHeight),
                textStyle: const TextStyle(
                  fontSize: AuthCleanStyle.actionLabelSize,
                  height: PetTextHeight.single,
                  fontWeight: PetTextWeight.bold,
                  fontFamily: PetFonts.sans,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    AuthCleanStyle.actionRadius,
                  ),
                ),
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
