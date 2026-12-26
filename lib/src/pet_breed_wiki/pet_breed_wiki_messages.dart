import '../config/app_config.dart';
import '../data/pet_breed_catalog.dart';
import 'pet_breed_wiki_models.dart';

/// 「品种百科」页全部用户可见文案的单一目录（中英双语）。
///
/// 品种名、别名、毛色**不在这里**——那些是目录（`petBreedCatalog`）里的数据，展示时走
/// `displayName(language)` / `hairColorDisplayName(language)`，改名一处生效。
final class PetBreedWikiMessageCatalog {
  const PetBreedWikiMessageCatalog(this.language);

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  String _t(String zh, String en) => _english ? en : zh;

  // ------------------------------------------------------------------ 页面
  String get pageTitle => _t('品种百科', 'Breed wiki');

  /// 顶栏最右边那枚免责说明图标的独立页（用户口径 2026-12-03：「能不能吃和品种百科页面标题的
  /// 最右边都要加一个免责说明」→ 2026-10-20「最好就是一个图标」）。内容口径：品种资料与健康
  /// 建议的数据来源、能力图谱的推导方式、个体差异与不替代兽医的免责声明。
  String get disclaimerTitle => _t('免责说明', 'Please note');

  String get disclaimerCopy => _t(
    '这一页的品种资料、性格特点与饲养建议，参考国际通行的犬猫品种标准、兽医营养与预防医学的'
        '公开资料整理，并结合国内常见养宠场景做过编辑；品种图与插画来自我们自己的素材库。\n\n'
        '「能力图谱」由词条标签与榜单类型推导；「健康建议」按品种类型（短鼻、短腿、长毛等）'
        '整理，讲的都是这个品种常见的样子，不是对某一只宠物的检测结果。\n\n'
        '同一品种的不同个体，在性格、健康与耐受度上都可能差得很远。这些内容只是一般性参考，'
        '不构成诊断、用药或训练建议；具体的饮食、健康与行为问题，请以兽医或专业训练师的意见为准。'
        '\n\n'
        '您依据本页内容做出的任何决定及由此产生的后果，由您自行承担；在法律法规允许的范围内，'
        '因使用或依赖本页内容而造成的任何损失，我们不承担责任。本页内容与执业兽医或专业训练师'
        '的意见不一致时，以其意见为准。',
    'The breed profiles, temperament notes and care tips here are compiled from widely used '
        'canine / feline breed standards and public veterinary nutrition and preventive-care '
        'material, then edited for common pet-keeping situations in China. Breed artwork comes '
        'from our own asset library.\n\n'
        'The ability chart is derived from our tags and list membership. Health notes are grouped '
        'by breed type (flat-faced, short-legged, long-haired and so on): they describe how the '
        'breed usually is, not the result of any test on your own pet.\n\n'
        'Individuals of the same breed can differ widely in temperament, health and tolerance. '
        'This is general reference only — not a diagnosis, prescription or training plan. For '
        'anything about diet, health or behaviour, follow your vet or a professional trainer.'
        '\n\n'
        'Any decision you make based on this page, and any consequence of that decision, is '
        'your own responsibility. To the extent permitted by law, we accept no liability for '
        'any loss arising from the use of, or reliance on, this page. Where it differs from '
        'your veterinarian’s or trainer’s advice, follow them.',
  );

  /// 搜索框提示语（截图口径：「搜索品种名称 / 别名」）。
  String get searchHint => _t('搜索品种名称 / 别名', 'Search a breed or nickname');

  String get searchClearSemantic => _t('清空搜索', 'Clear search');

  /// 三个分类胶囊的名字。
  ///
  /// 用户口径 2026-12-03：原来叫「新手友好榜 / 陪伴需求榜 / 家庭适养榜」，这一版去掉「榜」
  /// 字、换成更好读的一组（逐字：「现在品种百科里面的有三个榜，你能不能换个好点的名词」）：
  /// - 「陪伴需求榜」最别扭——「需求榜」容易被读成「谁最需要陪伴」的排行，而这一档里既有
  ///   黏人的也有精力旺的（见 [PetBreedWikiList.companion] 的定义），换成「高陪伴」；
  /// - 「家庭适养」的「适养」偏书面，换成「家庭友好」，与「新手友好」成对；
  /// - 去掉「榜」之后它们是**分类标签**而不是排行榜（数据本来就是编辑口径的分类，不是打分
  ///   排名，见 `pet_breed_wiki_models.dart` 的枚举注释）。
  String listLabel(PetBreedWikiList list) => switch (list) {
    PetBreedWikiList.newbieFriendly => _t('新手友好', 'Good for beginners'),
    PetBreedWikiList.companion => _t('高陪伴', 'Needs lots of company'),
    PetBreedWikiList.familyFit => _t('家庭友好', 'Good with families'),
  };

  /// 名次标签（TOP·1 / TOP 4）。
  String listTopLabel(int rank) => _t('TOP·$rank', 'TOP $rank');

  /// 领奖台卡片上的按钮。

