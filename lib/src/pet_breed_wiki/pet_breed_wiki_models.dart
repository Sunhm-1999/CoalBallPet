import '../config/app_config.dart';
import '../data/pet_breed_catalog.dart';

/// 「品种百科」里那三个榜单（搜索框下面那三枚）。
///
/// 榜单是**编辑口径**（哪些品种适合新手 / 需要更多陪伴 / 适合家庭），不是服务端字段，
/// 所以归属于词条表自己的数据（[PetBreedWikiEntry.lists]）——一个品种可以同时上多个榜。
enum PetBreedWikiList {
  /// 新手友好榜：性格稳、打理成本低。
  newbieFriendly,

  /// 陪伴需求榜：黏人或精力旺，需要主人投入更多时间。
  companion,

  /// 家庭适养榜：对小孩与其他成员更宽容。
  familyFit,
}

/// 词条里的一个标签（如「聪明」「少掉毛」）。
///
/// 中英各留一份并按**下标一一对应**：标签是短词，拆成两张表维护早晚会错位。
typedef PetBreedWikiTag = ({String zh, String en});

/// 一条品种词条。
///
/// **只存目录里没有的那部分**：性格介绍、标签、榜单归属。品种名、别名、头像、毛色全部由
/// `petBreedCatalog` 提供（AGENTS §59：同一份数据不写第二遍）。
final class PetBreedWikiEntry {
  const PetBreedWikiEntry({
    required this.breedName,
    required this.summary,
    required this.summaryEnglish,
    required this.tags,
    this.lists = const <PetBreedWikiList>[],
  });

  /// **主品种名**（如 `英国短毛猫`、`金毛巡回犬`）。
  ///
  /// 与目录对齐的口径（用户 2026-10-16）：「用的修改品种里面的品种数据，只不过不需要年幼的
  /// 和不同毛色，只要常见的」——所以这里写的是**毛色变体归并之后的主名**，不是目录里
  /// `英国短毛猫-蓝猫` 那一类带色号的条目名。主名到具体目录条目（取图 / 别名 / 毛色）的映射
  /// 由 [petBreedWikiBreeds] 一处给出，词条表里不再重复写条目名。
  final String breedName;

  /// 一句话介绍（一到两句：先讲它是什么样，再讲饲养上要注意什么）。
  final String summary;

  /// [summary] 的英文版；缺失时英文界面回落中文。
  final String summaryEnglish;

  /// 标签（3~5 个），按显示顺序给。
  final List<PetBreedWikiTag> tags;

  /// 上了哪几个榜（可以为空 = 只在全部列表里出现）。
  final List<PetBreedWikiList> lists;

  /// 按当前语言取介绍。
  String displaySummary(AppLanguage language) =>
      language == AppLanguage.english && summaryEnglish.isNotEmpty
      ? summaryEnglish
      : summary;

  /// 按当前语言取标签文本。
  List<String> displayTags(AppLanguage language) => <String>[
    for (final tag in tags)
      language == AppLanguage.english && tag.en.isNotEmpty ? tag.en : tag.zh,
  ];

  /// 是否上了某个榜（列表页的榜单筛选用它）。
  bool inList(PetBreedWikiList list) => lists.contains(list);
}

/// 一个**常见主品种**：主名 + 代表目录条目 + （可能有的）词条。
///
/// 页面上的一切都取自这三样：名字用 [name]（毛色变体归并后的主名），图片 / 别名 / 毛色用
/// [option]（该主名在目录里的**第一个**条目，即代表条目），介绍与标签用 [entry]。
final class PetBreedWikiBreed {
  const PetBreedWikiBreed({
    required this.name,
    required this.option,
    this.entry,
  });

  /// 主品种名（如 `英国短毛猫`）。
  final String name;

  /// 该主品种在目录里的代表条目（取图 / 别名 / 毛色）。
  final PetBreedOption option;

  /// 词条；`null` 表示这一支还没有介绍（卡片只显示名字与图）。
  final PetBreedWikiEntry? entry;

  /// 按当前语言取展示名：目录里有英文名就用英文名，否则回落主名。
  String displayName(AppLanguage language) {
    // 主名是**毛色变体归并后**的名字，目录条目的 `englishName` 是同一支的英文名，可以直接用。
    return language == AppLanguage.english && option.englishName.isNotEmpty
        ? option.englishName
        : name;
  }
}

/// 品种条目名 → **主品种名**：毛色 / 花纹变体归到主名（`英国短毛猫-蓝猫` → `英国短毛猫`，
/// `哈士奇-灰白` → `哈士奇`）。
///
/// 目录里用 `-` 连接「品种 + 色号」（`边境牧羊犬-咖啡/红棕`、`狸花猫-三花-幼猫`），主名一直是
/// 第一段，所以取第一个 `-` 之前的部分即可。
String petBreedWikiMainName(String breedName) => breedName.split('-').first;

