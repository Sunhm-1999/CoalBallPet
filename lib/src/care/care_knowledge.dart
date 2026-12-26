import 'care_messages.dart';
import 'care_models.dart';

/// 护理项的**状态档**（状态胶囊的四色）。
///
/// [danger] 只给「必打」这类**必须做**的档位（疫苗清单 / 记录弹层），
/// 不参与「已超期 / 该做了」的 [warn] 口径：两者都暖，但一个是红、一个是橙。
enum CareStateTone { warn, info, mute, danger }

/// 一条护理项知识（对应原型 `KNOWLEDGE`）。
///
/// 用户口径 2026-10-25：按 `产出文件/日常护理-演示.html` 重做护理分签。正文是**编辑
/// 内容**（不是业务文案），因此放在这里而不是文案目录；`care_messages.dart` 只登记
/// 分区标题、状态胶囊、按钮这些「界面文案」。
///
/// 与 `spec.behavior.knowledge` 的对应关系：hook / takeaway / why / rule / when /
/// steps / avoid / vet / gear / breed / quote —— 逐条都有；其中 quote 属家长实测，
/// 当前是演示稿的编辑文案，接入真实评价源后替换（已在交付说明里列为待办）。
final class CareKnowledge {
  const CareKnowledge({
    required this.summary,
    required this.rule,
    required this.when,
    required this.why,
    required this.emoji,
    required this.steps,
    required this.avoid,
    required this.vet,
    required this.gear,
    required this.breed,
    required this.hook,
    required this.takeaway,
    required this.quote,
  });

  /// 一句话结论（珊瑚色，卡内第一行）。
  final String summary;

  /// 建议周期（`4-6 周一次`）。
  final String rule;

  /// 什么时候该做。
  final String when;

  /// 为什么做。
  final String why;

  /// 分区标题前的 emoji。
  final String emoji;

  /// 做法：分段小标题 + 正文。
  ///
  /// 在家能做的护理项（洗澡 / 指甲 / 耳部 / 口腔 / 驱虫）是「在家怎么做」；体检 /
  /// 疫苗只能到院完成，内容是当天 / 接种前后的配合与注意，分区标题由
  /// `CareFlowMessages.knowledgeHowFor` 按护理项给（用户口径 2026-10-27）。
  final List<CareKnowledgeStep> steps;

  /// 容易做错。
  final List<String> avoid;

  /// 出现这些要看医生。
  final List<String> vet;

  /// 需要准备。
  final String gear;

  /// 品种提醒。
  final String breed;

  /// 养宠笔记标题。
  ///
  /// 中文表里这句可以写 `{breed}`：护理列表与护理笔记读的都是这个字段，`{breed}`
  /// 由 `care_item_plan.dart` 换成**当前选中宠物**的主品种名（`中华田园犬-黑色` →
  /// `中华田园犬`），没有品种时退回物种词（`狗` / `猫`）。用户口径 2026-10-29：
  /// 标题不能写泛指的猫 / 狗，要写清楚这只具体是什么猫、什么狗。
  final String hook;

  /// 养宠笔记的一句话重点。
  final String takeaway;

  /// 家长实测。
  final String quote;

  /// 只替换与品种有关的两句（养宠笔记标题 / 品种提醒）。
  ///
  /// 原型文案把「哈士奇」写死在标题与品种提醒里；App 换成当前宠物的品种，
  /// 非哈士奇家庭不会读到别人的品种。其余编辑内容不动。
  CareKnowledge copyWith({String? hook, String? breed}) => CareKnowledge(
    summary: summary,
    rule: rule,
    when: when,
    why: why,
    emoji: emoji,
    steps: steps,
    avoid: avoid,
    vet: vet,
    gear: gear,
    breed: breed ?? this.breed,
    hook: hook ?? this.hook,
    takeaway: takeaway,
    quote: quote,
  );
}

final class CareKnowledgeStep {
  const CareKnowledgeStep({required this.title, required this.body});

  final String title;
  final String body;
}

/// 取某个护理项的知识（中 / 英两版，**按物种**）。
///
/// 2026-10-27 用户口径：「你的日常护理里，为啥我选中的猫咪，进入后任务大标题下面的
/// 文案全是狗」——原来只有犬版一套，猫也只能看犬的内容。现在猫有自己的一整套
/// （洗澡频率、耳道、牙龈线、驱虫用药禁忌、疫苗组合都不一样），按 [isCat] 选表；
/// 某一项猫表缺条目时回退犬表，避免出现空知识。
CareKnowledge careKnowledgeOf(
  CareCategory category, {
  required bool english,
  bool isCat = false,
}) {
  final dog = english ? _english : _chinese;
  final cat = english ? _englishCat : _chineseCat;
  return (isCat ? cat[category] : null) ??
      dog[category] ??
      _chinese[CareCategory.bath]!;
}

/// 护理项在列表里的展示顺序（原型 `ORDER`）：推荐项插到最前，其余按这个顺序兜底。
const List<CareCategory> careItemOrder = <CareCategory>[
  CareCategory.bath,
  CareCategory.nails,
  CareCategory.ears,
  CareCategory.dental,
  CareCategory.deworm,
  CareCategory.checkup,
  CareCategory.vaccine,
];

