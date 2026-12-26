// 毛球摄像机「全能 AI」Mock 后端数据。
//
// 真实后端落地前，`MockCameraAiRepository` 使用本文件数据模拟各接口响应，
// 数据形状与 `docs/全能AI链路接口契约.md` 一致。接入真实接口后删除本文件。
//
// 国际化口径（2026-10-08）：演示文案按语言建两份并列常量表（中文表逐字不变），
// 由各生成函数的 `language` 参数选表；`serviceId` / `eventId` / `eventType` /
// 相关度字符串是接口值与判定值，任何语言下都不翻译。

import '../config/app_config.dart';
import 'camera_ai_models.dart';

/// 判断 license 是否命中「AI 演示态」：
/// - 空 license（预览模式）视为已开通；
/// - license 含 `preview` / `demo` / `ai`（不区分大小写）视为已开通。
/// 其余真实设备 license 返回未开通，用于走查升级引导链路。
bool isMockAiDemoLicense(String license) {
  final value = license.trim().toLowerCase();
  if (value.isEmpty) return true;
  return value.contains('preview') ||
      value.contains('demo') ||
      value.contains('ai');
}

/// 演示设备已连续守护天数。
const mockAiOpenDay = 36;

// —— 演示事件文案（下标一一对应）——

/// 演示事件一律取宠物摄像头场景（宠物在家做什么），不使用「门口人员 /
/// 快递送达 / 厨房安全 / 老人看护」这类通用安防摄像头口径——置顶 AI 引导
/// 与 AI 总结、AI 搜索都消费这份数据，演示文案必须与产品定位一致。
const _aiEventTitlesZh = <String>[
  '毛球在门口徘徊等待',
  '毛球在猫爬架上玩耍',
  '毛球在食盆旁提醒添粮',
  '毛球长时间趴卧不动',
  '毛球在饮水机旁喝水',
];

const _aiEventTitlesEn = <String>[
  'Furball is waiting by the door',
  'Furball is playing on the cat tree',
  'Furball is by the food bowl — time for a refill',
  'Furball has been lying still for a long time',
  'Furball is drinking at the water fountain',
];

const _aiEventContentsZh = <String>[
  '检测到毛球在门口来回走动并望向门口，持续约 1 分钟。',
  '检测到毛球在客厅猫爬架附近活动，持续约 2 分钟。',
  '检测到毛球在食盆旁停留并频繁低头，疑似食盆已空。',
  '检测到毛球在窝里长时间趴卧，超过 3 小时没有明显活动。',
  '检测到毛球在智能饮水机旁喝水，状态正常。',
];

const _aiEventContentsEn = <String>[
  'Furball paced by the door and kept looking at it for about a minute.',
  'Furball was moving around the cat tree in the living room for about '
      '2 minutes.',
  'Furball lingered at the food bowl and kept lowering its head — the bowl '
      'may be empty.',
  'Furball has been lying in its bed for over 3 hours with little movement.',
  'Furball was drinking at the smart water fountain; everything looks normal.',
];

/// 每条事件命中的自定义关注标签（可为多条）。
const _aiEventFocusZh = <List<String>>[
  <String>['宠物等待', '门口张望'],
  <String>['宠物活动'],
  <String>['宠物进食', '食盆提醒'],
  <String>['宠物休息', '久卧提醒'],
  <String>['宠物饮水', '饮水机'],
];

const _aiEventFocusEn = <List<String>>[
  <String>['Pet waiting', 'Watching the door'],
  <String>['Pet activity'],
  <String>['Pet feeding', 'Food bowl'],
  <String>['Pet resting', 'Long lying down'],
  <String>['Pet drinking', 'Water fountain'],
];

