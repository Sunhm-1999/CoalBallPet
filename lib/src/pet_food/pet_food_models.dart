import '../config/app_config.dart';
import '../data/pet_sex.dart';
import '../home/home_models.dart';

/// 一种食物对某种宠物的**安全结论**。
///
/// 三档是全页唯一的分类轴：列表分组、筛选胶囊、统计与状态色都按它走。
enum PetFoodVerdict {
  /// 可以吃（按条目说明的方式与份量）。
  safe,

  /// 需谨慎：能吃但有前提（去核 / 熟透 / 限量 / 只看人类食用品种）。
  caution,

  /// 不能吃：猫狗都应绝对避免。
  danger,
}

/// 食物所属的大类。
///
/// 页面上只作行内的一枚次要标签（真正的分组轴是 [PetFoodVerdict]）；留成结构化字段
/// 是为了将来按「水果 / 蔬菜 / 植物」这类维度做二次筛选时不用重排数据表。
enum PetFoodCategory {
  fruit,
  vegetable,
  meat,
  seafood,
  eggDairy,
  grain,
  nut,
  snack,
  drink,
  plant,
  other,
}

/// 「能不能吃」知识库里的一项食物。
///
/// **一条数据同时带猫与狗两档结论**（[dogVerdict] / [catVerdict]）：同一种食物在两个
/// 物种下的答案常常相反（牛油果、百合、木糖醇），拆成两张表会让「切换宠物」时同一行
/// 文案在两个物种下各写一遍、早晚漂掉。原因说明也只有一份（[note] / [noteEnglish]），
/// 措辞按「两档都成立」写，物种差异由结论档位本身表达。
///
/// 名称与说明都是**用户可见文案**，因此中英各留一份（AGENTS §27）；[name] / [aliases]
/// 同时是搜索用的匹配文本（[matches]），任何语言下都不变——与品种目录
/// `PetBreedOption` 的落库值 / 展示名分工同口径。
final class PetFoodItem {
  const PetFoodItem({
    required this.id,
    required this.name,
    required this.englishName,
    required this.category,
    required this.dogVerdict,
    required this.catVerdict,
    required this.note,
    required this.noteEnglish,
    this.aliases = const <String>[],
  });

  /// 稳定标识：列表行的 `ValueKey` 用，不随文案改名而漂。
  final String id;

  /// 中文名（同时是中文搜索的匹配文本）。
  final String name;

  /// 英文名；英文界面下的展示名，也是英文搜索的匹配文本。
  final String englishName;

  final PetFoodCategory category;

  /// 对**狗**的结论。
  final PetFoodVerdict dogVerdict;

  /// 对**猫**的结论。
  final PetFoodVerdict catVerdict;

  /// 中文原因说明（一到两句，说清「为什么」与必要前提）。
  final String note;

  /// 英文原因说明；缺失时英文界面回落 [note]。
  final String noteEnglish;

  /// 其它可搜写法（俗称、商品名、拆分写法）。
  final List<String> aliases;

  /// 该条目在某一物种下的结论。
  ///
  /// [HomePetSpecies.unknown]（服务端没给物种 / 老数据）与狗同档：狗的禁忌面比猫宽，
  /// 认不出物种时给更保守的那一档，不假装知道。
  PetFoodVerdict verdictFor(HomePetSpecies species) =>
      species == HomePetSpecies.cat ? catVerdict : dogVerdict;

  /// 展示名按当前语言取（英文名单条缺失时回落中文名）。
  String displayName(AppLanguage language) =>
      language == AppLanguage.english && englishName.isNotEmpty
      ? englishName
      : name;

  /// 原因说明按当前语言取（英文说明缺失时回落中文）。
  String displayNote(AppLanguage language) =>
      language == AppLanguage.english && noteEnglish.isNotEmpty
      ? noteEnglish
      : note;

  /// 模糊匹配：**整串包含** → **全字包含**（查询里每个字符都在可搜文本里出现过，
  /// 顺序不限）。
  ///
  /// 与品种目录 `PetBreedOption.matches` 的前两层同构，但**不带第三层之前的「分段命中」
  /// 与毛色特例**——那一层服务的是「品种词 + 毛色词」这种结构化名字，食物名里没有对应
  /// 结构，照搬只会把「葡萄」和「葡萄干」之外的东西也捞进来。全字包含这一层保留，
  /// 是因为用户常把名字记串（「巧可力」能捞到「巧克力」）。
  bool matches(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    final haystacks = _searchHaystacks;
    if (haystacks.any((haystack) => haystack.contains(needle))) return true;

    // 全字包含只对**两个字符及以上**生效：单字查询上一层已经覆盖，再放宽没有区分度。
    final characters = needle.runes
        .map(String.fromCharCode)
        .where((character) => character.trim().isNotEmpty)
        .toList(growable: false);
    if (characters.length < 2) return false;
    return characters.every(
      (character) => haystacks.any((haystack) => haystack.contains(character)),
    );
  }

  /// 本项的全部可搜文本（小写）：中文名、英文名与别名。
  List<String> get _searchHaystacks => <String>[
    name.toLowerCase(),
    englishName.toLowerCase(),
    for (final alias in aliases) alias.toLowerCase(),
  ];
}