const Map<CareCategory, CareKnowledge> _chinese = <CareCategory, CareKnowledge>{
  CareCategory.bath: CareKnowledge(
    summary: '洗对了，毛蓬松、没味儿、皮肤不闹脾气',
    rule: '4-6 周一次',
    when: '闻到味儿、毛打结、皮屑变多、老蹭痒——就该洗了。',
    why: '双层毛一湿就抱团，没梳开直接洗，毛结会越洗越紧；没吹干，第二天就返味。',
    emoji: '🛁',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(
        title: '洗前先梳开',
        body: '浮毛、打结全梳开，顺手翻一遍皮肤有没有红点。这步偷懒，后面全是坑。',
      ),
      CareKnowledgeStep(title: '水温别烫手', body: '37℃ 左右，犬用香波顺着毛揉，冲到摸起来不滑为止。'),
      CareKnowledgeStep(title: '吹到根', body: '毛巾按干，暖风分层吹，腋下、肚皮、脚缝别漏。吹不干 = 白洗。'),
    ],
    avoid: <String>[
      '别剃毛：双层毛是天然空调，剃了更容易晒伤。',
      '别用人用洗发水：pH 不对，越洗越痒。',
      '别洗太勤：一个月一次就够，脏了局部洗。',
    ],
    vet: <String>['洗完一直挠、起红疹、结痂。', '两三天还有味儿，或皮肤破溃流液。'],
    gear: '犬用香波、针梳、吸水毛巾、吹水机',
    breed: '{breed}换毛季先梳再洗；夏天靠梳毛 + 通风降温，不靠剃毛。',
    hook: '{breed}洗澡，别一上来就冲水',
    takeaway: '先梳开 → 再洗透 → 最后吹到根',
    quote: '换毛季我先把浮毛梳掉再洗，吹干多花 10 分钟，家里味道小很多。',
  ),
  CareCategory.nails: CareKnowledge(
    summary: '指甲短一点，走路稳一点',
    rule: '每 2 周看一眼',
    when: '听到指甲敲地、走路姿势变了，就该剪。',
    why: '指甲太长会改变走路受力，打滑、劈裂，久了影响关节。',
    emoji: '✂️',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(title: '先找血线', body: '透明指甲能看到粉色部分；深色指甲每次只剪 1 毫米。'),
      CareKnowledgeStep(title: '剪完磨一磨', body: '磨钝边缘，不刮人也不刮地板。'),
      CareKnowledgeStep(title: '顺带看脚垫', body: '裂口、草籽、烫伤，一次看完。'),
    ],
    avoid: <String>['别一次剪太深，剪到血线会记仇。', '别只剪不磨。', '别漏掉悬趾。'],
    vet: <String>['剪出血止不住，或红肿感染。', '脚垫裂口、跛行、趾间红肿。'],
    gear: '指甲剪、磨甲器、止血粉',
    breed: '{breed}运动量大，回家顺手看一眼脚垫。',
    hook: '{breed}指甲剪到血线，真的会记仇',
    takeaway: '少量多次，避开血线，剪完磨一磨',
    quote: '深色指甲别贪多，一次 1 毫米，剪完磨一下就不刮地板了。',
  ),
  CareCategory.ears: CareKnowledge(
    summary: '耳朵不臭，狗才不甩头',
    rule: '每周看一眼',
    when: '甩头、抓耳、有味儿、有深色分泌物，就该清洁。',
    why: '耳道潮湿容易长酵母菌和细菌，久了发炎、有味儿。',
    emoji: '👂',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(title: '滴洗耳液', body: '滴进耳道，别怕它甩。'),
      CareKnowledgeStep(title: '揉耳根 10 秒', body: '让洗耳液化开污物。'),
      CareKnowledgeStep(title: '让它自己甩', body: '甩完只擦外耳，棉签别往里捅。'),
    ],
    avoid: <String>['棉签捅深处。', '频繁深洗。', '用酒精、双氧水。'],
    vet: <String>['深色分泌物、明显异味、红肿疼。', '频繁甩头、歪头、走不稳。'],
    gear: '宠物洗耳液、棉球',
    breed: '立耳通风好，但洗澡后要擦干耳廓和耳根。',
    hook: '{breed}老甩头，别只当它在卖萌',
    takeaway: '洗耳液揉一揉，让它自己甩出来',
    quote: '以前一有味儿就猛掏，后来才知道越掏越容易发炎，现在只擦外耳。',
  ),
  CareCategory.dental: CareKnowledge(
    summary: '牙好，吃饭香，口气也清新',
    rule: '每天刷最好，至少一周 3 次',
    when: '口臭、牙黄、牙龈红，就该加强。',
    why: '牙菌斑 → 牙结石 → 牙龈炎，影响吃饭，还可能牵连心脏和肾脏。',
    emoji: '🦷',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(title: '先让它舔牙膏', body: '犬用牙膏，当零食一样适应。'),
      CareKnowledgeStep(title: '重点刷后槽牙', body: '软毛牙刷，牙齿外侧和后槽牙最关键。'),
      CareKnowledgeStep(title: '循序渐进', body: '先几秒，再慢慢加时间，别硬按。'),
    ],
    avoid: <String>['人用牙膏。', '只靠洁牙零食。', '啃硬骨头当刷牙。'],
    vet: <String>['牙龈出血、牙松动、口臭。', '吃饭疼、流口水、只肯吃软的。'],
    gear: '犬用牙膏、软毛宠物牙刷',
    breed: '大型犬也要刷，别等牙结石厚了才处理。',
    hook: '{breed}的嘴臭不是「狗味」，是牙在报警',
    takeaway: '每天刷最好，至少一周 3 次',
    quote: '从舔牙膏开始，一周就适应了，现在自己会凑过来。',
  ),
  CareCategory.deworm: CareKnowledge(
    summary: '外出多，驱虫别断档',
    rule: '按药品说明和兽医建议',
    when: '草地、林地活动多的季节更要注意。',
    why: '跳蚤、蜱虫、体内寄生虫，有的还会传给人。',
    emoji: '🛡️',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(title: '先称体重', body: '按体重选药，别估。'),
      CareKnowledgeStep(title: '体内外按计划', body: '体内外分开或复方，按周期来。'),
      CareKnowledgeStep(title: '记日期', body: '手机日历设提醒，别漏也别重复。'),
      CareKnowledgeStep(title: '回家摸一遍', body: '耳后、腋下、趾缝重点查蜱虫。'),
    ],
    avoid: <String>['漏用或重复用药。', '按人的经验估剂量。', '用人的驱虫药。'],
    vet: <String>['蜱虫叮咬、皮肤红点、频繁抓挠。', '腹泻、消瘦、便里有虫。'],
    gear: '体重秤、按体重选的驱虫药',
    breed: '户外多，回家先摸耳后、腋下、趾缝。',
    hook: '驱虫不是「想起来才做」',
    takeaway: '按体重选药、按周期用、记日期',
    quote: '手机日历设提醒，比我记脑子靠谱。',
  ),
  CareCategory.checkup: CareKnowledge(
    summary: '不是有病才体检',
    rule: '成年犬每年 1 次',
    when: '换粮、体重变化、长期用药前，也建议查。',
    why: '很多问题早期没症状，等有症状往往已经不轻。',
    emoji: '🩺',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(title: '前一晚开始空腹', body: '8-12 小时不吃东西，水照常喝；第二天早上别喂零食。'),
      CareKnowledgeStep(title: '出门前带上旧报告', body: '既往报告 + 正在用的药，医生对比起来快很多。'),
      CareKnowledgeStep(title: '到院做基础三件套', body: '血常规、生化、体格；7 岁以上加影像。'),
    ],
    avoid: <String>['只做单项。', '体检前喂食。', '不带历史报告。'],
    vet: <String>['体重骤变、喝水变多、没精神。', '持续咳嗽、呼吸急、走不稳。'],
    gear: '既往报告、用药清单、空腹',
    breed: '大型犬重点看髋关节和心脏。',
    hook: '{breed}不会说难受，体检替它说',
    takeaway: '成年犬一年一次，7 岁以上半年一次',
    quote: '第一次体检带上之前的报告，医生对比起来快很多。',
  ),
  CareCategory.vaccine: CareKnowledge(
    summary: '该打的针，一针都别漏',
    rule: '按免疫计划',
    when: '疫苗本上的下次日期到了就安排。',
    why: '犬瘟、细小、狂犬都是重症，疫苗是最划算的预防。',
    emoji: '💉',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(title: '出发前先确认健康', body: '发热、腹泻、精神差就先别去，等恢复再约。'),
      CareKnowledgeStep(title: '到院留观 30 分钟', body: '过敏反应大多在这半小时里出现，别打完就走。'),
      CareKnowledgeStep(title: '回家一周内别洗澡', body: '也别剧烈运动、别换环境，让它安静恢复。'),
      CareKnowledgeStep(title: '当场记下下次日期', body: '写进疫苗本并拍照存手机，换医院也不丢。'),
    ],
    avoid: <String>['带病接种。', '漏加强针。', '打完立刻洗澡。'],
    vet: <String>['脸肿、呼吸急、持续呕吐（过敏）。', '高热、精神差超过一天。'],
    gear: '疫苗本、既往接种记录',
    breed: '大型犬也按说明书剂量接种，不按体重换算，别自行加减。',
    hook: '疫苗不是打一次就一劳永逸',
    takeaway: '幼犬按程序，成年犬核心疫苗每 3 年加强',
    quote: '疫苗本拍照存手机，换医院也不怕找不到记录。',
  ),
};

