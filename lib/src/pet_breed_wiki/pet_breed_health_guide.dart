import '../config/app_config.dart';
import '../data/pet_breed_catalog.dart';
import 'pet_breed_wiki_models.dart';

/// 一条健康提示：中英各一份、按下标一一对应（与词条标签 [PetBreedWikiTag] 同一口径，
/// 拆成两张表维护早晚会错位）。
typedef PetBreedHealthPoint = ({String zh, String en});

/// 品种的**健康类型档**。
///
/// 用户口径 2026-12-03：详情页底部要加一块「健康建议」，**根据品种类型**提醒「需要重点关注
/// 什么 / 日常护理 / 异常表现」。
///
/// 这一页收录 50 支品种，但目录里有近 200 支；逐支写一份既不现实、也难保准确，所以按
/// **养起来健康上最像的一类**分档（短鼻、短腿、长毛、体型、脸型、耳型、遗传特点各一档），
/// 每一档写一份三段式建议（[PetBreedHealthGuide]）。归不到特殊档的品种落各自物种的通用档，
/// 所以任何品种点进来都有内容可读。
enum PetBreedHealthType {
  /// 短鼻（短头颅）犬：巴哥 / 法斗 / 英斗 / 拳师 / 西施等。
  dogFlatFace,

  /// 短腿长背犬：柯基 / 腊肠（椎间盘压力大）。
  dogShortLeg,

  /// 长毛 / 需要定期美容的犬：金毛 / 萨摩耶 / 贵宾（泰迪）等。
  dogLongCoat,

  /// 小型犬（10kg 以内那一档）。
  dogSmall,

  /// 大型犬（25kg 以上那一档）。
  dogLarge,

  /// 犬的通用档（体型 / 毛型都不特殊的犬种）。
  dogGeneric,

  /// 苏格兰折耳猫（软骨发育异常）。
  catFoldEar,

  /// 扁脸猫：波斯 / 异国短毛（加菲）/ 喜马拉雅 / 金吉拉。
  catFlatFace,

  /// 大型猫：缅因 / 布偶 / 挪威森林（心脏负担重）。
  catLarge,

  /// 长毛猫：布偶 / 波斯 / 缅因 / 金吉拉等。
  catLongCoat,

  /// 猫的通用档（短毛、体型脸型都不特殊）。
  catGeneric,
}

/// 一份健康建议：**重点关注 / 日常护理 / 异常表现**三段。
///
/// 每段是若干条短提示（不是一大段文字）：用户要的是"能照着看、照着做"的提醒，
/// 一屏扫得完比写得漂亮重要。
final class PetBreedHealthGuide {
  const PetBreedHealthGuide({
    required this.focus,
    required this.care,
    required this.warnings,
  });

  /// 重点关注：这一类最该盯住的问题。
  final List<PetBreedHealthPoint> focus;

  /// 日常护理：平时就该做的事。
  final List<PetBreedHealthPoint> care;

  /// 异常表现：出现这些就该就医。
  final List<PetBreedHealthPoint> warnings;

  List<String> displayFocus(AppLanguage language) => _display(focus, language);

  List<String> displayCare(AppLanguage language) => _display(care, language);

  List<String> displayWarnings(AppLanguage language) =>
      _display(warnings, language);
}

/// 按语言取一组提示（英文缺失时回落中文，与词条标签同一口径）。
List<String> _display(List<PetBreedHealthPoint> points, AppLanguage language) {
  return <String>[
    for (final point in points)
      language == AppLanguage.english && point.en.isNotEmpty
          ? point.en
          : point.zh,
  ];
}

