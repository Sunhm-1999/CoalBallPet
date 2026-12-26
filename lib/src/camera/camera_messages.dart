import '../config/app_config.dart';
import '../device/camera_ai_models.dart';

/// 摄像头相关页面（实时画面 / 云回看 / AI 服务 / 消息 / 卡片回看）的用户可见文案。
///
/// 与 `DeviceMessageCatalog` 的分工：设备**通用**文案（设置页骨架、解绑、固件、
/// 设备名、状态、云服务对比表）在 `device/device_messages.dart`；本目录只收
/// **摄像头专属**的文案（AI 服务、云回看、画面操作、消息中心等）。
///
/// 与其余目录同构：按语言切分，全部文案集中在此，页面不散落硬编码（AGENTS §27）。
final class CameraMessageCatalog {
  const CameraMessageCatalog(this.language);

  const CameraMessageCatalog.chinese() : language = AppLanguage.chinese;

  const CameraMessageCatalog.english() : language = AppLanguage.english;

  final AppLanguage language;

  bool get _en => language == AppLanguage.english;

  String _t(String zh, String en) => _en ? en : zh;

  // ---------- 通用 / 共享组件（camera_ai_common.dart） ----------

  String get backLabel => _t('返回', 'Back');

  String get openLabel => _t('打开', 'Open');

  String get closeLabel => _t('关闭', 'Close');

  String get loadingLabel => _t('加载中…', 'Loading…');

  String get reloadLabel => _t('重新加载', 'Reload');

  String get retryLabel => _t('重试', 'Retry');

  String get cancelLabel => _t('取消', 'Cancel');

  String get confirmLabel => _t('确认', 'Confirm');

  String get saveLabel => _t('保存', 'Save');

  String get editLabel => _t('编辑', 'Edit');

  String get deleteLabel => _t('删除', 'Delete');

  String get viewLabel => _t('查看', 'View');

  String get todayLabel => _t('今天', 'Today');

  /// 具体日期：中文 `2026年9月10日`，英文 `9/10/2026`（与 `DeviceMessageCatalog`
  /// 的英文日期口径一致）。
  String dateLabel(DateTime date) => _en
      ? '${date.month}/${date.day}/${date.year}'
      : '${date.year}年${date.month}月${date.day}日';

  /// AI 报告入口卡 / 徽标上的短标题。
  String get aiSummaryReportLabel => _t('AI总结报告', 'AI Report');

  /// 「AI 总结报告」详情页顶栏标题（注意与短标题的空格差异，中文逐字保留）。
  String get aiSummaryReportTitle => _t('AI 总结报告', 'AI Report');

  String get noAiReportHint =>
      _t('暂无AI报告，快去生成吧~', 'No AI report yet — go generate one!');

  /// 未开通全能 AI 时置顶识别条的升级引导语（宠物摄像头口径）。
  ///
  /// 卡片文字列在 320dp 屏 / 1.35 字号下只剩约 130dp（封面 92 + 间距 12 +
  /// 卡片与列表内边距），文案必须足够短才不会被省略号截断——长度上限由
  /// `test/pages/camera_messages_page_pinned_ai_test.dart` 的断言守住。
  String get pinnedAiGuideLabel =>
      _t('升级全能AI，看懂毛球日常', 'Upgrade to All-Round AI for your pet’s day');

  String get sceneChangedLabel => _t('画面出现了变化', 'The scene changed');

  /// AI 搜索相关度的**展示文案**。
  ///
  /// `scoreDescription` 是接口值（`_ScoreBadge` 按它选色、且服务端下发中文），
  /// 任何语言下都不能改；英文界面下只把已知三档映射成英文，未收录的原样返回。
  String scoreDisplayLabel(String score) {
    if (!_en) return score;
    return switch (score.trim()) {
      '高度相关' => 'Highly relevant',
      '相关' => 'Relevant',
      '低相关' => 'Low relevance',
      _ => score,
    };
  }

  String get upgradeAiAlertTitle =>
      _t('升级全能 AI 报警', 'Upgrade to All-Round AI alerts');

  String get upgradeAiAlertSubtitle => _t(
    '体验精准识别、AI描述报警事件，画面内容一看就懂',
    'Get precise detection and AI-written alerts you can read at a glance',
  );

  String get upgradeAiServiceLabel => _t('升级全能AI服务', 'Upgrade to All-Round AI');

  String get newCustomFocusTitle => _t('新增自定义关注', 'New custom focus');

  String get editCustomFocusTitle => _t('编辑自定义关注', 'Edit custom focus');

  String get focusNameFieldLabel => _t('关注名称（4字内）', 'Focus name (max 4 chars)');

  /// 「关注名称」命中内容安全词表时的提示（2026-11-17 新增）。
  ///
  /// 判定口径见 `data/content_safety.dart` 的 `shortNameContainsSensitive`；
  /// 服务端 `device_rpc` 的自定义关注创建 / 更新用同一套词表独立判定。
  String get focusNameSensitive => _t(
    '关注名称包含敏感词，请重新填写',
    'That focus name contains blocked words. Please pick another one',
  );

