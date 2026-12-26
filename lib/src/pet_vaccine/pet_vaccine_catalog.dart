import '../config/app_config.dart';
import '../home/home_models.dart';
import 'pet_vaccine_models.dart';

/// 一只宠物「该打哪些疫苗」的唯一一份口径。
///
/// 用户口径 2026-10-28：日常护理 · 疫苗页要**按宠物的品种**把需要接种的疫苗列出来，
/// 由用户勾掉已经打过的。清单按三层拼出来：
///
/// 1. **物种**：猫与狗各有自己的核心疫苗（猫三联 / 犬四联）+ 狂犬，再各加
///    按风险决定的疫苗（猫白血病；犬窝咳、钩端螺旋体）；
/// 2. **品种**：短鼻犬、常社交的犬、常去户外的犬会把「建议」档抬上来；扁脸猫、
///    大型猫、折耳猫会拿到一句接种时的品种提示（呼吸 / 剂量 / 关节用药）；
/// 3. **年龄**：档案里有生日时给年龄档；幼猫（<1 岁）的猫白血病按「建议」处理。
///
/// 内容口径：以 WSAVA 2024 犬猫疫苗接种指南、AAHA 2022 犬疫苗指南、AAFP 2020
/// 猫疫苗指南，以及《动物防疫法》与各地养犬规定为准；只写「该打什么、按什么
/// 程序」，不写诊断与用药；具体品牌与间隔以疫苗说明书和医生意见为准（卡片底部
/// 有这句免责说明）。
///
/// 文案随语言切换（与 `care_knowledge.dart` 同一套做法：编辑内容不散落在页面里）。
PetVaccinePlan petVaccinePlanOf({
  required AppLanguage language,
  required HomePetSpecies species,
  required String? breed,
  required DateTime? birthDate,
  required DateTime now,
}) {
  final english = language == AppLanguage.english;
  final trimmedBreed = breed?.trim() ?? '';
  final ageMonths = _ageMonthsOf(birthDate, now);

  // 物种不明：清单只剩法规要求的狂犬，并提示先补齐档案（AGENTS §27：不猜物种）。
  if (species == HomePetSpecies.unknown) {
    return PetVaccinePlan(
      entries: <PetVaccineEntry>[_rabies(english)],
      subject: english ? 'your pet' : '它',
      speciesKnown: false,
      isCat: false,
      ageMonths: ageMonths,
    );
  }

  final isCat = species == HomePetSpecies.cat;
  final traits = _BreedTraits.of(trimmedBreed, isCat: isCat);
  final defaultSubject = isCat
      ? (english ? 'cat' : '猫咪')
      : (english ? 'dog' : '狗狗');
  final entries = isCat
      ? _catEntries(english: english, traits: traits, ageMonths: ageMonths)
      : _dogEntries(english: english, traits: traits);
  return PetVaccinePlan(
    entries: _sortedByRequirement(entries),
    subject: trimmedBreed.isEmpty ? defaultSubject : trimmedBreed,
    speciesKnown: true,
    isCat: isCat,
    ageMonths: ageMonths,
  );
}

/// 清单顺序：必打 → 建议 → 可选；同一档保持原本的排列（稳定排序）。
///
/// 品种把某一支从「可选」抬到「建议」时（如常社交的犬的窝咳），它要排到真正的
/// 「可选」前面，否则用户会在两支可选之间先读到一支更该打的。
List<PetVaccineEntry> _sortedByRequirement(List<PetVaccineEntry> entries) {
  final indexed = <({int index, PetVaccineEntry entry})>[
    for (var index = 0; index < entries.length; index++)
      (index: index, entry: entries[index]),
  ];
  indexed.sort((a, b) {
    final byRequirement = a.entry.requirement.index.compareTo(
      b.entry.requirement.index,
    );
    if (byRequirement != 0) return byRequirement;
    return a.index.compareTo(b.index);
  });
  return <PetVaccineEntry>[for (final item in indexed) item.entry];
}

