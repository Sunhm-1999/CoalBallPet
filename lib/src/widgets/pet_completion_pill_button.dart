import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../theme/pet_profile_completion_tokens.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'pet_pressable.dart';

enum PetCompletionPillTone {
  /// 品牌蓝底白字主行动（「好的」），与全 App 主按钮同色。
  primary,

  /// 白底描边次行动（「从相册选择」「拍一张照」）。
  outlined,
}

/// 「继续完善」头像步骤与证件领取页共用的胶囊按钮。
///
/// 几何与色彩全部来自 [PetProfileCompletionVisuals]；按压反馈、禁用与加载态
/// 在这里统一处理，调用方只给文案、图标与回调。
class PetCompletionPillButton extends StatelessWidget {
  const PetCompletionPillButton({
    required this.label,
    required this.onTap,
    this.tone = PetCompletionPillTone.primary,
    this.icon,
    this.loading = false,
    this.loadingLabel,
    this.semanticLabel,
    super.key,
  });

  final String label;

  /// 为空 = 禁用；[loading] 为真时也会忽略点击。
  final VoidCallback? onTap;

  final PetCompletionPillTone tone;

  /// 文案左侧的可选装饰图标。
  final Widget? icon;

  final bool loading;
  final String? loadingLabel;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final outlined = tone == PetCompletionPillTone.outlined;
    final enabled = onTap != null && !loading;
    final dimmed = onTap == null && !loading;
    final foreground = outlined
        ? PetProfileCompletionVisuals.outlinedButtonInk
        : PetProfileCompletionVisuals.primaryButtonInk;

    final Widget content;
    if (loading) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          SizedBox.square(
            dimension: PetProfileCompletionVisuals.buttonLoadingSize,
            child: CircularProgressIndicator(
              strokeWidth: PetProfileCompletionVisuals.buttonLoadingStroke,
              color: foreground,
            ),
          ),
          if (loadingLabel != null && loadingLabel!.trim().isNotEmpty) ...[
            const SizedBox(width: PetSpacing.s2),
            Flexible(
              child: Text(
                loadingLabel!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                style: PetTypography.bodyLarge.copyWith(
                  color: foreground,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ],
        ],
      );
    } else {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          if (icon != null) ...[
            SizedBox.square(
              dimension: PetProfileCompletionVisuals.buttonIconSize,
              child: icon,
            ),
            const SizedBox(width: PetSpacing.s2),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: PetTypography.bodyLarge.copyWith(
                color: foreground,
                fontWeight: outlined
                    ? PetTextWeight.medium
                    : PetTextWeight.heavy,
              ),
            ),
          ),
        ],
      );
    }

    final face = Opacity(
      opacity: dimmed ? PetProfileCompletionVisuals.buttonDisabledOpacity : 1,
      child: Container(
        height: PetProfileCompletionVisuals.buttonHeight,
        padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s5),
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: outlined
              ? PetProfileCompletionVisuals.outlinedButtonSurface
              : PetProfileCompletionVisuals.primaryButtonSurface,
          shape: MiuixSquircleBorder(
            cornerRadius: PetRadius.round,
            side: outlined
                ? const BorderSide(
                    color: PetProfileCompletionVisuals.outlinedButtonBorder,
                    width: PetProfileCompletionVisuals.buttonBorderWidth,
                  )
                : BorderSide.none,
          ),
        ),
        child: content,
      ),
    );

    return PetPressable(
      onTap: enabled ? onTap : null,
      enabled: enabled,
      borderRadius: PetRadius.round,
      semanticLabel: semanticLabel ?? label,
      feedback: outlined
          ? PetPressFeedback.subtle
          : PetPressFeedback.pressBounce,
      clip: false,
      child: face,
    );
  }
}
