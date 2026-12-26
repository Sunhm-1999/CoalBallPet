/// 新手指南 · **按品种类型追加的专属内容**（2026-10-20 重构）。
///
/// 为什么按「类型档」而不是逐支品种写：品种目录收录近 200 支，逐支写一份既维护不动、
/// 也没法保证说法准确。真正影响新手照护的是**生理类型**——短鼻、短腿、长毛、大型、
/// 易胖……同一类品种的日常重点基本相同，所以这里按类型档写，再由
/// `pet_guide_breed_profile.dart` 把具体品种（含毛色变体）归到一个或多个类型档上。
///
/// 每个类型档给**四章各一张卡**（环境准备 / 科学饮食 / 行为管理 / 健康管理），外加
/// 两条「先做这两件事」的速览。一个品种可命中多个类型档（金毛＝长毛 + 大型），
/// 合并时每章最多取两条，见 `PetGuideBreedProfile.cardsFor`。
///
/// 内容口径：只写**这个类型与普通犬猫真正不同**的地方，重复通用内容没有意义；数字给
/// 区间与可执行动作，不写诊断与用药。依据统一走 [PetGuideSource.breedGuide]。
library;

import 'pet_guide_models.dart';

/// 品种类型档。
///
/// 声明的先后顺序**不是**匹配优先级（优先级在 `pet_guide_breed_profile.dart` 的关键词
/// 表里）；这里只按「犬 → 猫」排列，便于内容维护。
enum PetGuideBreedTrait {
  /// 北方 / 雪橇型犬：萨摩耶、哈士奇、阿拉斯加、松狮、藏獒、高加索、秋田、柴犬。
  dogSled,

  /// 长毛 / 需要定期美容的犬：金毛、边牧、贵宾（泰迪）、比熊、博美、银狐等。
  dogLongCoat,

  /// 短鼻（短头颅）犬：法斗、巴哥、英斗、拳师、西施、北京犬等。
  dogFlatFace,

  /// 短腿长背犬：柯基、腊肠。
  dogShortLeg,

  /// 小型犬（10 公斤以内那一档）。
  dogSmall,

  /// 大型犬（25 公斤以上那一档）。
  dogLarge,

  /// 长毛猫：布偶、波斯、缅因、金吉拉、喜马拉雅、挪威森林等。
  catLongCoat,

  /// 大型猫：缅因、布偶、挪威森林、西伯利亚猫。
  catLarge,

  /// 扁脸猫：波斯、异国短毛（加菲）、喜马拉雅、金吉拉。
  catFlatFace,

  /// 苏格兰折耳猫（软骨发育异常）。
  catFoldEar,

  /// 易胖的短毛猫：英短、美短、橘猫、狸花、奶牛、三花、蓝猫、渐层等。
  catChubby,
}

/// 一个类型档的专属内容。
final class PetGuideBreedTraitContent {
  const PetGuideBreedTraitContent({
    required this.label,
    required this.quickWins,
    required this.cards,
  });

  /// 类型档的展示名（如「短鼻犬」「长毛猫」），入口页与速览卡上作说明用。
  final String label;

  /// 「先做这两件事」：入口页品种速览里挑出来给用户看的短句。
  final List<String> quickWins;

  /// 四章各一张专属卡（键是章节 id）。
  final Map<PetGuideSectionId, PetGuideCard> cards;
}

/// 造一张品种专属卡（统一 scope，省掉每张卡重复写 `breedOnly`）。
PetGuideCard _breedCard({
  required String id,
  required String title,
  required String conclusion,
  required List<String> points,
  required List<PetGuideSource> sources,
  bool alert = false,
}) {
  return PetGuideCard(
    id: id,
    scope: PetGuideScope.breedOnly,
    title: title,
    conclusion: conclusion,
    points: points,
    sources: sources,
    alert: alert,
  );
}

