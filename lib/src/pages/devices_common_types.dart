// 设备页共享类型：枚举、扩展与功能请求模型。
//
// 国际化口径（2026-10，SPEC §1.3「值不翻译」）：
//   * [CameraQuality.label]、[CameraCardBorderStyle.label]/`subtitle`、
//     [DeviceKindDetails.name]、[DeviceKindDetails.listActions] /
//     `detailActions` / `detailTabs` / `detailSection` 里的中文都是**值**——
//     它们被 `switch`/`case`、`==`、`DeviceFeatureKind.fromLabel`、路由与
//     `ValueKey` 匹配，切换语言不得改变；展示层改用同文件里的
//     `displayXxx(language)` / [deviceActionLabel] 取英文。
//   * `DeviceFeatureKind.fromLabel` 的入参永远是上面那些中文值，因此它本身
//     不参与翻译（匹配表 = 值表）。
//   * 只有**只此一处展示**的演示数据（`detailMessages`）另给英文表。

import '../config/app_config.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../data/camera_feed_mock_data.dart';
import 'devices_common_constants.dart';

enum CameraQuality {
  smooth('流畅', 'Smooth'),
  hd('高清', 'HD'),
  ultra('超清', 'Ultra HD');

  const CameraQuality(this.label, this.englishLabel);

  /// 画质档位文案：既是菜单展示名，也是「已切换为 xx 画质」提示的组成部分。
  ///
  /// **值不是文案**：切换语言不得改变它（英文展示走 [displayLabel]）。
  final String label;

  /// 英文展示名（`流畅` → `Smooth` 等）。
  final String englishLabel;

  /// 菜单 / 提示里真正显示的档位名：按语言取。
  String displayLabel(AppLanguage language) =>
      language == AppLanguage.english ? englishLabel : label;
}

enum DeviceKind { camera, feeder, litter, collar, water }

/// 设备卡片「顶部信息区 / 底部动作区」共用的高度。
///
/// 卡片由「顶部信息区 + 中部内容 + 底部动作区」三段组成，上下两块白色区域
/// **共用这一个高度**，卡片上下的留白才会对称——用户口径 2026-10-13：
/// 「所有设备卡片的上下白色部分尺寸不一致，现在上面高度高，下面低」。
///
/// 顶部信息区的内容是 42（缩略图 / 名称 / 设置）+ 6 + 18（在线状态行），
/// 即最低 66；底部动作区最高的一项内容（喂食器 / 猫砂盆的 64dp 悬浮圆按钮）
/// 需要 64，两块都放得下 89。两段高度一律引用本常量，避免各自硬编码后再次失配。
const double deviceCardChromeHeight = 89;

/// 设备卡片动作区的几何（2026-11-11 方案 B「奶油平键」落地）。
///
/// - 总高 [deviceCardActionHeight] = 44dp：工程统一的触控目标，也与顶部设置
///   按钮的 44dp 命中框同高；89dp 白区内上下各留 22.5dp。
/// - 圆角 [deviceCardActionRadius] = 14dp：与 AI 键 / 首页白卡键 / 顶栏「+」
///   同一档（`PetRadius.glassControl`），比原 12dp 更贴合卡片内圆角 21。
/// - 左右留白 [deviceCardActionInset] = 14dp：与卡片头部信息区的左右留白对齐。
/// - 键间距 [deviceCardActionGap] = 8dp：原 7dp 略挤，8dp 让三键并排更松。
///
/// 只动动作区内部几何；[deviceCardChromeHeight]、卡片总高公式与圆钮 64dp 均不变。
const double deviceCardActionHeight = 44;
const double deviceCardActionRadius = 14;
const double deviceCardActionInset = 14;
const double deviceCardActionGap = 8;

