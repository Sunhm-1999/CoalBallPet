import '../home/home_models.dart';

enum PetDailyActivity { walk, sniff, play, meals, water, toilet }

/// 犬种在每日陪伴清单里的运动风格。
///
/// 这里描述的是**安排运动时要照顾的身体特点**，不是给犬种贴性格标签：
/// 柯基 / 腊肠看腰背，短鼻犬看呼吸，雪橇犬看运动量，巨型犬看关节负担。
enum PetDailyBreedActivityStyle {
  sled,
  herding,
  retriever,
  scentHound,
  dwarf,
  brachycephalic,
  terrier,
  toyCompanion,
  sighthound,
  giantGuardian,
  independentSpitz,
  generic,
}

/// 犬种更适合的玩具类型。
enum PetDailyToyStyle {
  fetchTug,
  fetchPuzzle,
  tugPuzzle,
  snufflePuzzle,
  softIndoor,
  safeThrow,
  lure,
  ropePuzzle,
  gentleIndoor,
  generic,
}

/// 一份犬种每日计划档案：运动目标 + 运动方式 + 玩具组合。
///
/// [matchTerms] 使用 contains 语义并统一小写匹配，因此中文品种名与英文别名可以
/// 同时覆盖；[matchTerms] 越具体的品种排在 [dailyBreedProfiles] 越前面。
final class PetDailyBreedProfile {
  const PetDailyBreedProfile({
    required this.id,
    required this.matchTerms,
    required this.walkMinutes,
    required this.sniffMinutes,
    required this.playMinutes,
    required this.activityStyle,
    required this.toyStyle,
  });

  final String id;
  final List<String> matchTerms;
  final int walkMinutes;
  final int sniffMinutes;
  final int playMinutes;
  final PetDailyBreedActivityStyle activityStyle;
  final PetDailyToyStyle toyStyle;
}