/// 全 App 唯一一份「类型档 → 专属内容」。
///
/// 四章都必须给全：`PetGuideBreedProfile.cardsFor` 按章节取卡，缺章会让入口卡的
/// 「专属 N 条」与实际内容对不上。
final Map<PetGuideBreedTrait, PetGuideBreedTraitContent>
petGuideBreedTraitContents = <PetGuideBreedTrait, PetGuideBreedTraitContent>{
  // —————————————————————————— 犬 ——————————————————————————
  PetGuideBreedTrait.dogSled: PetGuideBreedTraitContent(
    label: '北方/雪橇型犬',
    quickWins: ['换毛季每天梳毛，平时每周 2–3 次。', '院墙与门窗先做防逃脱，出门先练召回。'],
    cards: {
      PetGuideSectionId.environment: _breedCard(
        id: 'breed-dog-sled-environment',
        title: '掉毛、挖洞与越狱',
        conclusion: '先把家和院子按"它会跑"的标准改造好。',
        points: [
          '双层被毛每年两次大换毛：换毛季每天梳 10 分钟，平时每周 2–3 次。',
          '雪橇犬擅长挖洞和越狱：院墙至少 1.8 米，墙根埋网，院门装锁扣。',
          '它们怕热不怕冷：夏天避开正午，室内保持 24–26℃，不要剃光被毛。',
          '单独关笼消耗不了精力，反而更容易拆家；留一块固定的活动区。',
        ],
        sources: [PetGuideSource.breedGuide, PetGuideSource.aaha],
      ),
      PetGuideSectionId.diet: _breedCard(
        id: 'breed-dog-sled-diet',
        title: '按运动量给粮，别按"它想吃"给',
        conclusion: '中大型北方犬吃得多，肥胖与胃扭转都要防。',
        points: [
          '按包装建议量结合体况评分调整，每周称一次体重。',
          '深胸犬少量多餐、用慢食碗，饭后 1 小时不做剧烈运动。',
          '换毛期皮肤需要优质蛋白与 Omega-3，不要用人吃的补品代替。',
          '夏天食欲下降属正常：先排除发热与肠胃问题，别用零食补足。',
        ],
        sources: [PetGuideSource.nutrition, PetGuideSource.emergency],
      ),
      PetGuideSectionId.behavior: _breedCard(
        id: 'breed-dog-sled-behavior',
        title: '召回是生命线，精力要每天清空',
        conclusion: '北方犬独立、爱跑，户外必须先练召回。',
        points: [
          '每天至少 1–2 小时高强度活动（奔跑、拉拽游戏、嗅闻），分两次。',
          '召回从室内 1 米开始，用高价值零食，逐步加距离与干扰。',
          '没练好召回不进开放式场地；牵引绳选固定长度，不用伸缩绳。',
          '拆家多半是精力与无聊：漏食玩具、嗅闻垫、啃咬物轮换，出门前先消耗。',
        ],
        sources: [PetGuideSource.aaha, PetGuideSource.fearFree],
      ),
      PetGuideSectionId.health: _breedCard(
        id: 'breed-dog-sled-health',
        title: '髋关节、眼睛与皮肤',
        conclusion: '幼年期控体重、少跳楼梯，成年后每年体检。',
        points: [
          '髋关节发育不良有品种倾向：幼犬期避免长时间上下楼与硬地跳跃，控制体重。',
          '萨摩耶、哈士奇有遗传性眼病（如 PRA、白内障），成年后每年查一次眼睛。',
          '双层被毛下的皮肤问题发现晚：洗澡后彻底吹干，每周翻看腋下、耳后与腹股沟。',
          '深胸犬出现干呕、腹部膨大、流口水，按胃扭转急症立即送医。',
        ],
        sources: [PetGuideSource.breedGuide, PetGuideSource.emergency],
      ),
    },
  ),
  PetGuideBreedTrait.dogLongCoat: PetGuideBreedTraitContent(
    label: '长毛/需美容犬',
    quickWins: ['每天梳 5–10 分钟，耳后、腋下、后腿内侧别漏。', '洗澡后彻底吹干，潮湿被毛最容易起皮疹。'],
    cards: {
      PetGuideSectionId.environment: _breedCard(
        id: 'breed-dog-long-coat-environment',
        title: '梳毛是每天都要做的事',
        conclusion: '长毛犬的皮肤病，多半从打结开始。',
        points: [
          '每天梳 5–10 分钟，重点耳后、腋下、后腿内侧、尾根。',
          '每 1–2 周洗澡并彻底吹干；被毛潮着捂 2 小时以上就容易起皮疹。',
          '脚底毛要剪短，否则在光滑地板上会打滑、脚趾容易受伤。',
          '打结严重时先剪开再梳，不要从根部硬拽——拽疼一次，以后就不让梳了。',
        ],
        sources: [PetGuideSource.breedGuide, PetGuideSource.aaha],
      ),
      PetGuideSectionId.diet: _breedCard(
        id: 'breed-dog-long-coat-diet',
        title: '别把"毛多"当成"可以多吃"',
        conclusion: '长毛盖住肋骨，体重靠手摸、不靠眼看。',
        points: [
          '每周固定时间称重，摸得到肋骨、看不出肋骨是合适。',
          '体重上涨 5% 就先减零食，再考虑减主粮 10%。',
          '皮肤反复发红、瘙痒，先排查跳蚤、食物过敏与洗澡频率，不要自己加保健品。',
          '换粮仍走七日法；长毛犬软便时更容易粘毛，要及时修剪肛门周围。',
        ],
        sources: [PetGuideSource.nutrition, PetGuideSource.aaha],
      ),
      PetGuideSectionId.behavior: _breedCard(
        id: 'breed-dog-long-coat-behavior',
        title: '从小练"被摆弄"',
        conclusion: '梳毛、剪指甲、吹风，都要从幼年开始脱敏。',
        points: [
          '每天摸耳朵、翻脚掌、碰嘴巴各 10 秒并给零食，持续两周。',
          '吹风机从最小风量、最远距离开始，配合零食，不要按住硬吹。',
          '长毛犬容易在草地捡食，出门练"放下"与"看我"。',
          '第一次去美容院只做短时体验，剪一点就回家，别当成惩罚场所。',
        ],
        sources: [PetGuideSource.fearFree],
      ),
      PetGuideSectionId.health: _breedCard(
        id: 'breed-dog-long-coat-health',
        title: '耳道、皮肤与关节',
        conclusion: '垂耳长毛犬的耳道，每周至少看一次。',
        points: [
          '垂耳犬（金毛、边牧、贵宾）耳道不通风：每周检查，洗澡时棉球塞耳、事后取出。',
          '皮肤瘙痒超过两周要就医，别长期自行用激素药膏。',
          '金毛、拉布拉多等大型长毛犬 6 岁后关注关节与肿瘤筛查。',
          '泪痕明显（比熊、贵宾、马尔济斯）先查饮食与泪管，不要只擦不查。',
        ],
        sources: [PetGuideSource.breedGuide, PetGuideSource.aaha],
      ),
    },
  ),
  PetGuideBreedTrait.dogFlatFace: PetGuideBreedTraitContent(
    label: '短鼻犬',
    quickWins: ['夏天室温 24–26℃，正午不出门。', '用胸背代替项圈，饭后 30 分钟不跑跳。'],
    cards: {
      PetGuideSectionId.environment: _breedCard(
        id: 'breed-dog-flat-face-environment',
        title: '先给家降温，再谈运动',
        conclusion: '短鼻犬散热差，夏天是高风险季节。',
        points: [
          '室温保持 24–26℃，夏天全天开空调或风扇，不要关在密闭阳台。',
          '用胸背代替项圈，遛狗时不让它持续拽绳。',
          '高温时段等地面凉透再出门，随身带水，走 10 分钟就休息。',
          '航空箱要够大、通风；长途出行前先问兽医。',
        ],
        sources: [PetGuideSource.breedGuide, PetGuideSource.fearFree],
      ),
      PetGuideSectionId.diet: _breedCard(
        id: 'breed-dog-flat-face-diet',
        title: '小碗分次喂，饭后先安静',
        conclusion: '短鼻犬吃快了容易呛，肥胖会加重呼吸负担。',
        points: [
          '每天 2–3 餐，用小碗或慢食碗，避免一次大口吞。',
          '体重每增加 10%，呼吸与关节负担都会明显上升。',
          '饭后 30 分钟内不跑跳、不兴奋玩耍，防呛咳与呕吐。',
          '打鼾声突然变大、吃东西呛咳变频繁，都记下来告诉兽医。',
        ],
        sources: [PetGuideSource.nutrition, PetGuideSource.aaha],
      ),
      PetGuideSectionId.behavior: _breedCard(
        id: 'breed-dog-flat-face-behavior',
        title: '用奖励教，不用拉扯教',
        conclusion: '短鼻犬一兴奋就喘，训练要短、要停。',
        points: [
          '每次训练 3–5 分钟，发现喘得厉害立刻停下休息。',
          '用零食引导坐下、等待，避免拽绳、按头这类压迫呼吸的动作。',
          '出门遇到其他狗先拉开距离，等它冷静再接近。',
          '打呼、张口呼吸是常态；舌头发紫、呼吸费力不是常态。',
        ],
        sources: [PetGuideSource.fearFree],
      ),
      PetGuideSectionId.health: _breedCard(
        id: 'breed-dog-flat-face-health',
        title: '呼吸、褶皱、眼睛',
        conclusion: '出现呼吸费力或舌头发紫，立刻就医。',
        points: [
          '鼻翼窄、软腭长（BOAS）：打鼾响、运动不耐受、睡觉憋醒，要评估是否手术。',
          '皮肤褶皱每天擦干、保持干燥；发红有异味要就医，别扑爽身粉。',
          '眼球突出，避免粗硬玩具与尖草；眼睛发红、眯眼要及时看。',
          '麻醉风险高：任何手术前都告知兽医短鼻情况，必要时转专科。',
        ],
        sources: [PetGuideSource.breedGuide, PetGuideSource.emergency],
      ),
    },
  ),
  PetGuideBreedTrait.dogShortLeg: PetGuideBreedTraitContent(
    label: '短腿长背犬',
    quickWins: ['沙发床边放坡道，家里铺防滑垫。', '每周称重，摸得到肋骨才算合格。'],
    cards: {
      PetGuideSectionId.environment: _breedCard(
        id: 'breed-dog-short-leg-environment',
        title: '防滑、坡道、少跳',
        conclusion: '短腿长背，最怕滑倒与从高处跳下。',
        points: [
          '客厅、走廊铺防滑垫，沙发与床边放坡道或台阶。',
          '上下楼尽量抱着，成年后也不要每天自己跑楼梯。',
          '抱的时候一手托胸、一手托臀，不要单拎前腿。',
          '食碗垫高到胸口高度，减少低头时腰背压力。',
        ],
        sources: [PetGuideSource.breedGuide, PetGuideSource.aaha],
      ),
      PetGuideSectionId.diet: _breedCard(
        id: 'breed-dog-short-leg-diet',
        title: '体重多一分，腰背重一分',
        conclusion: '按体况定量，零食不超过每日总热量 10%。',
        points: [
          '每周称重一次，超重先减零食，再减主粮 10%。',
          '不要用"补钙"防脊椎问题，补钙过量反而有害。',
          '每天两次散步；游泳是很好的低冲击运动。',
          '换粮走七日法，体重下降要慢，每周不超过体重的 1–2%。',
        ],
        sources: [PetGuideSource.nutrition, PetGuideSource.aaha],
      ),
      PetGuideSectionId.behavior: _breedCard(
        id: 'breed-dog-short-leg-behavior',
        title: '管住"跳"和"急转"',
        conclusion: '追球、接飞盘这类急停急转要少做。',
        points: [
          '用嗅闻散步、草地慢跑代替高强度跳跃。',
          '从高处跳下前先叫住，抱下来再奖励。',
          '幼年期不要做长时间爬楼训练。',
          '出现不愿跳、弓背、碰背就叫，先限制活动并就医。',
        ],
        sources: [PetGuideSource.aaha],
      ),
      PetGuideSectionId.health: _breedCard(
        id: 'breed-dog-short-leg-health',
        title: '后腿无力，别当成"老了"',
        conclusion: '椎间盘突出与退行性脊髓病都要早识别。',
        points: [
          '椎间盘突出：突然弓背、后腿发软、走路摇晃，严重时会大小便失禁。',
          '退行性脊髓病（DM）多见于柯基：后腿拖行、脚背磨破，进展缓慢但不可逆。',
          '出现后腿异常先限制活动、铺软垫，尽快拍片或做神经学检查。',
          '每年体检加一次步态评估，7 岁后每半年一次。',
        ],
        sources: [PetGuideSource.breedGuide, PetGuideSource.aaha],
      ),
    },
  ),
  PetGuideBreedTrait.dogSmall: PetGuideBreedTraitContent(
    label: '小型犬',
    quickWins: ['沙发床边放台阶，收好能吞的小物件。', '每周刷 3 次牙，幼犬少量多餐防低血糖。'],
    cards: {
      PetGuideSectionId.environment: _breedCard(
        id: 'breed-dog-small-environment',
        title: '给小体型做减法',
        conclusion: '高度、缝隙、温度，是小型犬的三个风险源。',
        points: [
          '沙发、床边放台阶或坡道，地面铺防滑垫。',
          '收好能被吞下的小物件：橡皮筋、纽扣、药片、骨头渣。',
          '冬天外出穿轻便保暖衣，但不要长时间捂着。',
          '围栏与航空箱要留出转身空间，过大过小都不安全。',
        ],
        sources: [PetGuideSource.aaha, PetGuideSource.fearFree],
      ),
      PetGuideSectionId.diet: _breedCard(
        id: 'breed-dog-small-diet',
        title: '少量多餐，牙齿要早刷',
        conclusion: '小型幼犬容易低血糖，牙结石也比大狗长得快。',
        points: [
          '幼犬每天 3–4 餐，间隔不超过 6 小时，出门随身带一点粮。',
          '每周至少刷 3 次牙；小型犬牙结石与牙周病高发。',
          '零食切小块，整颗坚果、硬骨头不要给。',
          '按品种标准控制体重，胖一点对髌骨和气管都是负担。',
        ],
        sources: [PetGuideSource.nutrition, PetGuideSource.aaha],
      ),
      PetGuideSectionId.behavior: _breedCard(
        id: 'breed-dog-small-behavior',
        title: '小不代表不用练',
        conclusion: '吠叫、护食、扑人，都要在幼年期教。',
        points: [
          '每天见不同的人、听不同的声音，保持"还能吃零食"的距离。',
          '吠叫时先用"叫它来做一件事"打断，再奖励安静，不要吼回去。',
          '不要因为体型小就总抱着：自己走、自己探索，才不容易胆小。',
          '训练一次 3–5 分钟，一天 2–3 次。',
        ],
        sources: [PetGuideSource.fearFree, PetGuideSource.aaha],
      ),
      PetGuideSectionId.health: _breedCard(
        id: 'breed-dog-small-health',
        title: '髌骨、气管、牙',
        conclusion: '走路偶尔三条腿跳一下，要尽早查髌骨。',
        points: [
          '髌骨脱位：走路偶尔跳一下、后腿突然不敢落地，早期干预效果好。',
          '气管塌陷：像鹅叫的干咳，兴奋或拽绳时加重，用胸背代替项圈。',
          '幼犬低血糖：发抖、站不稳、牙龈发白，立刻喂糖并就医。',
          '7 岁后每年查牙科与心脏（二尖瓣反流在小体型高发）。',
        ],
        sources: [PetGuideSource.breedGuide, PetGuideSource.aaha],
      ),
    },
  ),
  PetGuideBreedTrait.dogLarge: PetGuideBreedTraitContent(
    label: '大型犬',
    quickWins: ['幼犬期别催长：不额外补钙、不长时间跑跳。', '少量多餐 + 慢食碗，饭后 1 小时不剧烈运动。'],
    cards: {
      PetGuideSectionId.environment: _breedCard(
        id: 'breed-dog-large-environment',
        title: '空间、地面、围栏',
        conclusion: '大狗需要能转身的空间，也需要不打滑的地面。',
        points: [
          '幼犬期地面防滑，避免在瓷砖上反复奔跑急停。',
          '围栏高度按站立高度加 30 厘米，门锁要防它自己打开。',
          '窝垫要能完全摊开，别用小号窝凑合。',
          '出行用合适尺寸的航空箱或车载固定，不要让它站在副驾。',
        ],
        sources: [PetGuideSource.aaha],
      ),
      PetGuideSectionId.diet: _breedCard(
        id: 'breed-dog-large-diet',
        title: '幼犬别催长，成年别过量',
        conclusion: '大型幼犬长得快，吃太补反而伤关节。',
        points: [
          '选大型幼犬专用粮，按体重曲线喂，不额外补钙。',
          '幼犬 3–4 餐，用慢食碗，饭后 1 小时不剧烈运动。',
          '深胸犬防胃扭转：避免一次大量进食、大量饮水后运动。',
          '成年后按体况评分维持，肥胖会显著加重关节负担。',
        ],
        sources: [PetGuideSource.nutrition, PetGuideSource.emergency],
      ),
      PetGuideSectionId.behavior: _breedCard(
        id: 'breed-dog-large-behavior',
        title: '力量大，规则要更早立',
        conclusion: '爆冲、扑人、护食，在它还小的时候就要教。',
        points: [
          '幼犬期练松绳行走与"坐下等待"，不要等它长到 30 公斤再教。',
          '用胸背或头套配合正向训练，不靠猛拽。',
          '每天保证运动与嗅闻，精力没清空时训练效果差。',
          '大型犬社交要控制强度，避免和体型差距过大的狗硬玩。',
        ],
        sources: [PetGuideSource.fearFree, PetGuideSource.aaha],
      ),
      PetGuideSectionId.health: _breedCard(
        id: 'breed-dog-large-health',
        title: '髋肘关节与心脏',
        conclusion: '一岁前别做长距离奔跑与跳跃。',
        points: [
          '髋/肘关节发育不良：跛行、起身困难、后躯摇摆，早查早干预。',
          '幼年期控制体重与运动强度，避免硬地跳跃与长跑。',
          '大型犬 5–6 岁后关注心脏与肿瘤筛查（金毛、拉布拉多尤其）。',
          '出现腹部膨大、干呕、流口水，按胃扭转立刻送医。',
        ],
        sources: [PetGuideSource.breedGuide, PetGuideSource.aaha],
      ),
    },
  ),

  // —————————————————————————— 猫 ——————————————————————————
  PetGuideBreedTrait.catLongCoat: PetGuideBreedTraitContent(
    label: '长毛猫',
    quickWins: ['每天梳毛 5–10 分钟，重点腹部与后腿内侧。', '多喝水 + 化毛产品，防毛球梗阻。'],
    cards: {
      PetGuideSectionId.environment: _breedCard(
        id: 'breed-cat-long-coat-environment',
        title: '梳毛，是对猫和家都好的事',
        conclusion: '长毛猫的打结与毛球，靠日常梳毛防。',
        points: [
          '每天梳 5–10 分钟，重点腹部、腋下、后腿内侧、尾根。',
          '换毛季加排梳；打结严重先剪开再梳，不要硬拽。',
          '准备化毛膏或化毛粮，鼓励喝水，帮助排出毛球。',
          '猫爬架与窗台留位置，长毛猫也需要高处观察。',
        ],
        sources: [PetGuideSource.catEnvironment, PetGuideSource.breedGuide],
      ),
      PetGuideSectionId.diet: _breedCard(
        id: 'breed-cat-long-coat-diet',
        title: '化毛靠"梳 + 水 + 纤维"',
        conclusion: '毛球频繁，先加梳毛与饮水，再考虑化毛产品。',
        points: [
          '提高湿粮占比，多点位水碗或流动水，帮助排毛。',
          '化毛膏按说明用，不要长期天天喂。',
          '长毛猫也容易胖：每周称重，按体况评分定量。',
          '频繁干呕、便秘、食欲下降，要就医排除毛球梗阻。',
        ],
        sources: [PetGuideSource.nutrition, PetGuideSource.breedGuide],
      ),
      PetGuideSectionId.behavior: _breedCard(
        id: 'breed-cat-long-coat-behavior',
        title: '梳毛从"一小下"开始',
        conclusion: '被梳疼过的猫，很难再安静趴好。',
        points: [
          '先用宽齿梳梳 10 秒、给冻干，逐步增加时间。',
          '打结处用手指分开再梳，不要从根部硬拉。',
          '猫躲开就停，不要追着梳。',
          '每天固定时间梳毛，形成可预期的节奏。',
        ],
        sources: [PetGuideSource.fearFree],
      ),
      PetGuideSectionId.health: _breedCard(
        id: 'breed-cat-long-coat-health',
        title: '毛球、皮肤、心脏',
        conclusion: '布偶、缅因要关注 HCM，建议做一次心脏超声。',
        points: [
          '毛球梗阻：频繁干呕吐不出、便秘、不吃，尽快就医。',
          '皮肤藏在毛下：每周翻看腋下、腹部，发现结痂、皮屑及时看。',
          '布偶、缅因、波斯有 HCM 倾向，成年后做一次心脏超声。',
          '肛门周围的长毛要修剪，防止软便粘毛。',
        ],
        sources: [PetGuideSource.breedGuide, PetGuideSource.aaha],
      ),
    },
  ),
  PetGuideBreedTrait.catLarge: PetGuideBreedTraitContent(
    label: '大型猫',
    quickWins: ['砂盆至少是体长的 1.5 倍，跳台要固定牢。', '成年后做一次心脏超声，排查 HCM。'],
    cards: {
      PetGuideSectionId.environment: _breedCard(
        id: 'breed-cat-large-environment',
        title: '大猫需要更大的砂盆与跳台',
        conclusion: '砂盆长度至少是体长的 1.5 倍。',
        points: [
          '砂盆边缘要低、入口要宽，方便进出。',
          '猫爬架选承重更大的款，层板要能完全趴下。',
          '高处跳台与窗台要固定牢，避免跳塌。',
          '食碗垫高 5–10 厘米，减少颈部压力。',
        ],
        sources: [PetGuideSource.catEnvironment, PetGuideSource.breedGuide],
      ),
      PetGuideSectionId.diet: _breedCard(
        id: 'breed-cat-large-diet',
        title: '长得大，不代表要喂得多',
        conclusion: '按体况定量，别把"大猫"当多吃的理由。',
        points: [
          '幼猫按大型猫粮的建议量，分 3–4 餐。',
          '每周称重，体重曲线陡增就减量。',
          '湿粮 + 多点位饮水，保护泌尿与心脏。',
          '零食不超过每日总热量的 10%。',
        ],
        sources: [PetGuideSource.nutrition, PetGuideSource.aaha],
      ),
      PetGuideSectionId.behavior: _breedCard(
        id: 'breed-cat-large-behavior',
        title: '性格温和，也要每天玩',
        conclusion: '大型猫同样需要狩猎游戏与攀爬。',
        points: [
          '每天 2 次 × 10–15 分钟逗猫棒，完整走完狩猎序列。',
          '提供能承重的抓板与猫抓柱。',
          '布偶黏人：独处时间长要留玩具与高处休息位。',
          '抱猫时托住后腿，不要只抱前肢。',
        ],
        sources: [PetGuideSource.fearFree, PetGuideSource.catEnvironment],
      ),
      PetGuideSectionId.health: _breedCard(
        id: 'breed-cat-large-health',
        title: 'HCM 与关节，重点筛查',
        conclusion: '布偶、缅因成年后建议做一次心脏超声。',
        points: [
          'HCM 早期可能没有症状，呼吸变快、活动下降要警惕。',
          '大型猫关节负担大：控制体重，提供软垫与坡道。',
          '长毛品种配合每天梳毛，防毛球。',
          '每年体检加心脏听诊，必要时做超声。',
        ],
        sources: [PetGuideSource.breedGuide, PetGuideSource.aaha],
      ),
    },
  ),
  PetGuideBreedTrait.catFlatFace: PetGuideBreedTraitContent(
    label: '扁脸猫',
    quickWins: ['室温 24–26℃，用低粉尘猫砂。', '每天擦眼角，呼吸费力立刻就医。'],
    cards: {
      PetGuideSectionId.environment: _breedCard(
        id: 'breed-cat-flat-face-environment',
        title: '凉、静、干净',
        conclusion: '鼻腔短，怕热怕闷，也怕灰尘。',
        points: [
          '室温保持 24–26℃，避免闷热角落与空调直吹。',
          '用低粉尘猫砂，减少呼吸道刺激。',
          '食碗浅而宽，避免胡须压迫；水碗多点位。',
          '家里减少香水、烟与香薰。',
        ],
        sources: [PetGuideSource.breedGuide, PetGuideSource.catEnvironment],
      ),
      PetGuideSectionId.diet: _breedCard(
        id: 'breed-cat-flat-face-diet',
        title: '浅碗慢食，别让它吃进空气',
        conclusion: '扁脸猫吃快了容易呛，少量多餐更好。',
        points: [
          '用浅口宽碗或慢食碗，少量多餐。',
          '控制体重，肥胖会加重呼吸负担。',
          '以湿粮为主，帮助补水。',
          '饭后不要立刻剧烈玩耍。',
        ],
        sources: [PetGuideSource.nutrition, PetGuideSource.aaha],
      ),
      PetGuideSectionId.behavior: _breedCard(
        id: 'breed-cat-flat-face-behavior',
        title: '不强迫，给它退路',
        conclusion: '扁脸猫更容易紧张，互动要等它先靠近。',
        points: [
          '让它自己决定靠近，不追着抱。',
          '每天固定玩耍时间，用逗猫棒而不是手。',
          '提供安静躲藏处；访客多时让它留在安静房间。',
          '训练用零食，一次 1–2 分钟。',
        ],
        sources: [PetGuideSource.fearFree],
      ),
      PetGuideSectionId.health: _breedCard(
        id: 'breed-cat-flat-face-health',
        title: '泪痕要擦，更要查原因',
        conclusion: '呼吸费力、张口呼吸，立刻就医。',
        points: [
          '每天用生理盐水或专用湿巾擦眼角，保持干燥。',
          '泪痕突然加重、眼睛发红眯眼，要查角膜与泪管。',
          '鼻腔短：打鼾正常，张口呼吸、舌头发紫不正常。',
          '麻醉风险高，手术前告知扁脸情况。',
        ],
        sources: [PetGuideSource.breedGuide, PetGuideSource.emergency],
      ),
    },
  ),
  PetGuideBreedTrait.catFoldEar: PetGuideBreedTraitContent(
    label: '折耳猫',
    quickWins: ['沙发床边放坡道，减少高空跳。', '控制体重；尾巴僵硬、不愿跳要就医。'],
    cards: {
      PetGuideSectionId.environment: _breedCard(
        id: 'breed-cat-fold-ear-environment',
        title: '软垫、坡道，减少关节冲击',
        conclusion: '折耳基因影响软骨，跳上跳下要少。',
        points: [
          '沙发床边放坡道或台阶，地面铺软垫。',
          '猫爬架层板低一些、间距小一些。',
          '猫窝要有支撑，不要让它陷进去。',
          '保持环境稳定，减少应激。',
        ],
        sources: [PetGuideSource.breedGuide, PetGuideSource.catEnvironment],
      ),
      PetGuideSectionId.diet: _breedCard(
        id: 'breed-cat-fold-ear-diet',
        title: '体重越轻，关节越轻松',
        conclusion: '按体况定量，别让折耳猫胖。',
        points: [
          '每周称重，保持体况评分在合适区间。',
          '以湿粮为主，控制零食。',
          '关节补充剂（软骨素、Omega-3）先问兽医，不自行长期喂。',
          '出现不愿跳、走路僵硬，及时就医。',
        ],
        sources: [PetGuideSource.nutrition, PetGuideSource.aaha],
      ),
      PetGuideSectionId.behavior: _breedCard(
        id: 'breed-cat-fold-ear-behavior',
        title: '玩得动，但别玩太猛',
        conclusion: '短时、低强度、多次。',
        points: [
          '用逗猫棒在地面引导，少做高空扑跳。',
          '每次 5–10 分钟，观察它是否愿意继续。',
          '不强行拉伸、不按关节。',
          '提供抓板与嗅闻游戏，满足探索需求。',
        ],
        sources: [PetGuideSource.fearFree],
      ),
      PetGuideSectionId.health: _breedCard(
        id: 'breed-cat-fold-ear-health',
        title: '折耳不是"可爱"，是软骨问题',
        conclusion: '尾巴僵硬、脚趾变形、不愿跳，都要查。',
        points: [
          '折耳基因会导致全身软骨发育异常，不只是耳朵。',
          '早期信号：尾巴粗硬不能弯、脚趾关节肿大、走路僵硬。',
          '疼痛管理必须由兽医评估，不要自行用人的止痛药。',
          '不建议折耳与折耳配种；已养的家庭重点在减重与低冲击环境。',
        ],
        sources: [PetGuideSource.breedGuide, PetGuideSource.aaha],
      ),
    },
  ),
  PetGuideBreedTrait.catChubby: PetGuideBreedTraitContent(
    label: '易胖短毛猫',
    quickWins: ['定时定量，别长期自由采食。', '每周称重；公猫尿不出立刻就医。'],
    cards: {
      PetGuideSectionId.environment: _breedCard(
        id: 'breed-cat-chubby-environment',
        title: '把"吃"变成需要动脑的事',
        conclusion: '短毛猫不挑环境，最该改造的是喂食方式。',
        points: [
          '用漏食球、嗅闻垫、藏食游戏替代一部分碗喂。',
          '猫爬架、窗台、抓板给足，增加日常活动。',
          '每天 2 次逗猫棒，每次 10 分钟。',
          '多猫家庭分开喂，避免抢食。',
        ],
        sources: [PetGuideSource.catEnvironment, PetGuideSource.aaha],
      ),
      PetGuideSectionId.diet: _breedCard(
        id: 'breed-cat-chubby-diet',
        title: '英短、橘猫最容易胖',
        conclusion: '定时定量，别长期自由采食。',
        points: [
          '按体况评分定量，成年猫每天 2–3 餐。',
          '每周称重，体重上涨 5% 就减 10% 主粮。',
          '提高湿粮占比，减少干粮零食。',
          '减肥要慢：每周减重不超过体重的 1–2%。',
        ],
        sources: [PetGuideSource.nutrition],
      ),
      PetGuideSectionId.behavior: _breedCard(
        id: 'breed-cat-chubby-behavior',
        title: '短毛猫也需要每天玩',
        conclusion: '玩够的猫，才不容易乱抓乱尿。',
        points: [
          '每天完整狩猎游戏 2 次。',
          '抓板放在它常抓的位置，材质多试几种。',
          '环境变化（搬家、新成员）先给安全房间过渡。',
          '乱尿先查泌尿疾病，再改砂盆与环境。',
        ],
        sources: [PetGuideSource.fearFree, PetGuideSource.catEnvironment],
      ),
      PetGuideSectionId.health: _breedCard(
        id: 'breed-cat-chubby-health',
        title: '心脏、肾脏、体重',
        conclusion: '英短、美短有 HCM 倾向，体检要查。',
        points: [
          '呼吸变快、活动下降要查心脏，必要时做心脏超声。',
          '英短、波斯系关注多囊肾（PKD），体检做肾脏超声。',
          '公猫尿闭是急症：频繁蹲砂盆却尿不出，立刻就医。',
          '每年体检：体重、口腔、心脏听诊、血检与尿检。',
        ],
        sources: [PetGuideSource.breedGuide, PetGuideSource.emergency],
      ),
    },
  ),
};