/// 摄像头卡片边框样式（用户可自选，全局生效）。
///
/// `auto` 下已开通全能 AI 的摄像头自动切换为 [techGlow]（升级流光），
/// 未开通保持 [classic]；其余为手动固定样式。
enum CameraCardBorderStyle {
  auto('自动', 'AI 开启自动升级流光', 'Auto', 'Tech glow turns on with AI'),
  classic('经典暖白', '现有暖白描边', 'Classic', 'The current warm white border'),
  techGlow('升级流光', '珊瑚蜜糖渐变 + 光晕', 'Tech glow', 'Coral honey gradient + glow'),
  honeyGradient(
    '蜜糖渐变',
    '蜜糖暖金渐变描边',
    'Honey gradient',
    'Honey gold gradient border',
  ),
  softFeather(
    '羽化柔边',
    '边缘柔和融入背景',
    'Soft feather',
    'Soft edges that fade into the card',
  );

  const CameraCardBorderStyle(
    this.label,
    this.subtitle,
    this.englishLabel,
    this.englishSubtitle,
  );

  /// 样式名（同时用于读屏标签）。**值不是文案**：持久化键用的是 `Enum.name`
  /// （如 `honeyGradient`），这里的中文只参与展示。
  final String label;

  /// 样式说明。**值不是文案**，展示见 [displaySubtitle]。
  final String subtitle;

  /// 英文样式名。
  final String englishLabel;

  /// 英文样式说明。
  final String englishSubtitle;

  /// 样式选择弹层里的样式名：按语言取。
  String displayLabel(AppLanguage language) =>
      language == AppLanguage.english ? englishLabel : label;

  /// 样式选择弹层里的说明：按语言取。
  String displaySubtitle(AppLanguage language) =>
      language == AppLanguage.english ? englishSubtitle : subtitle;
}

extension DeviceKindDetails on DeviceKind {
  String get id => switch (this) {
    DeviceKind.camera => 'camera',
    DeviceKind.feeder => 'feeder',
    DeviceKind.litter => 'litter',
    DeviceKind.collar => 'collar',
    DeviceKind.water => 'water',
  };

  String get name => switch (this) {
    DeviceKind.camera => '毛球摄像机',
    DeviceKind.feeder => '毛球宠物喂食器',
    DeviceKind.litter => '毛球宠物猫砂盆',
    DeviceKind.collar => '毛球项圈',
    DeviceKind.water => '毛球宠物饮水机',
  };

  /// 设备种类的英文展示名。
  String get englishName => switch (this) {
    DeviceKind.camera => 'Furball Camera',
    DeviceKind.feeder => 'Furball Pet Feeder',
    DeviceKind.litter => 'Furball Litter Box',
    DeviceKind.collar => 'Furball Collar',
    DeviceKind.water => 'Furball Water Fountain',
  };

  /// 设备种类的展示名：按语言取。
  ///
  /// [name] 同时被当作「未绑定设备时的兜底设备名」（`devices_water_pages` /
  /// `devices_camera_pages` 的 `_committedDeviceName`），所以它保持中文不动；
  /// 展示位改用本方法。
  String displayName(AppLanguage language) =>
      language == AppLanguage.english ? englishName : name;

  /// 卡片总高 = 上下各 1dp 描边内衬 + 顶部信息区 + 中部内容 + 底部动作区。
  ///
  /// 顶部与底部共用 [deviceCardChromeHeight]（两块白区等高，卡片上下留白对称），
  /// 因此**只有中部内容高度**按设备种类不同——取值必须与各自内容区的实现一致，
  /// 见 [cardMediaHeight]。
  double get cardHeight => 2 + deviceCardChromeHeight * 2 + cardMediaHeight;

  /// 卡片中部内容区（实时画面 / 地图 / 概览）的高度。
  ///
  /// 与内容区实现一一对应，改任一处必须同步改另一处：
  /// 摄像机 / 项圈 `DeviceMonitorLive`（190 / 154）、喂食器
  /// `FeederDeviceOverview`（142）、猫砂盆 `LitterDeviceOverview`（154）、
  /// 饮水器 `WaterDeviceOverview`（150.59375）。
  double get cardMediaHeight => switch (this) {
    DeviceKind.camera => 190,
    DeviceKind.feeder => 142,
    DeviceKind.litter => 154,
    DeviceKind.collar => 154,
    DeviceKind.water => 150.59375,
  };