/// 目录 → **常见主品种列表**（用户口径 2026-10-16：「用的修改品种里面的品种数据，只不过不需要
/// 年幼的和不同毛色，只要常见的」）。
///
/// 规则：
/// 1. 遍历共享的品种目录（＝建档页 / 宠物详情页「修改品种」用的那一份，两处不会漂）；
/// 2. **跳过幼年档**（[petBreedIsYoungStage]：`哈士奇-幼犬` 这些）；
/// 3. **按主名归并**（[petBreedWikiMainName]）：同一支的各个毛色变体只留**目录里第一个**条目
///    作代表（它自带图 / 别名 / 毛色），所以「英国短毛猫」只会出现一次，而不是蓝猫、蓝白、
///    金渐层各来一条；
/// 4. 顺序沿用目录顺序（犬在前、猫在后），页面不用再排。
///
/// 词条按主名索引（[PetBreedWikiEntry.breedName]）；没写词条的主品种 [PetBreedWikiBreed.entry]
/// 为 `null`，页面照常显示它的名字与图。
List<PetBreedWikiBreed> petBreedWikiBreeds(List<PetBreedWikiEntry> entries) {
  final byName = <String, PetBreedWikiEntry>{
    for (final entry in entries) entry.breedName: entry,
  };
  final order = <String>[];
  final representatives = <String, PetBreedOption>{};
  for (final option in petBreedCatalog) {
    if (petBreedIsYoungStage(option)) continue;
    final main = petBreedWikiMainName(option.name);
    final key = '${option.species.name}|$main';
    final existed = representatives[key];
    if (existed == null) {
      order.add(key);
      representatives[key] = option;
      continue;
    }
    // 同一主名再来一条时**优先留"裸名条目"**（名字恰好等于主名的那条）。
    //
    // 目录里变体并不总排在裸名后面（金毛是「-奶白色」在前、裸名在后，哈士奇则相反），
    // 而裸名条目才是这一支的"正统"名字：它带的别名是「金毛寻回犬 / 金毛」这种通用叫法，
    // 变体条目带的却是「奶白色金毛 / 金毛寻回犬-奶白色」（用户口径 2026-10-16：
    // 「为啥有的别名会是英文的，我不要哦，请你去根据品种修改」——别名要干净、要是通用叫法）。
    if (option.name == main && existed.name != main) {
      representatives[key] = option;
    }
  }
  return List<PetBreedWikiBreed>.unmodifiable(<PetBreedWikiBreed>[
    for (final key in order)
      PetBreedWikiBreed(
        name: petBreedWikiMainName(representatives[key]!.name),
        option: representatives[key]!,
        entry: byName[petBreedWikiMainName(representatives[key]!.name)],
      ),
  ]);
}

/// 主品种是否命中搜索词。
///
/// 命中口径直接复用目录自己的 [PetBreedOption.matches]（品种名 / 英文名 / 别名 / 毛色，含分段
/// 与全字两层模糊）：用户在品种选择页怎么搜，在这里就怎么搜，两处不会各有一套。介绍文字也扫
/// 一遍，这样「掉毛少」这类描述词也能捞到相关品种。
bool petBreedWikiBreedMatches(PetBreedWikiBreed breed, String query) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return true;
  if (breed.option.matches(needle)) return true;
  if (breed.name.toLowerCase().contains(needle)) return true;
  final entry = breed.entry;
  return entry != null && entry.summary.toLowerCase().contains(needle);
}

// ---------------------------------------------------------------- 适养能力图谱

/// 图谱的五个维度（照用户给的参考图：陪伴需求 / 掉毛程度 / 训练难度 / 护理难度 / 运动需求）。
enum PetBreedWikiAbility {
  /// 陪伴需求：需要主人投入多少时间。
  companion,

  /// 掉毛程度：家里掉毛的量级。
  shedding,

  /// 训练难度：建立规矩、学动作的难易。
  training,

  /// 护理难度：梳毛、洗澡、美容、清洁的开销。
  grooming,

  /// 运动需求：每天需要的活动量。
  exercise,
}

/// 档位（图谱里的「高 / 中 / 低」，也用在解读文案上）。
enum PetBreedWikiLevel { low, medium, high }

/// 一个品种在五个维度上的评分（每项 [minScore]~[maxScore]）。
final class PetBreedWikiAbilityScores {
  const PetBreedWikiAbilityScores({
    required this.companion,
    required this.shedding,
    required this.training,
    required this.grooming,
    required this.exercise,
  });