  String get focusContentFieldLabel => _t('关注内容描述', 'What to watch for');

  String get focusRequiredHint =>
      _t('请填写名称与内容', 'Enter a name and a description');

  String get addKeyFocusLabel => _t('新增重点关注', 'Add a focus');

  String get readonlyNotice => _t(
    '请联系属主用户\n分享用户暂无设置权限',
    'Ask the device owner\nShared users cannot change settings',
  );

  /// 「今日重点关注」条目右侧的消息数徽标。
  String messageCountLabel(int count) => _en ? '$count' : '$count条';

  String viewKeyMessagesSemantic(String title) =>
      _en ? 'View key messages for $title' : '查看$title关键消息';

  // ---------- 自定义关注（管理页 / 介绍页） ----------

  String get customFocusTitle => _t('自定义关注', 'Custom focus');

  String get helpLabel => _t('帮助', 'Help');

  String get gotItLabel => _t('知道了', 'Got it');

  String get focusHelpBody => _t(
    '你可以添加、编辑、删除自定义关注项，也可以单独开关每个关注项。'
        '长按卡片可拖动排序。',
    'Add, edit, delete or toggle custom focus items. '
        'Long-press a card to reorder the list.',
  );

  String get saveFailedHint => _t('保存失败，请稍后重试', 'Save failed, try again later');

  String get deleteFailedHint =>
      _t('删除失败，请稍后重试', 'Delete failed, try again later');

  String get actionFailedHint =>
      _t('操作失败，请稍后重试', 'Action failed, try again later');

  String get reorderSaveFailedHint =>
      _t('排序保存失败，请稍后重试', 'Order save failed, try again later');

  String get deleteFocusConfirmTitle =>
      _t('确认删除该条自定义关注吗？', 'Delete this custom focus?');

  String get deleteFocusConfirmMessage =>
      _t('删除后该关注类型将不再被优先识别。', 'It will no longer be prioritized.');

  String get focusConfigLoadingLabel =>
      _t('关注配置加载中…', 'Loading focus settings…');

  String get focusIntroTitle => _t('告别信息过载', 'No more overload');

  String get focusIntroSubtitle => _t(
    '告诉AI您的关心所在，让「重要信息」第一时间找到您',
    'Tell the AI what you care about, and let key alerts find you first',
  );

  String get focusIntroDisclaimer => _t(
    '*本功能由 AI 大模型提供，识别结果仅供提醒参考',
    '*Powered by an AI model; results are for reference only',
  );

  String get focusIntroCardBody => _t(
    '所有警报消息，由 AI 自动按你的关注整理\n你不再需要逐条查阅',
    'The AI sorts every alert around your focus\nNo need to read them one by one',
  );

  List<String> get focusExampleTags => _en
      ? const <String>[
          '#Package delivered',
          '#Pet activity',
          '#Elder care',
          '#Kitchen safety',
        ]
      : const <String>['#快递送达', '#宠物活动', '#老人看护', '#厨房安全'];

  // ---------- 全能 AI 服务页 ----------

  String get aiServiceTitle => _t('全能 AI 服务', 'All-Round AI');

  String get aiServiceHelpBody => _t(
    '你可以添加、编辑、删除关注项，也可以单独开关每个关注项。',
    'You can add, edit, delete and toggle each focus item.',
  );

  String get serviceInfoLoadingLabel => _t('服务信息加载中…', 'Loading service info…');

  String get allRoundAiShortLabel => _t('全能AI', 'All-Round AI');

  String get activatedLabel => _t('已开通', 'Active');

  String get notActivatedLabel => _t('未开通', 'Not active');

  /// 已开通服务页头卡：AI 已连续守护天数。
  String aiGuardDaysLabel(int days) => _en
      ? 'All-Round AI has been watching over you for $days days'
      : '全能 AI 已经连续守护您 $days 天';

  // ---------- AI 搜索页 ----------

  /// 「猜你想搜」关键词：**接口检索值，两种语言下都是中文**（AI 事件内容是中文，
  /// 向量检索按中文关键词命中）。展示文案见 [aiSearchSuggestionLabels]。
  static const List<String> aiSearchSuggestionKeywords = <String>[
    '老人',
    '宠物',
    '儿童',
    '跌倒',
    '包裹',
  ];

  /// 同一组关键词的展示文案：英文界面显示英文标签，检索仍用中文值。
  List<String> get aiSearchSuggestionLabels => _en
      ? const <String>['Elder', 'Pet', 'Child', 'Fall', 'Package']
      : aiSearchSuggestionKeywords;

  String get aiSearchTitle => _t('AI 搜索', 'AI Search');

  String get aiSearchHint => _t('AI搜索', 'AI Search');

  String get aiSearchingLabel => _t('AI搜索中…', 'Searching…');

  String get searchLabel => _t('搜索', 'Search');

  String get guessedSearchesLabel => _t('猜你想搜', 'Try searching');

  String get cloudPlaybackLabel => _t('云回看', 'Cloud Playback');

  String get searchFailedHint =>
      _t('搜索失败，请稍后重试', 'Search failed, try again later');