/// **猫**版知识（2026-10-27 新增，与 [_chinese] 逐条对应）。
///
/// 与犬版的差异不是换词，而是内容本身不同：猫不用常洗澡、指甲长得更快、耳道更深更易
/// 积垢、牙垢长在牙龈线、部分犬用驱虫成分对猫有毒、猫更擅长隐藏病痛。写法与犬版同一
/// 口径（家长视角、口语、结论先行），`{breed}` 由 `care_item_plan.dart` 换成当前品种。
const Map<CareCategory, CareKnowledge>
_chineseCat = <CareCategory, CareKnowledge>{
  CareCategory.bath: CareKnowledge(
    summary: '猫不用常洗，但洗一次就要洗对',
    rule: '2-3 个月一次，脏了再洗',
    when: '有味儿、毛油腻打结、沾了脏东西，才需要洗。',
    why: '猫自己会打理毛，洗太勤会破坏皮肤屏障、越洗越干；没吹干容易着凉，也容易闷出皮肤病。',
    emoji: '🛁',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(title: '先剪指甲、梳浮毛', body: '指甲先剪短、浮毛梳开，顺手翻一遍皮肤有没有红点。'),
      CareKnowledgeStep(title: '猫用香波、水温别烫', body: '38℃ 左右，避开眼睛和耳朵，冲到摸起来不滑为止。'),
      CareKnowledgeStep(
        title: '吹到根，别让它阴干',
        body: '毛巾按干，暖风从肚子、腋下、腿缝吹到根。猫很怕吵，用低噪吹水机。',
      ),
    ],
    avoid: <String>['别用人用洗发水：猫舔毛会把残留吃进去。', '别洗太勤：室内猫 2-3 个月一次就够。', '别没吹干就放它走。'],
    vet: <String>['洗完一直舔、起红疹、掉毛。', '耳朵进水后甩头、歪头。'],
    gear: '猫用香波、吸水毛巾、低噪吹水机',
    breed: '{breed}毛量大，洗完要分层吹到根。',
    hook: '{breed}不用常洗澡，洗一次就要洗透',
    takeaway: '剪指甲 → 洗透 → 吹到根',
    quote: '换了低噪吹水机之后它才肯让我吹完，不然一响就跑床底。',
  ),
  CareCategory.nails: CareKnowledge(
    summary: '两三周一剪，沙发和裤腿都保住',
    rule: '每 2-3 周剪一次前爪',
    when: '听到指甲敲地板、抓沙发勾住线头，就该剪了。',
    why: '猫指甲是层状生长，太长会勾住织物、劈裂，个别还会长进肉垫里。',
    emoji: '✂️',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(title: '先找血线', body: '透明指甲里的粉色就是血线，只剪尖端 1-2 毫米。'),
      CareKnowledgeStep(title: '趁它打盹剪', body: '一次剪两三根，剪完给点零食，比硬按着强。'),
      CareKnowledgeStep(title: '顺带看肉垫', body: '有没有裂口、扎伤、粘到异物。'),
    ],
    avoid: <String>['别一次剪到粉色。', '别剪完不磨钝：还是会勾沙发。', '别漏掉悬趾。'],
    vet: <String>['剪出血止不住，或红肿感染。', '指甲长进肉垫、走路一瘸一拐。'],
    gear: '猫用指甲剪、磨甲器、止血粉',
    breed: '{breed}活动量小，指甲长得更快，别拖。',
    hook: '{breed}指甲剪到血线，下次就别想抱它了',
    takeaway: '少量多次，避开粉色血线',
    quote: '趁它打盹一次剪两三根，剪完给零食，现在看到指甲剪都不跑了。',
  ),
  CareCategory.ears: CareKnowledge(
    summary: '耳朵干净，猫才不甩头',
    rule: '每周看一眼',
    when: '甩头、抓耳、耳道有黑褐色分泌物或有味儿。',
    why: '猫耳道又深又弯，潮湿积垢容易长马拉色菌、招耳螨，久了会发炎。',
    emoji: '👂',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(title: '滴洗耳液、揉耳根', body: '滴进耳道，轻揉耳根十几秒，让污物化开。'),
      CareKnowledgeStep(title: '让它自己甩', body: '甩完只擦外耳廓，棉签别往里捅。'),
      CareKnowledgeStep(title: '折耳猫多看一眼', body: '耳道更窄更弯，更容易积垢，建议每周查。'),
    ],
    avoid: <String>['棉签捅深处。', '频繁深洗。', '用水或酒精。'],
    vet: <String>['黑褐色分泌物、明显异味、红肿疼。', '频繁甩头、歪头、走路不稳。'],
    gear: '猫用洗耳液、棉球',
    breed: '{breed}的耳朵建议每周多看一次。',
    hook: '{breed}老甩头，不是卖萌，是耳朵不舒服',
    takeaway: '洗耳液揉一揉，只擦外耳',
    quote: '以前一有味儿就猛掏，现在只擦外耳，反而没再反复。',
  ),
  CareCategory.dental: CareKnowledge(
    summary: '猫的牙垢长在牙龈线，刷牙最有用',
    rule: '每天刷最好，至少一周 3 次',
    when: '口臭、牙龈发红、只肯吃软粮，就该加强。',
    why: '猫容易得牙龈炎和牙吸收，拖着会疼得不肯吃饭，还可能牵连肾脏。',
    emoji: '🦷',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(title: '先用指套适应', body: '指套沾猫用牙膏，让它先舔一舔，别一上来就刷牙。'),
      CareKnowledgeStep(title: '重点刷牙龈线', body: '小头软毛刷，沿牙龈线轻刷牙齿外侧。'),
      CareKnowledgeStep(title: '循序渐进', body: '从几秒开始，慢慢加时间，别硬掰嘴。'),
    ],
    avoid: <String>['人用牙膏。', '只靠洁牙零食。', '硬掰嘴硬刷。'],
    vet: <String>['牙龈出血、流口水、口臭明显。', '只肯吃软粮、掉体重。'],
    gear: '猫用牙膏、指套刷或小头软毛刷',
    breed: '{breed}要更早开始适应刷牙。',
    hook: '{breed}的嘴臭不是「猫味」，是牙龈在发炎',
    takeaway: '每天刷最好，重点刷牙龈线',
    quote: '指套那步别跳，适应了才肯让我刷。',
  ),
  CareCategory.deworm: CareKnowledge(
    summary: '不出门也要驱，虫会跟着你回家',
    rule: '按药品说明和兽医建议',
    when: '换季、接触过其他动物、家里有小孩时更要注意。',
    why: '跳蚤、蛔虫、心丝虫（蚊虫传播）都可能找上门，有的还能传给人。',
    emoji: '🛡️',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(title: '先称体重', body: '猫体型差得远，剂量一定按体重选，别估。'),
      CareKnowledgeStep(title: '体内外分别记周期', body: '滴剂和口服按各自说明来，别自己拼周期。'),
      CareKnowledgeStep(title: '记日期', body: '设个提醒，别漏也别重复。'),
      CareKnowledgeStep(title: '回家先摸一遍', body: '耳后、下巴、趾缝查跳蚤和蜱虫。'),
    ],
    avoid: <String>['用犬用驱虫药：部分成分对猫有毒。', '漏用或重复用药。', '按人的经验估剂量。'],
    vet: <String>['频繁抓挠、掉毛、皮肤红点。', '腹泻、消瘦、便里有虫。'],
    gear: '体重秤、猫用驱虫药',
    breed: '{breed}体型小，剂量必须按体重来。',
    hook: '室内猫也要驱虫，虫会跟着你回家',
    takeaway: '按体重选药、按周期用、记日期',
    quote: '犬用的药千万别给猫用，成分不一样。',
  ),
  CareCategory.checkup: CareKnowledge(
    summary: '猫会藏病，体检替它说',
    rule: '成年猫每年 1 次',
    when: '换粮、体重变化、喝水变多，都建议查一次。',
    why: '猫擅长忍痛，很多问题有症状时已经不轻；血检能更早看到肾和甲状腺的变化。',
    emoji: '🩺',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(title: '前一晚开始空腹', body: '8-12 小时不吃东西，水照常喝；第二天早上别喂零食。'),
      CareKnowledgeStep(title: '出门前带上旧报告', body: '既往结果 + 正在用的药，医生对比起来快很多。'),
      CareKnowledgeStep(title: '到院做基础三件套', body: '血常规、生化、体格；7 岁以上加甲状腺和影像。'),
    ],
    avoid: <String>['只做单项。', '体检前喂食。', '不带历史报告。'],
    vet: <String>['体重骤变、喝水变多、尿量变大。', '持续不吃、躲藏、呼吸急。'],
    gear: '既往报告、用药清单、空腹',
    breed: '{breed}建议加做心脏和肾脏筛查。',
    hook: '{breed}不会喊疼，体检替它说',
    takeaway: '成年猫一年一次，7 岁以上半年一次',
    quote: '老年猫加上甲状腺那一项之后，才把问题查出来。',
  ),
  CareCategory.vaccine: CareKnowledge(
    summary: '该打的针，一针都别漏',
    rule: '按免疫计划',
    when: '疫苗本上的下次日期到了就安排。',
    why: '猫瘟、疱疹、杯状都是重症，疫苗是最划算的预防。',
    emoji: '💉',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(title: '出发前先确认健康', body: '发热、腹泻、精神差就先别去，等恢复再约。'),
      CareKnowledgeStep(title: '到院留观 30 分钟', body: '过敏反应大多在这半小时里出现，别打完就走。'),
      CareKnowledgeStep(title: '回家一周内别洗澡', body: '也别带它换环境或剧烈活动，让它安静恢复。'),
      CareKnowledgeStep(title: '当场记下下次日期', body: '写进疫苗本并拍照存手机，换医院也不丢。'),
    ],
    avoid: <String>['带病接种。', '漏加强针。', '打完立刻洗澡。'],
    vet: <String>['脸肿、呼吸急、持续呕吐（过敏）。', '高热、精神差超过一天。'],
    gear: '疫苗本、既往接种记录',
    breed: '多猫家庭按只建档，别混着记；多猫或外出的猫风险更高。',
    hook: '疫苗不是打一次就一劳永逸',
    takeaway: '幼猫按程序，成年猫核心疫苗每 3 年加强',
    quote: '疫苗本拍照存手机，换医院也不怕找不到记录。',
  ),
};

