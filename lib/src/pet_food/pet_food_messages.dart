import '../config/app_config.dart';
import '../home/home_models.dart';
import 'pet_food_daily_plan.dart';
import 'pet_food_models.dart';
import 'pet_food_scan_agent.dart';

/// 「能不能吃」页全部用户可见文案的单一目录（中英双语）。
///
/// 页面与组件里不出现硬编码业务文案（AGENTS §27）：结论名、分组标题、空态、弹层标题、
/// 免责说明都从这里取。**食物名与原因说明不在这里**——那是 [PetFoodItem] 自带的展示字段
/// （数据与文案同源，改名时一处改）。
final class PetFoodMessageCatalog {
  const PetFoodMessageCatalog(this.language);

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  /// 当前目录是不是英文：数据层里的中英两份文案按它选（食材贴士等）。
  bool get isEnglish => _english;

  String _t(String zh, String en) => _english ? en : zh;

  // ------------------------------------------------------------------ 页面
  /// 食物清单页的标题（二级页：从「能不能吃」页点第一枚入口进入）。
  ///
  /// 这个文案同时是**入口卡**与**清单页顶栏**：2026-10-23 用户口径——外层入口与顶栏已
  /// 改为「能不能吃」，页内这枚入口不再重名，定为 **「食物清单」**（英文 `Food list`）。
  String get pageTitle => _t('食物清单', 'Food list');

  /// 营养页的顶栏标题（一级页：首页快捷入口「能不能吃」进入）。
  ///
  /// 用户口径 2026-10-21：「标题也要是：7日营养餐」——顶栏与首页入口同名；
  /// 2026-10-22：「7日营养餐的入口名称和里面的页面的顶部标题都改为营养搭配」；
  /// 2026-10-23 再改：「营养搭配的入口名称改为：能不能吃，里面的顶部标题也是能不能吃」
  /// ——顶栏与首页入口（`quickEntryCanEat`）同步改回「能不能吃」，页内区块标题仍是
  /// 「为您推荐」（[mealPlansTitle]）。
  String get dailyPageTitle => _t('能不能吃', 'Can they eat');

  /// 某一档为空时的标题（去掉搜索框后，空态不再说「没查到这种食物」）。
  String get verdictEmptyTitle =>
      _english ? 'Nothing in this group yet' : '这一档暂时没有条目';

  /// 某一档为空时的说明。
  String get verdictEmptyHint => _english
      ? 'Try another group, or open one of the common dangers below.'
      : '看看别的档位，或者点开下面这些最常见的禁忌。';

  /// 一天搭配里每件食物后面的份量（「约 80g」）。
  ///
  /// 用户口径 2026-10-22：「里面多少g就约多少g，不要都带个一天文案」——详情页每行不再
  /// 重复「一天」，份量口径由标题下的说明句与页尾 note 统一交代。
  String dayComboItemGrams(int grams) =>
      _english ? '~${grams}g' : '约 ${grams}g';

  /// 一天搭配的**名称**：按这一天的需求档给一个具体名字，统一是「XX 搭配餐」。
  ///
  /// 用户口径 2026-10-22：「还是叫做那种套餐名称类型的」——每天一张卡，但卡上要有名字，
  /// 名字随当天主需求变化，一周里能看到不同标题。
  ///
  /// 2026-10-23 再改（逐字）：「套餐名称要是什么搭配餐呀，现在叫做轻盈控体重搭配这类的
  /// 看不懂」——全部收成 **「XX 搭配餐」**，并把「轻盈控体重」这类营销式措辞换成直白的
  /// 「控体重」；英文同步用 `... meal`。
  ///
  /// 2026-10-28 一轮：改过更亲切的「XX 轻松餐」小名；同日用户又要求
  /// 「恢复成以前的，但是都要去掉搭配两个字」——**名称回到直白的「XX 餐」**：
  /// 保住以前的语义（关节养护 / 控体重 / 活力运动…），只把「搭配」二字去掉。
  /// 英文沿用旧版的 `... meal`（本来就没有"搭配"一词，无需同步删字）。
  String dayComboName(String need) => switch (need) {
    'dog-joint' => _t('关节养护餐', 'Joint-care meal'),
    'dog-weight' || 'cat-weight' => _t('体重控制餐', 'Weight-control meal'),
    'dog-active' || 'cat-active' => _t('活力运动餐', 'Active-energy meal'),
    'dog-coat' => _t('美毛护肤餐', 'Coat-care meal'),
    'dog-skin' || 'cat-skin' => _t('低敏护肤餐', 'Sensitive-skin meal'),
    'dog-small' => _t('小型犬易嚼餐', 'Small-breed meal'),
    'dog-soft' => _t('软食易嚼餐', 'Soft-food meal'),
    'dog-gentle' => _t('温和护关节餐', 'Gentle-joint meal'),
    'cat-hairball' => _t('化毛护理餐', 'Hairball-care meal'),
    'cat-heart' => _t('心脏养护餐', 'Heart-care meal'),
    'cat-urinary' => _t('泌尿养护餐', 'Urinary-care meal'),
    'cat-digest' => _t('肠胃调理餐', 'Digestive-care meal'),
    'dog-home' => _t('日常均衡餐', 'Everyday-balanced meal'),
    _ => _t('均衡营养餐', 'Balanced-nutrition meal'),
  };

