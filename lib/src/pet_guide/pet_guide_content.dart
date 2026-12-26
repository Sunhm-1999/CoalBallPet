/// 新手指南的内容入口：按**当前宠物 + 品种**取一版完整内容。
///
/// 页面只跟这里打交道（`PetGuideContent.of(subject)`），不直接 import 犬版 / 猫版 /
/// 品种类型档文件——将来若改成服务端下发，只换本文件里 `of` 的返回值来源，UI 层一行不动。
///
/// 2026-10-20 重构：从「按物种取一版」改成「物种通用版 + 品种专属卡」的组合。
/// 组合规则只在 [_buildForSubject] 一处：
/// * 物种通用版仍是 17 张卡（犬 / 猫各一份，见 `pet_guide_content_dog.dart`）；
/// * 品种专属卡按类型档追加到**每一章的最前面**（短鼻 / 短腿 / 长毛…，见
///   `pet_guide_breed_content.dart`），并统一带上「<品种名>专属」的 eyebrow；
/// * 每个品种组合一次后缓存（按物种 + 归一后的主品种名），build 里反复调用不会新建对象。
library;

import 'pet_guide_breed_profile.dart';
import 'pet_guide_content_cat.dart';
import 'pet_guide_content_dog.dart';
import 'pet_guide_models.dart';

abstract final class PetGuideContent {
  /// 取 [subject] 对应的那一版。
  ///
  /// 没有品种（物种通用档 / 认不出品种）时就是物种通用版；有品种时把该品种的专属卡
  /// 插到每章最前面。同一只宠物多次调用返回**同一个**不可变实例。
  static PetGuideVersion of(PetGuideSubject subject) {
    final profile = petGuideBreedProfileFor(
      breed: subject.breed,
      species: subject.species,
    );
    if (!profile.hasTraits) return ofSpecies(subject.species);
    final key = '${subject.species.name}|${profile.breedName ?? ''}';
    return _subjectVersions.putIfAbsent(
      key,
      () => _buildForSubject(subject.species, profile),
    );
  }

  /// 物种通用版（没有账号宠物 / 认不出品种时的兜底）。
  ///
  /// 返回的是**同一个**不可变实例（`PetGuideVersion` 的集合在构造时已经冻结），
  /// 所以每次 build 调用它都不会产生新对象，可以安全地放在 `build` 里。
  static PetGuideVersion ofSpecies(PetGuideSpecies species) =>
      species.isCat ? _cat : _dog;

  /// 认不出品种 / 没填品种时的「先做这几件事」。
  ///
  /// 入口页同一位置展示：有品种时用 `PetGuideBreedProfile.mustDos`（品种级文案优先），
  /// 认不出品种时用这三条最通用的新手动作，避免那一块空掉（空卡会让用户以为内容没加
  /// 载出来）。
  static List<String> genericQuickWins(PetGuideSpecies species) {
    return species.isCat
        ? const <String>[
            '砂盆数 = 猫数 + 1，先给它一个安静的小房间。',
            '到家头 48 小时不洗澡、不密集见客、不换粮。',
            '疫苗没打完不接触其他猫，窗户装好防护网。',
          ]
        : const <String>[
            '先把家排查一遍：电线、药品、有毒植物、带盖垃圾桶。',
            '到家头 48 小时只做吃饭、上厕所、睡觉三件事。',
            '七日换粮法，疫苗没打完不进犬只密集场所。',
          ];
  }

  static final PetGuideVersion _dog = petGuideDogVersion();
  static final PetGuideVersion _cat = petGuideCatVersion();

  /// 按「物种 + 主品种名」缓存的组合版本。
  static final Map<String, PetGuideVersion> _subjectVersions =
      <String, PetGuideVersion>{};

  static PetGuideVersion _buildForSubject(
    PetGuideSpecies species,
    PetGuideBreedProfile profile,
  ) {
    final base = ofSpecies(species);
    final eyebrow = '${profile.breedName}专属';
    return PetGuideVersion(
      species: species,
      coverAsset: base.coverAsset,
      sections: <PetGuideSection>[
        for (final section in base.sections)
          PetGuideSection(
            id: section.id,
            title: section.title,
            lead: section.lead,
            accent: section.accent,
            cards: <PetGuideCard>[
              for (final card in profile.cardsFor(section.id))
                _withEyebrow(card, eyebrow),
              ...section.cards,
            ],
          ),
      ],
    );
  }

  /// 给品种专属卡补上「<品种名>专属」的 eyebrow。
  ///
  /// 类型档内容是共享的（金毛和萨摩耶都会命中长毛档），所以品种名不能写死在内容表里，
  /// 只能在组合成某一版时补上。
  static PetGuideCard _withEyebrow(PetGuideCard card, String eyebrow) {
    return PetGuideCard(
      id: card.id,
      scope: card.scope,
      eyebrow: eyebrow,
      title: card.title,
      conclusion: card.conclusion,
      points: card.points,
      sources: card.sources,
      tip: card.tip,
      alert: card.alert,
    );
  }
}
