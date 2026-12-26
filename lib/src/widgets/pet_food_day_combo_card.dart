import 'package:flutter/material.dart';

import '../pet_food/pet_food_daily_plan.dart';
import '../pet_food/pet_food_messages.dart';
import '../theme/pet_tokens.dart';
import 'pet_food_combo_artwork.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

/// 「7日营养餐」页里**一天的搭配**（2026-10-22）。
///
/// 用户口径（逐字）：
///
/// * 「把7日营养餐里面的三个套餐改掉，就变为一个搭配的概念，不是套餐了，就是一天需要
///   什么食物搭配在一起」——早 / 中 / 晚三张套餐卡收成一张「一天的搭配」；
/// * 「删除为您推荐的套餐卡片右边的多少样那一行文案，然后卡片我要的是跟以前一样的左边
///   是套餐图片，右边是名称和介绍文案」——卡片版式回到改版前的套餐入口卡：
///   **左边套餐方图、右边「名称 + 介绍」**；卡面不再有「6 样 · 一天约 320g」统计行，
///   也不再摆一排食物小图与食物名清单（这些细节都进详情页）。
class PetFoodDayComboCard extends StatelessWidget {
  const PetFoodDayComboCard({
    required this.combo,
    required this.messages,
    required this.onTap,
    super.key,
  });

  final PetFoodDayCombo combo;
  final PetFoodMessageCatalog messages;
  final VoidCallback onTap;

  /// 左侧套餐图的边长（与改版前入口卡同一档）。
  static const double _artworkSize = 88;

  @override
  Widget build(BuildContext context) {
    final items = combo.items;
    final comboName = messages.dayComboName(combo.primaryNeed);
    final reason = messages.dayComboRecommendationFor(combo);

    return PetPressable(
      key: ValueKey('pet-food-day-combo-${combo.weekday}'),
      onTap: onTap,
      borderRadius: PetRadius.card,
      // 点击不缩放：整卡按下去会小幅缩小 / 下沉（默认 `subtle`），用户口径 2026-10-23
      // 「为您推荐下面的搭配卡片，点击不要变小呀」——这一张是大面积内容卡，点开是看搭配
      // 详情，卡面本身保持不动，点击与语义照旧。
      feedback: PetPressFeedback.none,
      // 读屏仍把「名称 + 全部食物 + 份量」读全：卡面删掉统计行只是视觉收敛，
      // 无障碍信息不改（AGENTS §54）。
      semanticLabel:
          '${messages.dayComboSemantic(comboName, items.map((item) => item.label).join('，'), items.length, combo.totalGrams)} ${messages.dayComboRecommendationTitle}：$reason',
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: PetSpacing.s4,
          vertical: PetSpacing.s2,
        ),
        decoration: BoxDecoration(
          color: PetColors.surface,
          borderRadius: BorderRadius.circular(PetRadius.card),
          border: Border.all(color: PetColors.surfaceBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                // 左边套餐图，右边名称 + 介绍（改版前的左图右文版式）。
                PetFoodComboPlanArtwork(
                  combo: combo,
                  // 2026-10-28：「能不能吃页面的…图片图标适配页面」——左侧方图同样
                  // 乘页面比例（基准 88），窄屏收、宽屏放。
                  size: _artworkSize * petFoodVisualScaleOf(context),
                ),
                const SizedBox(width: PetSpacing.s3),
                Expanded(
                  child: Column(
                    // 高度只取内容（配合 Row 默认交叉轴 center）：不然 Column 会撑满
                    // 88dp 的行高、文字从顶部排，读起来就是「标题与介绍没有居中」。
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        comboName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.body,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        messages.dayComboIntroFor(combo.primaryNeed),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.textSecondary,
                          fontSize: PetTextSize.label,
                          height: PetTextHeight.title,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: PetSpacing.s2),
            Container(
              key: const ValueKey('pet-food-combo-recommendation'),
              padding: const EdgeInsets.all(PetSpacing.s3),
              decoration: BoxDecoration(
                color: PetColors.surfaceMuted,
                borderRadius: BorderRadius.circular(PetRadius.sm),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    messages.dayComboRecommendationTitle,
                    style: const TextStyle(
                      color: PetColors.coralDeep,
                      fontSize: PetTextSize.caption,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                  const SizedBox(height: PetSpacing.s1),
                  Text(
                    reason,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.label,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
