/// 「营养搭配」的**一天搭配**排期（2026-10-22 第十二版：只有一天，没有早 / 中 / 晚）。
///
/// 用户口径（逐字）：「反正现在没有套餐了，就是一天的搭配，每个搭配根据品种来制定一天
/// 所需要的东西」。
///
/// 这一层产出**一周 7 天 × 每天一份搭配**：
/// * 搭配内容来自 [petFoodDayComboPool]（16 个需求档，每档一套一天的食物）；
/// * 品种决定一周先挑哪 4 个需求档：品种登记的主 / 次 / 补位 + 物种特护档
///   （狗 = 温和护关节；猫 = 泌尿，周中穿插肠胃）；
/// * 品种没被登记（自由填写 / 目录之外的通用档）时，按品种特征档挑需求
///   （短鼻 / 短腿 / 长毛 / 大型 / 小型，猫的折耳 / 扁脸 / 长毛 / 易胖）；
/// * 食物仍按 `petFoodSafetyCatalog` 的结论过滤（只留对这个物种「能吃」的），
///   不另造安全口径。
library;

import '../home/home_models.dart';
import '../pet_guide/pet_guide_breed_content.dart';
import '../pet_guide/pet_guide_breed_profile.dart';
import '../pet_guide/pet_guide_models.dart';
import 'pet_food_breed_plan_catalog.dart';
import 'pet_food_models.dart';
import 'pet_food_portion.dart';
import 'pet_food_shop_catalog.dart';

/// 一天搭配里的一件食物在「份量」里的角色：主食 / 蛋白 / 蔬果纤维 / 营养补充。
enum PetFoodPlanItemRole { base, protein, fiber, supplement }

/// 一天搭配里的一件：**宠物店商品或知识库食材**（鸡肉冻干、主食罐、南瓜、鸡胸肉…）。
///
/// 用户口径 2026-10-21：「推荐里面起码要有一个线下宠物店买的东西」——商品来自
/// `pet_food_shop_catalog.dart`，食材来自「能不能吃」知识库；[food] 是这一件对应的
/// 食材条目（营养膏这类宠物店成品为空），用于按物种过滤与详情页兜底。
final class PetFoodPlanItem {
  const PetFoodPlanItem({
    required this.label,
    required this.category,
    this.food,
    this.role = PetFoodPlanItemRole.protein,
    this.grams = 0,
    this.productId,
  });

  /// 展示名（商品名「鸡肉冻干」或食材名「南瓜」）。
  final String label;

  /// 分类（详情页 / 列表卡的小图按它取）。
  final PetFoodCategory category;

  /// 对应「能不能吃」知识库里的食材；`null` = 宠物店成品，不参与食材过滤。
  final PetFoodItem? food;

  /// 份量角色：决定这件东西在一天总量里分到多少克。
  final PetFoodPlanItemRole role;

  /// **一天**的参考克数（按品种成犬 / 成猫参考体重估算）。
  final int grams;

  /// 宠物店商品 id（`joint-paste` / `main-can`…）；来自知识库生鲜食材时为 `null`。
  ///
  /// 「营养说明」页的「图标 + 名称」条目按它取图标（见 `petFoodShopProductIcon`），
  /// 不靠展示名反查——商品改名时图标不会跟着丢。
  final String? productId;

  PetFoodPlanItem copyWith({int? grams, PetFoodPlanItemRole? role}) {
    return PetFoodPlanItem(
      label: label,
      category: category,
      food: food,
      role: role ?? this.role,
      grams: grams ?? this.grams,
      productId: productId,
    );
  }
}

/// 一天的**食物搭配**：页面与详情页唯一读的对象。
///
/// 用户口径 2026-10-22：「变为一个搭配的概念，不是套餐了，就是一天需要什么食物搭配
/// 在一起」——一套搭配就是一天要吃的全部食物，不再拆成早 / 中 / 晚。
final class PetFoodDayCombo {
  PetFoodDayCombo({
    required this.weekday,
    required this.primaryNeed,
    required List<PetFoodPlanItem> items,
    required this.referenceWeightKg,
    required this.isCat,
    this.weightFromPet = false,
  }) : items = List.unmodifiable(items);

