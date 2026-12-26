import 'pet_food_models.dart';

/// 线下宠物店能买到的**商品**（2026-10-21）。
///
/// 用户口径（逐字）：「注意推荐的东西肯定是线下宠物店能买到的」——旧推荐引用的是
/// 「能不能吃」知识库里的生鲜食材（三文鱼、南瓜、燕麦…），用户不一定买得到；这一层把
/// 搭配内容换成宠物店货架上确实有的形态：冻干、肉干、主食罐、泥罐、磨牙饼、营养膏、
/// 化毛膏、卵磷脂。
///
/// 每件商品带一个 [PetFoodShopProduct.foodId] 指向「能不能吃」知识库里的食材：搭配按
/// 物种过滤（猫 / 狗不能吃的不出现）仍用那张表，不另造安全口径；营养膏、化毛膏、卵磷脂
/// 这类宠物店成品没有单一食材对应，留 `null`，不参与食材过滤。
///
/// id 与展示名都是数据，不随 UI 改版漂；将来加商品只要往表里补一行。
final class PetFoodShopProduct {
  const PetFoodShopProduct({
    required this.id,
    required this.name,
    required this.category,
    this.foodId,
  });

  final String id;

  /// 货架上的名字（「鸡肉冻干」）。
  final String name;

  /// 分类：详情页 / 列表卡上的小图按它取（复用 `petFoodCategoryIcon`）。
  final PetFoodCategory category;

  /// 对应「能不能吃」知识库里的食材 id；`null` = 宠物店成品，不参与食材过滤。
  final String? foodId;
}

/// 已有**专属商品实拍图**的商品 id（`assets/pet_food/products/<id>.webp`，2026-10-22 入包）。
///
/// 用户口径（逐字）：「商品的图片，应该是里面的」——这 13 个是货架成品的真实包装图，
/// 取图时**商品图优先于食材图**：主食罐 / 汤罐 / 猫条虽然有 `foodId`，但那只是「能不能吃」
/// 安全目录的映射，显示食材图（白米饭 / 鸡胸肉 / 鸭肉）明显对不上。
const Set<String> petFoodProductImageIds = <String>{
  // 纯成品（没有 foodId）
  'dental-chew',
  'fish-oil',
  // 2026-10-26：卵磷脂颗粒补入产品图（用户提供实拍，320×320 WebP）。
  'lecithin-granules',
  'goat-milk',
  'hairball-paste',
  'joint-paste',
  'probiotics',
  'taurine-paste',
  // 有 foodId，但商品形态与食材不同
  'egg-yolk-freeze-dried',
  'main-can',
  'low-fat-can',
  'low-allergen-can',
  'soup-can',
  'cat-stick',
};