/// 按犬种归并的每日计划档案。
///
/// 同一个身体结构或工作类型的犬种可以共用档案；具体品种的别名仍单独列出，
/// 因此柯基、腊肠、哈士奇、短鼻犬等都会在清单文案和目标上体现自己的差异。
/// 未登记犬种落到通用犬档案，资料缺失时仍能生成完整清单。
///
/// **遛弯时长口径（用户 2026-09-30 给的犬类活动时间调查表，区间一律取下限）**：
///
/// | 表格类别 | 代表犬种 | 遛弯目标 |
/// | --- | --- | --- |
/// | 工作犬 / 牧羊犬 | 边牧、德牧、澳牧、哈士奇 | 90 分钟 |
/// | 运动犬 / 猎犬 | 拉布拉多、金毛、史宾格 | 90 分钟 |
/// | 中型犬 / 㹴犬 | 比格、柯基、柴犬 | 60 分钟 |
/// | 小型犬 / 玩具犬 | 吉娃娃、约克夏、博美、西施、马尔济斯 | 20 分钟 |
/// | 视觉猎犬 | 灵缇 | 45 分钟 |
/// | 巨型犬（低冲击） | 大丹、纽芬兰 | 45 分钟 |
/// | 低能量 / 短鼻犬 | 英斗、巴哥、波士顿梗 | 30 分钟 |
///
/// 表里的数字只算**遛弯这一项**：嗅闻与玩耍按各自档案另算，三张卡加起来正好落在
/// 表格区间内（如边牧 90 + 10 + 15 = 115 分钟）。表格没点到的品种按体型与精力就近
/// 归入：腊肠 / 雪纳瑞 / 杰克罗素 / 西高地按小型犬，罗威纳与杜宾按工作犬，
/// 柴犬 / 秋田 / 松狮 / 沙皮 / 美国恶霸与牛头梗按中型犬；中华田园犬与未登记犬种
/// 仍落通用档，保持原兜底值。
///
/// 2026-10-10 随品种目录新增的犬种**逐个登记**（不新建档）：中国细犬 → 视觉猎犬、
/// 下司犬 → 猎犬、昆明犬 → 工作犬、比特犬 → 㹴犬、藏獒犬 → 巨型犬、银狐犬 →
/// 中型 spitz、巨型贵宾犬 → 运动 / 猎犬（标准贵宾不是玩具贵宾，所以 `巨型贵宾`
/// 比 `贵宾` 更早命中 `retriever`）。
const dailyBreedProfiles = <PetDailyBreedProfile>[
  PetDailyBreedProfile(
    id: 'corgi',
    matchTerms: ['柯基', '威尔士柯基', 'corgi', 'pembroke'],
    walkMinutes: 60,
    sniffMinutes: 10,
    playMinutes: 10,
    activityStyle: PetDailyBreedActivityStyle.dwarf,
    toyStyle: PetDailyToyStyle.tugPuzzle,
  ),
  PetDailyBreedProfile(
    id: 'dachshund',
    matchTerms: ['腊肠', 'dachshund'],
    walkMinutes: 20,
    sniffMinutes: 10,
    playMinutes: 10,
    activityStyle: PetDailyBreedActivityStyle.dwarf,
    toyStyle: PetDailyToyStyle.tugPuzzle,
  ),
  PetDailyBreedProfile(
    id: 'sled_dog',
    matchTerms: [
      '哈士奇',
      '西伯利亚雪橇',
      '阿拉斯加',
      '萨摩耶',
      '雪橇',
      'husky',
      'siberian',
      'malamute',
      'samoyed',
    ],
    walkMinutes: 90,
    sniffMinutes: 10,
    playMinutes: 15,
    activityStyle: PetDailyBreedActivityStyle.sled,
    toyStyle: PetDailyToyStyle.fetchTug,
  ),
  PetDailyBreedProfile(
    id: 'herding_dog',
    matchTerms: [
      '边牧',
      '边境牧羊',
      '喜乐蒂',
      '澳大利亚牧羊',
      '澳牧',
      '古代英国牧羊',
      '古牧',
      '德国牧羊',
      '德牧',
      '马犬',
      '马林诺斯',
      '特弗伦',
      'collie',
      'shetland',
      'german shepherd',
      'malinois',
      'old english sheepdog',
    ],
    walkMinutes: 90,
    sniffMinutes: 10,
    playMinutes: 15,
    activityStyle: PetDailyBreedActivityStyle.herding,
    toyStyle: PetDailyToyStyle.fetchPuzzle,
  ),
  PetDailyBreedProfile(
    id: 'working_guard',
    matchTerms: ['罗威纳', '杜宾', '昆明', 'rottweiler', 'doberman'],
    walkMinutes: 90,
    sniffMinutes: 10,
    playMinutes: 10,
    activityStyle: PetDailyBreedActivityStyle.sled,
    toyStyle: PetDailyToyStyle.ropePuzzle,
  ),
  PetDailyBreedProfile(
    id: 'retriever',
    matchTerms: [
      '金毛',
      '拉布拉多',
      '大麦町',
      '斑点狗',
      '罗得西亚',
      '罗德西亚',
      '史宾格',
      '威玛',
      '巨型贵宾',
      'golden',
      'labrador',
      'dalmatian',
      'ridgeback',
      'springer',
      'weimaraner',
      'standard poodle',
    ],
    walkMinutes: 90,
    sniffMinutes: 5,
    playMinutes: 15,
    activityStyle: PetDailyBreedActivityStyle.retriever,
    toyStyle: PetDailyToyStyle.fetchPuzzle,
  ),
  PetDailyBreedProfile(
    id: 'scent_hound',
    matchTerms: ['比格', '米格鲁', '巴吉度', '下司', 'beagle', 'basset'],
    walkMinutes: 60,
    sniffMinutes: 15,
    playMinutes: 10,
    activityStyle: PetDailyBreedActivityStyle.scentHound,
    toyStyle: PetDailyToyStyle.snufflePuzzle,
  ),
  PetDailyBreedProfile(
    id: 'brachycephalic',
    matchTerms: [
      '法斗',
      '法国斗牛',
      '英斗',
      '英国斗牛',
      '巴哥',
      '哈巴狗',
      '波士顿梗',
      '北京犬',
      '京巴',
      'french bulldog',
      'english bulldog',
      'pug',
      'boston terrier',
      'pekingese',
    ],
    walkMinutes: 30,
    sniffMinutes: 5,
    playMinutes: 5,
    activityStyle: PetDailyBreedActivityStyle.brachycephalic,
    toyStyle: PetDailyToyStyle.softIndoor,
  ),
  // 西施在调查表里归「小型犬 / 玩具犬」（下限 20 分钟），但它同样鼻腔偏短，
  // 所以单独一档：**取小型犬的数字、留短鼻犬的提醒与室内玩法**。
  PetDailyBreedProfile(
    id: 'shih_tzu',
    matchTerms: ['西施', 'shih tzu'],
    walkMinutes: 20,
    sniffMinutes: 5,
    playMinutes: 5,
    activityStyle: PetDailyBreedActivityStyle.brachycephalic,
    toyStyle: PetDailyToyStyle.softIndoor,
  ),
  // 牛头梗按调查表的「中型犬 / 㹴犬」取下限 60 分钟。
  PetDailyBreedProfile(
    id: 'terrier',
    matchTerms: ['牛头梗', '牛头', '比特', 'bull terrier', 'pit bull'],
    walkMinutes: 60,
    sniffMinutes: 10,
    playMinutes: 10,
    activityStyle: PetDailyBreedActivityStyle.terrier,
    toyStyle: PetDailyToyStyle.ropePuzzle,
  ),
  // 雪纳瑞 / 杰克罗素 / 西高地 / 约克夏都是小型㹴，按「小型犬 / 玩具犬」取下限 20 分钟。
  PetDailyBreedProfile(
    id: 'small_terrier',
    matchTerms: [
      '雪纳瑞',
      '杰克罗素',
      '西高地',
      '约克夏',
      'schnauzer',
      'jack russell',
      'west highland',
      'yorkshire',
    ],
    walkMinutes: 20,
    sniffMinutes: 10,
    playMinutes: 10,
    activityStyle: PetDailyBreedActivityStyle.terrier,
    toyStyle: PetDailyToyStyle.ropePuzzle,
  ),
  PetDailyBreedProfile(
    id: 'toy_companion',
    matchTerms: [
      '泰迪',
      '贵宾',
      '比熊',
      '博美',
      '吉娃娃',
      '蝴蝶犬',
      '马尔济斯',
      '查理王',
      '中国冠毛',
      'poodle',
      'teddy',
      'bichon',
      'pomeranian',
      'chihuahua',
      'papillon',
      'maltese',
      'cavalier',
    ],
    walkMinutes: 20,
    sniffMinutes: 5,
    playMinutes: 10,
    activityStyle: PetDailyBreedActivityStyle.toyCompanion,
    toyStyle: PetDailyToyStyle.fetchPuzzle,
  ),
  PetDailyBreedProfile(
    id: 'sighthound',
    matchTerms: [
      '灵缇',
      '细犬',
      '格力犬',
      '阿富汗猎犬',
      '萨路基',
      'greyhound',
      'afghan hound',
      'saluki',
    ],
    walkMinutes: 45,
    sniffMinutes: 5,
    playMinutes: 10,
    activityStyle: PetDailyBreedActivityStyle.sighthound,
    toyStyle: PetDailyToyStyle.lure,
  ),
  PetDailyBreedProfile(
    id: 'giant_guardian',
    matchTerms: [
      '大丹',
      '圣伯纳',
      '纽芬兰',
      '大白熊',
      '比利牛斯',
      '伯恩山',
      '高加索',
      '藏獒',
      '中亚牧羊',
      'great dane',
      'saint bernard',
      'newfoundland',
      'pyrenees',
      'bernese',
      'caucasian',
      'central asian',
      'tibetan mastiff',
    ],
    walkMinutes: 45,
    sniffMinutes: 5,
    playMinutes: 10,
    activityStyle: PetDailyBreedActivityStyle.giantGuardian,
    toyStyle: PetDailyToyStyle.gentleIndoor,
  ),
  PetDailyBreedProfile(
    id: 'independent_spitz',
    matchTerms: [
      '柴犬',
      '秋田',
      '银狐',
      '松狮',
      '沙皮',
      '美国恶霸',
      'shiba',
      'akita',
      'chow',
      'shar pei',
      'spitz',
    ],
    walkMinutes: 60,
    sniffMinutes: 10,
    playMinutes: 10,
    activityStyle: PetDailyBreedActivityStyle.independentSpitz,
    toyStyle: PetDailyToyStyle.ropePuzzle,
  ),
  PetDailyBreedProfile(
    id: 'generic_dog',
    matchTerms: [],
    walkMinutes: 15,
    sniffMinutes: 5,
    playMinutes: 10,
    activityStyle: PetDailyBreedActivityStyle.generic,
    toyStyle: PetDailyToyStyle.generic,
  ),
];