  /// 榜单页顶部那句副标题：一句话说清**这个分类是按什么挑的**（用户口径 2026-10-19：
  /// 榜单页照电商榜单那种排版——左边大字、右边图标）。
  String listCaption(PetBreedWikiList list) => switch (list) {
    PetBreedWikiList.newbieFriendly => _t(
      '性格稳、打理省心的品种',
      'Calm, low-maintenance breeds',
    ),
    PetBreedWikiList.companion => _t(
      '黏人或精力旺、需要更多陪伴的品种',
      'Breeds that want more of your time',
    ),
    PetBreedWikiList.familyFit => _t(
      '对小孩和家人更宽容的品种',
      'Breeds that suit families',
    ),
  };

  /// 物种 Tab 的名字（汪星人 / 喵星人）。
  String speciesTabLabel(PetBreedSpecies species) => switch (species) {
    PetBreedSpecies.dog => _t('汪星人', 'Dogs'),
    PetBreedSpecies.cat => _t('喵星人', 'Cats'),
  };

  /// 卡片右上角那枚「详情 ›」。
  String get entryDetailLabel => _t('详情', 'Details');

  String entryDetailSemantic(String breed) =>
      _t('查看$breed的详情', 'See details for $breed');

  /// 列表卡左上角那枚「在养」小胶囊（用户口径 2026-10-19：「该卡左上角加一枚在养小徽标」）。
  ///
  /// 只出现在**账号里养着这一支**的品种卡上（同主名、不同毛色合并，见
  /// `petBreedWikiMineIndex`）；它是归属标识，不随图谱 / 榜单变化。
  String get mineBadge => _t('在养', 'With you');

  // ------------------------------------------------------------------ 空态
  String get emptyTitle => _t('没找到这个品种', 'No breed matches');

  String get emptyCopy => _t(
    '换个叫法试试，比如「柯基」「英短」；目前收录的是常见犬猫品种。',
    'Try another name, such as “corgi”. The wiki covers common dog and cat breeds.',
  );

  // ---------------------------------------------------------------- 详情页
  // ------------------------------------------------------ 详情页：饲养建议那一块

  /// 详情页那一块卡的标题（用户口径 2026-10-16：不一定要叫「简介」）。
  ///
  /// 2026-10-19 真机口径（逐字）：「品种百科里面的适养建议文案不对吧？应该叫饲养建议」——
  /// 这张卡讲的是怎么喂、怎么照料，不是"适不适合养"，所以从「适养建议」改为「饲养建议」。
  String get detailCareTitle => _t('饲养建议', 'Care guide');

  /// 卡内第一段的小标题。
  ///
  /// 这一段取的是词条的 `summary`——讲的是"这是什么品种、养起来大体什么样"，属于品种科普而
  /// 不是饲养建议；原来叫「适养建议概述」，既与卡标题「饲养建议」重复一遍，又和内容对不上
  /// （用户口径 2026-12-03：「适养建议文案好吗」），所以改成一个名副其实的名字。
  String get detailOverviewTitle => _t('品种简介', 'Breed profile');

  /// 卡内能力图谱的小标题。
  ///
  /// 去掉前缀「适养」——卡标题已经说了这是「饲养建议」，小标题再重复一遍既啰嗦又和卡标题
  /// 争层级。
  String get detailAbilityTitle => _t('能力图谱', 'Ability profile');

  /// 图谱下面那段总结的小标题（用户口径 2026-12-03：图谱下只留一段总的总结文案）。
  String get detailAbilitySummaryTitle => _t('一句话总结', 'In short');

  // ------------------------------------------------------ 详情页：健康建议那一块

  /// 详情页最下面那块卡的标题（用户口径 2026-12-03：新增健康建议模块）。
  ///
  /// 这一块**不按具体品种逐支写**，而是按品种类型档给建议（短鼻 / 短腿 / 长毛 / 体型 /
  /// 脸型 / 耳型…，见 `pet_breed_health_guide.dart` 的档位说明），落不到特殊档的按物种给
  /// 通用提示，所以任何品种点进来都有内容。
  String get detailHealthTitle => _t('健康建议', 'Health guide');

  /// 健康建议第一段：这一类最该盯住的问题。
  String get healthFocusTitle => _t('重点关注', 'Watch for');

  /// 健康建议第二段：平时就该做的事。
  String get healthCareTitle => _t('日常护理', 'Daily care');

  /// 健康建议第三段：出现就该就医的信号。
  String get healthWarningTitle => _t('异常表现', 'Warning signs');

  /// 健康建议卡最后一行：口径说明（通用照护提示，不诊断、不替代兽医）。
  String get healthDisclaimer => _t(
    '以上是按品种类型整理的常见照护提示，不能替代兽医诊断；出现异常请及时就医。',
    'These are general care notes by breed type. They are not a diagnosis — see a vet if something looks wrong.',
  );

