import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'comic_icon.dart';

import '../theme/pet_typography.dart';

/// 新手指南入口页的**分组小标签**（一行 12dp 小字）。
///
/// 它不是标题：入口页真正的标题是宠物卡下面那行「<品种> · 新手必做」，这枚只负责
/// 把一组内容圈出来。所以这里**既不套底、也不加竖条**——上一版每个分块都用
/// 「竖条 + 粗体」自成一行，和上面的模块标题同构，页面上像并排出现了三个同级标题
/// （用户口径 2026-10-20：「排版、ui 很奇怪」）。降成一枚小字后，层级只剩
/// 「范围标题 → 小标签 → 内容」三层。
///
/// 2026-10-20 现状：入口页四章上方那枚标签改用与「新手必做」同字号的
/// `_guideFunctionLabelStyle`（18dp），本组件与下面的 [PetGuideChip] 暂时都没有
/// 调用方，保留待复用。
class PetGuideGroupLabel extends StatelessWidget {
  const PetGuideGroupLabel({required this.label, super.key});

  /// 标签文字（已由调用方从文案目录取好）。
  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textScaler: PetType.fixedTextScaler,
      style: const TextStyle(
        color: PetColors.coralDeep,
        fontSize: PetTextSize.caption,
        height: PetTextHeight.single,
        fontWeight: PetTextWeight.heavy,
        letterSpacing: 0.6,
      ),
    );
  }
}

/// 新手指南的**浅底小胶囊**：一行小字（可带一枚前置图标）。
///
/// 为什么抽出来（AGENTS §57/§58：同一结构出现第二处就收敛成组件）：它原本是
/// `pet_guide_card.dart` 里私有的「适用范围角标」，2026-10-19 入口页的
/// 「N 条要点」也要用同一种胶囊——两处若各写一份，圆角、内距、字号迟早会漂。
///
/// 几何与配色全部走 [PetGuideStyle] / [PetColors] 的现成 token：
/// * 底 [PetGuideStyle.scopeChipSurface] 比卡面深一档的暖白，压在白卡上仍分得清；
/// * 文字**不取品牌珊瑚 / 三级灰**（在角标底上分别只有 2.70:1 / 2.90:1，11dp 小字
///   达不到 AA），默认用二级灰 [PetColors.textSecondary]，需要强调时由调用方传
///   [PetColors.guideCoralInk]。
///
/// 小字走 [PetType.fixedTextScaler]（与全 App 的小标签同档），单行省略——它只是
/// 辅助标记，不允许被系统字号撑成两行挤掉正文。
class PetGuideChip extends StatelessWidget {
  const PetGuideChip({
    required this.label,
    this.icon,
    this.iconColor,
    this.foreground = PetColors.textSecondary,
    super.key,
  });

  /// 胶囊里的字（已由调用方从文案目录取好）。
  final String label;

  /// 可选的左侧小图标（红牌卡的「就医」标记用它）。
  final IconData? icon;

  /// 小图标的颜色；不传时与文字同色。
  final Color? iconColor;

  /// 文字与图标的颜色。
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: PetGuideStyle.scopeChipHeight,
      padding: PetGuideStyle.scopeChipPadding,
      decoration: BoxDecoration(
        color: PetGuideStyle.scopeChipSurface,
        borderRadius: BorderRadius.circular(PetGuideStyle.scopeChipRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon case final icon?) ...[
            ComicIcon(
              icon,
              size: PetType.micro,
              color: iconColor ?? foreground,
            ),
            const SizedBox(width: PetSpacing.s1),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: TextStyle(
              color: foreground,
              fontSize: PetTextSize.micro - 1,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.bold,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}
