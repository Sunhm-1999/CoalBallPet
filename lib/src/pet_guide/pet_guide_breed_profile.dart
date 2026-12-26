/// 新手指南的**品种档案**：把一只宠物的品种归到类型档上（2026-10-20 重构）。
///
/// 输入是服务端落库的品种原文（可能是 `英国短毛猫-蓝白` / `金毛巡回犬-幼犬` 这种带毛色、
/// 带年龄档的写法），先走品种目录归一，再取主品种名（第一个 `-` 之前），最后按关键词表
/// 命中一个或多个 [PetGuideBreedTrait]。
///
/// 为什么允许命中多个档：一个品种常常同时属于两类（金毛＝长毛 + 大型，布偶＝大型 +
/// 长毛），只取一个会漏掉另一半真正重要的提醒。合并后每章最多两条专属卡
/// （[PetGuideBreedProfile.cardsFor]），不会把章节撑爆。
///
/// 目录里认不出的品种（服务端自由文案 / 用户自己填的）**不猜**：返回空档案，页面只显示
/// 物种通用内容，并在入口页提示「补上品种后能看到专属提醒」。
library;

import '../data/pet_breed_catalog.dart';
import 'pet_guide_breed_content.dart';
import 'pet_guide_breed_must_do.dart';
import 'pet_guide_models.dart';

/// 入口页模块标题用的**品种简称**：把展示名里的毛色 / 年龄段后缀去掉。
///
/// 例：`英国短毛猫-蓝白` → `英国短毛猫`，`British Shorthair - Blue and White` →
/// `British Shorthair`。只切第一个 `-`：目录里的毛色写成 `-蓝白`、英文写成
/// ` - Blue and White`，主品种名都在它之前（与 [petGuideBreedProfileFor] 取
/// `breedName` 的口径一致）；没有 `-` 的品种名（金毛巡回犬 / 萨摩耶）原样返回。
///
/// 为什么标题要收短：18dp 的一行标题在 320dp 窄屏只有约 280dp 宽，带毛色的长名
/// （尤其是英文）会被省略号截成半截，读起来不如主品种名干净。
String petGuideBreedTitleName(String displayLabel) =>
    displayLabel.split('-').first.trim();

/// 一只宠物的品种档案。
final class PetGuideBreedProfile {
  const PetGuideBreedProfile({
    required this.species,
    required this.traits,
    this.breedName,
  });

  final PetGuideSpecies species;

  /// 归一后的**主品种名**（中文，带毛色 / 年龄档的后缀已去掉）；认不出时为 null。
  final String? breedName;

  /// 命中的类型档（按优先级排列，最多两个）。
  final List<PetGuideBreedTrait> traits;

  /// 有没有任何专属内容。
  bool get hasTraits => traits.isNotEmpty;

  /// 入口页「新手必做」的三条。
  ///
  /// **品种优先**（用户口径 2026-10-21：「必做肯定是针对品种的，一定要符合品种」）：
  /// 目录里逐品种写了文案就取它（见 `pet_guide_breed_must_do.dart`）；目录没覆盖的
  /// 自由填写的品种才回落到类型档 [quickWins]；都没有时返回空，由页面回落
  /// `PetGuideContent.genericQuickWins`。
  List<String> get mustDos => petGuideBreedMustDosFor(breedName) ?? quickWins;

  /// 类型档兜底的三条「先做这几件事」。
  ///
  /// 按各档**轮转**取值（每个档先取第一条、再取第二条……）：一个品种常同时命中两档
  /// （金毛＝长毛 + 大型），顺序取满会让排在前面的档独占三条，另一档的关键动作
  /// （控体重护关节、饭后别剧烈运动）根本露不出来。
  List<String> get quickWins {
    final result = <String>[];
    var index = 0;
    while (result.length < 3) {
      var addedAny = false;
      for (final trait in traits) {
        final wins = petGuideBreedTraitContents[trait]!.quickWins;
        if (index >= wins.length) continue;
        addedAny = true;
        final win = wins[index];
        if (!result.contains(win)) result.add(win);
        if (result.length >= 3) return result;
      }
      if (!addedAny) return result;
      index++;
    }
    return result;
  }