  /// 每套搭配自己的**一句介绍**（卡片第二行 + 详情页标题下方）。
  ///
  /// 用户口径 2026-10-22：「为啥所有的搭配的介绍文案都是相同的」——介绍按需求档分开写，
  /// 说清这套搭配吃什么、为什么这么配，不再所有卡共用一句通用说明。
  String dayComboIntroFor(String need) => switch (need) {
    'dog-active' => _t(
      '鸡肉、三文鱼双蛋白，燕麦南瓜补能量，活动量大就吃这套。',
      'Chicken and salmon protein with oats and pumpkin for energy — for the very active dog.',
    ),
    'dog-weight' => _t(
      '低脂主食配鸡胸肉，黄瓜南瓜青豆添饱腹，控量不挨饿。',
      'Low-fat base with chicken; cucumber, pumpkin and green beans add fullness without extra calories.',
    ),
    'dog-joint' => _t(
      '低脂主食减负担，关节膏配鱼油，三文鱼和鸡胸肉撑肌肉。',
      'Low-fat base, joint paste and fish oil; salmon and chicken keep the muscle around the joints.',
    ),
    'dog-coat' => _t(
      '蛋黄、卵磷脂、鱼油补脂肪酸，三文鱼配红薯养毛护肤。',
      'Egg yolk, lecithin and fish oil for fatty acids; salmon with sweet potato for coat and skin.',
    ),
    'dog-skin' => _t(
      '低敏主食配鸭肉新蛋白，鱼油帮皮肤稳住屏障。',
      'Low-allergen base with duck as a fresh protein; fish oil supports the skin barrier.',
    ),
    'dog-home' => _t(
      '主食罐打底，鸡肉配米饭和两种蔬菜，日常吃着不挑。',
      'Complete base with chicken, rice and two vegetables — an everyday bowl that is easy to keep up.',
    ),
    'dog-gentle' => _t(
      '好消化的鸡肉配南瓜，关节膏温和补，青豆添纤维。',
      'Easy-to-digest chicken with pumpkin, gentle joint paste and green beans for fibre.',
    ),
    'dog-small' => _t(
      '鸡肉泥罐和冻干切小口，南瓜胡萝卜好嚼，奶粉添能量。',
      'Chicken pâté and small freeze-dried pieces, pumpkin and carrot to chew, goat milk for energy.',
    ),
    'dog-soft' => _t(
      '鸡肉泥罐配红薯泥，全是软糊状，短鼻小嘴都好吞咽。',
      'Chicken pâté with sweet-potato purée, all soft — easy for flat faces and small mouths.',
    ),
    'cat-active' => _t(
      '主食罐打底，鸡肉三文鱼双蛋白，熟鸡蛋南瓜补热量。',
      'Complete base, chicken and salmon protein, cooked egg and pumpkin for calories.',
    ),
    'cat-weight' => _t(
      '低脂主食配猫条提味，鸡胸肉保肌肉，瓜豆控量。',
      'Low-fat base with a cat stick, chicken for muscle, cucumber and greens for volume.',
    ),
    'cat-hairball' => _t(
      '化毛膏配南瓜纤维帮排毛，熟鸡蛋和冻干补蛋白。',
      'Hairball paste with pumpkin fibre, cooked egg and freeze-dried chicken for protein.',
    ),
    'cat-heart' => _t(
      '牛磺酸膏打头，三文鱼鱼油补 Omega-3，鸡胸肉撑肌肉。',
      'Taurine paste first, salmon and fish oil for omega-3, chicken for muscle.',
    ),
    'cat-urinary' => _t(
      '汤罐打底补水分，鸡心冻干补牛磺酸，瓜类清淡不刺激。',
      'Soup base for moisture, chicken-heart freeze-dried for taurine, mild vegetables.',
    ),
    'cat-digest' => _t(
      '主食罐配益生菌，鸡肉冻干好消化，南瓜米饭护肠胃。',
      'Complete base with probiotics, easy chicken and pumpkin with rice for digestion.',
    ),
    'cat-skin' => _t(
      '低敏主食配鱼油，鸡肉冻干低敏蛋白，蓝莓添抗氧化物。',
      'Low-allergen base with fish oil, chicken as a low-allergen protein, blueberries for antioxidants.',
    ),
    _ => _t(
      '一天需要的食物按份量配在一起：主食打底，鲜食与零食合计不超过 10%。',
      'The foods one day needs, portioned together. A complete base leads; fresh food and treats stay under 10%.',
    ),
  };

  String get dayComboRecommendationTitle => _t('推荐理由', 'Why we recommend it');

  /// 只引用过滤后实际保留的食材，说明它们在当天搭配中的作用。
  /// 不再按本周出现频次挑单品，也不把商品的安全映射当作它的名称。
  String dayComboRecommendationFor(PetFoodDayCombo combo) {
    String nameOf(PetFoodPlanItem item) {
      if (!_english) return item.label;
      if (item.productId == null) {
        return item.food?.displayName(language) ?? item.label;
      }
      return switch (item.productId) {
        'main-can' => 'The complete canned food',
        'low-fat-can' => 'The low-fat canned food',
        'low-allergen-can' => 'The limited-ingredient canned food',
        'soup-can' => 'The soup-based food',
        'chicken-paste' => 'Chicken pâté',
        'chicken-freeze-dried' => 'Freeze-dried chicken',
        'salmon-freeze-dried' => 'Freeze-dried salmon',
        'egg-yolk-freeze-dried' => 'Freeze-dried egg yolk',
        'chicken-heart-freeze-dried' => 'Freeze-dried chicken heart',
        'duck-jerky' => 'Duck jerky',
        'chicken-jerky' => 'Chicken jerky',
        'fish-oil' => 'Fish oil',
        _ => dayComboRoleTitle(item.role),
      };
    }

    final clauses = <String>[];
    final bases = combo.itemsOfRole(PetFoodPlanItemRole.base);
    if (bases.isNotEmpty) {
      final name = nameOf(bases.first);
      clauses.add(
        combo.primaryNeed == 'cat-urinary'
            ? _t('$name增加餐食水分', '$name adds moisture to the meal')
            : _t('以$name为基础', '$name forms the base'),
      );
    }

    final proteins = combo.itemsOfRole(PetFoodPlanItemRole.protein);
    final freshProteins = proteins.where((item) => item.productId == null);
    if (proteins.isNotEmpty) {
      final protein = freshProteins.isNotEmpty
          ? freshProteins.first
          : proteins.first;
      final name = nameOf(protein);
      clauses.add(_t('$name补充蛋白质', '$name provides protein'));
    }

    final omegaSources = combo.items.where(
      (item) =>
          item.productId == 'fish-oil' ||
          item.productId == 'salmon-freeze-dried' ||
          (item.productId == null && item.food?.id == 'salmon'),
    );
    final coatFocus = const {
      'dog-coat',
      'dog-skin',
      'cat-skin',
      'cat-heart',
      'dog-joint',
    }.contains(combo.primaryNeed);
    final vegetables = combo.items.where(
      (item) =>
          item.role == PetFoodPlanItemRole.fiber &&
          (item.category == PetFoodCategory.vegetable ||
              item.category == PetFoodCategory.fruit),
    );
    if (coatFocus && omegaSources.isNotEmpty) {
      final name = nameOf(omegaSources.first);
      clauses.add(
        _t('$name提供 Omega-3 脂肪酸', '$name supplies omega-3 fatty acids'),
      );
    } else if (vegetables.isNotEmpty) {
      final name = nameOf(vegetables.first);
      clauses.add(_t('$name提供膳食纤维', '$name adds dietary fibre'));
    }
    if (clauses.isEmpty) {
      return _t(
        '搭配以日常营养需求为出发点，食物种类与份量需结合实际体况调整。',
        'This mix considers everyday nutrition; adjust foods and portions to body condition.',
      );
    }
    return '${clauses.join(_english ? ', ' : '，')}${_english ? '.' : '。'}';
  }

