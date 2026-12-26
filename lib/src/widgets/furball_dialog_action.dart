import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

/// 暖风家族对话框里的胶囊操作按钮（取消 / 确认 / 关闭 / 购买这类）。
///
/// 原来 `furball_confirm_dialog.dart` 的 `_FurballConfirmAction` 与
/// `furball_insufficient_dialog.dart` 的 `_DialogAction` 是**两份逐字相同**的实现；
/// 2026-09-30 自定义宠物形象对话框要用同一枚按钮，按 AGENTS §56 / §58 收敛到这一处。
///
/// 视觉按 2026-12 扁平口径：46dp 高、白底+发丝边次要态、珊瑚渐变主按钮、
/// [PetPressable] 按压反馈与 [PetType.compactButton] 字号。差异只有 [primary]
/// 与 [label]、[onTap]，结构共享。
class FurballDialogAction extends StatelessWidget {
  const FurballDialogAction({
    super.key,
    required this.label,
    required this.onTap,
    this.primary = false,
    this.loading = false,
  });

  /// 按钮文案（可见文案即无障碍语义）。
  final String label;
  final VoidCallback onTap;

  /// 主按钮：珊瑚渐变 + 白字；否则奶白底 + 次级文字色。
  final bool primary;

  /// **请求在途**：忽略点击，文案前压一颗小转圈。
  ///
  /// 用户口径 2026-10-20（专属形象详情档）：「重试按钮点击现在没有交互的感觉，
  /// 根本无法感知是否重试了」——只靠 [PetPressable] 的按压缩放，几百毫秒的请求
  /// 回来之后画面一点没变，用户会以为没点上。这里与全 App 其它在途按钮同一套
  /// 语言（转圈 + 文案，禁用点击），几何不变。
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final busy = loading;
    return PetPressable(
      onTap: busy ? null : onTap,
      enabled: !busy,
      semanticLabel: label,
      borderRadius: PetRadius.control,
      child: Container(
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: primary ? null : PetFlatButtons.secondaryFace,
          gradient: primary ? PetFlatButtons.primaryFace : null,
          borderRadius: BorderRadius.circular(PetRadius.control),
          border: primary
              ? null
              : Border.all(
                  color: PetFlatButtons.secondaryBorder,
                  width: PetFlatButtons.borderWidth,
                ),
        ),
        // 非在途时保持改造前那枚纯 Text（20 处既有调用零视觉变化）；
        // 在途时才换成带转圈的 rich text。
        child: busy
            ? Text.rich(
                TextSpan(
                  children: <InlineSpan>[
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: ExcludeSemantics(
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: primary
                                ? PetFlatButtons.primaryInk
                                : PetColors.coral,
                          ),
                        ),
                      ),
                    ),
                    const WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: SizedBox(width: PetSpacing.s2),
                    ),
                    TextSpan(text: label),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                textScaler: PetType.fixedTextScaler,
                style: TextStyle(
                  color: primary
                      ? PetFlatButtons.primaryInk
                      : PetFlatButtons.secondaryInk,
                  fontSize: PetTextSize.label,
                  height: PetTextHeight.fixed,
                  fontWeight: PetTextWeight.heavy,
                ),
              )
            : Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                style: TextStyle(
                  color: primary
                      ? PetFlatButtons.primaryInk
                      : PetFlatButtons.secondaryInk,
                  fontSize: PetTextSize.label,
                  height: PetTextHeight.fixed,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
      ),
    );
  }
}
