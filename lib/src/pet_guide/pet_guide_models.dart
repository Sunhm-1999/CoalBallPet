/// 新手指南（毛球小屋宠物卡下方快捷入口的第一枚）的领域模型。
///
/// 两版内容（犬版 / 猫版）**骨架逐格同构**：都是 [PetGuideSectionId] 那四章、每章
/// 同样数量的卡。所以入口页的四张卡在两版之间位置不变、章节页的章号与卡数也一致，
/// 切换物种读起来是「同一页换了套内容」，而不是「跳到了另一个页面」
/// （页面见 `pages/pet_guide_page.dart` 的入口页与 `pages/pet_guide_section_page.dart`）。
///
/// 边界（AGENTS §7–§28）：这里是**纯数据**——没有 Provider、没有网络、没有副作用。
/// 内容本体在 `pet_guide_content_dog.dart` / `pet_guide_content_cat.dart`，
/// 两者共用同一批「犬猫同一句话」的卡（`pet_guide_content_shared.dart`），
/// 共用卡**只写一次**（改一处两版同时生效）。
library;

import 'package:flutter/material.dart';

import '../data/pet_sex.dart';
import '../home/home_models.dart';
import '../theme/pet_tokens.dart';

/// 指南物种。
///
/// 页面内**唯一**的物种维度。首页把它算好传进来（毛球小屋当前选中的那只），
/// 页内用户也可以自己切。换算只有调用点一处：
/// `PetRoomSpecies.cat → cat`，其余（狗 / 未知）→ [dog] —— 与小屋 / 学业 / 勋章墙
/// 那份物种兜底口径一致。
enum PetGuideSpecies {
  dog,
  cat;

  bool get isCat => this == PetGuideSpecies.cat;
}

/// 四个章节。声明顺序 ＝ 页面自上而下的顺序 ＝ [PetAssets.petGuideSectionDog] 的素材顺序。
enum PetGuideSectionId {
  /// 环境准备：到家前把安全的家准备好。
  environment,

  /// 科学饮食：选粮、换粮、喂食量、禁食清单。
  diet,

  /// 行为管理：正向强化、社会化、精力消耗、专属行为问题。
  behavior,

  /// 健康管理：疫苗、驱虫、体检、每日三看、立即就医。
  health,
}

/// 章节图标底座的配色档。
///
/// 枚举的是**用途**而不是色值（AGENTS §51：色值只定义一次，且由 token 给）：
/// 四个档位分别取首页快捷入口那一排已有的 `homeQuick*` 渐变对，用户从那一枚
/// 「新手指南」点进来，头图与外层入口同色才读成「同一个东西」。
enum PetGuideAccent {
  /// 暖橙（首页快捷入口「新手指南」那枚）。
  guide,

  /// 草绿（「能不能吃」那枚）。
  eat,

  /// 天蓝（「养宠政策」那枚）。
  policy,

  /// 紫（「品种百科」那枚）。
  breed;

  /// 图标底座渐变的**亮端**（上）。
  Color get start => switch (this) {
    PetGuideAccent.guide => PetColors.homeQuickGuideStart,
    PetGuideAccent.eat => PetColors.homeQuickEatStart,
    PetGuideAccent.policy => PetColors.homeQuickPolicyStart,
    PetGuideAccent.breed => PetColors.homeQuickBreedStart,
  };

  /// 图标底座渐变的**深端**（下）。
  Color get end => switch (this) {
    PetGuideAccent.guide => PetColors.homeQuickGuideEnd,
    PetGuideAccent.eat => PetColors.homeQuickEatEnd,
    PetGuideAccent.policy => PetColors.homeQuickPolicyEnd,
    PetGuideAccent.breed => PetColors.homeQuickBreedEnd,
  };
}

/// 一张要点卡对物种的适用范围。
///
/// [shared] 的卡在两版里都出现，但**只定义一次**（写在
/// `pet_guide_content_shared.dart` 里，两份版本各自引用同一个常量）——所以
/// 「七日换粮法」这类句子改一处，犬猫两版同时生效。
enum PetGuideScope {
  /// 犬猫同一句话。
  shared,

  /// 只出现在犬版。
  dogOnly,

  /// 只出现在猫版。
  catOnly,

  /// 只出现在**这一支品种**的版本里（2026-10-20 起按品种定制）。
  ///
  /// 与 [dogOnly] / [catOnly] 的区别：那两档是「物种通用内容」，这一档是
  /// `pet_guide_breed_content.dart` 按品种类型追加的卡（卡面显示品种名的 eyebrow）。
  breedOnly,
}

/// 一条要点的依据来源。
///
/// 只用来给卡片页脚那行来源小字取**展示名**，不做脚注编号（App 内不搞学术排版）。
enum PetGuideSource {
  /// 世界小动物兽医协会（WSAVA）全球营养指南等营养口径。
  nutrition,