  String get aiSearchEmptyTitle => _t('未找到相关消息', 'No related messages');

  String get aiSearchEmptyMessage => _t('尝试使用其他关键词搜索', 'Try another keyword');

  String get aiSearchPrompt => _t(
    '输入关键词后，AI会帮你定位相关消息',
    'Type a keyword and the AI will find related messages',
  );

  String get aiSearchResultsLabel => _t('AI搜索结果：', 'AI search results:');

  String get aiSearchUpgradeSubtitle => _t(
    '用关键词快速查找历史事件\n升级全能 AI 后即可使用',
    'Search past events by keyword\nAvailable after upgrading to All-Round AI',
  );

  // ---------- 全能 AI 购买落地页 ----------

  String get packageLoadingHint =>
      _t('套餐加载中，请稍后', 'Loading plans, please wait');

  String get noPackagesHint => _t('暂无可购买套餐', 'No plans available');

  String get agreeAgreementHint =>
      _t('请先阅读并同意服务协议', 'Read and accept the service agreement first');

  String get deviceNotSupportedHint => _t(
    '该设备不支持全能 AI，请重新选择摄像机设备',
    'This device does not support All-Round AI — pick another camera',
  );

  String get planCatalogUpdatedHint =>
      _t('套餐目录已更新，请重新选择套餐', 'Plans were updated — please choose again');

  String get priceUpdatedHint =>
      _t('套餐价格已更新，请重新确认', 'The price changed — please confirm again');

  String get activationSucceededHint =>
      _t('开通成功，全能 AI 已开始守护', 'All-Round AI is now watching over your home');

  String get copiedHint => _t('复制成功', 'Copied');

  /// 「支付即代表同意《全能 AI 报警服务协议》」里渲染成**可点链接**的那一段原文
  /// （2026-11-28 用户口径：协议名得是链接、点了打开线上协议 H5）。
  ///
  /// 中英各一份，必须与 [payAgreementNotice] 里逐字一致，否则那一段不会被画成链接。
  ///
  /// 协议正文以线上 H5 为**唯一真源**（法务改版不必发版本），原先写在 App 里的那份
  /// 正文与「我已阅读并同意」按钮随弹窗一并退役。
  String get aiAgreementLinkText =>
      _t('《全能 AI 报警服务协议》', 'All-Round AI Alert Service Agreement');

  /// 协议页（App 内 H5）顶栏标题。
  String get aiAgreementTitle =>
      _t('全能 AI 报警服务协议', 'All-Round AI Alert Service Agreement');

  String get packagesLoadingLabel => _t('套餐加载中…', 'Loading plans…');

  String get packagesLoadFailedLabel => _t('套餐加载失败', 'Could not load plans');

  String get choosePlanLabel => _t('选择套餐', 'Choose a plan');

  String get whyNeededLabel => _t('为什么需要？', 'Why do I need it?');

  String get loadingDotsLabel => _t('加载中…', 'Loading…');

  String get noPlanLabel => _t('暂无套餐', 'No plans');

  /// 划线原价的拼接片段（保留中文前缀里的空格以维持原有排版）。
  String originalPriceText(String price) => _en ? ' was $price' : ' 原价 $price';

  String get agreementCheckedSemantic =>
      _t('已同意服务协议', 'Service agreement accepted');

  String get agreementUncheckedSemantic =>
      _t('未同意服务协议', 'Service agreement not accepted');

  String get payAgreementNotice => _t(
    '支付即代表同意《全能 AI 报警服务协议》',
    'Paying means you agree to the All-Round AI Alert Service Agreement',
  );

  String get heroSubtitle => _t(
    '把「宠物出现」升级成「宠物在猫爬架活动」「快递到了」等明确描述',
    'Turns "Pet appeared" into "Pet on the cat tree" or "Package delivered"',
  );

  String get videoLoadFailedLabel => _t('视频加载失败', 'Could not load the video');

  String get tapToRetryLabel => _t('点击重试', 'Tap to retry');

  String get pauseLabel => _t('暂停', 'Pause');

  String get playLabel => _t('播放', 'Play');

  String get unmuteLabel => _t('取消静音', 'Unmute');

  String get muteLabel => _t('静音', 'Mute');

  String get playbackProgressSemantic => _t('播放进度', 'Playback progress');

  /// 「为什么需要?」四个卖点（图标由页面决定，文案按下标对应）。
  List<({String title, String subtitle})> get aiFeatureItems => _en
      ? const <({String title, String subtitle})>[
          (
            title: 'AI object detection',
            subtitle:
                'Turns "Pet appeared" into "Pet on the cat tree" or '
                '"Package delivered".',
          ),
          (
            title: 'AI daily summary',
            subtitle:
                'Automatically sums up the day\'s key events so you scroll '
                'through fewer messages.',
          ),
          (
            title: 'AI search',
            subtitle:
                'Find past events by keyword, such as "elder fall" or '
                '"package delivered".',
          ),
          (
            title: 'Custom focus',
            subtitle:
                'Follow the scenes that really matter at home, so alerts fit '
                'your family.',
          ),
        ]
      : const <({String title, String subtitle})>[
          (title: 'AI 万物检测', subtitle: '把「宠物出现」升级成「宠物在猫爬架活动」「快递到了」等明确描述。'),
          (title: 'AI 全天总结', subtitle: '自动归纳每天发生的重要事件，减少反复翻看消息列表的时间。'),
          (title: 'AI 搜索', subtitle: '用关键词快速查找历史事件，例如「老人跌倒」「快递送达」。'),
          (title: '自定义关注', subtitle: '自定义关注家中真正重要的场景，让告警更贴合具体家庭。'),
        ];