/// 生成某天的 AI 事件（时间基于当天 08:00~22:00 固定偏移，结果稳定）。
List<AiMessageEvent> mockAiEventsForDate(
  DateTime localDay, {
  AppLanguage language = AppLanguage.chinese,
}) {
  final en = language == AppLanguage.english;
  final titles = en ? _aiEventTitlesEn : _aiEventTitlesZh;
  final contents = en ? _aiEventContentsEn : _aiEventContentsZh;
  final focuses = en ? _aiEventFocusEn : _aiEventFocusZh;
  final start = DateTime(localDay.year, localDay.month, localDay.day, 8);
  final events = <AiMessageEvent>[
    AiMessageEvent(
      eventId: '${start.millisecondsSinceEpoch}0001',
      eventType: 'home',
      startUtc: start.toUtc(),
      title: titles[0],
      content: contents[0],
      imageUrl: '',
      hasCloudVideo: true,
      videoUrl: '',
      focusTitles: focuses[0],
      serviceId: 5,
    ),
    AiMessageEvent(
      eventId: '${start.millisecondsSinceEpoch}0002',
      eventType: 'pet',
      startUtc: start.add(const Duration(minutes: 22)).toUtc(),
      title: titles[1],
      content: contents[1],
      imageUrl: '',
      hasCloudVideo: false,
      videoUrl: '',
      focusTitles: focuses[1],
      serviceId: 3,
    ),
    AiMessageEvent(
      eventId: '${start.millisecondsSinceEpoch}0003',
      eventType: 'kitchen',
      startUtc: start.add(const Duration(hours: 1, minutes: 8)).toUtc(),
      title: titles[2],
      content: contents[2],
      imageUrl: '',
      hasCloudVideo: false,
      videoUrl: '',
      focusTitles: focuses[2],
      serviceId: 4,
    ),
    AiMessageEvent(
      eventId: '${start.millisecondsSinceEpoch}0004',
      eventType: 'elder',
      startUtc: start.add(const Duration(hours: 2, minutes: 15)).toUtc(),
      title: titles[3],
      content: contents[3],
      imageUrl: '',
      hasCloudVideo: true,
      videoUrl: '',
      focusTitles: focuses[3],
      serviceId: 2,
    ),
    AiMessageEvent(
      eventId: '${start.millisecondsSinceEpoch}0005',
      eventType: 'pet',
      startUtc: start.add(const Duration(hours: 3, minutes: 40)).toUtc(),
      title: titles[4],
      content: contents[4],
      imageUrl: '',
      hasCloudVideo: false,
      videoUrl: '',
      focusTitles: focuses[4],
      serviceId: 3,
    ),
  ];
  return events;
}

/// 近 3 天有 AI 事件的 UTC 自然日。
List<DateTime> mockAiEventDays(DateTime nowLocal) {
  final today = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
  return List<DateTime>.unmodifiable(<DateTime>[
    DateTime.utc(today.year, today.month, today.day),
    DateTime.utc(
      today.subtract(const Duration(days: 1)).year,
      today.subtract(const Duration(days: 1)).month,
      today.subtract(const Duration(days: 1)).day,
    ),
    DateTime.utc(
      today.subtract(const Duration(days: 2)).year,
      today.subtract(const Duration(days: 2)).month,
      today.subtract(const Duration(days: 2)).day,
    ),
  ]);
}

/// 近 3 天有 AI 总结报告的 UTC 自然日。
///
/// Mock 中总结报告由当天 AI 事件生成，演示数据与事件日历一致（近 3 天）；
/// 真实后端落地后由 `GET /furball_home/devices/ai/summaries/days` 返回。
List<DateTime> mockAiSummaryDays(DateTime nowLocal) {
  final today = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
  return List<DateTime>.unmodifiable(<DateTime>[
    DateTime.utc(today.year, today.month, today.day),
    DateTime.utc(
      today.subtract(const Duration(days: 1)).year,
      today.subtract(const Duration(days: 1)).month,
      today.subtract(const Duration(days: 1)).day,
    ),
    DateTime.utc(
      today.subtract(const Duration(days: 2)).year,
      today.subtract(const Duration(days: 2)).month,
      today.subtract(const Duration(days: 2)).day,
    ),
  ]);
}