/// 全 App 唯一一份「类型档 → 健康建议」。
///
/// 三段内容的边界（避免三段互相串）：
/// * **重点关注**＝这一类天生的身体特点带来的风险（短鼻的呼吸、大型犬的关节…）；
/// * **日常护理**＝主人平时能直接做的事（梳毛、刷牙、称重、控制体重…）；
/// * **异常表现**＝出现就该联系兽医的具体信号，写成能对照观察的样子。
///
/// 口径是**通用照护提示**，不诊断、不开药、不替代兽医（与「能不能吃」页页脚同一态度，
/// 卡片最后一行由页面补免责说明）。
const Map<PetBreedHealthType, PetBreedHealthGuide>
petBreedHealthGuides = <PetBreedHealthType, PetBreedHealthGuide>{
  PetBreedHealthType.dogFlatFace: PetBreedHealthGuide(
    focus: <PetBreedHealthPoint>[
      (
        zh: '短鼻犬天生鼻腔窄，怕热、怕闷、怕剧烈运动，夏天尤其要当心。',
        en: 'A short muzzle means narrow airways — heat, stuffiness and hard exercise are all risky, summer especially.',
      ),
      (
        zh: '眼球比其他犬种突出，玩闹时容易被抓伤或蹭伤角膜。',
        en: 'The eyes sit further out than in other dogs, so play injuries and scratches are common.',
      ),
    ],
    care: <PetBreedHealthPoint>[
      (
        zh: '夏天只在清晨或傍晚出门，任何季节都不要把它单独留在车里。',
        en: 'Walk early or late in summer, and never leave it alone in a parked car.',
      ),
      (
        zh: '用胸背带代替脖圈，牵引时别勒住脖子。',
        en: 'Use a harness instead of a collar so the throat is never pulled tight.',
      ),
      (
        zh: '小碗分次喂，饭后半小时内别跑跳。',
        en: 'Feed smaller portions more often, and keep it calm for half an hour after meals.',
      ),
    ],
    warnings: <PetBreedHealthPoint>[
      (
        zh: '张口喘得像打呼、舌头发紫、呼吸明显费力。',
        en: 'Loud snoring-style breathing, a purple tongue, or obvious effort to breathe.',
      ),
      (
        zh: '眼睛发红、怕光、眯眼或有分泌物。',
        en: 'Red or light-shy eyes, squinting, or discharge.',
      ),
      (zh: '频繁干呕却吐不出东西。', en: 'Repeated retching that brings nothing up.'),
    ],
  ),
  PetBreedHealthType.dogShortLeg: PetBreedHealthGuide(
    focus: <PetBreedHealthPoint>[
      (
        zh: '腿短背长，椎间盘压力大，是这类犬最该防的问题。',
        en: 'A long back on short legs loads the spinal discs — that is the main risk here.',
      ),
      (
        zh: '它们也容易发胖，体重多一分，腰背的负担就重一分。',
        en: 'They gain weight easily, and every extra gram weighs on the back.',
      ),
    ],
    care: <PetBreedHealthPoint>[
      (
        zh: '上下楼、上下沙发尽量抱着，或者给它一条坡道。',
        en: 'Carry it up and down stairs and sofas, or put in a ramp.',
      ),
      (
        zh: '抱的时候用两只手平托胸和屁股，别单拎前腿。',
        en: 'Support the chest and rear with both hands — never lift it by the front legs.',
      ),
      (
        zh: '控制体重，摸得到肋骨为准。',
        en: 'Keep it lean enough that you can feel the ribs.',
      ),
    ],
    warnings: <PetBreedHealthPoint>[
      (
        zh: '突然不爱走路、弓着背、一碰背就叫。',
        en: 'Suddenly unwilling to walk, a hunched back, or yelping when touched.',
      ),
      (
        zh: '后腿发软、走路摇晃，或者拖着一只脚。',
        en: 'Wobbly hind legs, unsteady walking, or dragging a foot.',
      ),
      (zh: '突然控制不住大小便。', en: 'Sudden loss of bladder or bowel control.'),
    ],
  ),
  PetBreedHealthType.dogLongCoat: PetBreedHealthGuide(
    focus: <PetBreedHealthPoint>[
      (
        zh: '被毛厚，皮肤和耳朵的问题藏得深，发现时往往已经不轻。',
        en: 'A thick coat hides skin and ear problems until they are already advanced.',
      ),
      (
        zh: '换毛季掉毛成团，打结的毛会一直扯着皮肤。',
        en: 'In shedding season the coat comes out in clumps, and mats keep pulling on the skin.',
      ),
    ],
    care: <PetBreedHealthPoint>[
      (
        zh: '每天梳 5–10 分钟，重点腋下、耳后和后腿内侧。',
        en: 'Brush five to ten minutes a day, focusing on armpits, behind the ears and inner thighs.',
      ),
      (
        zh: '每 1–2 周洗一次并彻底吹干，湿毛捂着容易起皮肤问题。',
        en: 'Bathe every one to two weeks and dry thoroughly — damp coat invites skin trouble.',
      ),
      (
        zh: '定期剪掉趾间的毛、清理耳道。',
        en: 'Trim the hair between the toes and clean the ears regularly.',
      ),
    ],
    warnings: <PetBreedHealthPoint>[
      (
        zh: '皮肤发红、结痂、成片脱毛，或者一直抓挠。',
        en: 'Red or crusty skin, patchy hair loss, or constant scratching.',
      ),
      (
        zh: '耳朵有异味、频繁摇头、耳道里有黑褐色分泌物。',
        en: 'Smelly ears, frequent head shaking, or dark discharge in the ear canal.',
      ),
      (
        zh: '毛下面摸到硬块，或者某一块突然秃了。',
        en: 'A lump under the coat, or a patch that suddenly goes bald.',
      ),
    ],
  ),
  PetBreedHealthType.dogSmall: PetBreedHealthGuide(
    focus: <PetBreedHealthPoint>[
      (
        zh: '小型犬骨头细，膝关节（髌骨）和牙齿是最常出问题的地方。',
        en: 'Fine bones make the knee (patella) and the teeth the usual weak points.',
      ),
      (
        zh: '代谢快、胃小，一顿吃多了容易吐，幼犬还可能低血糖。',
        en: 'A fast metabolism and a small stomach mean one big meal can cause vomiting or, in puppies, low blood sugar.',
      ),
    ],
    care: <PetBreedHealthPoint>[
      (
        zh: '每周至少刷三次牙，小型犬牙结石长得比大狗快。',
        en: 'Brush its teeth at least three times a week — tartar builds faster than in big dogs.',
      ),
      (
        zh: '家里铺防滑垫，别让它反复从沙发、床上跳下来。',
        en: 'Add a non-slip mat, and stop it from jumping off sofas and beds again and again.',
      ),
      (
        zh: '幼年期每两周称一次体重，按体重给粮。',
        en: 'Weigh it every two weeks while it is growing, and feed by weight.',
      ),
    ],
    warnings: <PetBreedHealthPoint>[
      (
        zh: '走路时偶尔「三条腿跳一下」，过一会儿又恢复正常。',
        en: 'An occasional three-legged hop that then resolves on its own.',
      ),
      (
        zh: '口臭明显、牙龈发红、吃饭时歪着头嚼。',
        en: 'Noticeable bad breath, red gums, or chewing to one side.',
      ),
      (
        zh: '突然发抖、站不起来、精神很差，幼犬尤其要当心。',
        en: 'Sudden trembling, weakness or lethargy — especially urgent in puppies.',
      ),
    ],
  ),
  PetBreedHealthType.dogLarge: PetBreedHealthGuide(
    focus: <PetBreedHealthPoint>[
      (
        zh: '体重大，关节与骨骼负担最重，髋关节和肘关节是重点。',
        en: 'Heavy bodies load the joints most — hips and elbows come first.',
      ),
      (
        zh: '幼年期长得快，过早剧烈跑跳会伤到生长板。',
        en: 'Fast growth means hard jumping too early can damage the growth plates.',
      ),
    ],
    care: <PetBreedHealthPoint>[
      (
        zh: '每天给足一小时以上的活动量，一岁前避免长距离奔跑和跳跃。',
        en: 'An hour or more of activity a day, but no long runs or jumps before one year old.',
      ),
      (
        zh: '控制体重，摸得到肋骨为准。',
        en: 'Keep the weight down — you should be able to feel the ribs.',
      ),
      (
        zh: '七岁以后每年体检一次，重点看关节和心脏。',
        en: 'From age seven, a yearly check-up focused on joints and heart.',
      ),
    ],
    warnings: <PetBreedHealthPoint>[
      (
        zh: '跛行、起身困难、不愿意上下楼。',
        en: 'Limping, trouble getting up, or refusing stairs.',
      ),
      (zh: '后躯摇摆、后腿无力。', en: 'A swaying rear or weak hind legs.'),
      (
        zh: '频繁舔咬某个关节，趴下的动作发僵。',
        en: 'Licking at one joint, or stiff movement when lying down.',
      ),
    ],
  ),
  PetBreedHealthType.dogGeneric: PetBreedHealthGuide(
    focus: <PetBreedHealthPoint>[
      (
        zh: '先摸清它的活动量和食量，再定喂食与运动的节奏。',
        en: 'Learn its appetite and energy level first, then set the feeding and exercise rhythm.',
      ),
      (
        zh: '犬种之间差异很大，体重和牙齿是最通用的两个观察点。',
        en: 'Breeds differ widely, but weight and teeth are the two things worth watching in any dog.',
      ),
    ],
    care: <PetBreedHealthPoint>[
      (
        zh: '每天遛两次，随时有干净的饮水。',
        en: 'Two walks a day, with clean water always available.',
      ),
      (
        zh: '按月做体外驱虫、按医嘱做体内驱虫，疫苗按时打。',
        en: 'Monthly parasite prevention, deworming as advised, and vaccines on schedule.',
      ),
      (
        zh: '成年后每年体检一次，八岁以后加查血常规与生化。',
        en: 'A yearly check-up as an adult, plus blood work from age eight.',
      ),
    ],
    warnings: <PetBreedHealthPoint>[
      (
        zh: '不吃东西超过一天，或者反复呕吐、腹泻。',
        en: 'Not eating for more than a day, or repeated vomiting and diarrhoea.',
      ),
      (
        zh: '走路姿势变了、跛行、不愿意上下楼。',
        en: 'A changed gait, limping, or refusing stairs.',
      ),
      (zh: '呼吸急促、牙龈发白或发紫。', en: 'Fast breathing, or pale or bluish gums.'),
    ],
  ),
  PetBreedHealthType.catFoldEar: PetBreedHealthGuide(
    focus: <PetBreedHealthPoint>[
      (
        zh: '折耳是软骨发育异常的表现，受影响的其实还有全身的关节。',
        en: 'Folded ears signal a cartilage defect — the joints are affected too.',
      ),
      (
        zh: '这类猫的骨骼问题会随年龄慢慢明显，越早开始观察越好。',
        en: 'Bone problems show up gradually with age, so early watching matters.',
      ),
    ],
    care: <PetBreedHealthPoint>[
      (
        zh: '每半年看一次步态和跳跃意愿，把变化记下来。',
        en: 'Check gait and willingness to jump every six months, and note any change.',
      ),
      (
        zh: '别让它长期跳上跳下，给它坡道或者矮一点的家具。',
        en: 'Keep jumping to a minimum — add ramps or lower furniture.',
      ),
      (
        zh: '体重控制在偏轻的一侧，给关节减负。',
        en: 'Keep it on the lean side to spare the joints.',
      ),
    ],
    warnings: <PetBreedHealthPoint>[
      (
        zh: '尾巴僵硬、不愿意被摸尾巴根部。',
        en: 'A stiff tail, or refusing to be touched at the base of the tail.',
      ),
      (
        zh: '走路发僵、后腿外八、跳之前犹豫很久。',
        en: 'Stiff walking, splayed hind legs, or hesitating a long time before jumps.',
      ),
      (
        zh: '关节肿大，或者走路时能听到关节响。',
        en: 'Swollen joints, or audible clicking when it walks.',
      ),
    ],
  ),
  PetBreedHealthType.catFlatFace: PetBreedHealthGuide(
    focus: <PetBreedHealthPoint>[
      (
        zh: '鼻泪管短，泪痕、结膜炎和呼吸道问题是这一脸型最常见的事。',
        en: 'Short tear ducts make weepy eyes, conjunctivitis and airway trouble the usual problems.',
      ),
      (
        zh: '牙齿排列拥挤，牙周问题比普通猫更多。',
        en: 'Crowded teeth mean more dental trouble than in other cats.',
      ),
    ],
    care: <PetBreedHealthPoint>[
      (
        zh: '每天用湿棉片轻擦眼角，别让眼泪一直泡着皮肤。',
        en: 'Wipe the eye corners daily so tears do not sit on the skin.',
      ),
      (
        zh: '用浅口宽碗吃饭，减少下巴和鼻子蹭脏。',
        en: 'Use a shallow wide bowl to keep the chin and nose clean.',
      ),
      (
        zh: '每年检查一次牙齿，需要时洗牙。',
        en: 'Have the teeth checked yearly, with a scaling when needed.',
      ),
    ],
    warnings: <PetBreedHealthPoint>[
      (
        zh: '眼睛红肿、怕光，分泌物变成黄绿色。',
        en: 'Red, light-shy eyes, or yellow-green discharge.',
      ),
      (
        zh: '打喷嚏带血、鼻子堵、张口呼吸。',
        en: 'Sneezing with blood, a blocked nose, or open-mouth breathing.',
      ),
      (zh: '下巴长黑点、发红掉毛。', en: 'Black spots, redness or hair loss on the chin.'),
    ],
  ),
  PetBreedHealthType.catLarge: PetBreedHealthGuide(
    focus: <PetBreedHealthPoint>[
      (
        zh: '体型大、心脏负担重，肥厚型心肌病（HCM）是最需要留意的。',
        en: 'A big body means a heavier cardiac load — hypertrophic cardiomyopathy (HCM) is the main concern.',
      ),
      (
        zh: '它们长到三四岁才完全成年，幼年期不能按小猫的量喂。',
        en: 'They keep growing until three or four, so do not feed them like kittens.',
      ),
    ],
    care: <PetBreedHealthPoint>[
      (
        zh: '每年体检一次，条件允许做一次心脏超声筛查。',
        en: 'A yearly check-up, with a heart ultrasound if it is available.',
      ),
      (
        zh: '猫砂盆、猫爬架都按大猫的尺寸准备。',
        en: 'Size the litter box and the cat tree for a big cat.',
      ),
      (
        zh: '控制体重，大猫胖起来更难减。',
        en: 'Watch the weight — it is much harder for a big cat to slim down.',
      ),
    ],
    warnings: <PetBreedHealthPoint>[
      (
        zh: '呼吸变快、活动后张口呼吸，或者后腿突然无力。',
        en: 'Faster breathing, open-mouth breathing after play, or sudden hind-leg weakness.',
      ),
      (
        zh: '精神差、吃得少、不再愿意跳上跳下。',
        en: 'Low energy, poor appetite, or no longer jumping up.',
      ),
      (zh: '突然躲起来，叫声和平时不一样。', en: 'Suddenly hiding away, or an unusual cry.'),
    ],
  ),
  PetBreedHealthType.catLongCoat: PetBreedHealthGuide(
    focus: <PetBreedHealthPoint>[
      (
        zh: '毛长而密，毛球和打结是日常最需要盯的两件事。',
        en: 'A long dense coat makes hairballs and mats the two daily worries.',
      ),
      (
        zh: '皮肤问题藏在毛下面，等发现时往往已经比较明显。',
        en: 'Skin trouble hides under the coat until it is fairly advanced.',
      ),
    ],
    care: <PetBreedHealthPoint>[
      (
        zh: '每天梳毛，重点腹部、腋下和后腿内侧。',
        en: 'Brush daily, focusing on the belly, armpits and inner thighs.',
      ),
      (
        zh: '喂化毛膏或化毛粮，让它多喝水帮助排毛。',
        en: 'Use a hairball remedy or formula, and encourage it to drink.',
      ),
      (
        zh: '定期剪趾甲、清理耳道，耳内的长毛也要看。',
        en: 'Trim the nails and clean the ears regularly — long ear hair hides dirt.',
      ),
    ],
    warnings: <PetBreedHealthPoint>[
      (
        zh: '频繁干呕却吐不出毛球，吃得少、便秘。',
        en: 'Repeated retching without producing a hairball, poor appetite or constipation.',
      ),
      (
        zh: '毛下面成块打结，皮肤发红或者有皮屑。',
        en: 'Matting under the coat, or red skin and dandruff.',
      ),
      (
        zh: '呼吸变快，甚至张口呼吸。',
        en: 'Faster breathing, or even open-mouth breathing.',
      ),
    ],
  ),
  PetBreedHealthType.catGeneric: PetBreedHealthGuide(
    focus: <PetBreedHealthPoint>[
      (
        zh: '猫很会忍痛，不舒服往往先表现在吃喝、上厕所和活动量上。',
        en: 'Cats hide pain — changes usually show up first in eating, litter habits and activity.',
      ),
      (
        zh: '体重和尿量是家里最容易观察到的两个指标。',
        en: 'Weight and urine output are the two easiest things to track at home.',
      ),
    ],
    care: <PetBreedHealthPoint>[
      (
        zh: '每天铲猫砂，顺便看尿块的大小和数量。',
        en: 'Scoop daily, and note the size and number of clumps.',
      ),
      (
        zh: '每周称一次体重，或者摸肋骨判断胖瘦。',
        en: 'Weigh it weekly, or check the ribs to judge body condition.',
      ),
      (
        zh: '每年体检一次，疫苗和驱虫按时做。',
        en: 'A yearly check-up, with vaccines and parasite prevention on schedule.',
      ),
    ],
    warnings: <PetBreedHealthPoint>[
      (
        zh: '频繁进猫砂盆却尿不出来、尿里带血（公猫可能是尿闭，急症）。',
        en: 'Frequent litter trips with little urine, or blood in it — in males this can be a blockage, an emergency.',
      ),
      (
        zh: '超过一天不吃不喝，躲起来不理人。',
        en: 'More than a day without food or water, hiding away from you.',
      ),
      (
        zh: '呕吐或腹泻超过一天，体重明显下降。',
        en: 'Vomiting or diarrhoea for over a day, or clear weight loss.',
      ),
    ],
  ),
};

