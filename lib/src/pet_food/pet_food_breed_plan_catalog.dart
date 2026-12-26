/// 「营养搭配」的**一天搭配池 + 品种需求映射**（2026-10-22 第十二版）。
///
/// 用户口径（逐字）：「反正现在没有套餐了，就是一天的搭配，每个搭配根据品种来制定一天
/// 所需要的东西」——原来按 16 个需求 × 早 / 中 / 晚存的 48 套内容全部收成 **16 套一天
/// 搭配**：每套 5~6 件食物（1 件完整主食 + 2~3 件蛋白 + 1~2 件蔬果纤维 + 1 件营养补充），
/// 每套至少 2 件是**线下宠物店能买到的商品**，其余来自「能不能吃」知识库的食材。
///
/// 品种只决定「先挑哪几套」：常见品种在 [petFoodBreedNeedIds] 里登记 3 个需求档
/// （主 / 次 / 补位），第 4 个特护档由物种决定（狗 = 温和护关节；猫 = 泌尿，周中穿插
/// 肠胃）。页面每天展示其中一套，不再有早 / 中 / 晚。
library;

/// 一套**一天搭配**（纯数据）。
final class PetFoodDayComboPlan {
  const PetFoodDayComboPlan({
    required this.id,
    required this.need,
    required this.itemIds,
  });

  /// 与 [need] 同值，便于按 id 取。
  final String id;

  /// 需求档 key（`dog-joint` / `cat-urinary`…）：搭配名与营养统计都按它取。
  final String need;

  /// 一天的食物 id：宠物店商品 id 或「能不能吃」知识库的食材 id，按展示顺序取。
  final List<String> itemIds;
}

/// 造一套一天搭配（精简调用点，数据表更好读）。
PetFoodDayComboPlan _combo(String need, List<String> itemIds) =>
    PetFoodDayComboPlan(id: need, need: need, itemIds: itemIds);

/// 搭配池：**16 个需求档，每档一套一天的食物**（5~6 件、至少 2 件宠物店商品）。
///
/// 每套的顺序就是页面上的展示顺序：
/// 完整主食 → 蛋白（商品 / 食材）→ 蔬果纤维 → 营养补充。
final Map<String, PetFoodDayComboPlan> petFoodDayComboPool =
    <String, PetFoodDayComboPlan>{
      // ————————————————————— 犬 —————————————————————
      'dog-active': _combo('dog-active', <String>[
        'main-can',
        'chicken-freeze-dried',
        'salmon-freeze-dried',
        'chicken',
        'oats',
        'pumpkin',
      ]),
      'dog-weight': _combo('dog-weight', <String>[
        'low-fat-can',
        // 2026-11-25 用户口径：「鸡肉干也一并换成鸡胸 / 鸡肉」——不再列「鸡肉干」，
        // 蛋白来源只留「鸡肉」这一件食材（重编号后由 `_applyPortions` 重算克数）。
        'chicken',
        'cucumber',
        'pumpkin',
        'green-bean',
      ]),
      'dog-joint': _combo('dog-joint', <String>[
        'low-fat-can',
        'joint-paste',
        'salmon-freeze-dried',
        'chicken',
        'pumpkin',
        'fish-oil',
      ]),
      'dog-coat': _combo('dog-coat', <String>[
        'main-can',
        'egg-yolk-freeze-dried',
        'salmon-freeze-dried',
        'lecithin-granules',
        'salmon',
        'sweet-potato',
      ]),
      'dog-skin': _combo('dog-skin', <String>[
        'low-allergen-can',
        // 2026-11-25 用户口径（逐字）：「不是呀，我不要鸭肉干呀」——皮肤这套搭配里
        // 不再列「鸭肉干」，蛋白来源直接给「鸭肉」这一件食材。
        'duck',
        'pumpkin',
        'green-bean',
        'fish-oil',
      ]),
      'dog-home': _combo('dog-home', <String>[
        'main-can',
        // 2026-11-25 用户口径：「鸡肉干也一并换成鸡胸 / 鸡肉」——不再列「鸡肉干」，
        // 蛋白来源只留「鸡肉」这一件食材（重编号后由 `_applyPortions` 重算克数）。
        'chicken',
        'rice',
        'carrot',
        'cabbage',
      ]),
      'dog-gentle': _combo('dog-gentle', <String>[
        'main-can',
        // 2026-11-25 用户口径：「鸡肉干也一并换成鸡胸 / 鸡肉」——不再列「鸡肉干」，
        // 蛋白来源只留「鸡肉」这一件食材（重编号后由 `_applyPortions` 重算克数）。
        'chicken',
        'pumpkin',
        'green-bean',
        'joint-paste',
      ]),
      'dog-small': _combo('dog-small', <String>[
        'chicken-paste',
        'chicken-freeze-dried',
        'chicken',
        'pumpkin',
        'carrot',
        'goat-milk',
      ]),
      'dog-soft': _combo('dog-soft', <String>[
        'chicken-paste',
        'sweet-potato-puree',
        'chicken',
        'pumpkin',
        'sweet-potato',
        'rice',
      ]),
      // ————————————————————— 猫 —————————————————————
      'cat-active': _combo('cat-active', <String>[
        'main-can',
        'chicken-freeze-dried',
        'salmon-freeze-dried',
        'chicken',
        'cooked-egg',
        'pumpkin',
      ]),
      'cat-weight': _combo('cat-weight', <String>[
        'low-fat-can',
        'cat-stick',
        'chicken',
        'cucumber',
        'pumpkin',
        'green-bean',
      ]),
      'cat-hairball': _combo('cat-hairball', <String>[
        'main-can',
        'hairball-paste',
        'chicken-freeze-dried',
        'cooked-egg',
        'pumpkin',
        'blueberry',
      ]),
      'cat-heart': _combo('cat-heart', <String>[
        'main-can',
        'taurine-paste',
        'salmon-freeze-dried',
        'chicken',
        'salmon',
        'fish-oil',
      ]),
      'cat-urinary': _combo('cat-urinary', <String>[
        'soup-can',
        'chicken-heart-freeze-dried',
        'chicken',
        'cucumber',
        'pumpkin',
        'fish-oil',
      ]),
      'cat-digest': _combo('cat-digest', <String>[
        'main-can',
        'probiotics',
        'chicken-freeze-dried',
        'chicken',
        'pumpkin',
        'rice',
      ]),
      'cat-skin': _combo('cat-skin', <String>[
        'low-allergen-can',
        'fish-oil',
        'chicken-freeze-dried',
        'chicken',
        'pumpkin',
        'blueberry',
      ]),
    };