/// 按关键词返回搜索结果（在当天事件里做标题/正文包含匹配），并附加相关度。
///
/// `scoreDescription` 是**接口值**（`_ScoreBadge` 按它选色），两种语言下都是
/// 中文；展示时由目录映射英文（见 `CameraMessageCatalog.scoreDisplayLabel`）。
List<AiMessageEvent> mockAiSearchResults(
  DateTime localDay,
  String keyword, {
  AppLanguage language = AppLanguage.chinese,
}) {
  final keywordValue = keyword.trim();
  if (keywordValue.isEmpty) return const <AiMessageEvent>[];
  final events = mockAiEventsForDate(localDay, language: language);
  final hits = <AiMessageEvent>[];
  for (final event in events) {
    final text = '${event.title}${event.content}';
    if (!text.contains(keywordValue)) continue;
    final score = hits.isEmpty ? '高度相关' : (hits.length == 1 ? '相关' : '低相关');
    hits.add(
      AiMessageEvent(
        eventId: event.eventId,
        eventType: event.eventType,
        startUtc: event.startUtc,
        title: event.title,
        content: event.content,
        imageUrl: event.imageUrl,
        hasCloudVideo: event.hasCloudVideo,
        videoUrl: event.videoUrl,
        focusTitles: event.focusTitles,
        scoreDescription: score,
        serviceId: event.serviceId,
      ),
    );
  }
  if (hits.isEmpty &&
      (keywordValue.contains('宠物') || keywordValue.contains('猫'))) {
    hits.addAll(
      mockAiEventsForDate(
        localDay,
        language: language,
      ).where((e) => e.serviceId == 3),
    );
  }
  return List<AiMessageEvent>.unmodifiable(hits);
}

/// 某天的总结报告（当天有报告时返回一条）。
List<AiDailySummary> mockAiSummariesForDate(
  DateTime localDay, {
  AppLanguage language = AppLanguage.chinese,
}) {
  final en = language == AppLanguage.english;
  final dateUtc = DateTime.utc(localDay.year, localDay.month, localDay.day);
  final events = mockAiEventsForDate(localDay, language: language);
  if (events.isEmpty) return const <AiDailySummary>[];
  final short = events.length >= 3
      ? (en
            ? '${events.length} key moments today — most notable: '
                  '「${events.first.title}」.'
            : '今天共 ${events.length} 条重要动态，'
                  '最值得关注的是「${events.first.title}」。')
      : (en
            ? '${events.length} moments today; everything looks calm.'
            : '今天共 ${events.length} 条动态，整体状态平稳。');
  final diary =
      StringBuffer(
          en
              ? '${events.length} key moments were detected today.'
              : '今日共检测到 ${events.length} 条重要动态。',
        )
        ..write(
          en
              ? '「${events.first.title}」stands out the most. '
              : '其中「${events.first.title}」最值得关注，',
        )
        ..write(events.first.content)
        ..write(
          en
              ? ' The rest of the day at home stayed calm with nothing unusual.'
              : '其余时段家中整体状态平稳，未发现异常。',
        );
  final summary = AiDailySummary(
    summaryId: '${dateUtc.millisecondsSinceEpoch}',
    dateUtc: dateUtc,
    shortContent: short,
    diary: diary.toString(),
    primaryList: <AiSummaryPrimaryItem>[
      AiSummaryPrimaryItem(
        paragraph: 'p1',
        title: events.first.title,
        content: events.first.content,
        messageCount: 1,
      ),
      if (events.length >= 4)
        AiSummaryPrimaryItem(
          paragraph: 'p2',
          title: events[3].title,
          content: events[3].content,
          messageCount: 1,
        ),
    ],
    createdAtUtc: DateTime.utc(localDay.year, localDay.month, localDay.day, 22),
  );
  return <AiDailySummary>[summary];
}

/// 某个重点关注段落关联的关键事件。
List<AiMessageEvent> mockAiPrimaryMessages(
  AiDailySummary summary,
  String paragraph, {
  AppLanguage language = AppLanguage.chinese,
}) {
  final events = mockAiEventsForDate(
    summary.dateUtc.toLocal(),
    language: language,
  );
  if (paragraph == 'p1' && events.isNotEmpty) {
    return <AiMessageEvent>[events.first];
  }
  if (paragraph == 'p2' && events.length >= 4) {
    return <AiMessageEvent>[events[3]];
  }
  return const <AiMessageEvent>[];
}

// —— 演示自定义关注配置文案（id 为服务端风格的 UUID v7 字符串，不随语言变化）——

