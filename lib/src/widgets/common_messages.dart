import '../config/app_config.dart';

/// **跨 feature 通用组件**的用户可见文案（确认 / 取消 / 保存 / 删除 / 加载中 /
/// 失败重试这类被多个页面共用的按钮与提示）。
///
/// 为什么单独一份（AGENTS §56/§58）：这类文案此前在每个页面各写一份中文，
/// 同一句「确定」散落十几处，改一处不会影响其它处。收敛到本目录后只维护一份。
///
/// 归属边界：**只有确实被 2 个及以上 feature 共用**的通用文案放这里；
/// 某个 feature 自己的业务文案仍归它的 `XxxMessageCatalog`（例：设备的「解绑」
/// 在 `DeviceMessageCatalog`，不进本目录）。
final class CommonMessageCatalog {
  const CommonMessageCatalog(this.language);

  const CommonMessageCatalog.chinese() : language = AppLanguage.chinese;

  const CommonMessageCatalog.english() : language = AppLanguage.english;

  final AppLanguage language;

  bool get _en => language == AppLanguage.english;

  String _t(String zh, String en) => _en ? en : zh;

  /// App 名称：**操作系统展示用**（`MaterialApp.title`，出现在任务切换器 /
  /// 最近任务列表里，Android 上还有 `android:label` 兜底）。
  ///
  /// 与 App 内页头标题不是同一处：页头标题各自归 feature 目录。
  String get appTitle => _t('煤球宠物', 'Meiqiu Pet');

  /// 通用确认弹窗 / 权限引导的主按钮：跳到系统设置页。
  ///
  /// 被多个 feature 共用（活动地图的定位引导、相册受限授权引导…），
  /// 按 AGENTS §56 收敛在这里，不要再各写一份。
  String get openSettings => _t('去设置', 'Open Settings');

  /// 通用确认弹窗的次按钮：这一次不做。
  String get notNow => _t('暂不', 'Not now');

  /// 通用确认弹窗（`furball_confirm_dialog.dart`）的两个默认按钮。
  ///
  /// 这两个是**默认值**：不传 `cancelLabel` / `confirmLabel` 的调用点（设备喂食器、
  /// 猫砂盆计划、宠物档案页等）靠它们出稿。既有译法沿用设备 / 摄像头 / 我的三处
  /// 目录的 `Cancel` / `Confirm`，不要另起译名。
  String get cancelLabel => _t('取消', 'Cancel');

  String get confirmLabel => _t('确认', 'Confirm');

  /// 分类：是否英文。给「按语言选一张并列的 const 表」的共享组件用
  /// （表本身不能带运行时 language 参数，见 SPEC §2.3）。
  bool get isEnglish => _en;

  /// 整页断网接管（`network_offline_gate.dart`）的唯一文案。
  ///
  /// 与各 feature 目录里那句一次性的失败提示同词（设备 / 订单 / 知识问答 / 邀请
  /// 等处本来各写一份）；这里是**全 App 共用**的那一份：手机没有网络时整页只
  /// 显示它（用户口径 2026-11-02）。
  String get networkUnavailableMessage =>
      _t('网络连接失败，请检查网络后重试', 'Unable to connect. Check your network');

  /// 通用「重试」按钮文案（断网接管卡等共用）。
  String get retryLabel => _t('重试', 'Retry');

  // ---------------------------------------------------------------------------
  // 通用按钮读屏 / 弹层（`prototype_dialog_close_button.dart`、`pet_info_sheet.dart`）
  // ---------------------------------------------------------------------------

  /// 关闭按钮的读屏文案（弹层关闭、浮层收起多处共用）。
  String get closeSemantic => _t('关闭', 'Close');

  /// 顶部宠物切换入口与弹层的标题。
  String get switchPetTitle => _t('切换宠物', 'Switch pet');

  /// 顶部宠物切换入口的读屏文案。
  String get switchPetSemantic => _t('切换当前宠物', 'Switch current pet');

  // ---------------------------------------------------------------------------
  // 地图类共享组件（`map_locating_chip.dart`、`my_location_bubble_controller.dart`、
  // `map_navigation_picker.dart`、`route_endpoint_markers.dart`、`pet_location_pin.dart`）
  // ---------------------------------------------------------------------------

  /// 触发设备定位后、设备还没上报新位置时的地图提示。
  String get locatingDevice => _t('正在定位设备…', 'Locating device…');