  /// 评分下界（图谱按这个值画最内圈）。
  static const int minScore = 1;

  /// 评分上界（图谱按这个值画最外圈）。
  static const int maxScore = 5;

  final int companion;
  final int shedding;
  final int training;
  final int grooming;
  final int exercise;

  int operator [](PetBreedWikiAbility ability) => switch (ability) {
    PetBreedWikiAbility.companion => companion,
    PetBreedWikiAbility.shedding => shedding,
    PetBreedWikiAbility.training => training,
    PetBreedWikiAbility.grooming => grooming,
    PetBreedWikiAbility.exercise => exercise,
  };

  /// 五个维度的评分（按 [PetBreedWikiAbility] 声明顺序，供画图用）。
  List<int> get values => <int>[
    for (final ability in PetBreedWikiAbility.values) this[ability],
  ];

  /// 评分落到哪一档：4~5 高 / 3 中 / 1~2 低。
  PetBreedWikiLevel levelOf(PetBreedWikiAbility ability) =>
      levelOfScore(this[ability]);

  /// 分数 → 档位（供解读文案复用）。
  static PetBreedWikiLevel levelOfScore(int score) {
    if (score >= 4) return PetBreedWikiLevel.high;
    if (score >= 3) return PetBreedWikiLevel.medium;
    return PetBreedWikiLevel.low;
  }
}

/// 从**词条已有的标签与榜单**派生适养能力图谱的评分。
///
/// 这样做的好处是：77 支品种**不用各自再写一份五维打分表**——标签本来就是按这些维度标的
/// （「掉毛多」「精力旺」「易训练」「需美容」……），榜单则补充了"陪伴"与"家庭适配"这两个
/// 编辑口径。规则集中在这一个函数里，将来要调只需改这里的加减。
///
/// 每项都夹在 [PetBreedWikiAbilityScores.minScore]~[maxScore] 之间；没有任何相关标签时取中值 3。
PetBreedWikiAbilityScores petBreedWikiAbilityScores(PetBreedWikiBreed breed) {
  final entry = breed.entry;
  final tags = <String>{
    for (final tag in entry?.tags ?? const <PetBreedWikiTag>[]) tag.zh,
  };
  final lists = entry?.lists ?? const <PetBreedWikiList>[];
  bool has(String tag) => tags.contains(tag);
  int clamp(int value) => value.clamp(
    PetBreedWikiAbilityScores.minScore,
    PetBreedWikiAbilityScores.maxScore,
  );

  // 陪伴需求：亲人 / 撒娇 / 粘人往上，独立 / 安静往下；上了「陪伴需求榜」再加一档。
  var companion = 3;
  if (has('粘人') || has('爱撒娇')) companion = 4;
  if (has('亲人')) companion = companion < 4 ? 4 : companion;
  if (has('独立')) companion -= 1;
  if (has('安静')) companion -= 1;
  if (lists.contains(PetBreedWikiList.companion)) companion += 1;

  // 掉毛程度：直接由标签给；长毛（需美容）按偏高一档算。
  var shedding = 3;
  if (has('少掉毛')) shedding = 1;
  if (has('需美容')) shedding = 4;
  if (has('掉毛多')) shedding = 5;

  // 训练难度：聪明 / 易训练往下（好学），有个性 / 独立 / 需经验往上（主意大）。
  var training = 3;
  if (has('聪明') || has('易训练')) training = 2;
  if (has('机警')) training -= 1;
  if (has('有个性') || has('独立')) training += 1;
  // 「倔强」也算训练难度上浮：2026-10 权威性审计把牛头梗的「易训练」改成「倔强」之后，
  // 若评分不认这个词，它的训练难度会从 2 变成 3（中间档），与"倔、不服强硬手段"不符。
  if (has('倔强')) training += 1;
  if (has('需经验')) training = 5;

  // 护理难度：要美容 / 要护理往上，易打理 / 爱干净往下。
  var grooming = 3;
  if (has('易打理') || has('爱干净')) grooming = 2;
  if (has('需护理')) grooming = 4;
  if (has('需美容')) grooming = 5;

  // 运动需求：精力旺 / 猎犬 / 牧羊犬往上，安静往下。
  var exercise = 3;
  if (has('安静')) exercise -= 1;
  if (has('活泼')) exercise = exercise < 4 ? 4 : exercise;
  if (has('猎犬') || has('牧羊犬')) exercise = exercise < 4 ? 4 : exercise;
  if (has('精力旺')) exercise = 5;

  return PetBreedWikiAbilityScores(
    companion: clamp(companion),
    shedding: clamp(shedding),
    training: clamp(training),
    grooming: clamp(grooming),
    exercise: clamp(exercise),
  );
}