  /// 某一章的品种专属卡（每个命中的类型档各一张，最多两张）。
  ///
  /// 顺序与 [traits] 一致：更特殊的档排在前面（如短鼻在小型犬之前），读者先看到
  /// 这一支品种最该注意的那条。
  List<PetGuideCard> cardsFor(PetGuideSectionId sectionId) => <PetGuideCard>[
    for (final trait in traits)
      ?petGuideBreedTraitContents[trait]!.cards[sectionId],
  ];
}

/// 取一只宠物的品种档案。
///
/// [breed] 是服务端落库原文，可为空；[species] 决定走犬表还是猫表。
PetGuideBreedProfile petGuideBreedProfileFor({
  String? breed,
  required PetGuideSpecies species,
}) {
  final raw = breed?.trim() ?? '';
  final canonical = petBreedCanonicalName(raw);
  final main = canonical.split('-').first.trim();
  final haystack = '${main.toLowerCase()} ${raw.toLowerCase()}';
  final traits = species.isCat
      ? _catTraitsFor(haystack)
      : _dogTraitsFor(haystack);
  return PetGuideBreedProfile(
    species: species,
    breedName: main.isEmpty ? null : main,
    traits: traits,
  );
}

/// 犬的匹配优先级：**从特殊到一般**。
///
/// 短鼻（呼吸风险最高）→ 短腿（椎间盘）→ 北方犬（精力与逃脱）→ 长毛（日常美容）→
/// 大型（关节与胃扭转）→ 小型（髌骨与低血糖）。一个品种最多取前两个命中的档。
const List<PetGuideBreedTrait> _dogTraitPriority = <PetGuideBreedTrait>[
  PetGuideBreedTrait.dogFlatFace,
  PetGuideBreedTrait.dogShortLeg,
  PetGuideBreedTrait.dogSled,
  PetGuideBreedTrait.dogLongCoat,
  PetGuideBreedTrait.dogLarge,
  PetGuideBreedTrait.dogSmall,
];

/// 猫的匹配优先级：折耳（软骨）→ 扁脸（呼吸与泪痕）→ 大型（HCM）→ 长毛（毛球）→
/// 易胖短毛（体重与泌尿）。
const List<PetGuideBreedTrait> _catTraitPriority = <PetGuideBreedTrait>[
  PetGuideBreedTrait.catFoldEar,
  PetGuideBreedTrait.catFlatFace,
  PetGuideBreedTrait.catLarge,
  PetGuideBreedTrait.catLongCoat,
  PetGuideBreedTrait.catChubby,
];