  String get unnamedDeviceLabel => _t('未命名设备', 'Unnamed device');

  String deviceIdLabel(String deviceId) =>
      _en ? 'Device ID: $deviceId' : '设备ID：$deviceId';

  // ---------- AI 总结（列表页 / 详情页 / 关键事件页） ----------

  String get todaySummaryTabLabel => _t('AI 今日总结', "Today's AI summary");

  String get moreReportsTabLabel => _t('更多报告', 'More reports');

  String get reportGeneratingHint =>
      _t('AI报告生成中，请稍后刷新查看', 'Generating the AI report — refresh in a moment');

  String get noMessagesToSummarizeHint => _t(
    '今天还没有可总结的消息，稍后再来试试吧',
    'No messages to summarize yet today — come back later',
  );

  String get reportInProgressHint =>
      _t('已有报告正在生成中，请稍候', 'A report is already being generated');

  String get summaryQuotaTitle => _t('AI 总结次数不足', 'No AI summaries left');

  String get summaryQuotaSubtitle =>
      _t('升级全能AI，让AI继续伴你～', 'Upgrade to All-Round AI to keep it going!');

  String get reportLoadingLabel => _t('报告加载中…', 'Loading report…');

  String get reportLoadFailedHint =>
      _t('报告加载失败，请稍后重试', 'Could not load the report. Try again later');

  String get noAiSummaryTitle => _t('暂无AI总结', 'No AI summary yet');

  String get noAiSummaryMessage => _t(
    '生成今日报告后，这里会展示 AI 整理的一天重点',
    "Generate today's report and the AI highlights will show up here",
  );

  String get primaryFocusTitle => _t('今日重点关注', "Today's highlights");

  String get noPrimaryFocusLabel => _t('暂无重点关注', 'No highlights yet');

  String get summaryReportTitle => _t('总结报告', 'Summary report');

  String get noSummaryContentLabel => _t('暂无总结内容', 'No summary content');

  String get aiGeneratedNotice => _t('内容由AI生成', 'Generated by AI');

  String get summaryDisclaimer => _t(
    '*本功能由AI大模型提供，个别结果可能有所误差',
    '*Powered by an AI model; some results may be inaccurate',
  );

  String get summaryLockedIntro => _t(
    '所有警报消息，由AI自动整理成清晰的每日报告\n你不再需要逐条查阅',
    'The AI turns every alert into a clear daily report\n'
        'No need to read them one by one',
  );

  String get noMoreReportsTitle => _t('暂无更多报告', 'No more reports');

  String get noReportForDateMessage =>
      _t('该日期还没有生成报告', 'No report was generated for this date');

  /// 「总结报告（09:30 生成）」。
  String summaryTitleWithTime(String time) =>
      _en ? 'Summary report (generated $time)' : '总结报告（$time 生成）';

  String get reportCardPrimaryTitle =>
      _t('👏今日重点关注：', "👏 Today's highlights:");

  String aiGeneratedAtLabel(String time) =>
      _en ? 'AI generated at $time' : 'AI生成时间：$time';

  String get wrongDetectionLabel => _t('识别不准？', 'Wrong detection?');

  String get generateReportLabel => _t('生成今日总结报告', "Generate today's summary");

  String get reportGeneratingLabel => _t('AI报告生成中…', 'Generating AI report…');

  String remainingCountLabel(int remaining) =>
      _en ? ' ($remaining left)' : '（可用次数$remaining）';

  String get keyEventsTitle => _t('关键事件', 'Key events');

  String get eventsLoadingLabel => _t('事件加载中…', 'Loading events…');

  String get eventsLoadFailedHint =>
      _t('事件加载失败，请稍后重试', 'Could not load events. Try again later');

  String get noKeyEventsTitle => _t('暂无关键事件', 'No key events');

  String get noKeyEventsMessage =>
      _t('该关注点今天没有关联事件', 'No events linked to this focus today');

  // ---------- 消息列表页 ----------

  /// 事件没有 AI 分析文案时的兜底标题（消息列表与演示事件数据共用）。
  String get defaultEventTitle => _t('宠物出现了', 'Pet appeared');

  String get messagesTitle => _t('消息', 'Messages');

  String get chooseMessageDateLabel => _t('选择消息日期', 'Choose message date');

  /// 只到「月日」的短日期：中文 `9月10日`，英文 `9/10`。
  String monthDayLabel(DateTime date) =>
      _en ? '${date.month}/${date.day}' : '${date.month}月${date.day}日';