  /// 1 = 周一 … 7 = 周日。
  final int weekday;

  /// 这一天的主导需求档（`dog-joint` / `cat-urinary`…）：搭配名按它取
  /// （「关节养护餐」「泌尿养护餐」），统一「XX 餐」格式。
  final String primaryNeed;

  /// 一天要吃的全部食物（按模板顺序：主食 → 蛋白 → 蔬果纤维 → 营养补充）。
  final List<PetFoodPlanItem> items;

  /// 份量所依据的体重（kg）：宠物档案填过体重就是**真实体重**，否则是品种成年参考体重
  /// （见 `petFoodWeekPlansFor` 的 `weightKg`）。
  final double referenceWeightKg;

  /// [referenceWeightKg] 是不是宠物档案里的**真实体重**（`false` = 品种参考体重兜底）。
  ///
  /// ⚠ 2026-10-23 用户口径：详情页与营养说明页**不再显示**「按体重 X kg 估算 / 按品种
  /// 参考体重 X kg 估算」这句文案（克数照旧按这个体重算）。字段保留：份量计算的分支仍要
  /// 知道用的是真实体重还是品种兜底。
  final bool weightFromPet;

  /// 参考体重是猫（文案用「成猫」）还是犬。
  final bool isCat;

  bool get isEmpty => items.isEmpty;

  /// 一天的总克数（逐件一天份量之和；只用于展示/说明，不做营养计算）。
  int get totalGrams => items.fold<int>(0, (sum, item) => sum + item.grams);

  /// 按角色取出这一天的食物（详情页分组用）。
  List<PetFoodPlanItem> itemsOfRole(PetFoodPlanItemRole role) =>
      <PetFoodPlanItem>[
        for (final item in items)
          if (item.role == role) item,
      ];
}

/// 某一天的搭配：周几 + 需求档 + 食物清单。
final class PetFoodDayPlan {
  const PetFoodDayPlan({
    required this.weekday,
    required this.need,
    required this.combo,
  });

  /// 1 = 周一 … 7 = 周日。
  final int weekday;

  /// 这一天用的是哪个需求档的搭配（`dog-joint` / `cat-urinary`…）。
  ///
  /// 供「营养说明」页按这一周实际用到的需求做计数，不再写通用套话。
  final String need;

  /// 这一天的一份食物搭配。
  final PetFoodDayCombo combo;
}

/// 一周的 7 日排期。
final class PetFoodWeekPlan {
  const PetFoodWeekPlan({
    required this.days,
    required this.proteinSourceCount,
    required this.proteinSources,
  });

  /// 周一..周日（长度 7）。
  final List<PetFoodDayPlan> days;

  /// 一周里出现过的蛋白来源数（鸡 / 鱼 / 牛 / 鸭 / 蛋 / 贝）。
  final int proteinSourceCount;

  /// 一周里出现过的蛋白来源 key（`chicken` / `fish` / `beef` / `duck` /
  /// `egg` / `shellfish`），已排序，供弹层逐项列名。
  final List<String> proteinSources;

  PetFoodDayPlan dayOf(int weekday) {
    if (weekday < 1) return days.first;
    if (weekday > 7) return days.last;
    return days[weekday - 1];
  }
}

/// 一周 7 天各用哪个需求档（0 = 主需求、1 = 次需求、2 = 补位、3 = 特护）。
///
/// 主需求 2 天、次需求 2 天、补位 2 天、特护 1 天：一周里搭配会轮换，但不会天天一个样。
const List<int> _weekNeedPattern = <int>[0, 1, 2, 3, 1, 0, 2];