/// 各类型档的关键词（中文 + 英文小写）。
///
/// 只匹配**品种名里的特征词**，不依赖品种目录是否收录这一支——目录认不出、但名字里
/// 写着「柯基」的服务端文案，照样能拿到短腿犬的提醒。
const Map<PetGuideBreedTrait, List<String>> _traitKeywords =
    <PetGuideBreedTrait, List<String>>{
      PetGuideBreedTrait.dogFlatFace: <String>[
        '法斗',
        '法国斗牛',
        '巴哥',
        '八哥犬',
        '英国斗牛',
        '英斗',
        '拳师',
        '西施',
        '北京犬',
        '京巴',
        '波士顿梗',
        '牛头梗',
        '日本狆',
        'french bulldog',
        'pug',
        'english bulldog',
        'boxer',
        'boston terrier',
        'bull terrier',
        'shih tzu',
        'pekingese',
      ],
      PetGuideBreedTrait.dogShortLeg: <String>[
        '柯基',
        '腊肠',
        'corgi',
        'dachshund',
      ],
      PetGuideBreedTrait.dogSled: <String>[
        '萨摩耶',
        '哈士奇',
        '阿拉斯加',
        '松狮',
        '藏獒',
        '高加索',
        '秋田',
        '柴犬',
        '西伯利亚雪橇',
        'samoyed',
        'husky',
        'malamute',
        'chow chow',
        'tibetan mastiff',
        'caucasian',
        'akita',
        'shiba',
      ],
      PetGuideBreedTrait.dogLongCoat: <String>[
        '金毛',
        '边牧',
        '边境牧羊',
        '贵宾',
        '泰迪',
        '比熊',
        '博美',
        '银狐',
        '喜乐蒂',
        '古牧',
        '古代牧羊',
        '马尔济斯',
        '蝴蝶犬',
        '雪纳瑞',
        '约克夏',
        '阿富汗',
        '萨摩耶',
        'golden retriever',
        'border collie',
        'poodle',
        'bichon',
        'pomeranian',
        'japanese spitz',
        'shetland',
        'old english sheepdog',
        'maltese',
        'papillon',
        'schnauzer',
        'yorkshire',
        'afghan hound',
      ],
      PetGuideBreedTrait.dogLarge: <String>[
        '金毛',
        '拉布拉多',
        '德国牧羊',
        '德牧',
        '罗威纳',
        '杜宾',
        '大丹',
        '圣伯纳',
        '大白熊',
        '纽芬兰',
        '藏獒',
        '高加索',
        '阿拉斯加',
        '哈士奇',
        '萨摩耶',
        '松狮',
        '秋田',
        '拳师',
        'labrador',
        'german shepherd',
        'rottweiler',
        'doberman',
        'great dane',
        'saint bernard',
        'great pyrenees',
        'newfoundland',
        'alaskan malamute',
        'samoyed',
        'husky',
        'chow chow',
        'akita',
      ],
      PetGuideBreedTrait.dogSmall: <String>[
        '泰迪',
        '贵宾',
        '比熊',
        '吉娃娃',
        '博美',
        '马尔济斯',
        '蝴蝶犬',
        '银狐',
        '约克夏',
        '杰克罗素',
        '北京犬',
        '京巴',
        '西施',
        'poodle',
        'bichon',
        'chihuahua',
        'pomeranian',
        'maltese',
        'papillon',
        'yorkshire',
        'jack russell',
        'pekingese',
        'shih tzu',
      ],
      PetGuideBreedTrait.catFoldEar: <String>['折耳', 'scottish fold'],
      PetGuideBreedTrait.catFlatFace: <String>[
        '波斯',
        '异国短毛',
        '加菲',
        '喜马拉雅',
        '金吉拉',
        'persian',
        'exotic shorthair',
        'himalayan',
        'chinchilla',
      ],
      PetGuideBreedTrait.catLarge: <String>[
        '缅因',
        '布偶',
        '挪威森林',
        '西伯利亚猫',
        'maine coon',
        'ragdoll',
        'norwegian forest',
        'siberian',
      ],
      PetGuideBreedTrait.catLongCoat: <String>[
        '布偶',
        '波斯',
        '缅因',
        '金吉拉',
        '喜马拉雅',
        '挪威森林',
        '安哥拉',
        '狮子猫',
        '长毛',
        'ragdoll',
        'persian',
        'maine coon',
        'chinchilla',
        'himalayan',
        'norwegian forest',
        'angora',
      ],
      PetGuideBreedTrait.catChubby: <String>[
        '英短',
        '英国短毛',
        '美短',
        '美国短毛',
        '橘猫',
        '橘',
        '狸花',
        '奶牛',
        '三花',
        '蓝猫',
        '渐层',
        '田园',
        'british shorthair',
        'american shorthair',
        'orange',
        'tabby',
        'calico',
      ],
    };

List<PetGuideBreedTrait> _dogTraitsFor(String haystack) =>
    _traitsFor(haystack, _dogTraitPriority);

List<PetGuideBreedTrait> _catTraitsFor(String haystack) =>
    _traitsFor(haystack, _catTraitPriority);

/// 按优先级取最多两个命中的类型档。
List<PetGuideBreedTrait> _traitsFor(
  String haystack,
  List<PetGuideBreedTrait> priority,
) {
  final result = <PetGuideBreedTrait>[];
  for (final trait in priority) {
    final keywords = _traitKeywords[trait]!;
    if (keywords.any(haystack.contains)) {
      result.add(trait);
      if (result.length >= 2) break;
    }
  }
  return List<PetGuideBreedTrait>.unmodifiable(result);
}
