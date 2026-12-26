import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'comic_icon.dart';
import 'pet_flat_button.dart';
import 'pet_pressable.dart';

/// 主 Tab 右侧那枚「记数据」浮动按钮。
///
/// 用户口径 2026-11-25：仿华为运动健康右侧栏那枚竖排「＋记数据」——竖着的珊瑚
/// 胶囊，`＋` 在上、三个字竖排在下；点开是四项记录的选择弹层。
///
/// 视觉与全 App 主行动按钮同一套材质（[PetFlatButtonFace] 的 primary 档：珊瑚
/// 渐变 + 一层柔影），不另造色相；几何只用现有尺度 token（宽 = 触控最小尺寸
/// [PetSizes.touchTarget]，高 = 2 × [PetSizes.controlLarge]）。
///
/// 只负责外观与点击语义：显示 / 隐藏、位置与「点开后去哪」都由主 Tab 外壳决定。
class HealthRecordSideButton extends StatelessWidget {
  const HealthRecordSideButton({
    required this.label,
    required this.onTap,
    super.key,
  });

  /// 语义标签与可见文案（中文「记数据」/ 英文 `Log data`）。
  final String label;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 中文「记数据」按用户口径竖排（一行一个）；英文没有竖排习惯，保持短横排、
    // 在 44dp 宽里自然折成两行。
    final vertical = label.runes.length <= 3 && !label.contains(' ')
        ? label.split('').join('\n')
        : label;
    return PetPressable(
      onTap: onTap,
      borderRadius: PetRadius.round,
      semanticLabel: label,
      // 柔影画在面片之外，裁掉就没影了。
      clip: false,
      child: ExcludeSemantics(
        child: PetFlatButtonFace(
          height: _height,
          minWidth: PetSizes.touchTarget,
          radius: PetRadius.round,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: PetSpacing.s1 + 2,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const ComicIcon(
                LucideIcons.plus,
                size: 16,
                color: PetColors.onCoral,
              ),
              const SizedBox(height: 2),
              Text(
                vertical,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.onCoral,
                  fontSize: PetTextSize.caption,
                  height: 1.35,
                  fontWeight: PetTextWeight.heavy,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const double _height = PetSizes.controlLarge * 2;
}