  /// 一天搭配卡的读屏语义。
  String dayComboSemantic(String name, String foods, int count, int grams) =>
      _english
      ? '$name: $foods. $count foods, about ${grams}g a day.'
      : '$name：$foods。共 $count 样食物，一天约 ${grams}g。';

  /// 一天搭配按角色分组的小标题（详情页）。
  String dayComboRoleTitle(PetFoodPlanItemRole role) => switch (role) {
    PetFoodPlanItemRole.base => _english ? 'Complete base' : '主食打底',
    PetFoodPlanItemRole.protein => _english ? 'Protein' : '蛋白',
    PetFoodPlanItemRole.fiber => _english ? 'Fruit & veg fibre' : '蔬果纤维',
    PetFoodPlanItemRole.supplement => _english ? 'Nutrition extras' : '营养补充',
  };

  // 一天搭配的份量口径（`dayComboNote`）已随用户口径 2026-10-23「去除搭配详情页下面的
  // 这些克数是一天的那一段文案」整段下线：详情页清单读完直接到「去哪买」。

  // 没记体重时的提醒弹窗（2026-10-23）：「如果这个宠物在创建宠物档案时没有输入体重，
  // 进入页面需要增加一个输入体重的提醒弹窗」——填了体重，份量才算得准。
  //
  // 2026-10-27 起体重存在服务端（`pet.weight_kg` / `HomePet.weightKg`）：弹窗只对
  // **宠物所有者**弹；分享宠物只读展示档案体重，不提供补/改入口（接口仅所有者可写）。
  String get weightPromptTitle => _english ? 'Add the weight' : '补个体重';

  /// 提醒正文：点名当前这只宠物。
  ///
  /// 用户口径 2026-10-23：「小文案里应该要说明给什么宠物补充体重，因为你是知道入口
  /// 选择哪一只宠物的」——弹窗由营养搭配页弹出，`petName` 就是入口选中的那只。
  ///
  /// 同日再改（逐字）：「名称的左右不要是那个符号，换一个合适的」——名称两侧的「」
  /// 换成中文双引号 **“”**（比「」轻、读起来是引用而不是书名 / 章节）；英文句子用
  /// 所有格 `'s`，不再额外加引号。
  String weightPromptBodyFor(String petName) {
    final name = petName.trim();
    if (_english) {
      return name.isEmpty
          ? 'Portions get sharper with a real weight than a breed estimate.'
          : "Add $name's weight — portions get sharper than a breed estimate.";
    }
    // 2026-11-25 用户口径（逐字）：「下面的给毛球的那个宠物名称的包着的符号改为这种
    // “”」——宠物名外面的直角引号「」换成中文弯引号“”。
    return name.isEmpty ? '按体重算份量，比按品种估算更准。' : '给“$name”补个体重，按体重算份量比按品种估算更准。';
  }

  String get weightPromptLater => _t('稍后', 'Later');

  String get weightPromptConfirm => _t('填写体重', 'Add weight');

  /// 体重选完后的**页面中间 toast**（用户口径 2026-10-23：「弹窗选择完后，起码来个
  /// 页面中间的 toast 提示吧」）。
  ///
  /// 同日再收一次：「已记录体重的提示里文案太多了，只要已记录什么宠物为多少 kg 就好了」
  /// ——只说「谁、多少 kg」，不再解释份量已重算。[weight] 是展示值（如 `12.0 kg`）。
  String weightSavedToast(String petName, String weight) {
    final name = petName.trim();
    if (_english) {
      return name.isEmpty
          ? 'Weight saved: $weight'
          : "$name's weight saved: $weight";
    }
    return name.isEmpty ? '已记录体重 $weight' : '已记录「$name」$weight';
  }

  /// 体重滚轮弹层的标题与确认钮（与建档页 / 我的宠物同一套档位）。
  String get weightPickerTitle => _t('选择体重', 'Select weight');

  String get weightPickerConfirm => _t('确定', 'Confirm');

  /// 营养搭配页「参考数据」分区标题与那一行体重（用户口径 2026-10-23：宠物卡下面
  /// 先一行「参考数据」标题，再一行「体重：多少 kg」，右边是「修改」）。
  String get weightReferenceTitle => _t('参考数据', 'Reference');

  String currentWeightLabel(String weight) =>
      _t('体重：$weight', 'Weight: $weight');

  String referenceWeightLabel(String weight) =>
      _t('参考体重：$weight', 'Ref. weight: $weight');

  String get weightMissingLabel => _t('体重：未填写', 'Weight: not set');
  String get weightSaveFailed =>
      _t('体重保存失败，请重试', 'Could not save weight. Try again.');
  String get weightEditLabel => _t('修改', 'Edit');

  /// 「参考数据」那一行右侧的动作：还没记过体重时是「补体重」（点开滚轮），
  /// 有记录时是 [weightEditLabel]（「修改」）。
  String get weightAddLabel => _t('补体重', 'Add weight');

  /// 页内搭配区块的标题（**卡片外**的一行标题）。
  ///
  /// 用户口径 2026-10-21：「为您推荐」——顶栏已经叫「7日营养餐」，区块不再重复
  /// 产品名；周一到周日选择器本身会说明这是一周。
  String get mealPlansTitle => _english ? 'For you' : '为您推荐';

