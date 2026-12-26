import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../pet_food/pet_food_daily_plan.dart';
import '../pet_food/pet_food_shop_catalog.dart';
import '../theme/pet_tokens.dart';
import 'pet_food_safety_widgets.dart';

/// 「能不能吃 / 营养搭配」这一族页面里**图片 / 图标**的视觉比例。
///
/// 用户口径 2026-10-28（逐字）：「能不能吃页面的，除了返回按钮，其他图片图标也适配一下
/// 页面」——以 375dp 为设计基准，`屏宽 / 375` 夹在 **0.92 ~ 1.15**：窄屏（320）收一档，
/// 宽屏（430+）放大一档。返回键走全 App 统一的 44dp 触控，不在这套里。
double petFoodVisualScaleOf(BuildContext context) =>
    (MediaQuery.sizeOf(context).width / 375).clamp(0.92, 1.15);

/// 一天搭配的**套餐方图**：按当天主需求取套餐产品图（`assets/pet_food/meal_plans/combo/`）。
///
/// 用户口径 2026-10-22：「卡片我要的是跟以前一样的左边是套餐图片，右边是名称和介绍文案」
/// ——列表卡左图回到改版前的套餐产品图。
///
/// 2026-10-23：16 套搭配各自有了专属产品图（用户提供），不再按「需求档 × 早/中/晚」
/// 取午餐那张，也不再让猫的「控体重 / 低敏护肤」借狗那两张——直接按
/// [PetFoodDayCombo.primaryNeed] 取一张。
String petFoodComboPlanAsset(PetFoodDayCombo combo) =>
    PetAssets.petFoodMealPlanComboEntry(combo.primaryNeed);

/// 一天搭配的**套餐方图**（列表卡左侧那一枚）：实拍图铺满 + 描边，缺图时回落分类图标。
///
/// 与 [PetFoodComboThumb]（单件食物方图）不是同一种图：这一枚表达「这一天推荐的是哪套
/// 搭配」，尺寸也更大（88dp）；单件食物的方图只出现在详情页的逐件清单里。
class PetFoodComboPlanArtwork extends StatelessWidget {
  const PetFoodComboPlanArtwork({
    required this.combo,
    required this.size,
    super.key,
  });

  final PetFoodDayCombo combo;

  /// 方图边长。
  final double size;

  @override
  Widget build(BuildContext context) {
    Widget fallback() {
      final item = combo.items.isEmpty ? null : combo.items.first;
      return Center(
        child: Icon(
          item == null
              ? LucideIcons.utensils
              : petFoodCategoryIcon(item.category),
          size: size * 0.42,
          color: PetColors.coralDeep,
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: PetColors.surfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.control),
      ),
      // 描边画在子节点之上：实拍图铺满时，底下那层 `decoration.border` 会被图盖住。
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(PetRadius.control),
        border: Border.all(color: PetColors.surfaceBorder),
      ),
      child: Image.asset(
        petFoodComboPlanAsset(combo),
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        errorBuilder: (context, error, stackTrace) => fallback(),
      ),
    );
  }
}

/// 一天搭配里的一件食物的**实拍图**：商品图优先 → 食材实拍图 → `null`（调用方兜底图标）。
///
/// 用户口径 2026-10-22：「套餐详情页……商品图/套餐里的东西要显示图片」。改成「一天搭配」
/// 后取图口径不变：主食罐 / 汤罐 / 猫条这类虽然有对应食材，但食材图明显对不上（罐头显示成
/// 米饭 / 生肉），所以有专属商品图的一律优先。
String? petFoodPlanItemAsset(PetFoodPlanItem item) {
  final productId = item.productId;
  if (productId != null && petFoodProductImageIds.contains(productId)) {
    return PetAssets.petFoodProductImage(productId);
  }
  final foodId = item.food?.id;
  if (foodId == null || foodId.isEmpty) return null;
  return PetAssets.petFoodImage(foodId);
}

/// 一天搭配里的一枚**食物方图**：实拍图铺满 + 描边，没有图时回落分类图标。
///
/// 只用于详情页（顶部拼图与逐件清单）：同一种食物在这两处的图形语言一致。
/// 列表卡 2026-10-22 起改回套餐产品图（见 [PetFoodComboPlanArtwork]），不再用这一枚。
class PetFoodComboThumb extends StatelessWidget {
  const PetFoodComboThumb({
    required this.item,
    required this.size,
    this.radius = PetRadius.control,
    super.key,
  });

  final PetFoodPlanItem item;

  /// 方图边长。
  final double size;

  final double radius;

  @override
  Widget build(BuildContext context) {
    final asset = petFoodPlanItemAsset(item);
    Widget fallback() => Center(
      child: Icon(
        petFoodCategoryIcon(item.category),
        size: size * 0.42,
        color: PetColors.coralDeep,
      ),
    );

    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: PetColors.surfaceMuted,
        borderRadius: BorderRadius.circular(radius),
      ),
      // 描边画在子节点之上：实拍图铺满时，底下那层 `decoration.border` 会被图盖住。
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: PetColors.surfaceBorder),
      ),
      child: asset == null
          ? fallback()
          : Image.asset(
              asset,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              // 2026-10-27 用户口径：「为您推荐下面的套餐，点击进入，左下角还是再闪」——
              // 缩略图底色是 `surfaceMuted`，第一次解码前只看到那块灰底。这里让图解码
              // 完成后 120ms 淡入（同步命中缓存时不加动画），配合入口处的整组预解码，
              // 进详情页不会再看到「灰块 → 实拍图」的突跳。
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                if (wasSynchronouslyLoaded) return child;
                return AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 120),
                  curve: Curves.easeOut,
                  child: child,
                );
              },
              errorBuilder: (context, error, stackTrace) => fallback(),
            ),
    );
  }
}
