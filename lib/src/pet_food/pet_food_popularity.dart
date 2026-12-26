/// 「能不能吃」列表的**默认展示顺序**（人工热度表）。
///
/// 用户口径 2026-10-22：「要默认排一下呀，就是啥苹果、香蕉，不仅是能吃，注意和
/// 不能吃也是」——三档共用这一张顺序：越靠前越常见（家常肉 / 主食 / 蛋奶 → 常见水果 →
/// 常见蔬菜 → 坚果零食饮料与常见危险物）。不在表里的食物按知识库目录顺序排在后面。
///
/// 页面排序规则（见 `pet_food_safety_page.dart` 的 `_itemsFor`）：
/// 1. 本机点开过的排前面，按次数从高到低；
/// 2. 次数相同或没点过的，按这张热度表；
/// 3. 表外的按目录顺序。
///
/// 维护：新增食物条目时把它插到「大概该出现的位置」即可；表与知识库不用严格一一对应。
library;

/// 默认热度顺序（id 取自 `pet_food_safety_catalog.dart`）。
const List<String> petFoodPopularityOrder = <String>[
  // ————————————— 家常蛋白 / 主食 / 蛋奶（最常查） —————————————
  'chicken',
  'beef',
  'cooked-egg',
  'rice',
  'salmon',
  'duck',
  'pork',
  'lamb',
  'turkey',
  'sweet-potato',
  'oats',
  'cod',
  'shrimp',
  'tuna',
  'mussel',
  'chicken-heart',
  'liver',
  'cheese',
  'yogurt',
  'milk',
  'butter',
  'bread',
  'noodle',
  'raw-egg',
  // ————————————— 水果（苹果、香蕉打头） —————————————
  'apple',
  'banana',
  'watermelon',
  'blueberry',
  'strawberry',
  'peach',
  'pear',
  'orange',
  'mango',
  'kiwi',
  'pineapple',
  'cantaloupe',
  'cherry',
  'lemon',
  'coconut',
  'durian',
  'persimmon',
  'pomegranate',
  'grape',
  'avocado',
  // ————————————— 蔬菜 —————————————
  'carrot',
  'pumpkin',
  'broccoli',
  'cucumber',
  'cabbage',
  'potato',
  'tomato',
  'corn',
  'green-bean',
  'spinach',
  'celery',
  'lettuce',
  'bell-pepper',
  'mushroom',
  'zucchini',
  'eggplant',
  'asparagus',
  'leek',
  'chives',
  'onion',
  'garlic',
  // ————————————— 坚果 / 零食 / 饮料（「注意 / 不能吃」里最常查） —————————————
  'peanut',
  'walnut',
  'almond',
  'cashew',
  'macadamia',
  'pecan',
  'pistachio',
  'chocolate',
  'xylitol',
  'sugar',
  'ice-cream',
  'chips',
  'popcorn',
  'honey',
  'coffee',
  'tea',
  'alcohol',
  'salt',
  'peanut-butter',
  'coconut-oil',
  'raw-dough',
  'cooked-bone',
  'raw-bone',
  // ————————————— 植物 / 其它冷门 —————————————
  'sago-palm',
  'azalea',
  'lily',
  'aloe',
  'pothos',
  'tulip',
  'narcissus',
  'oleander',
  'snake-plant',
  'apricot',
  'plum',
];

/// `id → 热度名次`（0 起，越小越靠前）。
final Map<String, int> petFoodPopularityRanks = <String, int>{
  for (final (index, id) in petFoodPopularityOrder.indexed) id: index,
};

/// 表外的食物统一排在表内之后（同分时用原始目录顺序做次关键字）。
const int petFoodPopularityFallbackRank = 1 << 20;
