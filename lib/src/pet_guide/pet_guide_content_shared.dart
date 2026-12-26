/// 新手指南里**犬猫同一句话**的那几张卡。
///
/// 为什么单独立一份（AGENTS §56/§58）：这些卡在犬版与猫版里都要出现，如果两边各写
/// 一份字面量，改一处就会漏改另一处——两条版本的内容从此开始漂移。所以它们**只定义
/// 一次**，由 `pet_guide_content_dog.dart` 与 `pet_guide_content_cat.dart` 各自引用
/// 同一个常量。
///
/// 判定标准：整张卡的标题、结论、要点、依据在犬猫身上**读完是同一句话**才算共用。
/// 只要有一个数字或一个动作不同（例如饮水量、社会化窗口），就必须拆成两张
/// `dogOnly` / `catOnly` 的卡——宁可多写两张，也不要把差异藏进共用卡里。
library;

import 'pet_guide_models.dart';

/// 居家安全排查：趴地视角查一遍，犬猫风险源本来就重叠。
final PetGuideCard petGuideCardHomeSafety = PetGuideCard(
  id: 'home-safety',
  scope: PetGuideScope.shared,
  title: '居家安全排查',
  conclusion: '先趴到地上，用它的视角把家看一遍。',
  points: [
    '阳台与窗户装防坠网，缝隙小于它的头围；纱窗要能扣死。',
    '电线收进线槽或走墙边，插座加保护盖，避免啃咬触电。',
    '药品、清洁剂、针线、皮筋、纽扣、牙签全部入柜或加锁。',
    '百合、绿萝、芦荟、郁金香、水仙对犬猫有毒，搬出活动范围。',
    '垃圾桶换成带盖的，厨余与骨头不过夜。',
  ],
  sources: [PetGuideSource.poison, PetGuideSource.aaha],
);

/// 按生命阶段选粮：犬猫都要认「全价」与适用阶段。
final PetGuideCard petGuideCardLifeStageFood = PetGuideCard(
  id: 'life-stage-food',
  scope: PetGuideScope.shared,
  title: '按生命阶段选粮',
  conclusion: '认准包装上的「全价」与适用阶段，别用人的饭补营养。',
  points: [
    '包装上要有「全价 / complete & balanced」与适用阶段（幼年 / 成年 / 老年）。',
    '幼年、成年、老年的营养配比不同，换阶段时同步换粮。',
    '主粮已经配平，额外加钙片、营养膏、人吃的饭菜反而会失衡。',
    '换新品种先从最小包装试起，观察一周的排便与精神。',
  ],
  sources: [PetGuideSource.nutrition],
);

/// 驱虫：犬猫的节奏口径相同（数目与频次按产品说明）。
final PetGuideCard petGuideCardDeworming = PetGuideCard(
  id: 'deworming',
  scope: PetGuideScope.shared,
  title: '驱虫',
  conclusion: '体内体外都要做，这是人宠共患的第一道防线。',
  points: [
    '幼年从 2 周龄起每月一次，直到 6 月龄。',
    '成年按产品说明：体外通常每月，体内每 1–3 个月。',
    '家里有小孩、老人或孕妇时尤其不能漏。',
    '滴剂要滴在它舔不到的位置，多宠家庭滴完先隔开几小时。',
  ],
  sources: [PetGuideSource.parasite],
);

/// 体检与记录：犬猫都靠趋势而不是单次数值。
final PetGuideCard petGuideCardHealthCheck = PetGuideCard(
  id: 'health-check',
  scope: PetGuideScope.shared,
  title: '体检与记录',
  conclusion: '成年每年一次，七岁以后每半年一次。',
  points: [
    '基础项：血常规、生化、尿检，加一次体况评分与称重。',
    '老年（犬 ≥7 岁 / 猫 ≥8 岁）加心脏与关节评估。',
    '把体重、牙结石、体况评分记进宠物档案——看趋势比看单次数值有用得多。',
    '打疫苗与体检尽量约在同一次，减少出门应激。',
  ],
  sources: [PetGuideSource.aaha],
);