  /// 消息列表的小时分组标签：当天只显示 `HH:00`，跨天再带日期前缀。
  String hourGroupLabel(DateTime time, {required bool sameDay}) {
    final hour = time.hour.toString().padLeft(2, '0');
    if (sameDay) return '$hour:00';
    return _en
        ? '${time.month}/${time.day} $hour:00'
        : '${time.month}月${time.day}日 $hour:00';
  }

  String get messagesLoadingLabel => _t('消息加载中…', 'Loading messages…');

  String get messagesLoadFailedHint =>
      _t('消息加载失败，请稍后重试', 'Could not load messages. Try again later');

  String get noActivityTitle => _t('暂无动态', 'No activity yet');

  String noActivityMessage(String dateLabel) =>
      _en ? 'No Furball activity on $dateLabel' : '$dateLabel还没有记录到毛球活动';

  String get aiSearchEntryHint => _t('输入关键词查找历史事件', 'Search past events');

  String get aiSearchEntryLockedHint => _t('升级后可用关键词搜索', 'Upgrade to search');

  String get allFilterLabel => _t('全部', 'All');

  String get searchPromptLine1 => _t(
    '不停地查看消息找不到关键信息很麻烦？',
    'Tired of scrolling through messages to find what matters?',
  );

  String get searchPromptLine2 => _t('试试AI搜索吧  前往搜索 >', 'Try AI search Go >');

  // ---------- 反馈 / 举报弹层 ----------

  String get feedbackLabel => _t('反馈', 'Feedback');

  String get reportLabel => _t('举报', 'Report');

  String get feedbackEmptyHint => _t('反馈内容不能为空', 'Feedback cannot be empty');

  String get feedbackSucceededHint => _t('反馈成功', 'Feedback sent');

  String get feedbackFailedHint =>
      _t('反馈失败，请稍后重试', 'Feedback failed, try again later');

  String get feedbackInputTitle => _t('请输入反馈内容', 'Tell us what went wrong');

  String get feedbackInputHint => _t('请输入…', 'Type here…');

  String get reportSucceededHint => _t('举报成功', 'Report sent');

  String get reportFailedHint =>
      _t('举报失败，请稍后重试', 'Report failed, try again later');

  // ---------- 消息详情页 ----------

  String get shareLabel => _t('分享', 'Share');

  String get shareComingSoonHint => _t('分享功能即将开放', 'Sharing is coming soon');

  String get deviceEventDetectedLabel =>
      _t('检测到一条设备事件', 'A device event was detected');

  String get upgradeLabel => _t('升级', 'Upgrade');

  String get exclusiveBenefitsLabel => _t('专属权益', 'Benefits');

  /// 基础摘要面板底部的「服务分类 | 时间」行。
  String eventServiceLine(int serviceId, String time) =>
      '${AiEventServiceKind.fromServiceId(serviceId).displayLabel(language)}'
      ' | $time';

  // ---------- 卡回看 / 云回看（播放页、事件列表、共享组件） ----------

  String get cardReviewTitle => _t('回看', 'Playback');

  String get reconnectLabel => _t('重连', 'Reconnect');

  String get resumeLabel => _t('继续播放', 'Resume');

  String get enterLandscapeLabel => _t('进入横屏', 'Fullscreen');

  String get exitLandscapeLabel => _t('退出横屏', 'Exit fullscreen');

  String get chooseDateLabel => _t('选择日期', 'Choose date');

  String get memoryCardLabel => _t('存储卡', 'Memory card');

  String get cloudStorageLabel => _t('云存储', 'Cloud storage');

  String get loadingReviewDataLabel =>
      _t('毛小球正在加载回看数据', 'Maoqiu is loading playback data');

  String get deviceOfflineLabel => _t('设备离线', 'Device offline');

  /// 视频区**离线态**的主文案（2026-10-30 用户口径：「设备离线文案改为，设备离线，
  /// 请检查网络」，并删掉它下面那行小文案）。
  ///
  /// 与 [deviceOfflineLabel] 分开：[deviceOfflineLabel] 还被运动健康等状态标签复用，
  /// 那里不该出现「请检查网络」。
  String get deviceOfflineCheckNetworkLabel =>
      _t('设备离线，请检查网络', 'Device offline, check your network');

  String get offlineDetailLabel => _t(
    '设备不在线，暂时无法加载存储卡录像\n请检查设备电源和网络后重试',
    'The device is offline, so memory card clips cannot load\n'
        'Check its power and network, then try again',
  );

  String get calendarLoadFailedLabel =>
      _t('加载失败，点击重试', 'Load failed, tap to retry');

  /// 卡回看事件列表标题：「事件录像（12条）」。
  String eventClipsTitle(int count) =>
      _en ? '$count event clips' : '事件录像（$count条）';

  /// 云回看事件列表标题：「云回看事件（5条）」。
  String cloudEventsTitle(int count) =>
      _en ? '$count cloud events' : '云回看事件（$count条）';

  String nowPlayingLabel(String title) =>
      _en ? 'Now playing · $title' : '正在播放 · $title';

  String get noEventsForDayLabel => _t('当前日期暂无事件', 'No events on this date');