/// 主品种名 → **3 个需求档**（主 / 次 / 补位）；第 4 个特护档由物种决定。
///
/// 键与 `pet_guide_breed_profile.dart` 的 `breedName` 同口径：品种目录 `name` 去掉
/// `-毛色 / -幼犬` 后缀，所以「金毛巡回犬-奶白色」也命中「金毛巡回犬」。
///
/// 没有被收录的品种不在这里硬塞：`_weekNeedsFor` 会按品种特征档（短鼻 / 短腿 / 长毛 /
/// 大型 / 小型、猫的折耳 / 扁脸 / 长毛 / 易胖）挑需求，再退到物种通用档。
final Map<String, List<String>> petFoodBreedNeedIds = <String, List<String>>{
  '哈士奇': <String>['dog-active', 'dog-joint', 'dog-coat'],
  '阿拉斯加雪橇犬': <String>['dog-active', 'dog-weight', 'dog-joint'],
  '萨摩耶': <String>['dog-coat', 'dog-joint', 'dog-active'],
  '金毛巡回犬': <String>['dog-joint', 'dog-weight', 'dog-coat'],
  '拉布拉多寻回犬': <String>['dog-weight', 'dog-joint', 'dog-active'],
  '山东狮子猫': <String>['cat-hairball', 'cat-weight', 'cat-heart'],
  '中华田园猫': <String>['cat-weight', 'cat-active', 'cat-hairball'],
  '起司猫': <String>['cat-weight', 'cat-active', 'cat-hairball'],
};

/// 取一个品种登记的 3 个需求档；主品种名不在表里时返回空（调用方按特征档兜底）。
List<String> petFoodBreedNeedIdsFor(String? breed) {
  final raw = breed?.trim() ?? '';
  if (raw.isEmpty) return const <String>[];
  final main = raw.split('-').first.trim();
  return petFoodBreedNeedIds[main] ?? const <String>[];
}