/// 品种特征档 → 需求档：品种没被 `petFoodBreedNeedIds` 收录时按特征挑。
const Map<PetGuideBreedTrait, String> _traitNeedIds =
    <PetGuideBreedTrait, String>{
      PetGuideBreedTrait.dogFlatFace: 'dog-soft',
      PetGuideBreedTrait.dogShortLeg: 'dog-weight',
      PetGuideBreedTrait.dogLarge: 'dog-joint',
      PetGuideBreedTrait.dogSled: 'dog-active',
      PetGuideBreedTrait.dogLongCoat: 'dog-coat',
      PetGuideBreedTrait.dogSmall: 'dog-small',
      PetGuideBreedTrait.catFoldEar: 'cat-weight',
      PetGuideBreedTrait.catFlatFace: 'cat-hairball',
      PetGuideBreedTrait.catLarge: 'cat-heart',
      PetGuideBreedTrait.catLongCoat: 'cat-hairball',
      PetGuideBreedTrait.catChubby: 'cat-weight',
    };

String? _traitNeed(Iterable<PetGuideBreedTrait> traits, {required bool isCat}) {
  for (final trait in traits) {
    final need = _traitNeedIds[trait];
    if (need == null) continue;
    if (need.startsWith(isCat ? 'cat-' : 'dog-')) return need;
  }
  return null;
}

/// 这一周用哪 4 个需求档：主 / 次 / 补位 / 特护。
///
/// 前三个优先取品种登记的映射；品种没登记就用品种特征档，再退到物种通用档。
/// 四个档必须互不相同，否则一周里会反复出现同一套搭配。
({String primary, String secondary, String complementary, String variety})
_weekNeedsFor({
  required PetFoodAudience audience,
  required bool isCat,
  required PetGuideBreedProfile profile,
}) {
  final pool = petFoodDayComboPool;
  final defaultPrimary = isCat ? 'cat-weight' : 'dog-home';
  final defaultSecondary = isCat ? 'cat-active' : 'dog-weight';
  final defaultComplementary = isCat ? 'cat-hairball' : 'dog-coat';
  final registered = petFoodBreedNeedIdsFor(
    audience.breed,
  ).where(pool.containsKey).toList(growable: false);
  final traitNeed = _traitNeed(profile.traits, isCat: isCat);

  var primary = registered.isNotEmpty
      ? registered[0]
      : (traitNeed ?? defaultPrimary);
  var secondary = registered.length > 1 ? registered[1] : defaultSecondary;
  if (secondary == primary) {
    secondary = isCat ? 'cat-active' : 'dog-weight';
    if (secondary == primary) secondary = isCat ? 'cat-heart' : 'dog-coat';
  }

  var complementary = registered.length > 2
      ? registered[2]
      : defaultComplementary;
  final variety = isCat ? 'cat-urinary' : 'dog-gentle';
  if (complementary == primary ||
      complementary == secondary ||
      complementary == variety) {
    complementary = traitNeed ?? defaultComplementary;
  }
  // 四个档必须互不相同：重复会让一周里反复出现同一套（例如哈士奇的主 / 次 / 补位
  // 都落在运动档），蛋白与营养侧重点就轮不开。补位档按物种优先挑「毛发 / 皮肤 /
  // 家常」这几类不抢主次需求的档。
  if (complementary == primary ||
      complementary == secondary ||
      complementary == variety) {
    final candidates = isCat
        ? const <String>['cat-hairball', 'cat-skin', 'cat-heart', 'cat-digest']
        : const <String>[
            'dog-coat',
            'dog-skin',
            'dog-home',
            'dog-active',
            'dog-small',
            'dog-soft',
          ];
    complementary = candidates.firstWhere(
      (need) =>
          need != primary &&
          need != secondary &&
          need != variety &&
          pool.containsKey(need),
      orElse: () => defaultComplementary,
    );
  }

  return (
    primary: primary,
    secondary: secondary,
    complementary: complementary,
    variety: variety,
  );
}