  /// 卡回看事件列表的空态（2026-11-25 用户口径（逐字）：「没有事件录像，下面
  /// 应该居中显示暂无事件录像的一行文案」）。
  String get noEventClipsLabel => _t('暂无事件录像', 'No event clips');

  /// 存储卡回看「当天没有任何录像」时，播放器区域的空态主文案。
  ///
  /// 播放器区域**不放设备侧建链失败的原始错误串**（如
  /// `StartRecord HTTP 500: rpc error: … device response timed out`），
  /// 也不给「重连」——用户口径 2026-10-13。
  String get noPlaybackLabel => _t('暂无回看', 'No playback available');

  String get noCloudEventsForDayLabel =>
      _t('当前日期暂无云回看事件', 'No cloud events on this date');

  /// 云回看事件列表加载失败（真实事件接口：`GET /furball_home/devices/events`）。
  String get cloudEventsLoadFailedLabel =>
      _t('云回看事件加载失败', 'Failed to load cloud events');

  /// 事件卡片角标：该事件没有云存视频（点击不会有画面，先把事实说清楚）。
  String get noCloudVideoLabel => _t('暂无云录像', 'No cloud clip');

  /// 点选没有云存视频的事件时播放区的主文案。
  String get noCloudVideoForEventHint =>
      _t('该事件暂无云录像', 'No cloud clip for this event');

  String get chooseCloudEventHint =>
      _t('选择云回看事件开始播放', 'Pick a cloud event to start playback');

  String get chooseTimeHint => _t('选择时间开始回看', 'Pick a time to start playback');

  String get replayFailedHint =>
      _t('回放失败，请稍后重试', 'Playback failed, try again later');

  String get petCloudComparisonTitle =>
      _t('宠物影像 · 云回看对比存储卡', 'Pet clips · Cloud vs memory card');

  /// 对比表上方的一行解释：把「为什么云回看更好」说在人话里，不重复表格数值。
  String get petCloudComparisonSubtitle => _t(
    '存储卡会满也会坏，云回看让每个瞬间都在云端',
    'Cards fill up and can fail; Cloud Playback keeps every moment safe',
  );

  /// 云回看未开通时的宠物向权益对比行（列头由 `CloudComparisonTable` 决定）。
  ///
  /// 2026-11-12 第二版：每格收到 3–6 字。三列在 390dp 手机上各约 110dp，上一版
  /// 「不在家也能看毛孩子 / 设备离线看不了」这类长句会被压成两行并断字；短句让
  /// 每行稳定单行，表格高度也回到一屏内。
  List<({String label, String cloud, String card})>
  get petCloudComparisonRows => _en
      ? const <({String label, String cloud, String card})>[
          (
            label: 'Away from home',
            cloud: 'Watch anytime',
            card: 'No offline view',
          ),
          (label: 'Backup', cloud: 'In the cloud', card: 'Lost if damaged'),
          (label: 'Storage', cloud: 'No limit', card: 'Card capacity'),
          (label: 'Retention', cloud: '7-365 days', card: 'Overwritten'),
          (label: 'Sharing', cloud: 'Remote share', card: 'Not supported'),
        ]
      : const <({String label, String cloud, String card})>[
          (label: '远程看护', cloud: '随时回看', card: '离线不可看'),
          (label: '录像备份', cloud: '云端保存', card: '卡坏即丢'),
          (label: '存储空间', cloud: '无上限', card: '受卡容量限制'),
          (label: '保存周期', cloud: '7-365 天', card: '卡满即覆盖'),
          (label: '分享家人', cloud: '远程分享', card: '不支持分享'),
        ];

  String get cloudRequiredTitle => _t('需要开通云回看', 'Cloud Playback required');

  String get cloudActivateLabel => _t('立即开通云回看', 'Get Cloud Playback');

  String get cloudActivateShortLabel => _t('立即开通', 'Get it now');

  /// 统一日历弹层的星期表头（中文单字 / 英文两字母）。
  List<String> get calendarWeekdays => _en
      ? const <String>['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa']
      : const <String>['日', '一', '二', '三', '四', '五', '六'];

  /// 统一日历弹层的月份标题：中文 `2026年9月`，英文 `9/2026`。
  String calendarMonthTitle(DateTime month) =>
      _en ? '${month.month}/${month.year}' : '${month.year}年${month.month}月';

  // ---------- 回放控制器（播放失败提示） ----------

  String get playbackConnectFailedHint =>
      _t('回放连接失败，请稍后重试', 'Playback connection failed, try again later');

  String get recordUnplayableHint => _t(
    '该时段录像暂不可用，请稍后重试',
    'No recording available for this period, try again later',
  );

  String get playbackNetworkSlowHint => _t(
    '网络不佳，回放中断，正在重连…',
    'Poor network — playback interrupted, reconnecting…',
  );

  String get playbackFailedHint =>
      _t('回放失败，请稍后重试', 'Playback failed, try again later');

  // ---------- 分享观看页 ----------

  String get shareViewTitle => _t('分享观看', 'Shared view');

  String get shareConnectingPlaybackLabel =>
      _t('正在连接回放…', 'Connecting to playback…');