/// 猫：猫三联（必打）→ 狂犬（必打）→ 猫白血病（幼猫建议，成年猫按风险）。
List<PetVaccineEntry> _catEntries({
  required bool english,
  required _BreedTraits traits,
  required int? ageMonths,
}) {
  // WSAVA 2024：FeLV 在流行地区对 1 岁以下幼猫按核心疫苗对待；成年纯室内
  // 单猫风险低，是否接种交给医生评估。清单没有更细的生活方式字段，因此这里
  // 只按年龄把幼猫抬到「建议」，不替成年猫做决定。
  final felvRecommended = ageMonths != null && ageMonths < 12;
  return <PetVaccineEntry>[
    PetVaccineEntry(
      key: 'cat_core',
      name: english ? 'Feline core (FVRCP)' : '猫三联',
      shortName: english ? 'FVRCP' : '猫三联',
      prevents: english
          ? 'Panleukopenia · herpesvirus · calicivirus'
          : '猫瘟 · 猫鼻气管炎（疱疹）· 杯状病毒',
      schedule: english
          ? 'Kittens: start at 6–8 weeks, one dose every 2–4 weeks '
                '(at least 3 doses; the last at 16 weeks or older). '
                'Booster at around 1 year, then every 3 years for low-risk '
                'cats — yearly for multi-cat or outdoor cats if your vet '
                'advises.'
          : '幼猫 6–8 周龄起，每 2–4 周 1 针（至少 3 针，最后一针不早于 '
                '16 周龄）；1 岁左右加强 1 针，之后低风险猫每 3 年 1 针，'
                '多猫 / 外出的猫按医生意见每年加强。',
      requirement: PetVaccineRequirement.core,
      breedNote: traits.foldEar
          ? (english
                ? 'Folded-ear cats often have joint issues — tell the vet '
                      'about any medicine they are on.'
                : '折耳猫常有关节问题，接种前把正在用的药和关节情况告诉医生。')
          : traits.flatFace
          ? (english
                ? 'Flat-faced cats have narrow airways and stress easily — '
                      'skip a heavy meal before the visit and wait the full '
                      '30 minutes afterwards.'
                : '扁脸猫鼻道窄，接种前后更容易应激；出发前别喂太饱，'
                      '留观满 30 分钟。')
          : traits.largeCat
          ? (english
                ? 'Big cats still get the dose on the label — it is not '
                      'scaled by body weight, so never reduce it yourself.'
                : '体型大的猫也按疫苗说明书打，剂量不按体重换算，别自行减量。')
          : '',
    ),
    _rabies(english),
    PetVaccineEntry(
      key: 'felv',
      name: english ? 'Feline leukemia' : '猫白血病疫苗',
      prevents: english ? 'Feline leukemia virus (FeLV)' : '猫白血病病毒（FeLV）',
      schedule: english
          ? 'Test for FeLV first; vaccinate only if negative. Primary course: '
                '2–3 doses 2–4 weeks apart (per label), a booster at around '
                '1 year, then yearly for cats at high risk. Indoor-only '
                'single cats are low risk — decide with your vet.'
          : '先做 FeLV 检测，阴性再接种：首年 2–3 针（按疫苗说明书），间隔 '
                '2–4 周；1 岁左右加强 1 针，之后高风险猫每年 1 针。'
                '纯室内单猫风险较低，多猫家庭或会外出的猫先和医生评估。',
      requirement: felvRecommended
          ? PetVaccineRequirement.recommended
          : PetVaccineRequirement.optional,
      breedNote: felvRecommended
          ? (english
                ? 'Cats under 1 year are at higher risk — worth deciding now.'
                : '1 岁以下的幼猫风险更高，建议现在就和医生定下来。')
          : '',
    ),
  ];
}