/// 当前宠物命中的犬种档案；猫和未知物种返回通用档案作为占位，
/// 具体目标由 [dailyDefaultTarget] 再按物种与年龄处理。
PetDailyBreedProfile dailyBreedProfileFor(HomePet pet) {
  final breed = pet.breed?.trim().toLowerCase() ?? '';
  if (pet.species != HomePetSpecies.dog || breed.isEmpty) {
    return dailyBreedProfiles.last;
  }
  for (final profile in dailyBreedProfiles) {
    if (profile.matchTerms.isEmpty) continue;
    if (profile.matchTerms.any(breed.contains)) return profile;
  }
  return dailyBreedProfiles.last;
}

HomeDeviceType dailyAutomaticDeviceType(
  PetDailyActivity activity,
  HomePetSpecies species,
) => switch (activity) {
  PetDailyActivity.walk => HomeDeviceType.collar,
  PetDailyActivity.sniff || PetDailyActivity.play => HomeDeviceType.camera,
  PetDailyActivity.meals => HomeDeviceType.feeder,
  PetDailyActivity.water => HomeDeviceType.waterFountain,
  PetDailyActivity.toilet =>
    species == HomePetSpecies.cat
        ? HomeDeviceType.litterBox
        : HomeDeviceType.camera,
};

/// 每只宠物按资料生成适用清单；任务标识保持稳定，已有记录无需迁移。
List<PetDailyActivity> dailyActivitiesForPet(HomePet pet) =>
    switch (pet.species) {
      HomePetSpecies.dog => PetDailyActivity.values,
      HomePetSpecies.cat => const [
        PetDailyActivity.sniff,
        PetDailyActivity.play,
        PetDailyActivity.meals,
        PetDailyActivity.water,
        PetDailyActivity.toilet,
      ],
      HomePetSpecies.unknown => const [
        PetDailyActivity.play,
        PetDailyActivity.meals,
        PetDailyActivity.water,
        PetDailyActivity.toilet,
      ],
    };