const Set<String> _baseProductIds = <String>{
  'main-can',
  'low-fat-can',
  'low-allergen-can',
  'soup-can',
};

const Set<String> _supplementProductIds = <String>{
  'joint-paste',
  'lecithin-granules',
  'hairball-paste',
  'taurine-paste',
  'probiotics',
  'fish-oil',
  'goat-milk',
  'dental-chew',
  'cat-stick',
};

PetFoodPlanItemRole _roleForProduct(
  String id,
  PetFoodShopProduct product,
  PetFoodItem? food,
) {
  if (_baseProductIds.contains(id)) return PetFoodPlanItemRole.base;
  if (_supplementProductIds.contains(id)) return PetFoodPlanItemRole.supplement;
  final category = food?.category ?? product.category;
  return switch (category) {
    PetFoodCategory.vegetable ||
    PetFoodCategory.fruit ||
    PetFoodCategory.grain => PetFoodPlanItemRole.fiber,
    PetFoodCategory.meat ||
    PetFoodCategory.seafood ||
    PetFoodCategory.eggDairy => PetFoodPlanItemRole.protein,
    _ => PetFoodPlanItemRole.supplement,
  };
}

int _roundPortion(double grams) {
  if (grams <= 0) return 0;
  if (grams >= 50) return (grams / 5).round() * 5;
  return grams.round().clamp(1, 1000);
}

/// 按品种参考体重给一天的食物分份量。
///
/// 口径是**一天**（不是单餐）：
/// * 主食 12g/kg（按一天两顿完整主食估）；
/// * 蛋白 4.4g/kg（猫 6.4）；
/// * 蔬果纤维 1.4g/kg（猫 1.6）；
/// * 营养补充犬 3g / 猫 2g（随体重封顶）。
///
/// 同类多件时均分；营养膏 / 鱼油这类按「一天一小份」给，但要随体重封顶：
/// 2kg 的吉娃娃不该和 30kg 的金毛吃同样 3g。上限取体重 0.15%，下限由
/// [_roundPortion] 兜到 1g。
List<PetFoodPlanItem> _applyPortions(
  List<PetFoodPlanItem> items, {
  required double referenceWeightKg,
  required bool isCat,
}) {
  if (items.isEmpty) return items;
  final counts = <PetFoodPlanItemRole, int>{};
  for (final item in items) {
    counts[item.role] = (counts[item.role] ?? 0) + 1;
  }
  final supplementCap = referenceWeightKg * 0.15;
  final supplementBase = isCat ? 2.0 : 3.0;
  final supplementG = supplementBase < supplementCap
      ? supplementBase
      : supplementCap;
  double totalFor(PetFoodPlanItemRole role) => switch (role) {
    PetFoodPlanItemRole.base => referenceWeightKg * 12,
    PetFoodPlanItemRole.protein => referenceWeightKg * (isCat ? 6.4 : 4.4),
    PetFoodPlanItemRole.fiber => referenceWeightKg * (isCat ? 1.6 : 1.4),
    PetFoodPlanItemRole.supplement => supplementG,
  };
  return <PetFoodPlanItem>[
    for (final item in items)
      item.copyWith(
        grams: _roundPortion(totalFor(item.role) / (counts[item.role] ?? 1)),
      ),
  ];
}