  List<String> get listActions => switch (this) {
    DeviceKind.camera => const ['消息', '回看', '全能AI'],
    DeviceKind.feeder => const ['立即喂食', '喂食计划', '喂食记录'],
    DeviceKind.litter => const ['立即清理', '清理计划', '如厕记录'],
    DeviceKind.collar => const ['地图', ...collarSharedFeatureActions],
    DeviceKind.water => const ['饮水记录'],
  };

  List<String> get detailActions => switch (this) {
    // 语音对讲已上移到播放器控制行，相机底部菜单不再保留该动作。
    DeviceKind.camera => const [],
    DeviceKind.feeder => const [
      '立即喂食',
      '喂食计划',
      '喂食记录',
      // Temporarily hide feeder voice intercom from the detail menu.
      // '语音对讲',
    ],
    DeviceKind.litter => const ['立即清理', '清理计划', '如厕记录'],
    DeviceKind.collar => const ['地图', ...collarSharedFeatureActions, '功能'],
    DeviceKind.water => const ['饮水记录'],
  };

  String get detailSection => switch (this) {
    DeviceKind.camera => '今日动态',
    DeviceKind.feeder => '今日吃播',
    DeviceKind.litter => '今日如厕',
    DeviceKind.collar => '今日足迹',
    DeviceKind.water => '水箱状态',
  };

  List<String> get detailTabs => switch (this) {
    // 摄像机动态条数由选中日期决定，此值仅作为兜底默认。
    DeviceKind.camera => const ['全部 4'],
    DeviceKind.feeder => const ['全部'],
    DeviceKind.litter => const ['全部'],
    DeviceKind.collar => const ['全部 5', '位置 2', '活动 2', '安全 1'],
    DeviceKind.water => const ['全部'],
  };

  List<CameraFeedMessage> get detailMessages => switch (this) {
    // 摄像机动态按选中日期从 mock（后续为 Remote repository）取数，
    // 此值仅作为「今天」的兜底。
    DeviceKind.camera => cameraFeedTodayMessages,
    DeviceKind.feeder => const [
      (
        time: '08:20',
        title: '毛球来到食盆旁',
        detail: '',
        avatar: 'dog',
        imageUrl: null,
        videoUrl: null,
      ),
      (
        time: '08:21',
        title: '本次进食完成',
        detail: '用时 48 秒，本次进食约 45 g，进食速度正常。',
        avatar: null,
        imageUrl: null,
        videoUrl: null,
      ),
      (
        time: '07:52',
        title: '早餐计划已出粮',
        detail: '01 仓出粮 45 g，喂食计划执行完成。',
        avatar: null,
        imageUrl: null,
        videoUrl: null,
      ),
      (
        time: '昨天',
        title: '晚餐计划已出粮',
        detail: '01 仓出粮 55 g，设备出粮状态正常。',
        avatar: null,
        imageUrl: null,
        videoUrl: null,
      ),
    ],
    DeviceKind.litter => const [
      (
        time: '09:12',
        title: '团团完成一次如厕',
        detail: '',
        avatar: 'cat',
        imageUrl: null,
        videoUrl: null,
      ),
      (
        time: '09:14',
        title: '自动清理完成',
        detail: '本次清理用时 48 秒，设备运行正常。',
        avatar: null,
        imageUrl: null,
        videoUrl: null,
      ),
      (
        time: '08:36',
        title: '团团进入猫砂盆',
        detail: '',
        avatar: 'cat',
        imageUrl: null,
        videoUrl: null,
      ),
      (
        time: '08:39',
        title: '晨间清理完成',
        detail: '异味控制已开启，舱内保持洁净。',
        avatar: null,
        imageUrl: null,
        videoUrl: null,
      ),
      (
        time: '昨天',
        title: '团团完成晚间如厕',
        detail: '如厕记录已同步到健康档案。',
        avatar: 'cat',
        imageUrl: null,
        videoUrl: null,
      ),
      (
        time: '昨天',
        title: '猫砂余量保持充足',
        detail: '当前余量 76%，暂时无需补充。',
        avatar: null,
        imageUrl: null,
        videoUrl: null,
      ),
    ],
    DeviceKind.collar => const [
      (
        time: '10:06',
        title: '毛球正在家中活动',
        detail: '位置精度约 8 米，安全围栏状态正常。',
        avatar: null,
        imageUrl: null,
        videoUrl: null,
      ),
    ],
    DeviceKind.water => const [
      // 暂时隐藏宠物单次饮水数据，保留记录便于后续恢复。
      // (
      //   time: '10:24',
      //   title: '毛球完成一次饮水',
      //   detail: '本次饮水约 46 ml，饮水状态正常。',
      //   avatar: null,
      // ),
      (
        time: '08:10',
        title: '饮水机完成循环净化',
        detail: '水质检测正常，循环净化已完成。',
        avatar: null,
        imageUrl: null,
        videoUrl: null,
      ),
      (
        time: '昨天',
        title: '今日饮水目标已达成',
        detail: '全天共饮水 318 ml，饮水频次稳定。',
        avatar: null,
        imageUrl: null,
        videoUrl: null,
      ),
    ],
  };