const Map<CareCategory, CareKnowledge> _english = <CareCategory, CareKnowledge>{
  CareCategory.bath: CareKnowledge(
    summary: 'Bathe it right: fluffy coat, no smell, calm skin',
    rule: 'Every 4-6 weeks',
    when:
        'Smelly, matted, flaky, or scratching more than usual — time to bathe.',
    why:
        'A wet double coat clumps; washing without brushing tightens mats, '
        'and an unfinished dry leaves that damp smell by tomorrow.',
    emoji: '🛁',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(
        title: 'Brush first',
        body:
            'Brush out loose hair and tangles, and check the skin for red '
            'spots. Skipping this makes everything harder.',
      ),
      CareKnowledgeStep(
        title: 'Water you can hold',
        body:
            'About 37°C with dog shampoo, working along the coat. Rinse '
            'until the coat no longer feels slippery.',
      ),
      CareKnowledgeStep(
        title: 'Dry to the roots',
        body:
            'Press with a towel, then dry layer by layer with warm air. '
            'Armpits, belly and paw pads included. A damp coat is a wasted bath.',
      ),
    ],
    avoid: <String>[
      'Do not shave: the double coat is built-in climate control.',
      'Do not use human shampoo: the pH is wrong and it itches more.',
      'Do not bathe too often: once a month, spot-clean in between.',
    ],
    vet: <String>[
      'Constant scratching, rash, or scabs after a bath.',
      'Still smelly after two days, or broken, oozing skin.',
    ],
    gear: 'Dog shampoo, pin brush, towel, dryer',
    breed:
        'For double-coated dogs, brush before washing in shedding season; '
        'cool them with brushing and airflow, not by shaving.',
    hook: 'Do not just hose down a double-coated dog',
    takeaway: 'Brush → wash through → dry to the roots',
    quote:
        'In shedding season I brush out the loose coat first, then spend '
        '10 more minutes drying. The house smells much better.',
  ),
  CareCategory.nails: CareKnowledge(
    summary: 'Shorter nails, steadier steps',
    rule: 'Check every 2 weeks',
    when: 'You can hear nails click, or the gait changes — time to trim.',
    why:
        'Long nails change how weight lands, causing slips and splits, and '
        'strain joints over time.',
    emoji: '✂️',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(
        title: 'Find the quick',
        body:
            'Clear nails show the pink quick; with dark nails trim only '
            '1 mm at a time.',
      ),
      CareKnowledgeStep(
        title: 'File after cutting',
        body: 'Smooth the edges so they catch nothing.',
      ),
      CareKnowledgeStep(
        title: 'Check the pads',
        body: 'Cracks, seeds, burns — all in one look.',
      ),
    ],
    avoid: <String>[
      'Do not cut deep in one go — hitting the quick teaches fear.',
      'Do not skip filing.',
      'Do not miss the dewclaws.',
    ],
    vet: <String>[
      'Bleeding that will not stop, or redness and swelling.',
      'Cracked pads, limping, or red skin between toes.',
    ],
    gear: 'Nail clipper, grinder, styptic powder',
    breed: 'High-energy dogs: glance at the pads when you get home.',
    hook: 'A dog remembers a nail cut into the quick',
    takeaway: 'Little and often, avoid the quick, file after',
    quote:
        'With dark nails, take 1 mm at a time and file afterwards — no '
        'more scratching the floor.',
  ),
  CareCategory.ears: CareKnowledge(
    summary: 'Clean ears, no head shaking',
    rule: 'Check weekly',
    when: 'Shaking, scratching, smell, or dark discharge — time to clean.',
    why:
        'A damp ear canal grows yeast and bacteria, and ends up inflamed '
        'and smelly.',
    emoji: '👂',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(
        title: 'Add ear cleaner',
        body: 'Drip it into the canal; let it shake.',
      ),
      CareKnowledgeStep(
        title: 'Massage the base 10s',
        body: 'This loosens the debris.',
      ),
      CareKnowledgeStep(
        title: 'Let it shake',
        body: 'Then wipe the outer ear only — no cotton buds down the canal.',
      ),
    ],
    avoid: <String>[
      'Cotton buds deep in the canal.',
      'Frequent deep cleaning.',
      'Alcohol or hydrogen peroxide.',
    ],
    vet: <String>[
      'Dark discharge, strong smell, redness or pain.',
      'Frequent shaking, head tilt, or unsteady walking.',
    ],
    gear: 'Pet ear cleaner, cotton balls',
    breed:
        'Upright ears ventilate well, but dry the ear flap and base after '
        'a bath.',
    hook: 'When a dog keeps shaking its head, it is not being cute',
    takeaway: 'Massage the cleaner in, let the dog shake it out',
    quote:
        'I used to dig in whenever it smelled; now I only wipe the outer '
        'ear — digging made it worse.',
  ),
  CareCategory.dental: CareKnowledge(
    summary: 'Good teeth, good meals, fresh breath',
    rule: 'Daily is best, at least 3 times a week',
    when: 'Bad breath, yellow teeth, red gums — step it up.',
    why:
        'Plaque becomes tartar, then gum disease; it hurts eating and can '
        'affect the heart and kidneys.',
    emoji: '🦷',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(
        title: 'Start with toothpaste',
        body: 'Dog toothpaste, offered like a treat.',
      ),
      CareKnowledgeStep(
        title: 'Focus on back molars',
        body: 'Soft brush; the outer surfaces and back molars matter most.',
      ),
      CareKnowledgeStep(
        title: 'Go slow',
        body: 'A few seconds first, then longer. Never force it.',
      ),
    ],
    avoid: <String>[
      'Human toothpaste.',
      'Relying on dental chews alone.',
      'Hard bones as brushing.',
    ],
    vet: <String>[
      'Bleeding gums, loose teeth, bad breath.',
      'Pain when eating, drooling, only soft food.',
    ],
    gear: 'Dog toothpaste, soft pet toothbrush',
    breed: 'Large dogs need brushing too — do not wait for thick tartar.',
    hook: 'Dog breath is not "dog smell" — it is the teeth talking',
    takeaway: 'Daily is best, at least 3 times a week',
    quote:
        'We started with toothpaste, adapted within a week, and now it '
        'comes over on its own.',
  ),
  CareCategory.deworm: CareKnowledge(
    summary: 'Outdoors a lot? Do not skip prevention',
    rule: 'Follow the product and your vet',
    when: 'Especially in seasons with lots of grass and woodland walks.',
    why: 'Fleas, ticks and worms — some of them can pass to people.',
    emoji: '🛡️',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(
        title: 'Weigh first',
        body: 'Pick the dose by weight. Do not guess.',
      ),
      CareKnowledgeStep(
        title: 'Follow the schedule',
        body: 'Internal and external, separate or combined, on schedule.',
      ),
      CareKnowledgeStep(
        title: 'Write the date',
        body: 'Set a calendar reminder so nothing is missed or doubled.',
      ),
      CareKnowledgeStep(
        title: 'Check after walks',
        body: 'Behind the ears, armpits, between toes for ticks.',
      ),
    ],
    avoid: <String>[
      'Missing or doubling a dose.',
      'Guessing the dose by human standards.',
      'Using human parasite medicine.',
    ],
    vet: <String>[
      'Tick bites, red spots, frequent scratching.',
      'Diarrhoea, weight loss, worms in stool.',
    ],
    gear: 'Scale, weight-appropriate parasite prevention',
    breed:
        'Lots of outdoor time: check behind the ears, armpits, and toes '
        'when you get home.',
    hook: 'Prevention is not something you do when you remember',
    takeaway: 'Dose by weight, keep the schedule, write the date',
    quote: 'A calendar reminder beats my memory.',
  ),
  CareCategory.checkup: CareKnowledge(
    summary: 'Checkups are not only for sick days',
    rule: 'Once a year for adult dogs',
    when:
        'Before a diet change, a weight shift, or long-term medication, '
        'check too.',
    why:
        'Many problems show no signs early; by the time they do, they are '
        'often advanced.',
    emoji: '🩺',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(
        title: 'Fast from the night before',
        body: '8-12 hours without food; water is fine. No treats that morning.',
      ),
      CareKnowledgeStep(
        title: 'Bring old reports',
        body:
            'Previous results plus current medication — comparisons get fast.',
      ),
      CareKnowledgeStep(
        title: 'The basic three at the clinic',
        body: 'Blood count, chemistry, physical exam; imaging for seniors.',
      ),
    ],
    avoid: <String>[
      'A single test only.',
      'Feeding before the visit.',
      'No history at all.',
    ],
    vet: <String>[
      'Sudden weight change, drinking more, low energy.',
      'Persistent cough, fast breathing, unsteady walking.',
    ],
    gear: 'Previous reports, medication list, fasting',
    breed: 'For large dogs, focus on hips and heart.',
    hook: 'Your dog cannot say it hurts — the checkup can',
    takeaway: 'Yearly for adults, twice a year after 7',
    quote:
        'Bringing earlier reports to the first checkup made comparisons '
        'much faster.',
  ),
  CareCategory.vaccine: CareKnowledge(
    summary: 'Every shot on schedule',
    rule: 'Follow the vaccination plan',
    when: 'When the next date in the vaccine book arrives, book it.',
    why:
        'Distemper, parvovirus and rabies are serious; vaccines are the '
        'cheapest protection.',
    emoji: '💉',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(
        title: 'Check health before you go',
        body: 'Fever, diarrhoea or low energy — postpone and rebook.',
      ),
      CareKnowledgeStep(
        title: 'Wait 30 minutes at the clinic',
        body: 'Most reactions show up then, so do not rush off.',
      ),
      CareKnowledgeStep(
        title: 'No bath for a week at home',
        body: 'Skip intense exercise and new environments too.',
      ),
      CareKnowledgeStep(
        title: 'Write down the next date',
        body: 'Keep it in the vaccine book and a photo, so any clinic has it.',
      ),
    ],
    avoid: <String>[
      'Vaccinating while sick.',
      'Missing boosters.',
      'Bathing right after.',
    ],
    vet: <String>[
      'Facial swelling, fast breathing, ongoing vomiting (allergy).',
      'High fever or low energy for more than a day.',
    ],
    gear: 'Vaccine book, previous records',
    breed:
        'Large dogs get the label dose too — it is not scaled by body weight.',
    hook: 'One shot is not lifelong protection',
    takeaway:
        'Puppies follow the series; adults get core boosters every 3 years',
    quote:
        'A photo of the vaccine book in my phone means any clinic can find '
        'the record.',
  ),
};