  /// 逆地理编码进行中的位置气泡占位文本。
  String get gettingLocation => _t('正在获取位置…', 'Getting location…');

  /// 宠物大头针气泡的兜底文本（地址解析失败时使用）。
  String get petCurrentLocation => _t('毛球当前位置', 'Furball’s location');

  /// 「选择导航地图」底部弹层标题（运动健康 / 模拟地图 / 门店任务共用）。
  String get mapPickerTitle => _t('选择导航地图', 'Choose a map app');

  /// 地图能力开关关闭时，所有地图位置的统一占位文案（2026-11-24 地图开关）。
  ///
  /// 关闭是服务端部署开关主动停用地图 API，不是加载失败，因此文案不写「重试」。
  String get mapServiceDisabled => _t('地图服务已关闭', 'Map service is off');

  // ---------------------------------------------------------------------------
  // 云回看对比表（`cloud_comparison_table.dart`，云回看落地页与卡回看页共用）
  // ---------------------------------------------------------------------------

  String get cloudTableBenefitColumn => _t('专属权益', 'Benefit');
  String get cloudTableCardColumn => _t('存储卡', 'Memory card');

  /// 对比表中间那一列的列头。
  ///
  /// 用户口径（本次任务）：中文由「报警云回看」改为「云回看」——该列逐行比的是云回看
  /// 与存储卡的整体差异（离线看录像 / 录像备份 / 存储空间 / 存储周期 / 远程下载），
  /// 不只是报警片段；英文一并由 `Alarm cloud replay` 收到 `Cloud playback`。
  String get cloudTableCloudColumn => _t('云回看', 'Cloud playback');

  // ---------------------------------------------------------------------------
  // 下拉刷新（`prototype_pull_to_refresh.dart`，首页 / 设备页 / 好物页共用）
  // ---------------------------------------------------------------------------

  // ---------------------------------------------------------------------------
  // 轨迹播放卡（`route_timeline_playback_card.dart`，运动健康 / 项圈轨迹 / 模拟地图共用）
  // ---------------------------------------------------------------------------

  String get playbackCurrentTimeLabel => _t('当前时间', 'Current time');
  String get playbackHideLabel => _t('隐藏', 'Hide');
  String get playbackExpandLabel => _t('展开', 'Show');
  String get playbackCollapseSemantic => _t('收起播放器', 'Collapse the player');
  String get playbackExpandSemantic => _t('展开播放器', 'Expand the player');
  String get playbackReplaySemantic => _t('重播轨迹', 'Replay the route');
  String get playbackPauseSemantic => _t('暂停轨迹播放', 'Pause route playback');
  String get playbackPlaySemantic => _t('播放轨迹', 'Play the route');
  String get playbackSpeedSemantic => _t('播放倍速', 'Playback speed');

  // ---------------------------------------------------------------------------
  // 底部导航标签（`pet_bottom_nav.dart`，五个 tab 页共用一份）
  // ---------------------------------------------------------------------------

  String get navHome => _t('主页', 'Home');
  String get navHealth => _t('健康', 'Health');
  String get navDevices => _t('设备', 'Devices');
  String get navWelfare => _t('福利中心', 'Welfare');
  String get navProfile => _t('我的', 'Me');

  // ---------------------------------------------------------------------------
  // App 内 H5 文档页（`pages/agreement_h5_page.dart`，四份服务协议共用一份实现）
  // ---------------------------------------------------------------------------

  /// 主文档加载失败时的提示（页内兜底态）。
  String get documentLoadFailed => _t(
    '页面加载失败，请检查网络后重试',
    'Could not load the page — check your network and try again',
  );

  /// 兜底态的重试按钮。
  String get documentRetry => _t('重试', 'Retry');

  /// 当前平台没有 App 内 WebView 实现（Windows / Linux 桌面）时的提示。
  String get documentNoWebViewHint => _t(
    '当前设备不支持在 App 内查看，可改用系统浏览器打开',
    'In-app viewing is not supported on this device — open it in your browser instead',
  );

  /// 兜底出口：改用系统浏览器（或系统邮件等外部应用）打开。
  String get documentOpenInBrowser => _t('用系统浏览器打开', 'Open in browser');

  /// 连外部应用也拉不起来时的提示。
  String get documentOpenFailed =>
      _t('打不开，请稍后再试', 'Could not open it — please try again later');
}