/// 把一套搭配模板里的 id 换成可展示的食物，并按当前物种过滤掉不能吃的。
List<PetFoodPlanItem> _comboItemsFor(
  PetFoodDayComboPlan plan, {
  required PetFoodAudience audience,
  required List<PetFoodItem> catalog,
  required double referenceWeightKg,
  int max = 6,
}) {
  PetFoodItem? item(String id) => _itemById(catalog, id);
  bool safeOf(PetFoodItem? value) =>
      value != null && audience.verdictOf(value) == PetFoodVerdict.safe;

  final result = <PetFoodPlanItem>[];
  final seen = <String>{};

  /// 已经收进来的**知识库条目 id**（商品自身条目或它回退映射的食材）。
  ///
  /// 2026-11-25 用户口径（逐字）：「为啥蛋白里面会出现鸭肉和鸭肉干，重复了」——
  /// 皮肤那套模板同时列了 `duck-jerky`（鸭肉干 → 食材鸭肉）与 `duck`（鸭肉），
  /// 按 id 去重只挡「同一个 id」，两行仍会都出现；这里按**解析后的条目**去重，
  /// 同一份食材只保留模板里靠前的那一件（鸡胸 / 鸡肉干这类同理）。
  final seenFoods = <String>{};
  bool dedupeFood(PetFoodItem? food) {
    if (food == null) return true;
    return seenFoods.add(food.id);
  }

  for (final id in plan.itemIds) {
    if (!seen.add(id)) continue;
    final product = petFoodShopProducts[id];
    if (product != null) {
      // 2026-11-25 用户口径（逐字）：「为什么在能不能吃的某一天的套餐的详情页，点击对应
      // 的食物，有的进入的页面的介绍不对呢，例如我点击的是低敏主食罐，但是进入的是
      // 鸭肉的介绍页面」——商品 id 本身**可能就是知识库条目**（低敏主食罐 / 主食罐 /
      // 汤罐 / 低脂主食罐 / 猫条 / 蛋黄冻干 这 6 个），原来一律映射到它代表的单一食材
      // （duck / rice / chicken…），于是点商品名却进了食材页。这里优先取**商品自己那
      // 一条**，只有知识库里没有这条商品时才回退到 `foodId`。
      final selfFood = item(id);
      final food =
          selfFood ?? (product.foodId == null ? null : item(product.foodId!));
      // 有对应条目（自身条目或回退的食材）的商品按当前物种过滤；营养膏这类宠物店
      // 成品不参与食材过滤。
      if (!safeOf(food) && (selfFood != null || product.foodId != null)) {
        continue;
      }
      // 同一份食材已经出现过（如鸭肉干 → 鸭肉 之后又有 鸭肉）就不再重复列一行。
      if (!dedupeFood(food)) continue;
      result.add(
        PetFoodPlanItem(
          label: product.name,
          category: product.category,
          food: food,
          role: _roleForProduct(id, product, food),
          productId: id,
        ),
      );
    } else {
      final food = item(id);
      if (!safeOf(food)) continue;
      if (!dedupeFood(food)) continue;
      final role = switch (food!.category) {
        PetFoodCategory.vegetable ||
        PetFoodCategory.fruit ||
        PetFoodCategory.grain => PetFoodPlanItemRole.fiber,
        PetFoodCategory.meat ||
        PetFoodCategory.seafood ||
        PetFoodCategory.eggDairy => PetFoodPlanItemRole.protein,
        _ => PetFoodPlanItemRole.supplement,
      };
      result.add(
        PetFoodPlanItem(
          label: food.name,
          category: food.category,
          food: food,
          role: role,
        ),
      );
    }
    if (result.length >= max) break;
  }
  return _applyPortions(
    result,
    referenceWeightKg: referenceWeightKg,
    isCat: audience.species == HomePetSpecies.cat,
  );
}

/// 某一天用哪个需求档：0 = 主、1 = 次、2 = 补位、3 = 特护。
String _needForDay(
  int index,
  ({String primary, String secondary, String complementary, String variety})
  needs, {
  required bool isCat,
  required int day,
}) {
  switch (index) {
    case 1:
      return needs.secondary;
    case 2:
      return needs.complementary;
    case 3:
      // 猫：周六走肠胃档；狗：温和护关节档。
      if (isCat && day == 5) return 'cat-digest';
      return needs.variety;
    default:
      return needs.primary;
  }
}

