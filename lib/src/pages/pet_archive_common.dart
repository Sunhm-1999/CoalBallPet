import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import '../widgets/comic_icon.dart';
import '../widgets/pet_pressable.dart';

import '../theme/pet_typography.dart';

/// 宠物提醒弹层（日历 / 详情行 / 空态）共用的原子组件。
///
/// 日历行、当天的安排行与空态在这几处反复出现，所以集中在这里写一份
/// （AGENTS §56/§58）。
///
/// 为什么不复用 `OrderDetailSectionFrame`：这张卡的底色与描边写死在订单家族的
/// 十六进制色上（`0xFFFFFFFF` / `0xFFE5E7EB`），提醒卡跟随「陪他成长」的
/// 卡片家族（`PetColors.surface` / `surfaceBorder` / `PetRadius.card`）；
/// 按 AGENTS §51「不得硬编码颜色」与 §59「样式差异用 token 表达」，
/// 这里用 token 重写骨架。

/// 行内的浅色胶囊（提示、状态、依据）。
class PetArchiveChip extends StatelessWidget {
  const PetArchiveChip({
    required this.label,
    this.icon,
    this.background,
    this.foreground,
    super.key,
  });

  final String label;
  final IconData? icon;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final iconData = icon;
    final color = foreground ?? PetColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s2,
        vertical: PetSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: background ?? PetColors.surfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.round),
      ),
      // 文字可收缩：放窄列（如标题右侧）时按需省略，而不是把整行撑破
      // （AGENTS §28：不写死宽度，窄屏不溢出）。
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (iconData != null) ...[
            ComicIcon(iconData, size: PetSpacing.s3, color: color),
            const SizedBox(width: PetSpacing.s1),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: TextStyle(
                color: color,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 主/次操作胶囊。
class PetArchiveActionPill extends StatelessWidget {
  const PetArchiveActionPill({
    required this.label,
    required this.onTap,
    this.primary = false,
    this.icon,
    this.pillKey,
    super.key,
  });

  final String label;

  /// 为 null 时按禁用态渲染（不可点、无按压反馈）。
  final VoidCallback? onTap;
  final bool primary;
  final IconData? icon;
  final Key? pillKey;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final background = primary
        ? (enabled ? PetColors.coral : PetColors.surfaceMuted)
        : PetColors.surfaceMuted;
    final foreground = primary
        ? (enabled ? PetColors.surface : PetColors.textTertiary)
        : (enabled ? PetColors.textSecondary : PetColors.textTertiary);
    final iconData = icon;
    return PetPressable(
      key: pillKey,
      borderRadius: PetRadius.round,
      semanticLabel: label,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: PetSizes.touchTarget * 0.72,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: PetSpacing.s4,
          vertical: PetSpacing.s2,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(PetRadius.round),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (iconData != null) ...[
              ComicIcon(iconData, size: PetSpacing.s4, color: foreground),
              const SizedBox(width: PetSpacing.s1),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                style: TextStyle(
                  color: foreground,
                  fontSize: PetTextSize.label,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 空态行：一句话说明，不出现「0 / -- / 未知」这类硬凑字眼。
class PetArchiveEmptyLine extends StatelessWidget {
  const PetArchiveEmptyLine({required this.text, this.icon, super.key});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final iconData = icon;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (iconData != null) ...[
          ComicIcon(
            iconData,
            size: PetSpacing.s4,
            color: PetColors.textTertiary,
          ),
          const SizedBox(width: PetSpacing.s2),
        ],
        Expanded(
          child: Text(
            text,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ),
      ],
    );
  }
}