int dailyDefaultTarget(PetDailyActivity activity, HomePet pet, DateTime now) {
  final birth = pet.birthDate;
  final months = birth == null
      ? (pet.ageYears == null ? null : pet.ageYears! * 12)
      : (now.year - birth.year) * 12 +
            now.month -
            birth.month -
            (now.day < birth.day ? 1 : 0);
  // 月龄档现在只作用于嗅闻与玩耍：遛弯一律按品种表格给足（见下面 switch）。
  final gentle =
      months == null ||
      months < (pet.species == HomePetSpecies.cat ? 12 : 18) ||
      months >= (pet.species == HomePetSpecies.cat ? 120 : 84);
  // 陪伴小目标，不是全天运动/喂养处方；用户设置的目标由 plan.target 优先保留。
  final profile = dailyBreedProfileFor(pet);
  final gentleActivity = gentle || pet.species == HomePetSpecies.unknown;
  return switch (activity) {
    // 遛弯直接取品种所属表格类别的下限（用户口径 2026-09-30）：**不按月龄压缩**，
    // 幼犬 / 老年犬与成犬同数——调查表只有品种档、没有年龄档，压缩会让清单与表格
    // 口径不一致；呼吸道、关节、腰背的风险仍由对应品种的遛弯说明负责提醒。
    PetDailyActivity.walk => profile.walkMinutes,
    PetDailyActivity.sniff => gentleActivity ? 5 : profile.sniffMinutes,
    PetDailyActivity.play => gentleActivity ? 5 : profile.playMinutes,
    PetDailyActivity.meals => 2,
    PetDailyActivity.water || PetDailyActivity.toilet => 1,
  };
}