  // ---------- 实时画面（直播会话） ----------

  String get relayUpgradeFallbackHint => _t(
    '直播服务升级中，已切换为直连观看',
    'Live service is upgrading — switched to a direct connection',
  );

  String get relayUpgradeRetryHint =>
      _t('直播服务升级中，请稍后再试', 'Live service is upgrading, try again later');

  String get relayViewerFullHint => _t('直播人数已满', 'Live viewer limit reached');

  String get relayLiveEndedHint => _t('直播已结束', 'The live stream has ended');

  String get livePlaybackFailedHint =>
      _t('实时画面播放失败', 'Live video failed to play');

  // ---------- 实时视频页（设备 / 对讲 / 云台 / 功能 四 Tab） ----------

  /// 「虚拟体验」监控页（未接入摄像机的演示页）里，需要真实设备/直播会话的
  /// 能力提示：云台、横屏、卡回看在这里都不发起真实链路。
  String get demoUnavailableHint => _t(
    '虚拟体验中暂不可用，接入摄像机后即可使用',
    'Not available in the demo — connect a camera to use it',
  );

  String get messagesEntrySubtitle =>
      _t('查看毛球动态与告警消息', 'See Furball activity and alerts');

  String get playbackEntrySubtitle =>
      _t('查看历史录像与事件记录', 'Browse past clips and events');

  String get talkingLabel => _t('对讲中…', 'Talking…');

  String get tapToTalkLabel => _t('点击对讲', 'Tap to talk');

  String get talkSubtitle => _t('与毛球实时语音互动', 'Talk to Furball in real time');

  String get startTalkLabel => _t('开始语音对讲', 'Start talking');

  String get stopTalkLabel => _t('结束语音对讲', 'Stop talking');

  String get ptzLowPowerHint =>
      _t('电量低于 35% 时无法操作云台', 'PTZ is unavailable below 35% battery');

  String get ptzHoldHint => _t('按住方向键控制云台', 'Hold an arrow to move the camera');

  String get qualityLabel => _t('清晰度', 'Quality');

  String switchQualitySemantic(String quality) =>
      _en ? 'Switch to $quality quality' : '切换为$quality画质';

  String get flipLabel => _t('画面翻转', 'Flip image');

  String get whiteLightLabel => _t('白光灯', 'White light');

  String get indicatorLabel => _t('指示灯', 'Indicator light');

  String get alarmLabel => _t('一键报警', 'Siren');

  String get flipOnHint => _t('画面已翻转', 'Image flipped');

  String get flipOffHint => _t('画面已恢复', 'Image restored');

  String get lightOnHint => _t('白光灯已开启', 'White light on');

  String get lightOffHint => _t('白光灯已关闭', 'White light off');

  String get indicatorOnHint => _t('指示灯已开启', 'Indicator light on');

  String get indicatorOffHint => _t('指示灯已关闭', 'Indicator light off');

  String get alarmOnHint => _t('一键报警已开启', 'Siren on');

  String get alarmOffHint => _t('一键报警已关闭', 'Siren off');

  // ---------- 拍立得相机（pet_camera.dart） ----------

  /// 通用拍照页：白色大快门的读屏文案。
  String get cameraCaptureSemanticLabel => _t('拍照', 'Take photo');

  /// 通用拍照页：右下角相册入口的读屏文案。
  String get cameraAlbumSemanticLabel => _t('从相册选择', 'Choose from album');

  /// 通用拍照页：拍后确认态左侧「重新拍摄」。
  String get cameraRetakeLabel => _t('重新拍摄', 'Retake');

  /// 通用拍照页：照片来自相册时，确认态左侧改为「重新选择」。
  String get cameraChooseAgainLabel => _t('重新选择', 'Choose again');

  /// 通用拍照页：相册读取失败时的兜底提示。
  String get photoSelectionFailedHint => _t(
    '无法读取所选照片，请重新选择',
    'Unable to read the selected photo. Try another one',
  );

  /// 通用拍照页：某个拍摄入口没有传入自定义识别文案时的兜底。
  String get cameraRecognizingFallbackLabel => _t('正在识别…', 'Recognising…');

  String get cameraFlashOffLabel => _t('关', 'Off');

  String get cameraFlashAutoLabel => _t('自动', 'Auto');

  String get cameraFlashOnLabel => _t('开', 'On');

  String get cameraFlashOffSemanticLabel =>
      _t('闪光灯，关，点击切换', 'Flash off. Tap to change');

  String get cameraFlashAutoSemanticLabel =>
      _t('闪光灯，自动，点击切换', 'Flash auto. Tap to change');

  String get cameraFlashOnSemanticLabel =>
      _t('闪光灯，开，点击切换', 'Flash on. Tap to change');

  String get cameraFlashUnavailableSemanticLabel =>
      _t('当前设备不支持闪光灯', 'Flash is unavailable on this device');

  String get cameraPermissionDeniedHint => _t(
    '需要相机权限才能拍摄\n请在系统设置中允许相机权限',
    'Camera access is required to take photos\n'
        'Allow camera access in system settings',
  );