  /// 图谱五个维度的名字（画在图形四周）。
  String abilityLabel(PetBreedWikiAbility ability) => switch (ability) {
    PetBreedWikiAbility.companion => _t('陪伴需求', 'Companionship'),
    PetBreedWikiAbility.shedding => _t('掉毛程度', 'Shedding'),
    PetBreedWikiAbility.training => _t('训练难度', 'Training'),
    PetBreedWikiAbility.grooming => _t('护理难度', 'Grooming'),
    PetBreedWikiAbility.exercise => _t('运动需求', 'Exercise'),
  };

  /// 档位（高 / 中 / 低）。
  String levelLabel(PetBreedWikiLevel level) => switch (level) {
    PetBreedWikiLevel.high => _t('高', 'High'),
    PetBreedWikiLevel.medium => _t('中', 'Medium'),
    PetBreedWikiLevel.low => _t('低', 'Low'),
  };

  /// 能力图谱**下面那一段总总结**（用户口径 2026-12-03：「能力图谱下面只要有一段总的总结文案
  /// 就好了，去除下面的多余所有文案」）。
  ///
  /// 这一段承担原来「分最高的那一项 + 它的解读」再加下面「新手适养 / 家庭适养两张分块」的全部
  /// 信息：先点出**最值得注意的一项**（[focus] 与它的 [level]，由页面按图谱分数挑出），再给一句
  /// 怎么看待这张图谱的总口径。分块那两段因此下线（它们本质是同一批结论的另一种切法）。
  String abilitySummary(PetBreedWikiAbility focus, PetBreedWikiLevel level) {
    final head = switch ((focus, level)) {
      (PetBreedWikiAbility.companion, PetBreedWikiLevel.high) => _t(
        '它最需要的是陪伴：不太能长时间独处',
        'Companionship is what it needs most — long hours alone are hard on it',
      ),
      (PetBreedWikiAbility.companion, PetBreedWikiLevel.medium) => _t(
        '它对陪伴有一定要求，每天要留出固定的互动时间',
        'It expects regular one-to-one time every day',
      ),
      (PetBreedWikiAbility.companion, _) => _t(
        '它相对独立，白天不在家也不难适应',
        'Fairly independent — being out during the day is usually fine',
      ),
      (PetBreedWikiAbility.shedding, PetBreedWikiLevel.high) => _t(
        '养它最要有心理准备的是掉毛：换毛季尤其明显',
        'Shedding is the big one — coat-blowing season is the worst of it',
      ),
      (PetBreedWikiAbility.shedding, PetBreedWikiLevel.medium) => _t(
        '它的掉毛量中等，坚持定期梳理就能控制住',
        'Moderate shedding, kept in check with regular brushing',
      ),
      (PetBreedWikiAbility.shedding, _) => _t(
        '它掉毛很少，家里会相对干净',
        'It barely sheds, so the house stays relatively clean',
      ),
      (PetBreedWikiAbility.training, PetBreedWikiLevel.high) => _t(
        '训练它是件需要耐心的事：要少量多次、慢慢来',
        'Training takes patience — short, repeated sessions work best',
      ),
      (PetBreedWikiAbility.training, PetBreedWikiLevel.medium) => _t(
        '它学东西要一点时间，但方法对了就稳定',
        'It picks things up gradually, and reliably once the method clicks',
      ),
      (PetBreedWikiAbility.training, _) => _t(
        '它学得快、愿意配合，训练是件轻松的事',
        'It learns quickly and cooperates — training is the easy part',
      ),
      (PetBreedWikiAbility.grooming, PetBreedWikiLevel.high) => _t(
        '它的毛发打理最费工夫，美容与梳毛要排进日常',
        'Coat care is the heaviest lift — grooming has to be part of the routine',
      ),
      (PetBreedWikiAbility.grooming, PetBreedWikiLevel.medium) => _t(
        '它需要固定的护理节奏，别等打结才处理',
        'It needs a steady grooming rhythm — do not wait for mats to form',
      ),
      (PetBreedWikiAbility.grooming, _) => _t(
        '它打理起来省事，日常梳一梳就够',
        'Low-maintenance coat — a regular brush-through is enough',
      ),
      (PetBreedWikiAbility.exercise, PetBreedWikiLevel.high) => _t(
        '它的运动需求最高：每天要有足够的外出与奔跑',
        'Exercise tops the list — it needs real daily outings and running',
      ),
      (PetBreedWikiAbility.exercise, PetBreedWikiLevel.medium) => _t(
        '它每天要有一两次像样的活动量',
        'It needs one or two decent activity sessions a day',
      ),
      (PetBreedWikiAbility.exercise, _) => _t(
        '它活动量不大，室内玩一玩基本就够',
        'Low exercise needs — indoor play usually covers it',
      ),
    };
    return _t(
      '$head。这五项是养它之前最该对照自己时间与居住条件的地方，'
          '能接受就能养得舒服。',
      '$head. These five points are what to weigh against your time and living space '
          'before deciding — accept them and it will be an easy fit.',
    );
  }

  String get detailAliasLabel => _t('别名', 'Also called');
}