/// 本机单位口径，也是服务端 `unit` 未下发 / `UNSPECIFIED` 时的唯一兜底依据。
bool dailyUsesMinutes(PetDailyActivity activity) => activity.index <= 2;

/// 「每日必做」的单位口径。
///
/// 正常路径由服务端按契约 8.32.2 的 `unit` 下发（`…_MINUTE` / `…_COUNT`）；
/// `UNSPECIFIED` / 未识别 / 清单未就绪时回退本机口径 [dailyLocalUnit]。
enum PetDailyPlanUnit { minute, count }

/// 本机兜底单位：与 [dailyUsesMinutes] 同源（遛弯 / 嗅闻 / 玩耍为分钟，其余为计数）。
PetDailyPlanUnit dailyLocalUnit(PetDailyActivity activity) =>
    dailyUsesMinutes(activity)
    ? PetDailyPlanUnit.minute
    : PetDailyPlanUnit.count;

/// 一次录入的数值上限：分钟类 240、计数类 10（契约 8.32.3）。
///
/// **必须与单位同源**：单位以服务端下发的 `unit` 为准时，上限也要跟着走，
/// 否则会出现「显示分钟却只能填 10」这种自相矛盾的口径。
int dailyAmountMax(PetDailyPlanUnit unit) =>
    unit == PetDailyPlanUnit.minute ? 240 : 10;

/// 一笔「每日必做」记录是谁记的。
///
/// 用户口径 2026-10-15 续十三（**新增需求**）：任务围绕宠物活动，但**用户可能根本懒得
/// 经过 App**——他买了设备，设备自己就能测到宠物出门遛弯了。所以进度有两个来源：
/// - [user]：用户在 App 里手动记录（含升级前只存本机的老记录、离线补传队列里的记录）；
/// - [device]：项圈把线下运动回传给服务端，**服务端按宠物 + 事项 + 当天自动计入进度**
///   （客户端不替服务端算账，只负责把这一截画出来）。
///
/// 契约草案见 `codex/api/service_gateway_api.md` 8.32.7；服务端未下发该字段时一律按
/// [user] 处理，卡片与明细与加它之前逐像素一致。
enum PetDailyEntrySource {
  user,

  /// 设备自动记录（项圈运动回传，服务端入账）。
  device,

  /// 服务端下发了未识别的来源码：按「不是手动」处理，不猜具体来源。
  unknown,
}

/// 解析记录来源码；空串 / 未识别按 [PetDailyEntrySource.user]（契约未启用时的既有口径）。
PetDailyEntrySource petDailyEntrySourceFromApi(String name) =>
    switch (name.trim().toUpperCase()) {
      'PET_DAILY_PLAN_SOURCE_DEVICE' || 'DEVICE' => PetDailyEntrySource.device,
      'PET_DAILY_PLAN_SOURCE_USER' || 'USER' => PetDailyEntrySource.user,
      '' => PetDailyEntrySource.user,
      _ => PetDailyEntrySource.unknown,
    };