  /// 详情区标题的展示文案：按语言取。
  String detailSectionLabel(AppLanguage language) => switch (this) {
    DeviceKind.camera => language == AppLanguage.english ? 'Today' : '今日动态',
    DeviceKind.feeder =>
      language == AppLanguage.english ? 'Today\'s meals' : '今日吃播',
    DeviceKind.litter =>
      language == AppLanguage.english ? 'Today\'s visits' : '今日如厕',
    DeviceKind.collar =>
      language == AppLanguage.english ? 'Today\'s route' : '今日足迹',
    DeviceKind.water => language == AppLanguage.english ? 'Water tank' : '水箱状态',
  };

  /// 详情区筛选 Tab 的展示文案：按语言取（数量仍沿用 [detailTabs] 的计数）。
  List<String> detailTabLabels(AppLanguage language) => switch (this) {
    DeviceKind.camera => <String>[
      language == AppLanguage.english ? 'All 4' : '全部 4',
    ],
    DeviceKind.feeder => <String>[
      language == AppLanguage.english ? 'All' : '全部',
    ],
    DeviceKind.litter => <String>[
      language == AppLanguage.english ? 'All' : '全部',
    ],
    DeviceKind.collar => <String>[
      language == AppLanguage.english ? 'All 5' : '全部 5',
      language == AppLanguage.english ? 'Location 2' : '位置 2',
      language == AppLanguage.english ? 'Activity 2' : '活动 2',
      language == AppLanguage.english ? 'Safety 1' : '安全 1',
    ],
    DeviceKind.water => <String>[
      language == AppLanguage.english ? 'All' : '全部',
    ],
  };

  /// 卡片快捷动作的展示文案：按语言取。
  ///
  /// 返回的字符串**只用于展示**；`onSelected` 仍必须回传 [listActions] 里的中文值，
  /// 否则 `DeviceFeatureKind.fromLabel` 与路由会失配。
  List<String> listActionLabels(AppLanguage language) => <String>[
    for (final label in listActions) deviceActionLabel(label, language),
  ];

  /// 详情底部菜单动作的展示文案：按语言取（同上，回调仍回传中文值）。
  List<String> detailActionLabels(AppLanguage language) => <String>[
    for (final label in detailActions) deviceActionLabel(label, language),
  ];

  /// 「今日动态」兜底数据的展示文案：按语言取。
  ///
  /// 摄像机那条来自 `data/camera_feed_mock_data.dart`（摄像头工作包负责），
  /// 这里按原样返回，等那边补英文表后可直接接上。
  List<CameraFeedMessage> detailMessagesFor(AppLanguage language) {
    if (language != AppLanguage.english) return detailMessages;
    return switch (this) {
      DeviceKind.camera => cameraFeedTodayMessages,
      DeviceKind.feeder => _feederMessagesEn,
      DeviceKind.litter => _litterMessagesEn,
      DeviceKind.collar => _collarMessagesEn,
      DeviceKind.water => _waterMessagesEn,
    };
  }