/// **猫**版知识（英文，与 [_chineseCat] 一一对应；2026-10-27 新增）。
///
/// 写法与 [_english] 同口径：结论先行、家长视角、句子短。差异点与中文猫版一致——
/// 洗澡频率、指甲生长速度、耳道结构与积垢、牙龈线刷牙、犬用驱虫药对猫有毒、
/// 猫擅长隐藏病痛。
const Map<CareCategory, CareKnowledge>
_englishCat = <CareCategory, CareKnowledge>{
  CareCategory.bath: CareKnowledge(
    summary: 'Cats rarely need a bath — but do it right',
    rule: 'Every 2-3 months, or when dirty',
    when:
        'Smelly, greasy or matted coat, or something it should not have '
        'rolled in.',
    why:
        'Cats groom themselves; too-frequent washing breaks the skin '
        'barrier and leaves the coat drier. A damp coat also chills them '
        'and can bring on skin trouble.',
    emoji: '🛁',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(
        title: 'Trim nails, brush first',
        body:
            'Short nails and brushed-out loose hair make the wash easier; '
            'check the skin for red spots while you are at it.',
      ),
      CareKnowledgeStep(
        title: 'Cat shampoo, warm water',
        body:
            'About 38°C, keep it out of the eyes and ears, and rinse '
            'until the coat no longer feels slippery.',
      ),
      CareKnowledgeStep(
        title: 'Dry to the roots',
        body:
            'Press with a towel, then dry belly, armpits and leg creases '
            'with warm air. Use a quiet dryer — cats hate noise.',
      ),
    ],
    avoid: <String>[
      'Do not use human shampoo: cats lick their coat and swallow it.',
      'Do not bathe too often: every 2-3 months is enough indoors.',
      'Do not let it walk off damp.',
    ],
    vet: <String>[
      'Constant licking, rash or hair loss after a bath.',
      'Head shaking or tilt after water gets in the ears.',
    ],
    gear: 'Cat shampoo, absorbent towel, quiet dryer',
    breed: 'For a heavy-coated {breed}, dry layer by layer to the roots.',
    hook: 'Cats rarely need a bath, but one bath should be done properly',
    takeaway: 'Trim nails → wash through → dry to the roots',
    quote:
        'A quiet dryer changed everything — before that it bolted under '
        'the bed at the first sound.',
  ),
  CareCategory.nails: CareKnowledge(
    summary: 'Trim every 2-3 weeks and save the sofa',
    rule: 'Front claws every 2-3 weeks',
    when:
        'You hear nails on the floor, or it snags the sofa and your '
        'clothes.',
    why:
        'Cat claws grow in layers; long ones snag fabric, split, and can '
        'even curl into the paw pad.',
    emoji: '✂️',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(
        title: 'Find the quick',
        body:
            'The pink inside a clear claw is the quick — trim only the '
            '1-2 mm tip.',
      ),
      CareKnowledgeStep(
        title: 'Trim while it naps',
        body:
            'Two or three claws at a time, then a treat. Much easier than '
            'holding it down.',
      ),
      CareKnowledgeStep(
        title: 'Check the pads',
        body: 'Cracks, cuts or anything stuck between the toes.',
      ),
    ],
    avoid: <String>[
      'Do not cut into the pink quick.',
      'Do not skip filing — it still snags the sofa.',
      'Do not miss the dewclaws.',
    ],
    vet: <String>[
      'Bleeding that will not stop, or redness and swelling.',
      'A claw growing into the pad, or limping.',
    ],
    gear: 'Cat nail clipper, grinder, styptic powder',
    breed: 'A low-energy {breed} grows nails faster — do not put it off.',
    hook: 'Cut a cat claw into the quick and you are not picking it up again',
    takeaway: 'Little and often, stay clear of the pink quick',
    quote:
        'Two or three claws while it naps, then a treat — now it does not '
        'even run from the clipper.',
  ),
  CareCategory.ears: CareKnowledge(
    summary: 'Clean ears, no head shaking',
    rule: 'Check weekly',
    when: 'Shaking, scratching, dark brown discharge, or an unusual smell.',
    why:
        'A cat ear canal is deep and curved, so moisture and debris feed '
        'yeast and ear mites, and end up inflamed.',
    emoji: '👂',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(
        title: 'Add cleaner, massage the base',
        body:
            'Drip it in and massage the base for ten or so seconds to '
            'loosen the debris.',
      ),
      CareKnowledgeStep(
        title: 'Let it shake',
        body:
            'Then wipe the outer ear only — no cotton buds down the '
            'canal.',
      ),
      CareKnowledgeStep(
        title: 'Extra look for folded ears',
        body:
            'Narrower, more curved canals collect debris faster — check '
            'weekly.',
      ),
    ],
    avoid: <String>[
      'Cotton buds deep in the canal.',
      'Frequent deep cleaning.',
      'Water or alcohol.',
    ],
    vet: <String>[
      'Dark brown discharge, strong smell, redness or pain.',
      'Frequent shaking, head tilt, or unsteady walking.',
    ],
    gear: 'Cat ear cleaner, cotton balls',
    breed: 'Check a {breed}\'s ears weekly as a habit.',
    hook: 'A cat shaking its head is not being cute — its ears hurt',
    takeaway: 'Massage the cleaner in, wipe the outer ear only',
    quote:
        'I used to dig in whenever it smelled; wiping only the outside '
        'stopped it coming back.',
  ),
  CareCategory.dental: CareKnowledge(
    summary: 'Cat tartar sits at the gum line — brushing works',
    rule: 'Daily is best, at least 3 times a week',
    when: 'Bad breath, red gums, or only soft food — step it up.',
    why:
        'Cats are prone to gingivitis and tooth resorption; it ends up '
        'too painful to eat and can strain the kidneys.',
    emoji: '🦷',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(
        title: 'Start with a finger brush',
        body:
            'Finger brush with cat toothpaste, let it lick first. Do not '
            'start with a full brushing.',
      ),
      CareKnowledgeStep(
        title: 'Brush the gum line',
        body: 'A small soft brush, gently along the gum line, outside only.',
      ),
      CareKnowledgeStep(
        title: 'Go slow',
        body: 'A few seconds first, then longer. Never force the mouth open.',
      ),
    ],
    avoid: <String>[
      'Human toothpaste.',
      'Relying on dental treats alone.',
      'Forcing the mouth open.',
    ],
    vet: <String>[
      'Bleeding gums, drooling, strong bad breath.',
      'Only eating soft food, or losing weight.',
    ],
    gear: 'Cat toothpaste, finger brush or small soft brush',
    breed: 'Start a {breed} on brushing earlier rather than later.',
    hook: 'Cat breath is not "cat smell" — the gums are inflamed',
    takeaway: 'Daily is best, focus on the gum line',
    quote:
        'Do not skip the finger-brush step — once it adjusted, brushing '
        'was fine.',
  ),
  CareCategory.deworm: CareKnowledge(
    summary: 'Indoor cats need prevention too',
    rule: 'Follow the product and your vet',
    when:
        'Season changes, contact with other animals, or a household with '
        'children.',
    why:
        'Fleas, roundworm and heartworm (spread by mosquitoes) all find '
        'their way in, and some can pass to people.',
    emoji: '🛡️',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(
        title: 'Weigh first',
        body:
            'Cats vary a lot in size — dose strictly by weight, do not '
            'guess.',
      ),
      CareKnowledgeStep(
        title: 'Track internal and external separately',
        body:
            'Spot-on and oral products follow their own schedules; do not '
            'mix them up.',
      ),
      CareKnowledgeStep(
        title: 'Write the date',
        body: 'Set a reminder so nothing is missed or doubled.',
      ),
      CareKnowledgeStep(
        title: 'Check after coming home',
        body: 'Behind the ears, under the chin, between toes.',
      ),
    ],
    avoid: <String>[
      'Dog parasite products: some ingredients are toxic to cats.',
      'Missing or doubling a dose.',
      'Guessing the dose by human standards.',
    ],
    vet: <String>[
      'Frequent scratching, hair loss, red spots.',
      'Diarrhoea, weight loss, worms in stool.',
    ],
    gear: 'Scale, cat-specific parasite prevention',
    breed: 'A small {breed} must be dosed by weight.',
    hook: 'Indoor cats need deworming — parasites come home with you',
    takeaway: 'Dose by weight, keep the schedule, write the date',
    quote: 'Never give a cat dog medication — the ingredients differ.',
  ),
  CareCategory.checkup: CareKnowledge(
    summary: 'Cats hide illness — the checkup speaks for them',
    rule: 'Once a year for adult cats',
    when:
        'Before a diet change, a weight shift, or if it drinks more than '
        'usual.',
    why:
        'Cats hide pain well; blood work catches kidney and thyroid '
        'changes long before symptoms show.',
    emoji: '🩺',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(
        title: 'Fast from the night before',
        body: '8-12 hours without food; water is fine. No treats that morning.',
      ),
      CareKnowledgeStep(
        title: 'Bring old reports',
        body: 'Previous results plus current medication make comparison fast.',
      ),
      CareKnowledgeStep(
        title: 'The basic three at the clinic',
        body:
            'Blood count, chemistry, physical exam; add thyroid and '
            'imaging after 7.',
      ),
    ],
    avoid: <String>[
      'A single test only.',
      'Feeding before the visit.',
      'No history at all.',
    ],
    vet: <String>[
      'Sudden weight change, drinking more, more urine.',
      'Not eating, hiding, or fast breathing.',
    ],
    gear: 'Previous reports, medication list, fasting',
    breed: 'Ask for heart and kidney screening for a {breed}.',
    hook: 'Cats will not cry in pain — the checkup will',
    takeaway: 'Yearly for adults, twice a year after 7',
    quote:
        'Adding the thyroid test for my senior cat is what finally found '
        'the problem.',
  ),
  CareCategory.vaccine: CareKnowledge(
    summary: 'Every shot on schedule',
    rule: 'Follow the vaccination plan',
    when: 'When the next date in the vaccine book arrives, book it.',
    why:
        'Feline panleukopenia, herpesvirus and calicivirus are serious; '
        'vaccines are the cheapest protection.',
    emoji: '💉',
    steps: <CareKnowledgeStep>[
      CareKnowledgeStep(
        title: 'Check health before you go',
        body: 'Fever, diarrhoea or low energy — postpone and rebook.',
      ),
      CareKnowledgeStep(
        title: 'Wait 30 minutes at the clinic',
        body: 'Most reactions show up then, so do not rush off.',
      ),
      CareKnowledgeStep(
        title: 'No bath for a week at home',
        body: 'And no new environment or intense activity.',
      ),
      CareKnowledgeStep(
        title: 'Write down the next date',
        body: 'Keep it in the vaccine book and a photo, so any clinic has it.',
      ),
    ],
    avoid: <String>[
      'Vaccinating while sick.',
      'Missing boosters.',
      'Bathing right after.',
    ],
    vet: <String>[
      'Facial swelling, fast breathing, ongoing vomiting (allergy).',
      'High fever or low energy for more than a day.',
    ],
    gear: 'Vaccine book, previous records',
    breed:
        'In a multi-cat home, keep one record per cat — multi-cat or outdoor '
        'cats are at higher risk.',
    hook: 'One shot is not lifelong protection',
    takeaway: 'Kittens follow the series; adult core boosters every 3 years',
    quote:
        'A photo of the vaccine book in my phone means any clinic can find '
        'the record.',
  ),
};