final class PetDailyEntry {
  const PetDailyEntry({
    required this.activity,
    required this.amount,
    required this.at,
    this.recordId = '',
    this.idempotencyKey = '',
    this.source = PetDailyEntrySource.user,
  });
  final PetDailyActivity activity;
  final int amount;
  final DateTime at;

  /// 这一笔是手动记的还是设备回传的（见 [PetDailyEntrySource]）。
  final PetDailyEntrySource source;

  /// 服务端记录标识；本机待补传的记录为空串。
  final String recordId;

  /// 写入服务端时使用的幂等键；历史记录（升级前只存本机）为空串，
  /// 补传时按确定性业务键 `daily_backfill:v1:<petId>:<activity>:<occurredAtMs>` 生成。
  final String idempotencyKey;
}

/// 本机记录集合：`shared_preferences` 里 `pet_daily_plan.v1.<账号>/<petId>` 的纯模型。
///
/// 服务端为准之后它只承担两件事：**本机历史补传队列**（升级前只在本地记过、
/// 离线时新记的记录）与**服务端不可用时的兜底清单数据源**。正常路径下清单顺序、
/// 目标与进度都来自服务端（见 [PetDailyPlanBoard]）。
final class PetDailyPlan {
  PetDailyPlan({
    List<PetDailyEntry> entries = const [],
    Map<PetDailyActivity, int> targets = const {},
  }) : entries = List.unmodifiable(entries),
       targets = Map.unmodifiable(targets);
  final List<PetDailyEntry> entries;
  final Map<PetDailyActivity, int> targets;
  int progress(PetDailyActivity activity, DateTime day) => entries
      .where(
        (e) =>
            e.activity == activity &&
            e.at.year == day.year &&
            e.at.month == day.month &&
            e.at.day == day.day,
      )
      .fold(0, (sum, e) => sum + e.amount);
  int target(PetDailyActivity activity, HomePet pet, DateTime now) =>
      targets[activity] ?? dailyDefaultTarget(activity, pet, now);
  int remaining(PetDailyActivity activity, HomePet pet, DateTime now) =>
      (target(activity, pet, now) - progress(activity, now)).clamp(0, 1000000);
}

/// 一张「每日必做」卡片的渲染数据：目标、进度、单位、风格码与当天已记的每一笔。
///
/// 单位与输入上限都以服务端下发的 `unit` 为准（契约见
/// `codex/api/service_gateway_api.md` 8.32）；服务端没给可用值时由上游按
/// [dailyLocalUnit] 兜底后填进 [unit]，因此这里始终是一个确定值。
final class PetDailyPlanCard {
  PetDailyPlanCard({
    required this.activity,
    required this.target,
    required this.progress,
    required this.done,
    required this.unit,
    this.activityStyle,
    this.toyStyle,
    this.deviceProgress = 0,
    this.rewardClaimed = false,
    List<PetDailyEntry> records = const <PetDailyEntry>[],
  }) : records = List.unmodifiable(records);

  final PetDailyActivity activity;

  /// 当天目标值：正常路径由服务端算好（品种档 + 是否收敛），兜底路径按本机规则。
  final int target;
  final int progress;
  final bool done;

  /// 当天进度里**由设备（项圈）自动计入**的那一截（分钟 / 次数）。
  ///
  /// 用户口径 2026-10-15 续十三：用户没在 App 里记过，**设备测到宠物运动了也算数**。
  /// 服务端把设备回传按「宠物 + 事项 + 当天」入账并汇总进 [progress]（客户端不自己算账），
  /// 这一档只用来把「设备记了多少、人补了多少」画清楚：
  /// 「项圈已记录 7 分钟 · 手动补 13 分钟」。
  ///
  /// 缺省 0 = 服务端未下发（或这一项本来就没有设备来源），此时卡片只说 [progress]，
  /// 与加这个字段之前逐像素一致。**永远不大于 [progress]**，解析处已夹住。
  final int deviceProgress;