  /// 美国动物医院协会（AAHA）生活方式照护 / 行为管理 / 牙科护理指南。
  aaha,

  /// 猫科动物环境需求指南（AAFP / ISFM）。
  catEnvironment,

  /// 伴侣动物寄生虫委员会（CAPC）寄生虫防控指南。
  parasite,

  /// 无恐惧医疗（Fear Free）行为与就医体验口径。
  fearFree,

  /// ASPCA 有毒植物 / 有毒食物库与宠物中毒热线。
  poison,

  /// 中国兽医协会犬猫疫苗免疫指南与《中华人民共和国动物防疫法》。
  chinaImmunization,

  /// 兽医急症通行红线（APCC 与临床通行做法）。
  emergency,

  /// 品种饲养指南与品种健康资料（按品种类型整理的照护口径）。
  ///
  /// 2026-10-20 起新手指南按**具体宠物 + 品种**定制，品种专属卡的关键数字与风险点
  /// （短鼻犬的呼吸、柯基的椎间盘、英短的 HCM 等）来自品种饲养指南，与上面几条
  /// 通用指南并列展示。展示名见 `PetGuideMessageCatalog.sourceName`。
  breedGuide,
}

/// 一张要点卡。
///
/// 写法口径：`conclusion` 必须是**可执行的一句话**（不写「要注意营养均衡」这类
/// 无法执行的句子）；`points` 是展开后逐条给的要点；`tip` 是「注意」级提示；
/// `alert` 是「要立刻就医」级红线（只在健康管理章出现，走 [PetColors.danger]）。
///
/// 全部字段 `final` + `const` 构造 + 构造时冻结集合（AGENTS §12：新状态类必须不可变）。
final class PetGuideCard {
  PetGuideCard({
    required this.id,
    required this.scope,
    required this.title,
    required this.conclusion,
    required List<String> points,
    List<PetGuideSource> sources = const [],
    this.tip,
    this.alert = false,
    this.eyebrow,
  }) : points = List.unmodifiable(points),
       sources = List.unmodifiable(sources);

  /// 稳定标识（同时用作展开状态的 key 与出图目标的 `ValueKey`）。
  final String id;

  /// 适用范围（决定卡面那枚状态点与 eyebrow 文案）。
  final PetGuideScope scope;

  /// 卡片标题（折叠态也显示）。
  final String title;

  /// 卡面标题上方那行小字（如「萨摩耶专属」）。
  ///
  /// 2026-10-20 按品种定制时新增：品种专属卡需要让读者一眼看出「这条是冲我这只来的」，
  /// 通用卡保持为空（不再像旧版那样给每张卡都挂「犬猫通用」胶囊）。
  final String? eyebrow;

  /// 一句话结论（折叠态显示，是这一屏的主要信息密度来源）。
  final String conclusion;

  /// 展开后的要点，逐条给动作。
  final List<String> points;

  /// 依据来源（页脚小字）。
  final List<PetGuideSource> sources;

  /// 「注意」级提示（暖金，可选）。
  final String? tip;

  /// 是否是要立刻就医的红线卡（[PetColors.danger] 呈现，只在健康管理章）。
  final bool alert;
}

/// 一个章节：序号 + 章名 + 一句导语 + 头图 + 卡列。
final class PetGuideSection {
  PetGuideSection({
    required this.id,
    required this.title,
    required this.lead,
    required this.accent,
    required List<PetGuideCard> cards,
  }) : cards = List.unmodifiable(cards);

  final PetGuideSectionId id;
  final String title;

  /// 章节导语（一句话说清这一章解决什么问题）。
  final String lead;

  /// 图标配色档（见 [PetGuideAccent]）。
  final PetGuideAccent accent;

  final List<PetGuideCard> cards;

  /// 章节序号（从 1 起，页面显示成 `01`~`04`）。
  ///
  /// ⚠ 只用于**展示**。头图取材不要用它，见 [iconAsset] 的参数说明。
  int get number => PetGuideSectionId.values.indexOf(id) + 1;

  /// 章节头图素材；素材表里没有这一格时返回 null（调用方退到兜底块）。
  ///
  /// [position] 是这一章在**本版 [PetGuideVersion.sections] 里的下标**（由页面按
  /// 遍历顺序传入），不是 [number]：素材登记表 `PetAssets.petGuideSectionDog` /
  /// `_Cat` 是按**列表顺序**排的（环境准备 / 科学饮食 / 行为管理 / 健康管理），
  /// 与枚举声明顺序是两件事——用 [number] 取值的话，将来谁调整了
  /// [PetGuideSectionId] 的声明顺序，头图就会静默错位（图换章，不报错）。
  String? iconAsset(PetGuideSpecies species, int position) {
    final assets = species.isCat
        ? PetAssets.petGuideSectionCat
        : PetAssets.petGuideSectionDog;
    if (position < 0 || position >= assets.length) return null;
    return assets[position];
  }
}

