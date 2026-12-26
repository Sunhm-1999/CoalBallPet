import 'dart:math' as math;

import 'pet_food_daily_plan.dart';
import 'pet_food_models.dart';

/// 营养种类与本周真实食物来源的对应关系，不计算营养含量或达标率。
enum PetFoodNutrient { protein, energy, fats, minerals, fiber, water, taurine }

final class PetFoodWeekNutrient {
  PetFoodWeekNutrient({
    required this.nutrient,
    required List<PetFoodPlanItem> sources,
    required this.sourceDays,
  }) : sources = List.unmodifiable(sources);

  final PetFoodNutrient nutrient;
  final List<PetFoodPlanItem> sources;

  /// 这类来源在几天的搭配中出现；不代表营养已足量。
  final int sourceDays;
}

List<PetFoodWeekNutrient> petFoodWeekNutrientsFor(
  PetFoodWeekPlan week, {
  required bool isCat,
}) => List.unmodifiable([
  for (final nutrient in PetFoodNutrient.values)
    if (nutrient != PetFoodNutrient.taurine || isCat)
      _sourcesFor(week, nutrient),
]);

/// 一项营养的**每周参考量**：数值 + 单位（`g` / `ml` / `kcal`）。
///
/// 只表达「这一周大约需要多少」，不计算「本周排期实际提供了多少」——后者需要每件
/// 食材的营养成分表，工程里没有这份数据，硬算会造出假精度。
final class PetFoodNutrientWeeklyAmount {
  const PetFoodNutrientWeeklyAmount({required this.value, required this.unit});

  final double value;
  final String unit;
}

/// 按参考体重估算这一周某项营养的参考总量。
///
/// 用户口径 2026-10-22：「需要在营养卡片里显示对应营养一周要多少 g」。
///
/// 口径：
/// * 蛋白质 / 脂肪 / 钙磷 / 纤维 / 牛磺酸 = [每公斤体重每日参考量] × 参考体重 × 7 天；
/// * 水分按 ml（1 ml ≈ 1 g）；
/// * 能量按维持期热量估：`70 × 体重kg^0.75 × 系数 × 7`（成犬 1.6、成猫 1.2）。
///
/// 这些数字是**喂养参考**，不是兽医处方：疾病、怀孕、幼年 / 老年、绝育与活动量都要
/// 按体况评分调整（与 `pet_food_portion.dart` 的份量口径一致）。
PetFoodNutrientWeeklyAmount petFoodWeeklyNutrientAmount(
  PetFoodNutrient nutrient, {
  required double weightKg,
  required bool isCat,
}) {
  if (nutrient == PetFoodNutrient.energy) {
    // RER（静息能量需求）= 70 × kg^0.75；维持期再乘活动系数。
    final resting = 70 * math.pow(weightKg, 0.75).toDouble();
    final factor = isCat ? 1.2 : 1.6;
    return PetFoodNutrientWeeklyAmount(
      value: resting * factor * 7,
      unit: 'kcal',
    );
  }
  return PetFoodNutrientWeeklyAmount(
    value: _dailyAmountPerKgOf(nutrient, isCat: isCat) * weightKg * 7,
    unit: nutrient == PetFoodNutrient.water ? 'ml' : 'g',
  );
}

/// 每公斤体重**每天**的营养参考量（成犬 / 成猫维持期）。
///
/// 数值由 AAFCO 成犬 / 成猫营养标准的干物质占比换算到「按体重」的常见经验值并取整：
/// 蛋白质 / 脂肪 / 亚油酸一类取维持期常用区间中值；`minerals` 是**钙 + 磷合计**；
/// `water` 是 ml；`energy` 不在这里算（走热量公式）。
double _dailyAmountPerKgOf(PetFoodNutrient nutrient, {required bool isCat}) =>
    switch (nutrient) {
      PetFoodNutrient.protein => isCat ? 5.0 : 4.0,
      PetFoodNutrient.fats => isCat ? 2.0 : 1.4,
      PetFoodNutrient.minerals => isCat ? 0.2 : 0.3,
      PetFoodNutrient.fiber => 0.4,
      PetFoodNutrient.water => 50,
      PetFoodNutrient.taurine => 0.02,
      PetFoodNutrient.energy => 0,
    };

PetFoodWeekNutrient _sourcesFor(
  PetFoodWeekPlan week,
  PetFoodNutrient nutrient,
) {
  final sources = <String, PetFoodPlanItem>{};
  var sourceDays = 0;
  for (final day in week.days) {
    var found = false;
    for (final item in day.combo.items) {
      if (!_isSource(item, nutrient)) continue;
      sources.putIfAbsent(
        item.productId ?? item.food?.id ?? item.label,
        () => item,
      );
      found = true;
    }
    if (found) sourceDays++;
  }
  return PetFoodWeekNutrient(
    nutrient: nutrient,
    sources: sources.values.toList(),
    sourceDays: sourceDays,
  );
}

bool _isSource(PetFoodPlanItem item, PetFoodNutrient nutrient) {
  final product = item.productId;
  final food = item.food?.id;
  // 商品里的 foodId 只是安全目录映射（例如主食罐 -> 米饭），不能拿它当配方。
  final complete = const {
    'main-can',
    'low-fat-can',
    'low-allergen-can',
  }.contains(product);
  final meat =
      item.food?.category == PetFoodCategory.meat ||
      item.food?.category == PetFoodCategory.seafood ||
      item.food?.category == PetFoodCategory.eggDairy ||
      product == 'freeze-dried-quail';
  return switch (nutrient) {
    PetFoodNutrient.protein => complete || meat,
    PetFoodNutrient.energy =>
      complete || (product == null && item.category == PetFoodCategory.grain),
    PetFoodNutrient.fats =>
      complete ||
          food == 'salmon' ||
          product == 'salmon-freeze-dried' ||
          product == 'fish-oil',
    PetFoodNutrient.minerals => complete,
    PetFoodNutrient.fiber =>
      item.role == PetFoodPlanItemRole.fiber &&
          (item.category == PetFoodCategory.vegetable ||
              item.category == PetFoodCategory.fruit ||
              item.category == PetFoodCategory.grain),
    PetFoodNutrient.water =>
      complete || const {'soup-can', 'chicken-paste'}.contains(product),
    PetFoodNutrient.taurine =>
      complete ||
          food == 'chicken-heart' ||
          product == 'chicken-heart-freeze-dried' ||
          product == 'taurine-paste',
  };
}