  /// 当天由**用户手动记录**的那一截（= [progress] - [deviceProgress]）。
  int get manualProgress => (progress - deviceProgress).clamp(0, 1000000);

  /// 这一项当天确实有设备自动记录（决定卡片要不要把两截拆开说）。
  bool get hasDeviceProgress => deviceProgress > 0;

  /// 单位口径：服务端 `unit`（`UNSPECIFIED` / 未识别时已在解析处回退本机口径）。
  final PetDailyPlanUnit unit;

  /// 运动风格码。null = **本机兜底清单**（文案按本机品种档案渲染）；
  /// 服务端下发的 `UNSPECIFIED` 与未识别风格都按 [PetDailyBreedActivityStyle.generic] 处理。
  final PetDailyBreedActivityStyle? activityStyle;

  /// 玩具风格码，语义同 [activityStyle]。
  final PetDailyToyStyle? toyStyle;

  /// 当天该事项的记录，按发生时刻倒序。
  final List<PetDailyEntry> records;

  /// 这一项的奖励是否已经领过（一期新增：服务端 `items[].rewardClaimed`）。
  ///
  /// 「是否达成」仍由 [done] 表达；「是否领过」只看服务端——客户端不再用本机会话
  /// 台账推断（接口 11 的 `plan` 回包是唯一真源）。
  final bool rewardClaimed;

  bool get usesMinutes => unit == PetDailyPlanUnit.minute;

  int get remaining => (target - progress).clamp(0, 1000000);
}

/// 某只宠物某一天的「每日必做」清单：**卡片顺序即渲染顺序**。
///
/// 服务端已按物种规则排好顺序（狗 6 项 / 猫 5 项 / 未知物种 4 项），客户端不再裁剪。
final class PetDailyPlanBoard {
  PetDailyPlanBoard({
    required List<PetDailyPlanCard> cards,
    this.local = false,
    this.streakDays = 0,
    this.allDone = false,
    this.allDoneRewardClaimed = false,
  }) : cards = List.unmodifiable(cards);

  static final PetDailyPlanBoard empty = PetDailyPlanBoard(
    cards: const <PetDailyPlanCard>[],
  );

  final List<PetDailyPlanCard> cards;

  /// true = 服务端不可用，清单由本机规则兜底生成（页脚与提示按此换文案）。
  final bool local;

  /// **连续照护天数**：到昨天为止（含今天完成则含今天）每天都至少达成过一项的天数。
  ///
  /// 用户口径 2026-10-15 续十三（波奇式日活钩子，附「神奇星球每天长成一次」口径）：
  /// 「连续」要和日活挂钩，但**不能由客户端现算**——历史清单只有服务端有（本机只留
  /// 待补传记录）。所以它跟着 `plan` 一起下发（契约草案 8.32.7 `plan.streakDays`）。
  ///
  /// 0 / 负数 = **服务端未下发**（后端未实现或这一项没有该能力）：汇总条上不出现这一行，
  /// 与加它之前逐像素一致，客户端不编一个假数字。
  final int streakDays;

  /// 今天是否全部达成（一期新增 `plan.allDone`；缺省 false = 未下发）。
  final bool allDone;

  /// 「全部达成」那一档奖励是否已经领过（一期新增 `plan.allDoneRewardClaimed`）。
  final bool allDoneRewardClaimed;

  /// 今天已经达成的项数（汇总条的「今天 x/y 项」）。
  int get doneCount => cards.where((card) => card.done).length;

  PetDailyPlanCard? cardFor(PetDailyActivity activity) {
    for (final card in cards) {
      if (card.activity == activity) return card;
    }
    return null;
  }
}