  /// 周一到周日的短标签（7 日选择器一行放得下）。
  String weekdayShort(int weekday) {
    const zh = <String>['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    const en = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final index = weekday < 1 ? 0 : (weekday > 7 ? 6 : weekday - 1);
    return _english ? en[index] : zh[index];
  }

  /// 周选择器的读屏语义。
  String weekdaySemantic(int weekday) => _english
      ? '${weekdayShort(weekday)}, view that day\'s food mix'
      : '${weekdayShort(weekday)}，查看当天搭配';

  /// 周选择器右上那枚纯文案入口：「营养说明」，点开底部弹层。
  String get weekNutritionEntry => _english ? 'Nutrition notes' : '营养说明';

  /// 小入口的读屏语义。
  String get weekNutritionEntrySemantic =>
      _english ? 'How the 7-day nutrition plan works' : '查看 7 天营养搭配说明';

  /// 弹层标题。
  String get weekNutritionTitle => _t('营养说明', 'Nutrition notes');

  /// 「本周重点」分区大标题（页面顶部第一块）。
  ///
  /// 用户口径 2026-10-22：「本周重点后面的文案不要了，本周重点是一个大标题」→ 同日
  /// 「本周重点改为：本周所需营养」——只留标题本身，不带说明句。
  String get weekNutritionFocusTitle =>
      _english ? 'Nutrition you need this week' : '一周所需营养';

  /// 气泡里那句短文案：品种 + 这一周的主要目标。
  ///
  /// 用户口径 2026-10-22：「不是说改标题，我说的是毛小球右边的气泡里面的主要补」——
  /// 「控体重」这类是**目标**、不是「要补的东西」，所以气泡里的「主要补」改成
  /// 「主要目标」；标题保持「一周所需营养」不动。
  String weekNutritionNeedLine(String breedLabel, List<String> labels) {
    final name = breedLabel.trim();
    final list = labels.isEmpty ? '均衡营养' : labels.join('、');
    return _english
        ? "$name's main goals this week: $list."
        : '$name这一周主要目标：$list。';
  }

  String weekNutrientTitle(String nutrient) => switch (nutrient) {
    'protein' => _t('蛋白质', 'Protein'),
    'energy' => _t('能量', 'Energy'),
    'fats' => _t('脂肪与必需脂肪酸', 'Fats and essential fatty acids'),
    'minerals' => _t('钙磷与维生素', 'Calcium, phosphorus and vitamins'),
    'fiber' => _t('膳食纤维', 'Dietary fibre'),
    'water' => _t('水分', 'Hydration'),
    // 猫的「牛磺酸」：原来这一档漏了映射，标题直接漏出枚举名 `taurine`
    // （用户口径 2026-10-22：「怎么选择猫咪，有个营养叫做：taurine呢？」）。
    'taurine' => _t('牛磺酸', 'Taurine'),
    'focus' => _t('品种重点营养', 'Breed focus'),
    _ => nutrient,
  };

  String weekNutrientPurpose(String nutrient) => switch (nutrient) {
    'protein' => _t('维持肌肉、皮肤和日常修复。', 'Supports muscle, skin and daily repair.'),
    'energy' => _t(
      '提供每天活动所需的能量，份量随体况调整。',
      'Powers daily activity; adjust portions to body condition.',
    ),
    'fats' => _t(
      '提供能量与必需脂肪酸；鱼类及鱼油是这一周的相关来源。',
      'Provides energy and essential fatty acids; fish and fish oil appear this week.',
    ),
    'minerals' => _t(
      '完整主食负责钙磷比例、维生素和微量营养。',
      'Complete food supplies balanced minerals, vitamins and trace nutrients.',
    ),
    'fiber' => _t(
      '帮助排便和肠道规律，鲜食只作搭配。',
      'Supports regular digestion; fresh food stays complementary.',
    ),
    'water' => _t(
      '以每天自由饮水为主，湿粮和汤罐再补充一部分。',
      'Free access to fresh water daily; wet and soup foods add more.',
    ),
    'taurine' => _t(
      '猫需要从完整主食及合适的动物性来源获得牛磺酸。',
      'Cats need taurine from complete food and suitable animal sources.',
    ),
    'focus' => _t(
      '这是这个品种这一周的排期里出现最多的专项方向。',
      'This is the most frequent specialty focus in this breed\'s weekly plan.',
    ),
    _ => '',
  };

  /// 营养卡里**这一项营养的介绍**：通用目的句 +（有本周重点时）把重点接上的一句。
  ///
  /// 用户口径 2026-10-22：「我的意思是文案合并介绍呀，而不是前面有个本周重点：」——
  /// 不再单独起一行「本周重点：…」，而是把重点直接写进介绍句里，读起来是一段话：
  /// 「维持肌肉、皮肤和日常修复。这周护关节，蛋白负责关节周围的肌肉支撑。」
  ///
  /// [need] 为 null（没有本周重点）或这项营养与重点无关时，只返回通用目的句，不硬凑。
  String weekNutrientIntro(String nutrient, String? need) {
    final purpose = weekNutrientPurpose(nutrient);
    final extra = need == null ? null : weekNutrientFocusLink(nutrient, need);
    if (extra == null || extra.isEmpty) return purpose;
    return '$purpose$extra';
  }

  /// 接在通用目的句后面、把「本周重点」讲清楚的那半句；与重点无关时返回 null。
  ///
  /// 中文直接接在句号后（「…日常修复。这周护关节，…」）；英文用前导空格隔开。
  String? weekNutrientFocusLink(String nutrient, String need) => switch (need) {
    'dog-joint' => switch (nutrient) {
      'minerals' => _t(
        '这一周的目标是护关节：钙磷比例是骨骼与关节的基础。',
        ' The goal this week is joint care: calcium and phosphorus ratios underpin bones and joints.',
      ),
      'protein' => _t(
        '这一周的目标是护关节：蛋白撑住关节周围的肌肉。',
        ' The goal this week is joint care: protein supports the muscles around the joints.',
      ),
      'fats' => _t(
        '这一周的目标是护关节：Omega-3 帮减轻关节的炎症反应。',
        ' The goal this week is joint care: omega-3 helps ease joint inflammation.',
      ),
      _ => null,
    },
    'dog-weight' || 'cat-weight' => switch (nutrient) {
      'energy' => _t(
        '这一周的目标是控体重：能量总量直接决定体重走向。',
        ' The goal this week is weight control: total energy decides the trend.',
      ),
      'fiber' => _t(
        '这一周的目标是控体重：膳食纤维增加饱腹感、帮控量。',
        ' The goal this week is weight control: fibre adds fullness and helps portion control.',
      ),
      'protein' => _t(
        '这一周的目标是控体重：蛋白保住肌肉，也更耐饿。',
        ' The goal this week is weight control: protein keeps muscle and stays filling.',
      ),
      _ => null,
    },
    'dog-coat' => switch (nutrient) {
      'fats' => _t(
        '这一周的目标是美毛：必需脂肪酸是皮毛的第一原料。',
        ' The goal this week is the coat: essential fatty acids are the first material for it.',
      ),
      'protein' => _t(
        '这一周的目标是美毛：毛发本身就是蛋白，皮肤更新也靠它。',
        ' The goal this week is the coat: hair is protein, and skin renewal needs it too.',
      ),
      'minerals' => _t(
        '这一周的目标是美毛：锌、硒和维生素 E 帮皮肤保持弹性。',
        ' The goal this week is the coat: zinc, selenium and vitamin E keep the skin elastic.',
      ),
      _ => null,
    },
    'dog-skin' || 'cat-skin' => switch (nutrient) {
      'fats' => _t(
        '这一周的目标是顾皮肤：亚油酸与 Omega-3 帮皮肤屏障。',
        ' The goal this week is skin: linoleic acid and omega-3 support the skin barrier.',
      ),
      'protein' => _t(
        '这一周的目标是顾皮肤：优质蛋白参与皮肤修复。',
        ' The goal this week is skin: quality protein supports repair.',
      ),
      'minerals' => _t(
        '这一周的目标是顾皮肤：锌和维生素 E 参与皮肤修复。',
        ' The goal this week is skin: zinc and vitamin E help repair.',
      ),
      _ => null,
    },
    'dog-active' || 'cat-active' => switch (nutrient) {
      'protein' => _t(
        '这一周的目标是跟上活动量：蛋白负责肌肉修复。',
        ' The goal this week is matching activity: protein handles muscle repair.',
      ),
      'energy' => _t(
        '这一周的目标是跟上活动量：能量要跟上运动消耗。',
        ' The goal this week is matching activity: energy should match the burn.',
      ),
      'fats' => _t(
        '这一周的目标是跟上活动量：脂肪酸提供持续的能量。',
        ' The goal this week is matching activity: fat supplies steady energy.',
      ),
      _ => null,
    },
    'cat-heart' => switch (nutrient) {
      'taurine' => _t(
        '这一周的目标是护心脏：牛磺酸是猫心脏的必需氨基酸。',
        ' The goal this week is heart health: taurine is essential for cats.',
      ),
      'fats' => _t(
        '这一周的目标是护心脏：Omega-3 参与心肌代谢。',
        ' The goal this week is heart health: omega-3 supports heart muscle metabolism.',
      ),
      _ => null,
    },
    'cat-urinary' => switch (nutrient) {
      'water' => _t(
        '这一周的目标是护泌尿：充足饮水帮泌尿系统冲刷。',
        ' The goal this week is urinary health: plenty of water helps flush the tract.',
      ),
      _ => null,
    },
    'cat-hairball' => switch (nutrient) {
      'fiber' => _t(
        '这一周的目标是化毛：纤维帮毛球随粪便排出。',
        ' The goal this week is hairballs: fibre helps them pass with stool.',
      ),
      _ => null,
    },
    'cat-digest' || 'dog-soft' => switch (nutrient) {
      'fiber' => _t(
        '这一周的目标是顾肠胃：纤维与易消化蛋白减轻肠道负担。',
        ' The goal this week is digestion: fibre and easy protein ease the gut.',
      ),
      _ => null,
    },
    'dog-small' => switch (nutrient) {
      'minerals' => _t(
        '这一周的目标是照顾小体型：骨骼密度靠钙磷比例。',
        ' The goal this week is small-breed support: bone density relies on calcium-phosphorus balance.',
      ),
      _ => null,
    },
    _ => null,
  };

  String weekNutritionSources(String sources) =>
      _english ? 'Sources: $sources' : '来源：$sources';

  /// 水分项里**唯一不来自食物**的来源（用户口径 2026-10-22：「水分里面不对吧，要喝水的
  /// 呀，怎么都是吃的」）——水分这一项的第一枚胶囊固定是它。
  ///
  /// 名称与来源列表里其它**食物名**同档：不写「日常饮水」这种描述性说法，直接叫
  /// 「饮用水」（用户口径 2026-10-22：「日常饮水不是食物名称吧？叫饮用水？」）。
  String get weekNutritionWaterSource => _english ? 'Drinking water' : '饮用水';

  String weekNutritionSourceDays(int days) =>
      _english ? 'Planned on $days days' : '搭配 $days 天';

  /// 营养卡片右上角的**每周参考量**（「每周约 840 g」）。
  ///
  /// 用户口径 2026-10-22：「需要在营养卡片里显示对应营养一周要多少 g」——单位跟着
  /// 营养项走（多数 `g`、水分 `ml`、能量 `kcal`），文案只负责包一层。
  String weekNutritionWeeklyAmount(String amount) =>
      _english ? 'About $amount a week' : '每周约 $amount';

  /// 营养图谱卡片的标题（扇形环图）。
  ///
  /// 用户口径 2026-10-22：「再底下加一个营养图谱……各占用了多少，扇形圆的那种」。
  String get weekNutritionChartTitle => _english ? 'Nutrition chart' : '营养图谱';

  String get weekNutritionSourceFallback => _english
      ? 'No specific source is listed in this week\'s food mix.'
      : '这一周的搭配未单独安排明确来源，不能据此判断是否充足。';

  /// 需求档在「本周重点」里的短名。
  String weekFocusLabel(String need) => switch (need) {
    'dog-active' || 'cat-active' => _t('高能', 'energy'),
    'dog-weight' || 'cat-weight' => _t('控体重', 'weight'),
    'dog-joint' => _t('护关节', 'joint care'),
    'dog-coat' => _t('美毛', 'coat'),
    'dog-small' => _t('小型犬', 'small breed'),
    'dog-skin' || 'cat-skin' => _t('低敏', 'skin'),
    'dog-soft' => _t('软食', 'soft food'),
    'dog-home' => _t('家常', 'everyday'),
    'dog-gentle' => _t('温和', 'gentle'),
    'cat-hairball' => _t('化毛', 'hairball'),
    'cat-heart' => _t('心脏', 'heart'),
    'cat-urinary' => _t('泌尿', 'urinary'),
    'cat-digest' => _t('肠胃', 'digestive'),
    _ => _t('均衡', 'balanced'),
  };

  // ------------------------------------------------------------ 线下购买门店
  /// 一天搭配详情页底部「去哪买」区块的标题（用户口径 2026-10-21：「详情页里面底下
  /// 没有推荐线下购买门店的入口」→「去哪买应该是个图标加标题，大一些」）。
  String get buyStoresTitle => _t('去哪买', 'Where to buy');

  // 数据源 2026-10-28 起改为服务端购买门店目录（`GET /furball_home/orders/buy_stores`）：
  // 平台合作门店是列表真源，高德只补电话 / 营业时间 / 门店图，因此文案不再写「来自高德地图」。
  String get buyStoresLoading => _t('正在查找附近门店…', 'Finding stores nearby…');

  String get buyStoresEmpty => _t(
    '附近暂时没有可购买的合作门店，换个定位再试',
    'No partner stores nearby. Try another location.',
  );

  String get buyStoresError =>
      _t('附近门店暂时打不开，稍后再试', 'Pet stores are unavailable right now.');

  String get buyStoresRetry => _t('重试', 'Retry');

  String get buyStoresSourceNote => _t(
    '门店信息来自煤球宠物合作门店，营业情况以门店为准',
    'Store data from Maqiu Home partner stores; opening details may change',
  );

  /// 门店行里的距离（米 → 「约 800 米 / 约 1.2 公里」）。
  String buyStoreDistance(int meters) {
    if (meters < 1000) {
      return _english ? '$meters m away' : '约 $meters 米';
    }
    final km = (meters / 1000).toStringAsFixed(1);
    return _english ? '$km km away' : '约 $km 公里';
  }

  /// 门店行读屏语义（门店名 · 地址）。
  String buyStoreSemantic(String name, String address) =>
      address.isEmpty ? name : '$name，$address';

  /// 搜索框提示语。
  ///
  /// 用户口径 2026-10-19（逐字）：「能不能吃里面的搜索框只能搜食物，不能搜宠物」——这一页的
  /// 搜索框现在**只过滤食物清单**，不再匹配宠物名与品种名（原先那排"切过去看"的候选已下线），
  /// 所以提示语也改成只举食物例子。换宠物走宠物卡上那枚按钮（弹出账号宠物清单）。
  ///
  /// 用户口径 2026-10-20（追记）：「去除能不能吃页面搜索框里面的拍照识别文案，现在搜索框
  /// 只能搜索」——搜索框里不再出现拍照相关信息（相机钮本身已搬到底部吸底栏那条独立入口），
  /// 提示语只保留"搜食物"这一条路；上一版「搜食物，或体验拍照」已撤掉。
  String get searchHint => _t('搜食物，看看能不能吃', 'Search a food');

  String get searchClearSemantic => _t('清空搜索', 'Clear search');

  // -------------------------------------------------------------- 拍照识别
  /// 底部吸底入口的标题。
  ///
  /// 用户口径 2026-10-21（逐字）：「实际作用是拍照识别宠物能不能吃」——旧文案
  /// 「拍照识别食物」只说了拍什么、没说要得到什么，听着不知道点它干嘛；改为
  /// 「拍照看能不能吃」（7 字，动作 + 结果一句说完，用户从候选里选定）。
  /// 拍照识别入口的**统一名称**（用户口径 2026-10-23：营养搭配页那枚、能不能吃页底部
  /// 吸底栏、搜索无结果时的按钮，三处入口都叫这个名）。
  ///
  /// 命名过程：先叫「拍照看能不能吃」（7 字，太长）→「拍照识别」（用户：「不知道干啥的呀，
  /// 识别什么呀」）→ 最终「拍照查食物」（5 字：动作 + 对象 + 目的）。
  String get scanEntryTitle => _t('拍照查食物', 'Scan food');

  /// 营养搭配页那枚入口的读屏语义：动作 + 对象 + 结果一次说完。
  String get scanEntryShortSemantic => _t(
    '拍照查食物，拍一张食物照片看看宠物能不能吃',
    'Scan a food photo to see whether the pet can eat it',
  );

  /// 每次拍照识别消耗的毛球数。
  ///
  /// 2026-10-20 用户口径：「拍照识别食物的页面，消耗毛球改为20」——15 → 20。底部入口的读屏
  /// 语义、确认按钮右上角的价格角标、余额不足提醒、确认读屏全都从这里取，UI 里没有第二份
  /// 硬编码，改这一处即可。
  static const scanCost = 20;

  /// 点「确认识别」时**只有毛球不足才弹**的提醒（用户口径 2026-10-20：
  /// 「点击确认识别又弹出了弹窗，去掉，应该只有毛球不足，点击确认识别才有提醒弹窗」）。
  String get scanInsufficientTitle => _t('毛球不足', 'Not enough Furballs');

  String scanInsufficientBody(int cost, int balance) => _t(
    '本次拍照识别需要 $cost 毛球，当前余额 $balance 毛球。先去充值，再回来识别吧。',
    'A scan costs $cost Furballs, but your balance is $balance. Top up, then scan again.',
  );

  String get scanInsufficientConfirm => _t('知道了', 'Got it');

  /// 全屏取景页上方的引导文案。
  String get scanCameraHint =>
      _t('把食物放在画面中间，光线亮一点', 'Center the food and keep it well lit');

  /// 快门**圆内**的动作文案（与创建宠物拍摄页一致）。
  String get scanCameraCapture => _t('拍摄', 'Capture');

  String get scanCameraShutterSemantic => _t('拍照', 'Take photo');

  /// 拍摄页确认态：右侧那枚确认按钮（**纯动作**，价格走角标）。
  ///
  /// 用户口径 2026-10-20 先要求「不要在按钮上方显示需要消耗多少毛球」（并进按钮文案那一版
  /// 曾写成「确认 · 15 毛球」），随后选**方案 C**：按钮回到纯动作「确认识别」，消耗做成
  /// 挂在按钮右上角的一枚小角标（见 [scanConfirmBadgeLabel]）。
  String get scanConfirmLabel => _t('确认识别', 'Scan');

  /// 确认按钮右上角那枚价格角标的文案（方案 C：角标里显示消耗 15 毛球）。
  String get scanConfirmBadgeLabel => _t('$scanCost毛球', '$scanCost Furballs');

  /// 确认按钮的读屏语义：动作 + 消耗一次读完（角标本身不参与朗读，避免重复）。
  String get scanConfirmSemantic =>
      _t('确认识别，本次消耗 $scanCost 毛球', 'Scan: $scanCost Furballs');

  /// 拍摄页确认态：左侧「重新拍摄」。
  String get scanRetakeLabel => _t('重新拍摄', 'Retake');

  /// 拍摄页点确认后的识别态文案。
  String get scanRecognizingTitle => _t('正在识别…', 'Recognising…');

  /// 识别结果页顶栏标题。
  ///
  /// 用户口径 2026-10-20（逐字）：「拍照识别食物结果页面，应该顶部标题是：拍照识别食物」。
  String get scanResultTitle => _t('拍照识别食物', 'Scan a food');

  /// 智能体没有返回「原因」时，结果页说明卡的兜底文案。
  String get scanFallbackNote => _t(
    '这次识别没有给出更多说明。第一次喂先给一小块，观察 24 小时有没有呕吐、软便或皮肤发红。',
    'No extra detail this time. Start with a small piece and watch for vomiting, loose stool or skin redness for 24 hours.',
  );

  /// 识别服务没有配置 Key 时的标题（只在开发构建缺少 dart-define 时出现）。
  String get scanNotConfiguredTitle =>
      _t('识别服务未配置', 'Scan service not configured');

  /// 识别服务没有配置 Key 时的说明。
  String get scanNotConfiguredBody => _t(
    '这次构建没有配置拍照识别服务，暂时没法识别。换上带识别配置的安装包后再试。',
    'This build has no scan service configured, so scanning is unavailable. Try a build with the scan configuration.',
  );

  /// 识别失败的弹窗标题。
  String get scanFailedTitle => _t('识别失败', 'Scan failed');

  /// 识别结果页「本次识别那只宠物」卡片的标题。
  ///
  /// 用户口径 2026-10-21：「就结论两个字吧」——标题只写「结论」，宠物名放下一行，
  /// 结论本身由行尾胶囊表达，标题不重复「能吃 / 不能吃」。
  ///
  /// 2026-10-23 再改（逐字）：「结论改为对象」——这张卡回答的是「这次识别的是哪只
  /// 宠物、它能不能吃」，标题改成「对象」（英文 Subject），不再写「结论」。
  String get scanTargetVerdictTitle => _t('对象', 'Subject');

  /// 识别失败的弹窗按钮。
  String get scanFailedConfirm => _t('再试一次', 'Try again');

  /// 识别失败弹窗的说明：按失败类型给一句**能照着做**的话，不甩技术错误。
  String scanFailedBody(PetFoodScanFailureKind kind) => switch (kind) {
    PetFoodScanFailureKind.notConfigured => scanNotConfiguredBody,
    PetFoodScanFailureKind.unauthorized => _t(
      '识别服务没有通过校验，请稍后再试；一直不行就联系客服。',
      'The scan service rejected the request. Try later, or contact support.',
    ),
    PetFoodScanFailureKind.timeout => _t(
      '识别超时了。网络慢或照片太大都会这样，换个网络、把食物拍近一点再试。',
      'The scan timed out. Check your network and get closer to the food, then try again.',
    ),
    PetFoodScanFailureKind.network => _t(
      '网络好像断开了，检查一下网络再试。',
      'The network looks down. Check your connection and try again.',
    ),
    PetFoodScanFailureKind.server => _t(
      '识别服务暂时不可用，过一会儿再试。',
      'The scan service is busy. Try again in a moment.',
    ),
    PetFoodScanFailureKind.badResponse => _t(
      '这次没认出照片里的食物。把食物放正、拍清楚一点再试。',
      "The food wasn't recognised. Center it, keep it sharp, and try again.",
    ),
    PetFoodScanFailureKind.cancelled => _t(
      '识别已取消，可以重新拍一张。',
      'Scan cancelled. Take another photo.',
    ),
  };

  // -------------------------------------------------------------- 结论档位
  /// 结论档在筛选胶囊与统计里的短名。
  ///
  /// 中间档 2026-10-19 从「需谨慎」压成「谨慎」（用户口径：「需谨慎，就改为谨慎两个字」）
  /// ——切换按钮前面加了三档图标，档名再长会在 360dp 窄屏上被挤掉。
  ///
  /// 2026-10-20 再改：用户口径「切换谨慎这个词太严重了，感觉就跟不能吃一样」→
  /// 中间档定名「注意」（仍是两个字，宽度不变）。它表达的是「能吃，但要注意份量与做法」，
  /// 语气与「能吃」并列时不会被读成否定；英文沿用 `Careful`（同一语义档，无需换词）。
  String verdictLabel(PetFoodVerdict verdict) => switch (verdict) {
    PetFoodVerdict.safe => _t('能吃', 'Safe'),
    PetFoodVerdict.caution => _t('注意', 'Careful'),
    PetFoodVerdict.danger => _t('不能吃', 'Never'),
  };

  // ---------------------------------------------------------------- 宠物卡
  /// 宠物卡右上角那枚「换宠物」按钮。
  String get switchAudienceLabel => _t('换宠物', 'Switch');

  /// 「换宠物」按钮与弹层入口的完整读屏语义。
  String get switchAudienceSemantic => _t('切换查看的宠物', 'Switch pet');

  /// 物种通用档的**副标题**：名字给物种，这一行说明它不是账号下某一只宠物。
  String get genericListLabel => _t('通用清单', 'Generic list');

  /// 「分享来的宠物」的那句来源标注（弹层行标题右侧的小标，宠物卡副标题也用它）。
  ///
  /// 文案与毛球小屋「切换宠物」弹层的 `HomeMessageCatalog.sharedPetTitle` **逐字一致**
  /// （用户口径 2026-10-20：「统一跟切换宠物一样的：xxx分享的宠物」）。[name] 是分享人
  /// 展示名；为空时只写「分享的宠物」。
  String sharedByLabel(String name) => name.trim().isEmpty
      ? _t('分享的宠物', 'Shared pet')
      : _t('$name分享的宠物', "$name's pet");

  /// 物种展示名（宠物卡上真实宠物没有品种时的回落）。
  String speciesName(HomePetSpecies species) => switch (species) {
    HomePetSpecies.cat => _t('猫咪', 'Cat'),
    HomePetSpecies.dog => _t('狗狗', 'Dog'),
    HomePetSpecies.unknown => _t('宠物', 'Pet'),
  };

  // ------------------------------------------------------------ 宠物选择器
  /// 账号下还没有宠物时，弹层里那一行提示。
  ///
  /// 用户口径 2026-10-16：这个弹层里**只有账号里有的宠物**、也没有搜索框，所以没有再
  /// 「按物种看通用清单」的入口；页面本身仍会在这种情况下兜底开出一份物种清单，不会空白。
  String get pickerEmptyPets => _t('账号下还没有宠物', 'No pets on this account yet');

  // ------------------------------------------------------------------ 空态
  String get searchEmptyTitle => _t('没查到这种食物', 'No such food here');

  String get searchEmptyCopy =>
      _t('换个叫法试试，或者直接拍照查食物。', 'Try another name, or scan the food directly.');

  /// 空态里那排「最常见的禁忌」小标题。
  String get searchEmptySuggestions => _t('最常见的禁忌', 'Common dangers');

  // -------------------------------------------------------------- 免责说明
  String get disclaimerTitle => _t('免责说明', 'Please note');

  /// 免责全文：顶栏那枚 info 图标点进去的**独立页**就渲染这一段（用户口径 2026-10-19：
  /// 「点击进入一个单独的页面，就跟协议一样」；2026-10-20：「最好就是一个图标」，内容补充了
  /// 数据来源与判定口径）。段落之间用空行分隔，页面上按段渲染。
  String get disclaimerCopy => _t(
    '这份清单参考国际兽医营养学与宠物毒理学的公开资料整理（猫、狗分开），并结合国内常见食材、'
        '家常做法与喂食习惯做过编辑。品种差异来自我们的品种级知识库；没有单独登记的品种，回落到'
        '猫 / 狗通用结论。\n\n'
        '这里的结论是猫狗的普遍口径，不是针对某一只宠物的诊断。「能吃」指去核去籽、切小块、'
        '只当零食的少量喂法；「注意」指个体差异大，第一次只喂一小口、观察 24 小时；「不能吃」'
        '请一口都不要给。\n\n'
        '能不能吃、吃多少，还要看它的品种、年龄、体重、既往病史与当下的肠胃状态；同一只宠物'
        '在不同身体状态下，耐受度也可能不同。\n\n'
        '中毒表现常见呕吐、腹泻、流口水、抽搐、精神萎靡。如果它已经吃下去了、并且出现了异常，'
        '请立刻联系宠物医院——不要靠这一页自行处理。食物图片来自包内素材，仅用于识别，不代表'
        '具体品牌或产品。\n\n'
        '本页结论均为一般性参考。您依据本页内容喂食或处理宠物的任何决定及由此产生的后果，'
        '由您自行承担；在法律法规允许的范围内，因使用或依赖本页内容而造成的任何损失，'
        '我们不承担责任。本页内容与执业兽医的意见不一致时，以执业兽医的意见为准。',
    'This list is compiled from public veterinary nutrition and pet-toxicology material (dogs '
        'and cats are handled separately), then edited around common foods, home cooking and '
        'feeding habits in China. Breed differences come from our breed-level knowledge base; '
        'breeds without a dedicated entry fall back to the general dog / cat verdict.\n\n'
        'The verdicts are general guidance, not a diagnosis for one animal. “Safe” means a small '
        'treat, pitted, seeded and cut up. “Careful” means individual tolerance varies — start '
        'with a tiny piece and watch for 24 hours. “Never” means do not feed any amount.\n\n'
        'How much is safe also depends on breed, age, weight, medical history and current '
        'digestion; the same pet can tolerate different amounts in different conditions.\n\n'
        'Common signs of poisoning are vomiting, diarrhoea, drooling, tremors and lethargy. If '
        'your pet has already eaten it and shows any of those signs, call your vet right away '
        'instead of relying on this page. Food photos are bundled assets used for identification '
        'only and do not represent any brand or product.\n\n'
        'The verdicts here are general reference only. Any decision you make based on this page, '
        'and any consequence of that decision, is your own responsibility. To the extent '
        'permitted by law, we accept no liability for any loss arising from the use of, or '
        'reliance on, this page. Where it differs from your veterinarian’s advice, follow your '
        'veterinarian.',
  );

  // ---------------------------------------------------------------- 食物详情
  // 「怎么喂」原先按结论档给三句共用文案（`howToFeed`）与危险档的误食提示
  // （`detailEmergencyCopy`），详情页拼在食物原因后面会读成两段模板：同档食物永远同一句。
  // 用户口径 2026-10-21：「只有上面的一段文案不同食物不同，下面那个第一次先给一小块都是
  // 一样的呢？再说应该只有一段，不要分两段，然后文案数根现在差不多」——喂法与误食处置
  // 已逐条并入 `data/pet_food_safety_catalog.dart` 的 `note`，这两个 getter 一并下线。

  /// 详情页底部「你的宠物」卡的标题。
  ///
  /// 用户口径 2026-10-20：「标题叫做我家宠物合适吗？去除下面的点能吃，这个应该就在每个宠物的
  /// 最右边，是能吃、谨慎、不能吃」——标题改第二人称更中性（分享来的宠物也读得通）；卡里只列
  /// 账号下的宠物，结论直接挂在每行最右边，不再有分组小标题与 tab 切换。
  String get detailMyPetsTitle => _t('你的宠物', 'Your pets');
}