  String get cameraRestrictedHint =>
      _t('当前设备限制了相机访问', 'Camera access is restricted on this device');

  String get cameraUnavailableHint =>
      _t('暂时无法打开相机，请稍后重试', 'Camera is unavailable, try again later');

  String get cameraCaptureFailedHint =>
      _t('拍摄失败，请重新拍摄', 'Capture failed. Try again');

  /// 相机权限恢复：跳系统设置里本 App 的权限页。
  String get cameraOpenSettingsLabel => _t('去系统设置开启', 'Open settings');

  /// 跳系统设置失败（通道不可用 / 系统拒绝）时的兜底提示。
  String get cameraOpenSettingsFailedHint => _t(
    '打开系统设置失败，请手动到系统设置里开启相机权限',
    'Could not open settings. Enable camera access manually in system settings.',
  );

  // ---------- 扫码（qr_scanner.dart） ----------

  String get scanPermissionDeniedHint => _t(
    '需要相机权限才能扫描设备二维码\n请在系统设置中允许相机权限',
    'Camera access is required to scan the device QR code\n'
        'Allow camera access in system settings',
  );

  /// 扫码页无权限版面的**单行**提示（2026-11-20 用户口径：「提示需要相机权限的文案
  /// 有点太多了」——原先两行「…\n请在系统设置中允许相机权限」，只留一句）。
  String get scanPermissionRequiredHint =>
      _t('需要相机权限才能扫描设备二维码', 'Camera access is required to scan');

  /// 分享宠物扫码页的**单行**相机权限提示（2026-11-20 用户口径（逐字）：
  /// 「扫码添加分享宠物没有开启相机权限，直接就是黑屏」）。
  String get shareScanPermissionRequiredHint => _t(
    '需要相机权限才能扫描分享二维码',
    'Camera access is required to scan the share QR code',
  );

  /// 相机权限缺失时「去开启」按钮的文案（添加设备扫码页与创建宠物拍照页共用）。
  ///
  /// 2026-11-20 用户口径（逐字）：「下面的按钮就是去开启」/「加一个一样的去开启的按钮」。
  String get cameraPermissionOpenAction => _t('去开启', 'Open');

  /// 相机权限缺失版面里那枚相册入口的文案（与添加设备扫码页的「相册」同一句）。
  String get albumPickLabel => _t('相册', 'Album');

  /// 创建宠物拍照页的**单行**相机权限提示（2026-11-20 用户口径（逐字）：
  /// 「就是跟添加设备一样的权限提示」——排版同扫码页那一句，只是把「扫描设备二维码」
  /// 换成「拍摄」）。
  String get cameraPermissionRequiredHint =>
      _t('需要相机权限才能拍摄', 'Camera access is required to take photos');

  String get scanUnsupportedHint =>
      _t('当前设备无法使用扫码功能', 'Scanning is unavailable on this device');

  String get scanOpenFailedHint =>
      _t('暂时无法打开相机，请稍后重试', 'Camera is unavailable, try again later');

  String get scanSucceededLabel => _t('识别成功', 'Scanned');

  String get rescanLabel => _t('重新扫描', 'Scan again');

  String get copyLicenseLabel => _t('复制识别码', 'Copy code');

  String get continueLabel => _t('继续', 'Continue');

  // ---------- 实时画面组件（devices_camera_pages.dart 的横屏 / 云台 / 对讲） ----------

  /// 云台方向区域读屏文案：`镜头向左` / `Move the camera Left`。
  ///
  /// [direction] 传 `CameraPtzDirection.displayLabel(language)`（值仍是中文）。
  String ptzDirectionSemantics(String direction) =>
      _en ? 'Move the camera $direction' : '镜头向$direction';

  /// 横屏画面左上角返回键读屏文案（回到竖屏）。
  String get backToPortraitLabel => _t('返回竖屏', 'Back to portrait');

  /// 横屏画面容器读屏文案。
  String get landscapeViewSemantics =>
      _t('毛球摄像机横屏实时画面', 'Furball Camera landscape live view');

  /// 横屏清晰度按钮读屏文案：`当前高清画质，点击切换清晰度`。
  ///
  /// [quality] 传 `CameraQuality.displayLabel(language)`（值仍是中文）。
  String qualitySelectorSemantics(String quality) =>
      _en ? 'Current quality: $quality. Tap to switch' : '当前$quality画质，点击切换清晰度';

  /// 横屏声音按钮读屏文案：关闭实时画面声音。
  String get turnSoundOffSemantics => _t('关闭实时画面声音', 'Turn live sound off');

  /// 横屏声音按钮读屏文案：开启实时画面声音。
  String get turnSoundOnSemantics => _t('开启实时画面声音', 'Turn live sound on');

  /// 横屏左下角对讲状态胶囊（`正在语音对讲`）。
  String get talkingNowLabel => _t('正在语音对讲', 'Talking now');

  /// 详情页视频区的对讲徽标（`正在对讲中…`，与 [talkingLabel] 的中文口径不同，
  /// 逐字保留）。
  String get intercomActiveLabel => _t('正在对讲中…', 'Talking…');
}