/// 页面顶部「这份清单是给谁看的」——当前选中的宠物。
///
/// 三种来源，切换后整页（统计、分组、搜索命中）都跟着换：
///
/// 1. **账号下的某一只宠物**（[PetFoodAudience.fromHomePet]，「换宠物」弹层里选的就是它们）；
/// 2. **按品种看**（[PetFoodAudience.fromBreed]）：用户在页面顶部搜索框里搜一个品种
///    （如「金毛」「布偶猫」），不必先有这只宠物就能看它的通用清单；
/// 3. **物种通用档**（[PetFoodAudience.generic]）：账号下一只宠物都没有时的兜底，
///    保证这一页不会开成空白（它不出现在「换宠物」弹层里，见用户口径 2026-10-16）。
final class PetFoodAudience {
  const PetFoodAudience({
    required this.id,
    required this.name,
    required this.species,
    this.breed,
    this.avatarUrl,
    this.sex = PetSex.unknown,
    this.sharedByDisplayName,
    this.isGeneric = false,
    this.isOwner = false,
    this.weightKg,
  });

  /// 从服务端宠物档案构造（账号下的宠物）。
  factory PetFoodAudience.fromHomePet(HomePet pet) {
    return PetFoodAudience(
      id: pet.petId,
      name: pet.name,
      species: pet.species,
      breed: pet.breed,
      avatarUrl: pet.avatarUrl,
      // 性别跟着档案走：宠物卡那枚头像与毛球小屋左上角**同一款**（性别底色 +
      // 左下角性别徽章），性别缺了就会差一块。
      sex: pet.sex,
      // 别人分享过来的宠物要把分享人一起带上（用户口径 2026-12-03：「能不能吃的换宠物里，
      // 应该跟毛球小屋，切换宠物一样，会标注这个是分享宠物」）——弹层与宠物卡都靠它标注。
      sharedByDisplayName: pet.sharedByDisplayName,
      // 体重与所有权都取服务端档案：体重决定份量，所有权决定能不能在页内改体重
      // （2026-10-27 口径：改体重仅宠物所有者；分享宠物只读展示）。
      weightKg: pet.weightKg,
      isOwner: pet.relationship == HomePetRelationship.owner,
    );
  }

  /// 从品种目录构造（页面顶部搜品种选中的那一支）。
  ///
  /// [breedName] 必须是目录里的**落库名**（`PetBreedOption.name`）：要按它反查素材、
  /// 别名与展示名，自由文本会在切换时漂。
  factory PetFoodAudience.fromBreed({
    required String breedName,
    required HomePetSpecies species,
  }) {
    return PetFoodAudience(
      id: '$breedIdPrefix$breedName',
      name: breedName,
      species: species,
      breed: breedName,
      isGeneric: true,
    );
  }

  /// 物种通用档（名字取物种名，副标题是「通用清单」）。
  const PetFoodAudience.generic({required this.species})
    : id = species == HomePetSpecies.cat ? genericCatId : genericDogId,
      name = '',
      breed = null,
      avatarUrl = null,
      // 品种档 / 物种通用档都不是账号下的具体宠物，没有性别（头像不画徽章）。
      sex = PetSex.unknown,
      // 物种通用档不是某一只具体宠物，自然没有分享人。
      sharedByDisplayName = null,
      isGeneric = true,
      isOwner = false,
      weightKg = null;

  /// 品种档 id 的前缀（`breed:金毛巡回犬`）。
  ///
  /// 品种档不在账号清单里，靠 id 前缀与会话内的选中态对上号（见页面
  /// `_resolveAudience`）。
  static const String breedIdPrefix = 'breed:';

  /// 物种通用档的稳定 id（也是列表 `ValueKey` 的后缀）。
  static const String genericDogId = 'generic:dog';
  static const String genericCatId = 'generic:cat';

  final String id;

  /// 宠物名 / 品种名；物种通用档是空串（展示名改由物种文案给，见
  /// `petFoodAudienceName`）。
  final String name;

  final HomePetSpecies species;

  /// 品种：账号宠物是服务端落库值，品种档是目录里的落库名，物种通用档为 null。
  final String? breed;

  /// 宠物头像地址；非账号宠物为 null（用物种素材 / 爪印兜底）。
  final String? avatarUrl;

  /// 宠物性别（账号宠物取档案值；品种档 / 物种通用档为 [PetSex.unknown]）。
  ///
  /// 只服务头像：宠物卡那枚与毛球小屋左上角**同一款**（性别底色 + 左下角性别徽章）。
  final PetSex sex;

  /// 分享人展示名（`HomePet.sharedByDisplayName`）；账号自己的宠物与品种 / 物种档都是 `null`。
  ///
  /// 有值 ⇒ 这只是**别人分享过来的宠物**，界面在副标题上标一句「由 XX 分享」（用户口径
  /// 2026-12-03）。
  final String? sharedByDisplayName;

  /// 是否**不是**账号下某一只具体宠物（品种档与物种通用档都为真）。
  final bool isGeneric;

  /// 当前用户是否是这只宠物的**所有者**（品种档 / 物种通用档恒为 `false`）。
  ///
  /// 2026-10-27 起体重存在服务端，而「改体重」接口只允许所有者调用；「能不能吃」页
  /// 用它在分享宠物上隐藏「补体重 / 修改」入口，只读展示服务端下发的体重。
  final bool isOwner;

  /// 宠物**当前体重**（kg，一位小数）；`null` = 服务端档案未填写（品种档 / 通用档也是 null）。
  ///
  /// 页面用它算份量、显示「参考数据」那一行；保存成功后由 `homePageStateProvider`
  /// 回写 HomePet，这里会随重建拿到新值，不再读本机 SharedPreferences。
  final double? weightKg;

  /// 是否是「按品种看」那一档。
  bool get isBreed => id.startsWith(breedIdPrefix);

  /// 该受众在某条目下的结论。
  PetFoodVerdict verdictOf(PetFoodItem item) => item.verdictFor(species);
}