/// 一个物种的完整版本（犬版 / 猫版各一份）。
final class PetGuideVersion {
  PetGuideVersion({
    required this.species,
    required this.coverAsset,
    required List<PetGuideSection> sections,
  }) : sections = List.unmodifiable(sections);

  final PetGuideSpecies species;

  /// 封面横幅素材（见 [PetAssets.petGuideCoverDog] / [PetAssets.petGuideCoverCat]）。
  ///
  /// ⚠ 2026-10-19 入口页改版后**暂不显示**：首屏改成「标题 + 四张章节入口卡」，
  /// 16:9 封面会把四件事推到首屏之外。素材与字段都保留，供后续需要"封面位"时复用。
  final String coverAsset;

  final List<PetGuideSection> sections;
}

/// 这次指南是**给谁看的**：账号里的一只宠物，或没有宠物时的物种通用档。
///
/// 2026-10-20 重构：新手指南从「按物种分两版」改成「按当前宠物 + 品种定制」，与
/// 「能不能吃」同一套交互——进页默认当前宠物，页内可以换账号下别的宠物。这里只放
/// 展示与内容解析需要的值，不另存一份宠物档案（§16：数据仍以 `homePetsProvider` 为准）。
///
/// [isGeneric] 为 `true` 时是物种通用档：页面显示「通用指南」，不显示换宠物，也不
/// 追加品种专属卡（没有品种可依据）。
final class PetGuideSubject {
  const PetGuideSubject({
    required this.species,
    this.petId,
    this.name,
    this.breed,
    this.avatarUrl,
    this.sex = PetSex.unknown,
    this.sharedByDisplayName,
    this.isGeneric = false,
  });

  /// 账号宠物 → 指南主体。
  ///
  /// 物种换算只在这一处：`HomePetSpecies.cat → cat`，其余（狗 / 未知）→ [PetGuideSpecies.dog]，
  /// 与首页 `_petGuideSpecies` 的既有兜底保持一致。
  factory PetGuideSubject.fromHomePet(HomePet pet) {
    return PetGuideSubject(
      species: pet.species == HomePetSpecies.cat
          ? PetGuideSpecies.cat
          : PetGuideSpecies.dog,
      petId: pet.petId,
      name: pet.name,
      breed: pet.breed,
      avatarUrl: pet.avatarUrl,
      // 性别跟着档案走：宠物卡那枚头像与「能不能吃」/毛球小屋左上角是**同一款**
      // （性别底色 + 左下角性别徽章），性别缺了就会差一块（用户口径 2026-10-20）。
      sex: pet.sex,
      sharedByDisplayName: pet.sharedByDisplayName,
    );
  }

  /// 物种通用档（账号下一只宠物都没有 / 首页拿不到宠物档案时兜底）。
  const PetGuideSubject.generic({required this.species})
    : petId = null,
      name = null,
      breed = null,
      avatarUrl = null,
      // 物种通用档不是账号下的具体宠物，没有性别（头像不画徽章）。
      sex = PetSex.unknown,
      sharedByDisplayName = null,
      isGeneric = true;

  final PetGuideSpecies species;

  /// 宠物 id；物种通用档为 null。
  final String? petId;

  /// 宠物名；物种通用档为 null。
  final String? name;

  /// 服务端落库的品种原文（不归一：内容解析自己会归一，展示名由目录给）。
  final String? breed;

  /// 服务端头像地址；物种通用档为 null。
  final String? avatarUrl;

  /// 宠物性别：只服务顶部宠物卡那枚与「能不能吃」同款的头像（性别底色 + 左下角徽章）。
  ///
  /// 物种通用档为 [PetSex.unknown]（不画徽章）。
  final PetSex sex;

  /// 别人分享过来的宠物要标注分享人（与「能不能吃」同一口径）。
  final String? sharedByDisplayName;

  /// 是否物种通用档。
  final bool isGeneric;

  /// 去掉空白后的品种原文；没填品种时为 null。
  String? get trimmedBreed {
    final value = breed?.trim();
    return (value == null || value.isEmpty) ? null : value;
  }

  @override
  bool operator ==(Object other) {
    return other is PetGuideSubject &&
        other.species == species &&
        other.petId == petId &&
        other.name == name &&
        other.breed == breed &&
        other.avatarUrl == avatarUrl &&
        other.sex == sex &&
        other.sharedByDisplayName == sharedByDisplayName &&
        other.isGeneric == isGeneric;
  }

  @override
  int get hashCode => Object.hash(
    species,
    petId,
    name,
    breed,
    avatarUrl,
    sex,
    sharedByDisplayName,
    isGeneric,
  );
}