/// 一条护理项在列表 / 笔记页上的**当日状态**。
///
/// [dueAt] 同时是排序键：越早到期越靠前（已超期的自然排在最前），没有日期的不参与
/// 排序（排在最后，按 [careItemOrder] 的原顺序）。
final class CareItemState {
  const CareItemState({
    required this.label,
    required this.tone,
    required this.dueAt,
    required this.lastAt,
    required this.nextAt,
  });

  final String label;
  final CareStateTone tone;
  final DateTime? dueAt;
  final DateTime? lastAt;
  final DateTime? nextAt;
}

/// 算一条护理项的状态。
///
/// 判据：
/// * 有可量化周期的五项（洗澡 / 指甲 / 耳部 / 口腔 / 驱虫里的前四项）：上次记录 +
///   `PetCareKind.remindAfterDays`；
/// * 驱虫没有可量化周期 → 只显示「按医嘱」，不参与排序；
/// * 体检：上次记录 + 1 年（没有记录就「还没记录」）；
/// * 疫苗：优先用档案里排的下次日期（`nextAt`），没有再退回「上次 + 1 年」。
CareItemState careItemStateOf({
  required CareFlowMessages messages,
  required CareCategory category,
  required DateTime? lastAt,
  required DateTime? nextAt,
  required DateTime now,
  required int? remindAfterDays,
  required int? monthsAgoLimitDays,
}) {
  final today = DateTime(now.year, now.month, now.day);
  DateTime? dayOf(DateTime? value) {
    if (value == null) return null;
    final local = value.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  final last = dayOf(lastAt);
  final next = dayOf(nextAt);

  CareItemState build(String label, CareStateTone tone, DateTime? due) =>
      CareItemState(
        label: label,
        tone: tone,
        dueAt: due,
        lastAt: last,
        nextAt: next,
      );

  // 有「下次日期」的（疫苗 / 体检的档案提醒）：直接按倒计时说。
  if (next != null) {
    final days = next.difference(today).inDays;
    if (days < 0) {
      return build(messages.careStateOverdue(-days), CareStateTone.warn, next);
    }
    if (days == 0) {
      return build(messages.careStateDueToday, CareStateTone.warn, next);
    }
    return build(messages.careStateInDays(days), CareStateTone.info, next);
  }

  if (last == null) {
    return build(messages.careStateNoRecord, CareStateTone.mute, null);
  }

  // 年周期项（体检 / 疫苗）：不显示倒计时，只说「N 个月前做过」。
  if (monthsAgoLimitDays != null) {
    final months = (today.difference(last).inDays / 30).floor();
    if (months < 1) {
      // 本月刚做过：写「本月已记录」而不是「还没记录」——疫苗本接上之后，
      // 当天记下的那一针必须能在这张卡上看见（2026-10-28）。
      return build(
        messages.careStateThisMonth,
        CareStateTone.info,
        last.add(Duration(days: monthsAgoLimitDays)),
      );
    }
    return build(
      messages.careStateMonthsAgo(months),
      CareStateTone.mute,
      last.add(Duration(days: monthsAgoLimitDays)),
    );
  }

  final limit = remindAfterDays;
  if (limit == null) {
    // 驱虫：没有可量化周期时按医嘱，不猜天数、不参与排序。
    return build(messages.careStateAsAdvice, CareStateTone.mute, null);
  }

  final elapsed = today.difference(last).inDays;
  final due = last.add(Duration(days: limit));
  final overdue = elapsed - limit;
  if (overdue > 0) {
    return build(messages.careStateOverdue(overdue), CareStateTone.warn, due);
  }
  if (overdue == 0) {
    return build(messages.careStateDueToday, CareStateTone.warn, due);
  }
  return build(messages.careStateInDays(-overdue), CareStateTone.info, due);
}