const _aiFocusTitlesZh = <String>['宠物活动', '宠物进食', '门口张望'];
const _aiFocusTitlesEn = <String>[
  'Pet activity',
  'Pet feeding',
  'Watching the door',
];
const _aiFocusContentsZh = <String>[
  '宠物进食、饮水、玩耍等日常活动',
  '宠物到食盆进食、徘徊等待添粮',
  '宠物在门口徘徊、望向门口等动静',
];
const _aiFocusContentsEn = <String>[
  'Daily activities such as eating, drinking and playing',
  'Meals at the food bowl, or lingering there for a refill',
  'Pacing or watching by the door',
];

/// 演示自定义关注配置。
AiCustomFocusConfig mockAiFocusConfig({
  AppLanguage language = AppLanguage.chinese,
}) {
  final en = language == AppLanguage.english;
  final titles = en ? _aiFocusTitlesEn : _aiFocusTitlesZh;
  final contents = en ? _aiFocusContentsEn : _aiFocusContentsZh;
  return AiCustomFocusConfig(
    items: <AiCustomFocusItem>[
      AiCustomFocusItem(
        id: '0198f2e1-7d8a-7074-8000-000000000101',
        title: titles[0],
        content: contents[0],
        enabled: true,
      ),
      AiCustomFocusItem(
        id: '0198f2e1-7d8a-7074-8000-000000000102',
        title: titles[1],
        content: contents[1],
        enabled: true,
      ),
      AiCustomFocusItem(
        id: '0198f2e1-7d8a-7074-8000-000000000103',
        title: titles[2],
        content: contents[2],
        enabled: false,
      ),
    ],
  );
}

/// 演示 AI 套餐（毛球余额购买）。
final class MockAiServicePackageData {
  const MockAiServicePackageData({
    required this.planCode,
    required this.name,
    required this.serviceId,
    required this.pricePoints,
    required this.originalPricePoints,
    required this.cycleLabel,
    this.label = '',
    this.discountLabel = '',
  });

  final String planCode;
  final String name;
  final int serviceId;
  final int pricePoints;
  final int originalPricePoints;
  final String cycleLabel;
  final String label;
  final String discountLabel;
}

/// 演示套餐目录（中文，默认口径）。
const mockAiServicePackages = <MockAiServicePackageData>[
  MockAiServicePackageData(
    planCode: 'AI_MONTH_01',
    name: '全能 AI · 月卡',
    serviceId: 1,
    pricePoints: 990,
    originalPricePoints: 1290,
    cycleLabel: '1 个月',
    discountLabel: '77',
  ),
  MockAiServicePackageData(
    planCode: 'AI_YEAR_01',
    name: '全能 AI · 年卡',
    serviceId: 1,
    pricePoints: 6990,
    originalPricePoints: 9900,
    cycleLabel: '12 个月',
    label: '超值',
    discountLabel: '70',
  ),
  MockAiServicePackageData(
    planCode: 'AI_CLOUD_MONTH_01',
    name: 'AI + 云回看 · 月卡',
    serviceId: 2,
    pricePoints: 1490,
    originalPricePoints: 1990,
    cycleLabel: '1 个月',
    label: '推荐',
    discountLabel: '75',
  ),
];

/// 演示套餐目录（英文）；`planCode` 与 [mockAiServicePackages] 一一对应。
const mockAiServicePackagesEn = <MockAiServicePackageData>[
  MockAiServicePackageData(
    planCode: 'AI_MONTH_01',
    name: 'All-Round AI · Monthly',
    serviceId: 1,
    pricePoints: 990,
    originalPricePoints: 1290,
    cycleLabel: '1 month',
    discountLabel: '77',
  ),
  MockAiServicePackageData(
    planCode: 'AI_YEAR_01',
    name: 'All-Round AI · Yearly',
    serviceId: 1,
    pricePoints: 6990,
    originalPricePoints: 9900,
    cycleLabel: '12 months',
    label: 'Best value',
    discountLabel: '70',
  ),
  MockAiServicePackageData(
    planCode: 'AI_CLOUD_MONTH_01',
    name: 'AI + Cloud Playback · Monthly',
    serviceId: 2,
    pricePoints: 1490,
    originalPricePoints: 1990,
    cycleLabel: '1 month',
    label: 'Recommended',
    discountLabel: '75',
  ),
];

/// 按语言选演示套餐目录。
List<MockAiServicePackageData> mockAiServicePackagesFor(AppLanguage language) =>
    language == AppLanguage.english
    ? mockAiServicePackagesEn
    : mockAiServicePackages;
