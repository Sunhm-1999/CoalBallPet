/// 7 日营养搭配的**份量参考**：按品种成犬 / 成猫的参考体重估算克数。
///
/// 为什么用品种参考体重：搭配本身是**按品种**给的，账号宠物档案里没填体重
/// （`HomePet.weightKg == null`）或受众是品种档时，只能拿品种成年参考体重做基准；
/// 填过体重的账号宠物由调用方直接传真实体重（`petFoodWeekPlansFor` 的 `weightKg`）。
/// 实际喂量仍要按体况评分（BCS）与活动量调整，页面/弹层会写清这一点。
///
/// 这些数值是**喂养参考**，不是兽医处方：疾病、怀孕、幼年 / 老年、处方粮请按兽医
/// 方案。数值取品种成年体重区间的中位数附近，四舍五入到 1kg。
library;

import '../data/pet_breed_catalog.dart';
import '../home/home_models.dart';
import '../pet_guide/pet_guide_breed_content.dart';
import '../pet_guide/pet_guide_breed_profile.dart';
import '../pet_guide/pet_guide_models.dart';

/// 品种成年参考体重（kg）：键与搭配池的品种名同口径（`petFoodBreedNeedIds`）。
///
/// 同一品种的中文别名（藏獒 / 藏獒犬、柯基 / 柯基犬）各留一条；毛色 / 年龄后缀在
/// 查询时由 [petBreedCanonicalName] 归一后再取。
const Map<String, double> petFoodBreedAdultWeightKg = <String, double>{
  // —————————————————— 犬 ——————————————————
  '哈士奇': 22,
  '阿拉斯加雪橇犬': 38,
  '萨摩耶': 24,
  '金毛巡回犬': 30,
  '拉布拉多寻回犬': 30,
  '德国牧羊犬': 32,
  '罗威纳犬': 45,
  '杜宾犬': 35,
  '马犬': 28,
  '昆明犬': 25,
  '中华田园犬': 18,
  '高加索犬': 55,
  '藏獒犬': 55,
  '藏獒': 55,
  '松狮犬': 25,
  '法国斗牛犬': 11,
  '巴哥犬': 8,
  '西施犬': 6,
  '北京犬': 5,
  '柯基': 12,
  '柯基犬': 12,
  '腊肠犬': 9,
  '边境牧羊犬': 18,
  '喜乐蒂牧羊犬': 9,
  '泰迪犬': 5,
  '巨型贵宾': 25,
  '比熊犬': 5,
  '博美犬': 3,
  '银狐犬': 8,
  '雪纳瑞犬': 8,
  '马尔济斯犬': 3,
  '吉娃娃': 2,
  '蝴蝶犬': 4,
  '西高地白梗': 7,
  '比格犬': 12,
  '大麦町犬': 25,
  '伯恩山犬': 40,
  '圣伯纳犬': 60,
  '古代英国牧羊犬': 35,
  '牛头梗': 25,
  '美国恶霸犬': 30,
  '比特犬': 25,
  '中亚牧羊犬': 50,
  '中国细犬': 22,
  '沙皮犬': 22,
  '柴犬': 10,
  // —————————————————— 猫 ——————————————————
  '英国短毛猫': 5.5,
  '美国短毛猫': 5,
  '缅因猫': 8,
  '布偶猫': 6.5,
  '波斯猫': 4,
  '加菲猫': 4,
  '金吉拉猫': 4,
  '暹罗猫': 4,
  '孟加拉豹猫': 5,
  '无毛猫': 3.5,
  '曼基康猫': 4,
  '阿比西尼亚猫': 4,
  '德文猫': 3.5,
  '狸花猫': 4.5,
  '橘猫': 5,
  '奶牛猫': 4.5,
  '玳瑁猫': 4.5,
  '黑猫': 4.5,
  '白猫': 4.5,
  '简州猫': 4.5,
  '山东狮子猫': 5,
  '中华田园猫': 4,
  '起司猫': 4.5,
};

/// 品种未收录时，按类型档取参考体重（与搭配池的特征档同口径）。
const Map<PetGuideBreedTrait, double> _traitWeightKg =
    <PetGuideBreedTrait, double>{
      PetGuideBreedTrait.dogSmall: 6,
      PetGuideBreedTrait.dogLarge: 30,
      PetGuideBreedTrait.dogSled: 24,
      PetGuideBreedTrait.dogFlatFace: 10,
      PetGuideBreedTrait.dogShortLeg: 12,
      PetGuideBreedTrait.dogLongCoat: 24,
      PetGuideBreedTrait.catLarge: 7,
      PetGuideBreedTrait.catChubby: 6,
      PetGuideBreedTrait.catLongCoat: 4.5,
      PetGuideBreedTrait.catFlatFace: 4,
    };

/// 一只宠物用于份量估算的**参考体重（kg）**。
///
/// 优先取品种表；自由填写 / 未收录的品种按类型档；都没有时用物种默认（犬 15kg /
/// 猫 4.5kg）。账号宠物档案里填过体重（`HomePet.weightKg`）时，调用方
/// （`petFoodWeekPlansFor` 的 `weightKg`）会直接用真实体重，这里只在未填写时兜底。
double petFoodReferenceWeightKg({
  String? breed,
  required HomePetSpecies species,
}) {
  final isCat = species == HomePetSpecies.cat;
  final canonical = petBreedCanonicalName(breed?.trim() ?? '');
  final key = canonical.split('-').first.trim();
  final exact = petFoodBreedAdultWeightKg[key];
  if (exact != null) return exact;

  final profile = petGuideBreedProfileFor(
    breed: breed,
    species: isCat ? PetGuideSpecies.cat : PetGuideSpecies.dog,
  );
  for (final trait in profile.traits) {
    final weight = _traitWeightKg[trait];
    if (weight != null) return weight;
  }
  return isCat ? 4.5 : 15;
}