  /// 消息详情二级页标题：由 [detailSection] 去掉「今日」再拼「详情」得到。
  ///
  /// 该映射按设备种类分支，必须留在定义 [DeviceKind] 的这一层
  /// （`device_messages.dart` 属于 device 层，反向依赖页面层会形成循环依赖）。
  /// 中文输出与旧写法逐字一致（如 `今日动态` → `动态详情`）。
  String messageDetailTitle(AppLanguage language) => switch (this) {
    DeviceKind.camera =>
      language == AppLanguage.english ? 'Update detail' : '动态详情',
    DeviceKind.feeder =>
      language == AppLanguage.english ? 'Meal detail' : '吃播详情',
    DeviceKind.litter =>
      language == AppLanguage.english ? 'Visit detail' : '如厕详情',
    DeviceKind.collar =>
      language == AppLanguage.english ? 'Route detail' : '足迹详情',
    DeviceKind.water =>
      language == AppLanguage.english ? 'Water tank detail' : '水箱状态详情',
  };
}

// -----------------------------------------------------------------------------
// 「快捷动作 / 详情动作」标签的英文展示名。
//
// key 就是各动作的**中文字面值**（`listActions` / `detailActions` /
// `collarSharedFeatureActions` 以及视频控制行透传的三个伪动作），
// 值只用于展示；`DeviceFeatureKind.fromLabel` 与路由匹配始终用中文原值。
// 未收录时原样返回中文（回落可接受，多 key / 拼错 key 才是错）。
// -----------------------------------------------------------------------------

const deviceActionLabelsEn = <String, String>{
  // —— 卡片与详情菜单里真实出现的动作 ——
  '消息': 'Messages',
  '回看': 'Playback',
  '全能AI': 'All-Round AI',
  '立即喂食': 'Feed now',
  '喂食计划': 'Feeding plan',
  '喂食记录': 'Feeding log',
  '立即清理': 'Clean now',
  '清理计划': 'Cleaning plan',
  '如厕记录': 'Toilet log',
  '地图': 'Map',
  '饮水记录': 'Water log',
  '运动轨迹': 'Movement route',
  '安全围栏': 'Safety fence',
  '功能': 'Functions',
  // —— 视频控制行透传的伪动作（未映射到功能页，只出现在 toast 里）——
  '切换清晰度': 'Switch quality',
  '切换声音': 'Switch sound',
  '横屏查看': 'Landscape view',
};

/// 设备功能动作的展示名：按语言取，英文缺失时**原样返回中文**。
String deviceActionLabel(String label, AppLanguage language) =>
    language == AppLanguage.english
    ? (deviceActionLabelsEn[label] ?? label)
    : label;

const _feederMessagesEn = <CameraFeedMessage>[
  (
    time: '08:20',
    title: 'Furball came to the bowl',
    detail: '',
    avatar: 'dog',
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: '08:21',
    title: 'This meal is finished',
    detail: 'Took 48 seconds, about 45 g this time. Eating speed looks normal.',
    avatar: null,
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: '07:52',
    title: 'Breakfast plan dispensed',
    detail: 'Bin 01 dispensed 45 g. The feeding plan finished running.',
    avatar: null,
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: 'Yesterday',
    title: 'Dinner plan dispensed',
    detail: 'Bin 01 dispensed 55 g. The feeder is working normally.',
    avatar: null,
    imageUrl: null,
    videoUrl: null,
  ),
];