/// 狗：犬四联 / 六联（必打）→ 狂犬（必打）→ 犬窝咳 → 钩端螺旋体。
///
/// 犬窝咳的档位随品种 / 生活方式走：常寄养、常去狗公园或训练课的犬抬到「建议」；
/// 钩端螺旋体在国内通常建议接种（WSAVA 2024 对流行地区的犬按核心疫苗对待），
/// 户外犬另给一句风险提示。
List<PetVaccineEntry> _dogEntries({
  required bool english,
  required _BreedTraits traits,
}) {
  final kennelCoughRecommended = traits.social || traits.flatFace;
  return <PetVaccineEntry>[
    PetVaccineEntry(
      key: 'dog_core',
      name: english ? 'Canine core (DHPP)' : '犬四联 / 六联',
      shortName: english ? 'DHPP' : '四联/六联',
      prevents: english
          ? 'Distemper · parvovirus · adenovirus (infectious hepatitis) · '
                'parainfluenza; combination vaccines may add leptospirosis '
                'and more'
          : '犬瘟 · 细小 · 腺病毒（传染性肝炎）· 副流感；'
                '六联 / 八联通常再加钩端螺旋体等',
      schedule: english
          ? 'Puppies: start at 6–8 weeks, one dose every 2–4 weeks '
                '(at least 3 doses; the last at 16 weeks or older). '
                'Booster at 6–12 months, then every 3 years (follow the '
                'label).'
          : '幼犬 6–8 周龄起，每 2–4 周 1 针（至少 3 针，最后一针不早于 '
                '16 周龄）；6 个月–1 岁加强 1 针，之后每 3 年 1 针'
                '（以疫苗说明书为准）。',
      requirement: PetVaccineRequirement.core,
      breedNote: traits.flatFace
          ? (english
                ? 'Short-nosed dogs have narrow airways and stress easily — '
                      'pick a cool time of day and wait the full 30 minutes '
                      'afterwards.'
                : '短鼻犬呼吸道窄，接种前后更容易应激；选凉快的时段，'
                      '留观满 30 分钟。')
          : '',
    ),
    _rabies(english),
    PetVaccineEntry(
      key: 'kc',
      name: english ? 'Kennel cough' : '犬窝咳疫苗',
      shortName: english ? 'Kennel cough' : '犬窝咳',
      prevents: english
          ? 'Canine cough (parainfluenza · Bordetella)'
          : '犬窝咳（副流感病毒 · 支气管败血波氏杆菌）',
      schedule: english
          ? 'First course: one nasal dose, or two injectable doses 2–4 '
                'weeks apart; then yearly. A booster before boarding or '
                'training is reasonable.'
          : '首次接种：滴鼻型 1 针，或注射型 2 针（间隔 2–4 周）；'
                '之后每年 1 针。常寄养、去狗公园或训练课的犬，可在入住 / '
                '上课前加打 1 针。',
      requirement: kennelCoughRecommended
          ? PetVaccineRequirement.recommended
          : PetVaccineRequirement.optional,
      breedNote: traits.flatFace
          ? (english
                ? 'A short muzzle makes a cough harder to shake off — worth '
                      'discussing with your vet first.'
                : '短鼻犬呼吸道窄，咳嗽时更难受，建议和医生评估先打。')
          : traits.social
          ? (english
                ? 'If your dog boards, visits dog parks or attends training, '
                      'the risk is higher — yearly is worth discussing.'
                : '如果常去寄养、狗公园或训练课，窝咳风险更高，建议每年 1 针。')
          : '',
    ),
    PetVaccineEntry(
      key: 'lepto',
      name: english ? 'Leptospirosis' : '钩端螺旋体疫苗',
      shortName: english ? 'Lepto' : '钩端',
      prevents: english ? 'Leptospirosis (zoonotic)' : '钩端螺旋体病（人畜共患）',
      schedule: english
          ? 'Two doses 2–4 weeks apart in the first year, then yearly. '
                'Commonly recommended in China; skip the separate shot if the '
                'combination vaccine already includes leptospirosis.'
          : '首年 2 针（间隔 2–4 周），之后每年 1 针。国内通常建议接种；'
                '若六联 / 八联已含钩端，不必重复。',
      requirement: PetVaccineRequirement.recommended,
      breedNote: traits.outdoor
          ? (english
                ? 'Walks around water, grass or rodents raise the risk '
                      'further — worth vaccinating.'
                : '如果常去草地、水边，或会接触野鼠，钩端螺旋体风险更高，'
                      '建议接种。')
          : '',
    ),
  ];
}