String? _proteinSourceOf(String label) {
  // 鱼油是 omega-3 补充，不算「鱼类蛋白」；三文鱼 / 三文鱼冻干才算。
  if (label.contains('三文鱼')) return 'fish';
  if (label.contains('青口')) return 'shellfish';
  // 先判蛋：鸡胸肉 / 鸡心算鸡，熟鸡蛋 / 蛋黄冻干要单独算蛋。
  if (label.contains('蛋') || label.contains('鹌鹑')) return 'egg';
  if (label.contains('鸡')) return 'chicken';
  if (label.contains('鸭')) return 'duck';
  if (label.contains('牛')) return 'beef';
  return null;
}

/// 为一只宠物生成一周（周一..周日）的 7 日搭配：每天一套按品种需求挑好的食物。
///
/// 排期规则（依据 WSAVA / AAFCO / FEDIAF 的通行口径，见 UI 日志）：
/// * 每套搭配都以一份**完整主食**（主食罐 / 低脂主食罐 / 低敏主食罐 / 汤罐）打底；
/// * 一周内轮换蛋白来源，鱼（三文鱼 / 鱼油 / 青口贝）排在多个需求档里；
/// * 关节、皮肤、化毛、心脏、控体重、肠胃、泌尿等需求按品种映射与特征档分摊到不同天；
/// * 鲜食与零食只是搭配，总量不超过当天热量的 10%（文案写在页面提示里）。
PetFoodWeekPlan petFoodWeekPlansFor({
  required PetFoodAudience audience,
  required List<PetFoodItem> catalog,

  /// 宠物档案里的**真实体重**（kg，`HomePet.weightKg`）。传了就按它算份量，比品种参考体重更准；
  /// 传 null 时退回 [petFoodReferenceWeightKg]（品种成年参考体重）。
  double? weightKg,
}) {
  final isCat = audience.species == HomePetSpecies.cat;
  final referenceWeightKg =
      weightKg ??
      petFoodReferenceWeightKg(
        breed: audience.breed,
        species: audience.species,
      );
  final profile = petGuideBreedProfileFor(
    breed: audience.breed,
    species: isCat ? PetGuideSpecies.cat : PetGuideSpecies.dog,
  );
  final needs = _weekNeedsFor(
    audience: audience,
    isCat: isCat,
    profile: profile,
  );
  final fallbackPlan = petFoodDayComboPool[isCat ? 'cat-weight' : 'dog-home']!;

  final days = <PetFoodDayPlan>[];
  for (var day = 0; day < _weekNeedPattern.length; day++) {
    final need = _needForDay(
      _weekNeedPattern[day],
      needs,
      isCat: isCat,
      day: day,
    );
    final plan = petFoodDayComboPool[need] ?? fallbackPlan;
    final items = _comboItemsFor(
      plan,
      audience: audience,
      catalog: catalog,
      referenceWeightKg: referenceWeightKg,
    );
    days.add(
      PetFoodDayPlan(
        weekday: day + 1,
        need: need,
        combo: PetFoodDayCombo(
          weekday: day + 1,
          primaryNeed: need,
          items: items,
          referenceWeightKg: referenceWeightKg,
          isCat: isCat,
          weightFromPet: weightKg != null,
        ),
      ),
    );
  }

  final proteins = <String>{};
  String? sourceOf(PetFoodPlanItem item) {
    final byLabel = _proteinSourceOf(item.label);
    if (byLabel != null) return byLabel;
    final foodName = item.food?.name;
    return foodName == null ? null : _proteinSourceOf(foodName);
  }

  for (final day in days) {
    for (final item in day.combo.items) {
      final source = sourceOf(item);
      if (source != null) proteins.add(source);
    }
  }

  final proteinSources = proteins.toList()..sort();
  return PetFoodWeekPlan(
    days: days,
    proteinSourceCount: proteinSources.length,
    proteinSources: proteinSources,
  );
}

PetFoodItem? _itemById(List<PetFoodItem> catalog, String id) {
  for (final item in catalog) {
    if (item.id == id) return item;
  }
  return null;
}