const _litterMessagesEn = <CameraFeedMessage>[
  (
    time: '09:12',
    title: 'Used the litter box once',
    detail: '',
    avatar: 'cat',
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: '09:14',
    title: 'Auto cleaning finished',
    detail: 'Cleaning took 48 seconds. The device is working normally.',
    avatar: null,
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: '08:36',
    title: 'Entered the litter box',
    detail: '',
    avatar: 'cat',
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: '08:39',
    title: 'Morning cleaning finished',
    detail: 'Odor control is on, so the box stays clean.',
    avatar: null,
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: 'Yesterday',
    title: 'Evening litter box visit',
    detail: 'The litter record has synced to the health profile.',
    avatar: 'cat',
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: 'Yesterday',
    title: 'Litter level is still fine',
    detail: '76% left, no refill needed yet.',
    avatar: null,
    imageUrl: null,
    videoUrl: null,
  ),
];

const _collarMessagesEn = <CameraFeedMessage>[
  (
    time: '10:06',
    title: 'Furball is moving around at home',
    detail: 'Location accuracy is about 8 m. The safety fence is fine.',
    avatar: null,
    imageUrl: null,
    videoUrl: null,
  ),
];

const _waterMessagesEn = <CameraFeedMessage>[
  (
    time: '08:10',
    title: 'Fountain finished a purification cycle',
    detail: 'Water quality is normal. The purification cycle is done.',
    avatar: null,
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: 'Yesterday',
    title: 'Today\'s water goal reached',
    detail: '318 ml in total today. Drinking frequency is steady.',
    avatar: null,
    imageUrl: null,
    videoUrl: null,
  ),
];

/// 设备功能动作枚举。
///
/// [fromLabel] 的匹配表是**值表**：入参永远是 `listActions` / `detailActions`
/// 里的中文字面值，因此这里不做任何翻译。
enum DeviceFeatureKind {
  immediateFeed,
  feedingPlan,
  feedingRecord,
  voice,
  immediateClean,
  cleaningPlan,
  toiletRecords,
  location,
  activity,
  fence,
  functions,
  immediateWater,
  waterPlan,
  waterRecords,
  filterManagement,
  settings;

  static DeviceFeatureKind? fromLabel(String label) {
    return switch (label) {
      '立即投喂' || '立即喂食' => DeviceFeatureKind.immediateFeed,
      '喂食计划' => DeviceFeatureKind.feedingPlan,
      '投喂记录' || '喂食记录' => DeviceFeatureKind.feedingRecord,
      '实时语音' || '语音呼唤' || '语音对讲' => DeviceFeatureKind.voice,
      '立即清理' => DeviceFeatureKind.immediateClean,
      '清理计划' => DeviceFeatureKind.cleaningPlan,
      '如厕记录' || '健康报告' => DeviceFeatureKind.toiletRecords,
      '地图' || '实时定位' || '刷新实时位置' => DeviceFeatureKind.location,
      '活动统计' || '活动轨迹' || '运动轨迹' => DeviceFeatureKind.activity,
      '安全围栏' => DeviceFeatureKind.fence,
      '功能' => DeviceFeatureKind.functions,
      '立即出水' => DeviceFeatureKind.immediateWater,
      '饮水计划' => DeviceFeatureKind.waterPlan,
      '饮水记录' => DeviceFeatureKind.waterRecords,
      '滤芯管理' => DeviceFeatureKind.filterManagement,
      _ => null,
    };
  }
}

class DeviceFeatureRequest {
  const DeviceFeatureRequest({
    required this.type,
    required this.kind,
    required this.petId,
    this.device,
    this.deviceId = '',
    this.location,
    this.locationFailure,
  });

  final DeviceKind type;
  final DeviceFeatureKind kind;
  final String petId;

  /// 打开该页面时对应的具体设备；预览/原型模式可能为空。
  final DeviceSummary? device;

  /// 设备业务 ID；原型模式使用稳定的预览占位值。
  final String deviceId;

  /// 实时定位请求成功后携带的当前位置。
  final DeviceLocation? location;

  /// 实时定位请求失败时携带的失败信息（用于页面底部常驻提示）。
  final DeviceFailure? locationFailure;
}

enum DeviceFeatureProgressStage { idle, working, success }