/// 狂犬：猫狗共用一条，登记与办证通常都要这张免疫证明。
PetVaccineEntry _rabies(bool english) => PetVaccineEntry(
  key: 'rabies',
  name: english ? 'Rabies' : '狂犬疫苗',
  shortName: english ? 'Rabies' : '狂犬',
  prevents: english ? 'Rabies (zoonotic)' : '狂犬病（人畜共患）',
  schedule: english
      ? 'One dose from 3 months old, then yearly as local rules require. '
            'Recommended for both cats and dogs; the certificate is usually '
            'needed for pet registration.'
      : '满 3 月龄接种 1 针，之后按当地规定每年 1 针；猫狗都建议接种，'
            '办证通常需要这张免疫证明。',
  requirement: PetVaccineRequirement.core,
);

/// 品种关键词判定（与 `pet_breed_health_guide.dart` 同一套做法：按主品种名匹配）。
///
/// 只收「会影响疫苗选择 / 接种过程」的几类：短鼻、常社交、常户外、大型猫、扁脸猫、
/// 折耳猫。它是按品种常见生活方式做的轻量提示，不等于医学判断；品种库没收录或
/// 名字带毛色变体（`英国短毛猫-蓝猫`）也能命中。
final class _BreedTraits {
  const _BreedTraits({
    this.flatFace = false,
    this.social = false,
    this.outdoor = false,
    this.largeCat = false,
    this.foldEar = false,
  });

  static _BreedTraits of(String breed, {required bool isCat}) {
    if (breed.isEmpty) return const _BreedTraits();
    bool named(List<String> keys) => keys.any(breed.contains);
    if (isCat) {
      return _BreedTraits(
        foldEar: named(const <String>['折耳']),
        flatFace: named(const <String>['波斯', '异国短毛', '加菲', '喜马拉雅', '金吉拉']),
        largeCat: named(const <String>['缅因', '布偶', '挪威森林', '西伯利亚']),
      );
    }
    return _BreedTraits(
      flatFace: named(const <String>[
        '巴哥',
        '法斗',
        '法国斗牛',
        '英国斗牛',
        '英斗',
        '牛头梗',
        '拳师',
        '西施',
        '北京犬',
        '波士顿梗',
        '日本狆',
      ]),
      social: named(const <String>[
        '金毛',
        '拉布拉多',
        '边牧',
        '边境牧羊',
        '哈士奇',
        '阿拉斯加',
        '萨摩耶',
        '柴犬',
        '柯基',
        '杜宾',
        '德牧',
        '德国牧羊',
        '比熊',
        '泰迪',
        '贵宾',
        '雪纳瑞',
        '博美',
        '秋田',
        '中华田园犬',
      ]),
      outdoor: named(const <String>[
        '金毛',
        '拉布拉多',
        '哈士奇',
        '阿拉斯加',
        '德牧',
        '德国牧羊',
        '边牧',
        '边境牧羊',
        '萨摩耶',
        '杜宾',
        '秋田',
        '杰克罗素',
        '中华田园犬',
      ]),
    );
  }

  final bool flatFace;
  final bool social;
  final bool outdoor;
  final bool largeCat;
  final bool foldEar;
}

/// 档案生日 → 月龄；没填生日返回 null，未来日期按 0 处理。
int? _ageMonthsOf(DateTime? birthDate, DateTime now) {
  if (birthDate == null) return null;
  final birth = birthDate.toLocal();
  final today = now.toLocal();
  var months = (today.year - birth.year) * 12 + (today.month - birth.month);
  if (today.day < birth.day) months -= 1;
  return months < 0 ? 0 : months;
}