/// 内容池用到的全部商品（一份表，多处内容共用同一件商品）。
const Map<String, PetFoodShopProduct> petFoodShopProducts =
    <String, PetFoodShopProduct>{
      // —————————————————— 肉干 / 冻干 ——————————————————
      'chicken-jerky': PetFoodShopProduct(
        id: 'chicken-jerky',
        name: '鸡肉干',
        category: PetFoodCategory.meat,
        foodId: 'chicken',
      ),
      'chicken-freeze-dried': PetFoodShopProduct(
        id: 'chicken-freeze-dried',
        name: '鸡肉冻干',
        category: PetFoodCategory.meat,
        foodId: 'chicken',
      ),
      'salmon-freeze-dried': PetFoodShopProduct(
        id: 'salmon-freeze-dried',
        name: '三文鱼冻干',
        category: PetFoodCategory.seafood,
        foodId: 'salmon',
      ),
      'duck-jerky': PetFoodShopProduct(
        id: 'duck-jerky',
        name: '鸭肉干',
        category: PetFoodCategory.meat,
        foodId: 'duck',
      ),
      'beef-jerky': PetFoodShopProduct(
        id: 'beef-jerky',
        name: '牛肉干',
        category: PetFoodCategory.meat,
        foodId: 'beef',
      ),
      'egg-yolk-freeze-dried': PetFoodShopProduct(
        id: 'egg-yolk-freeze-dried',
        name: '蛋黄冻干',
        category: PetFoodCategory.eggDairy,
        foodId: 'cooked-egg',
      ),
      'chicken-heart-freeze-dried': PetFoodShopProduct(
        id: 'chicken-heart-freeze-dried',
        name: '鸡心冻干',
        category: PetFoodCategory.meat,
        // 鸡心是天然牛磺酸来源；安全口径走「能不能吃」的 chicken-heart 条目。
        foodId: 'chicken-heart',
      ),
      'mussel-freeze-dried': PetFoodShopProduct(
        id: 'mussel-freeze-dried',
        name: '青口贝冻干',
        category: PetFoodCategory.seafood,
        // 去壳冻干；青口贝条目负责「煮熟、去壳、少量」的安全口径。
        foodId: 'mussel',
      ),
      // —————————————————— 主食 / 泥罐 ——————————————————
      'main-can': PetFoodShopProduct(
        id: 'main-can',
        name: '主食罐',
        category: PetFoodCategory.other,
        foodId: 'rice',
      ),
      'low-fat-can': PetFoodShopProduct(
        id: 'low-fat-can',
        name: '低脂主食罐',
        category: PetFoodCategory.other,
        foodId: 'chicken',
      ),
      'low-allergen-can': PetFoodShopProduct(
        id: 'low-allergen-can',
        name: '低敏主食罐',
        category: PetFoodCategory.other,
        foodId: 'duck',
      ),
      'chicken-paste': PetFoodShopProduct(
        id: 'chicken-paste',
        name: '鸡肉泥罐',
        category: PetFoodCategory.other,
        foodId: 'chicken',
      ),
      'pumpkin-puree': PetFoodShopProduct(
        id: 'pumpkin-puree',
        name: '南瓜泥',
        category: PetFoodCategory.vegetable,
        foodId: 'pumpkin',
      ),
      'sweet-potato-puree': PetFoodShopProduct(
        id: 'sweet-potato-puree',
        name: '红薯泥',
        category: PetFoodCategory.vegetable,
        foodId: 'sweet-potato',
      ),
      // —————————————————— 零食 / 保健品 ——————————————————
      'oat-biscuit': PetFoodShopProduct(
        id: 'oat-biscuit',
        name: '燕麦磨牙饼',
        category: PetFoodCategory.grain,
        foodId: 'oats',
      ),
      'carrot-dry': PetFoodShopProduct(
        id: 'carrot-dry',
        name: '胡萝卜干',
        category: PetFoodCategory.vegetable,
        foodId: 'carrot',
      ),
      'blueberry-freeze-dried': PetFoodShopProduct(
        id: 'blueberry-freeze-dried',
        name: '蓝莓冻干',
        category: PetFoodCategory.fruit,
        foodId: 'blueberry',
      ),
      'joint-paste': PetFoodShopProduct(
        id: 'joint-paste',
        name: '关节营养膏',
        category: PetFoodCategory.other,
      ),
      'lecithin-granules': PetFoodShopProduct(
        id: 'lecithin-granules',
        name: '卵磷脂颗粒',
        category: PetFoodCategory.other,
      ),
      'hairball-paste': PetFoodShopProduct(
        id: 'hairball-paste',
        name: '化毛膏',
        category: PetFoodCategory.other,
      ),
      'taurine-paste': PetFoodShopProduct(
        id: 'taurine-paste',
        name: '牛磺酸营养膏',
        category: PetFoodCategory.other,
      ),
      // —————————————————— 2026-10-21 补充：线下常见但之前没进池 ——————————————————
      'cat-stick': PetFoodShopProduct(
        id: 'cat-stick',
        name: '猫条',
        category: PetFoodCategory.meat,
        foodId: 'chicken',
      ),
      'soup-can': PetFoodShopProduct(
        id: 'soup-can',
        name: '汤罐',
        category: PetFoodCategory.other,
        foodId: 'chicken',
      ),
      'dental-chew': PetFoodShopProduct(
        id: 'dental-chew',
        name: '洁齿骨',
        category: PetFoodCategory.other,
      ),
      'goat-milk': PetFoodShopProduct(
        id: 'goat-milk',
        name: '羊奶粉',
        category: PetFoodCategory.other,
      ),
      'probiotics': PetFoodShopProduct(
        id: 'probiotics',
        name: '益生菌',
        category: PetFoodCategory.other,
      ),
      'fish-oil': PetFoodShopProduct(
        id: 'fish-oil',
        name: '鱼油',
        category: PetFoodCategory.other,
      ),
      'freeze-dried-quail': PetFoodShopProduct(
        id: 'freeze-dried-quail',
        name: '冻干鹌鹑',
        category: PetFoodCategory.meat,
      ),
    };