/// 这个品种落在哪一档。
///
/// 判定顺序**从特殊到一般**（短鼻 → 短腿 → 长毛 → 体型 → 通用；折耳 → 扁脸 → 大型 →
/// 长毛 → 通用）：一个品种可能同时符合多档（布偶既是大型猫也是长毛猫），取更特殊的那一档
/// 才有信息量——通用档只负责兜住没有特殊之处的品种。
///
/// 依据只有三样，都是页面上已有的数据（不新造字段）：主品种名关键词、词条标签、物种；
/// 目录里没有这一支（`entry == null`）时靠名字与物种照样能分档。
PetBreedHealthType petBreedHealthTypeOf(PetBreedWikiBreed breed) {
  final name = breed.name;
  bool named(List<String> keys) => keys.any(name.contains);
  final tags = <String>[
    for (final tag in breed.entry?.tags ?? const <PetBreedWikiTag>[]) tag.zh,
  ];
  if (breed.option.species == PetBreedSpecies.dog) {
    if (named(const <String>[
      '巴哥',
      '法斗',
      '法国斗牛',
      '英国斗牛',
      '牛头梗',
      '拳师',
      '西施',
      '北京犬',
      '波士顿梗',
      '日本狆',
    ])) {
      return PetBreedHealthType.dogFlatFace;
    }
    if (named(const <String>['柯基', '腊肠'])) {
      return PetBreedHealthType.dogShortLeg;
    }
    if (named(const <String>[
          '泰迪',
          '贵宾',
          '比熊',
          '金毛',
          '萨摩耶',
          '阿拉斯加',
          '边境牧羊',
          '松狮',
          '藏獒',
          '银狐',
          '蝴蝶犬',
          '马尔济斯',
          '博美',
          '雪纳瑞',
          '喜乐蒂',
          '古牧',
        ]) ||
        tags.contains('需美容') ||
        tags.contains('掉毛多')) {
      return PetBreedHealthType.dogLongCoat;
    }
    if (named(const <String>[
          '泰迪',
          '贵宾',
          '比熊',
          '吉娃娃',
          '博美',
          '马尔济斯',
          '西施',
          '巴哥',
          '法斗',
          '腊肠',
          '柯基',
          '蝴蝶犬',
          '银狐',
          '约克夏',
          '雪纳瑞',
          '北京犬',
          '杰克罗素',
        ]) ||
        tags.contains('小型犬')) {
      return PetBreedHealthType.dogSmall;
    }
    if (named(const <String>[
          '金毛',
          '拉布拉多',
          '德国牧羊',
          '阿拉斯加',
          '哈士奇',
          '萨摩耶',
          '高加索',
          '藏獒',
          '松狮',
          '杜宾',
          '罗威纳',
          '大丹',
          '圣伯纳',
          '大白熊',
          '纽芬兰',
          '拳师',
          '秋田',
        ]) ||
        tags.contains('大型犬')) {
      return PetBreedHealthType.dogLarge;
    }
    return PetBreedHealthType.dogGeneric;
  }
  if (named(const <String>['折耳'])) {
    return PetBreedHealthType.catFoldEar;
  }
  if (named(const <String>['波斯', '异国短毛', '加菲', '喜马拉雅', '金吉拉'])) {
    return PetBreedHealthType.catFlatFace;
  }
  if (named(const <String>['缅因', '布偶', '挪威森林', '西伯利亚猫'])) {
    return PetBreedHealthType.catLarge;
  }
  if (named(const <String>[
    '布偶',
    '波斯',
    '缅因',
    '金吉拉',
    '喜马拉雅',
    '挪威森林',
    '安哥拉',
    '狮子猫',
    '长毛',
  ])) {
    return PetBreedHealthType.catLongCoat;
  }
  return PetBreedHealthType.catGeneric;
}

/// 取这个品种的健康建议（任何品种都有；档位表是全枚举覆盖的）。
PetBreedHealthGuide petBreedHealthGuideFor(PetBreedWikiBreed breed) {
  return petBreedHealthGuides[petBreedHealthTypeOf(breed)]!;
}