/// 「每日必做」清单当前处在哪一档（入口卡只据此选文案）。
enum PetDailyMustDoStatus {
  /// 还没拿到当天清单（首屏读取中）。
  syncing,

  /// 清单已就绪（服务端下发或本机兜底），[PetDailyMustDoProgress.total] 可信。
  ready,

  /// 读取失败且手里没有清单：入口照常在，重试交给任务中心。
  failed,
}

/// 首页「每日必做」入口卡的今日进度：完成数 / 总数 + 清单状态。
///
/// 纯计算（数一遍 [PetDailyPlanBoard.cards] 里 `done` 的条数），不发请求；清单状态本身
/// 仍由 `petDailyPlanStateProvider` 持有，任务中心分区与首页入口卡共用同一份（AGENTS §16）。
final class PetDailyMustDoProgress {
  const PetDailyMustDoProgress({
    required this.status,
    required this.done,
    required this.total,
  });

  /// 首屏还没读到清单时的初始态（入口卡显示「正在同步今天的清单」）。
  static const PetDailyMustDoProgress initial = PetDailyMustDoProgress(
    status: PetDailyMustDoStatus.syncing,
    done: 0,
    total: 0,
  );

  /// 由当天清单与读取状态算出今日进度。
  ///
  /// `board` 为 null 时按「一条都没有」算：syncing / failed 两档入口卡都不显示数字，
  /// 也不挂「还有没做完」的红点——没读到清单不等于「今天没做完」。
  static PetDailyMustDoProgress of(
    PetDailyPlanBoard? board,
    PetDailyMustDoStatus status,
  ) {
    final cards = board?.cards ?? const <PetDailyPlanCard>[];
    return PetDailyMustDoProgress(
      status: status,
      done: cards.where((card) => card.done).length,
      total: cards.length,
    );
  }

  final PetDailyMustDoStatus status;

  /// 当天清单里已做到的条数。
  final int done;

  /// 当天清单条数（狗 6 / 猫 5 / 未知物种 4，或服务端下发的条数）。
  final int total;

  /// 清单已就绪且有内容。
  bool get hasCards => status == PetDailyMustDoStatus.ready && total > 0;

  /// 今天还有没做完的必做项（入口卡红点只认这一档）。
  bool get hasPending => hasCards && done < total;

  /// 今天已经全部做完。
  bool get allDone => hasCards && done >= total;

  /// 清单已就绪但当天一条都没有。
  bool get isEmpty => status == PetDailyMustDoStatus.ready && total == 0;
}

/// 用本机规则生成兜底清单（服务端不可用 / 预览模式）。
///
/// 顺序取 [dailyActivitiesForPet]，目标取 [dailyDefaultTarget]（或本机已存的目标），
/// 单位取 [dailyLocalUnit]；与「服务端为准」之前的渲染口径完全一致，正常路径不使用本函数。
PetDailyPlanBoard buildLocalPetDailyPlanBoard({
  required PetDailyPlan plan,
  required HomePet pet,
  required DateTime now,
}) {
  final cards = <PetDailyPlanCard>[];
  for (final activity in dailyActivitiesForPet(pet)) {
    final records =
        plan.entries
            .where(
              (entry) =>
                  entry.activity == activity &&
                  entry.at.year == now.year &&
                  entry.at.month == now.month &&
                  entry.at.day == now.day,
            )
            .toList()
          ..sort((a, b) => b.at.compareTo(a.at));
    final progress = plan.progress(activity, now);
    final target = plan.target(activity, pet, now);
    cards.add(
      PetDailyPlanCard(
        activity: activity,
        target: target,
        progress: progress,
        done: progress >= target,
        // 兜底清单没有服务端 `unit`，单位与上限一律按本机口径。
        unit: dailyLocalUnit(activity),
        records: records,
      ),
    );
  }
  return PetDailyPlanBoard(cards: cards, local: true);
}
