import '../config/app_config.dart';
import 'home_models.dart';
import 'home_repository.dart';

final class HomeMessageCatalog {
  const HomeMessageCatalog(this.language);

  const HomeMessageCatalog.chinese() : language = AppLanguage.chinese;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  /// 首页顶部问候语：只按时段给一句（2026-09-21 用户口径）。
  ///
  /// 原先会拼上用户昵称（「下午好呀，毛球的家长」），在顶部 62dp 的头部里既挤又
  /// 要缩字，昵称本来也不在这里辨识（头像与宠物名承担了身份信息），故去掉。
  String greeting(DateTime now) {
    if (now.hour >= 5 && now.hour < 12) {
      return _english ? 'Good morning' : '早上好呀';
    }
    if (now.hour >= 12 && now.hour < 18) {
      return _english ? 'Good afternoon' : '下午好呀';
    }
    return _english ? 'Good evening' : '晚上好呀';
  }

  String presentFailure(HomeFailure failure) {
    // 宠物昵称命中服务端内容安全词表：给出「改昵称」的具体提示，不要落到下面
    // validation 的通用文案——用户看到「请求参数异常」根本不知道该改哪里。
    // 客户端本地预检（`petNameContainsSensitive`）只是即时反馈，服务端才是权威判定。
    if (failure.serverCode == 'USER_PET_NAME_SENSITIVE') {
      return petNameSensitive;
    }
    return switch (failure.kind) {
      HomeFailureKind.unauthenticated =>
        _english ? 'Your session has expired. Sign in again' : '登录状态已失效，请重新登录',
      HomeFailureKind.permissionDenied =>
        _english ? 'You cannot view this pet' : '当前账号无权查看该宠物',
      HomeFailureKind.notFound =>
        _english
            ? 'This pet or record is no longer available'
            : '宠物或记录不存在，请刷新后重试',
      HomeFailureKind.validation =>
        _english ? 'The request could not be processed' : '请求参数异常，请稍后重试',
      HomeFailureKind.conflict =>
        _english ? 'The data changed. Refresh and try again' : '数据状态已变化，请刷新后重试',
      HomeFailureKind.rateLimited =>
        _english ? 'Too many requests. Try again later' : '操作过于频繁，请稍后再试',
      HomeFailureKind.timeout =>
        _english ? 'The request timed out. Try again' : '请求超时，请重试',
      HomeFailureKind.connection =>
        _english ? 'Unable to connect. Check your network' : '网络连接失败，请检查网络后重试',
      HomeFailureKind.serviceUnavailable =>
        _english ? 'The service is temporarily unavailable' : '服务暂时不可用，请稍后再试',
      HomeFailureKind.contract =>
        _english
            ? 'The service response could not be processed'
            : '服务响应异常，请稍后再试',
      HomeFailureKind.unsupportedPlatform =>
        _english
            ? 'This feature is unavailable on this platform'
            : '当前平台暂不支持此功能',
      HomeFailureKind.sessionStorage =>
        _english
            ? 'The secure session could not be accessed'
            : '无法读取安全登录状态，请重新登录',
      HomeFailureKind.cancelled => '',
      // 环境没部署这个功能：入口通常已被隐藏，这里只作兜底文案（不弹错误）。
      HomeFailureKind.featureNotDeployed =>
        _english ? 'This feature is not available yet' : '该功能暂未开放',
      HomeFailureKind.unknown =>
        _english ? 'Something went wrong. Try again' : '加载失败，请稍后重试',
    };
  }

  String get petProfileUpdated => _english ? 'Pet profile updated' : '宠物档案已更新';

  /// 宠物昵称命中内容安全词表时的提示：与 `FirstUseMessageCatalog.petNameSensitive`
  /// / `ProfileMessageCatalog.petNameSensitive` 同一句，四处昵称输入框口径一致。
  /// 服务端返回 `USER_PET_NAME_SENSITIVE` 时由 [presentFailure] 直接使用。
  String get petNameSensitive => _english
      ? 'That pet name contains blocked words. Enter a new one'
      : '宠物昵称包含敏感词，请重新填写';

  String get happyTimeMomentsPitch =>
      _english ? 'Keep the little moments you love' : '把喜欢的瞬间，留在快乐时光';

  // ---------- 首页「每日必做」入口卡 ----------

  /// 首页「每日必做」入口卡的名字。
  ///
  /// 与任务中心那枚分签共用同一个名字（用户口径 2026-10-13：由「每天小事」改成
  /// 「每日必做」——每天必须陪它做完的事，不是可做可不做的小事）。这里另立一条
  /// 而不是复用 `OrdersMessageCatalog.taskCenterDailyCategory`：首页文案目录不依赖
  /// 订单目录，卡的文案由首页自己的目录给（AGENTS §27）。
  String get dailyMustDoTitle => _english ? 'Daily must-dos' : '每日必做';

  /// 今日进度：`今天 2/6 件`（完成数 / 当日清单条数）。
  String dailyMustDoProgress(int done, int total) =>
      _english ? 'Today $done/$total' : '今天 $done/$total 件';

  /// 今天已经全部做完。
  String get dailyMustDoAllDone => _english ? 'All done for today' : '今天都做完了';

  /// 当天清单为空（服务端 / 本机都没有派事）。
  String get dailyMustDoEmpty => _english ? 'Nothing to do today' : '今天没有要做的事';

  /// 首次读取还没回来。
  String get dailyMustDoSyncing =>
      _english ? 'Syncing today\'s list' : '正在同步今天的清单';

  /// 读取失败且没有可用清单：入口照常在，点进去由任务中心提供重试。
  String get dailyMustDoSyncFailed =>
      _english ? 'Today\'s list is not synced yet' : '今天的清单还没同步上';

  /// 入口卡读屏语义：入口名 + 当日状态（还有没做完的补一句）。
  String dailyMustDoSemantic(String detail, {required bool pending}) {
    if (_english) {
      return 'Daily must-dos, $detail${pending ? ', some are left' : ''}';
    }
    return '每日必做，$detail${pending ? '，还有没做完的' : ''}';
  }

  String careStatus(HomeCareMetric metric) => switch (metric.status) {
    HomeCareStatus.ready => _english ? 'Device data' : '设备数据',
    HomeCareStatus.noEvent => _english ? 'No events today' : '今日无事件',
    HomeCareStatus.unconnected => _english ? 'Not connected' : '未接入设备',
    HomeCareStatus.waitingFirstEvent =>
      _english ? 'Waiting for data' : '等待首条数据',
    HomeCareStatus.cached => _english ? 'Cached data' : '缓存数据',
    HomeCareStatus.pendingValidation =>
      metric.pendingValidationCount > 0
          ? (_english
                ? '${metric.pendingValidationCount} pending'
                : '${metric.pendingValidationCount} 条待校验')
          : (_english ? 'Pending review' : '待校验'),
    HomeCareStatus.error ||
    HomeCareStatus.unknown => _english ? 'Unavailable' : '暂不可用',
  };

  /// 未接入摄像机时进入消息虚拟体验所用的设备名。
  String get cameraDeviceName =>
      _english ? 'Furball smart camera' : '毛球智能看护摄像机';

  /// 绑定项圈的运动健康地图上还没有任何安全围栏时，
  /// 点击「安全围栏」展示的引导提示。
  String get noSafetyFenceHint => _english
      ? 'No safety fence yet — draw a cozy home for your pet first'
      : '还没有安全围栏，先给毛球画一个安心的家吧～';

  // ---------------------------------------------------------------------------
  // 宠物切换 / 添加分享宠物（`widgets/home_sheets.dart`、`widgets/home_header.dart`）
  // ---------------------------------------------------------------------------

  /// 切换宠物入口的无障碍语义（首页头部与宠物弹层共用同一句话）。
  String get switchPetSemantic => _english ? 'Switch pet' : '切换宠物';

  /// 宠物卡横滑到头时的提示（已经是第一只 / 最后一只）。
  ///
  /// 2026-11-24 用户口径（逐字）：「左右滑动切换到头了，应该要有页面中间的 toast
  /// 提示呀，现在是滑动无法切换后，滑动没有提示」。
  String get firstPetBoundaryToast =>
      _english ? 'This is the first pet' : '已经是第一只宠物了';

  String get lastPetBoundaryToast =>
      _english ? 'This is the last pet' : '已经是最后一只宠物了';

  String get addPetLabel => _english ? 'Add pet' : '添加宠物';

  String get createPetSheetTitle => _english ? 'Create a pet' : '创建宠物';

  String get createPetSheetSubtitle =>
      _english ? 'Take a photo to set up a new pet profile' : '拍照识别并建立新的宠物档案';

  String get addSharedPetSheetTitle => _english ? 'Add a shared pet' : '添加分享宠物';

  String get addSharedPetSheetSubtitle =>
      _english ? 'Scan the share QR code to add the pet' : '扫描分享二维码加入宠物';

  String get confirmSharedPetTitle =>
      _english ? 'Confirm shared pet' : '确认分享宠物';

  String get scanSharedPetTitle => _english ? 'Scan shared pet' : '扫描分享宠物';

  /// 首页头部「添加宠物或分享宠物」入口的无障碍语义。
  String get addOrSharePetSemantic =>
      _english ? 'Add or share a pet' : '添加宠物或分享宠物';

  /// 首页头部「煤球小日子」入口的无障碍语义。
  String get careCalendarSemantic => _english ? 'Meiqiu Moments' : '煤球小日子';

  /// 首页头部毛球余额入口的无障碍语义。
  /// 首页顶栏余额胶囊的读屏语义。
  ///
  /// 2026-11-23 起这枚胶囊点开的是「我的毛球」（毛球明细），不再是铲屎官中心
  /// （用户口径：「毛球小屋右上角的我的毛球的点击路由要改一下，统一进入到我的毛球的
  /// 页面」），语义随之改成「进入我的毛球」，否则读屏用户会被带到与标签不符的页面。
  String furballLedgerSemantic(String pointsText) => _english
      ? 'Open My Furballs · balance $pointsText'
      : '进入我的毛球，毛球余额 $pointsText';

  /// 毛球余额**还没读回来**时顶栏胶囊里的读数占位。
  ///
  /// 不能写 `0`：`0` 是「余额确实是 0」的断言，而这时我们只是还没拿到
  /// （用户 2026-12-03 截图里的 `0 → 1077` 跳变就是它）。破折号在中文/英文
  /// 里都读作"尚未有值"，与明细页的未知占位同一口径。
  String get balancePendingLabel => '—';

  /// 同上，读屏用：把「正在加载」说出来，而不是念一个 0。
  String get balancePendingSemantic =>
      _english ? 'Loading furball balance' : '毛球余额正在加载';

  /// 宠物二级页左上角返回按钮的无障碍语义。
  String get backToHouseSemantic =>
      _english ? 'Back to Furball House' : '返回毛球小屋';

  /// 物种名（宠物弹层与首页档案行共用）。
  String get catLabel => _english ? 'Cat' : '猫咪';

  String get dogLabel => _english ? 'Dog' : '狗狗';

  String get petLabel => _english ? 'Pet' : '宠物';

  /// 档案缺年龄时的说法（不硬凑数字）。
  String get ageUnknownLabel => _english ? 'Age unknown' : '年龄未知';

  /// `${n} 岁`：英文按年龄语序（`2 yrs`）。
  String ageYearsLabel(int years) => _english ? '$years yrs' : '$years 岁';

  /// 分享宠物弹层里「已在你的宠物列表」的状态胶囊。
  String get addedLabel => _english ? 'Added' : '已添加';

  String get joiningLabel => _english ? 'Joining…' : '正在加入…';

  /// 通用「重试」（分享宠物、详情页、步数卡多处共用）。
  String get retryLabel => _english ? 'Retry' : '重试';

  String get confirmAddLabel => _english ? 'Add' : '确认添加';

  /// 「XX 分享的宠物」；没有分享人时不写主谓。
  String sharedPetTitle(String owner) {
    final name = owner.trim();
    if (name.isEmpty) return _english ? 'Shared pet' : '分享的宠物';
    return _english ? "$name's pet" : '$name分享的宠物';
  }

  String get shareInviteCodeUnavailable =>
      _english ? 'Could not read the share invite code' : '暂时无法读取分享邀请码';

  String get placeShareQrInFrame =>
      _english ? 'Place the share QR code inside the frame' : '将分享二维码放入框内';

  String get fetchingPetInfo => _english ? 'Getting pet info…' : '正在获取宠物信息…';

  String get scanShowsPetInfoHint =>
      _english ? 'Pet info appears once the scan succeeds' : '识别成功后会显示宠物的信息';

  // ---------------------------------------------------------------------------
  // 日常记录弹层（`widgets/home_sheets.dart`）
  // ---------------------------------------------------------------------------

  String get onePhotoLabel => _english ? '1 photo' : '1张照片';

  String get momentPhotoHint => _english
      ? 'Pick photos or videos to save with the note'
      : '从相册选择照片或视频，和文字一起保存进成长档案';

  String get recordSyncHint => _english
      ? 'Records sync to the growth archive and feed AI daily insights'
      : '记录会同步进入成长档案，并用于 AI 日常分析';

  String get noteOptionalLabel => _english ? 'Notes (optional)' : '补充说明（可选）';

  String get noteHintFetchedToy => _english
      ? 'e.g. Fetched the toy back on its own for the first time'
      : '例如：今天第一次自己叼回玩具，开心得一直摇尾巴';

  String get noteHintDrankWater => _english
      ? 'e.g. Drank water after playing, in great spirits'
      : '例如：运动后主动喝水，精神状态不错';

  String get saveRecordLabel => _english ? 'Save  ♥' : '保存记录  ♥';

  String get photosSelectedLabel => _english ? '1 photo selected' : '已选择 1 张照片';

  String get pickFromAlbumLabel =>
      _english ? 'Pick photos or videos' : '从相册选择照片或视频';

  String get maxSixItemsHint => _english
      ? 'Pick up to 6 and keep the cute moments'
      : '最多选择 6 项，记录团子的可爱瞬间';

  String get reselectLabel => _english ? 'Choose again ›' : '重新选择 ›';

  String get chooseAlbumLabel => _english ? 'Choose album ›' : '选择相册 ›';

  // ---------------------------------------------------------------------------
  // 家中设备弹层（`widgets/home_sheets.dart`）
  // ---------------------------------------------------------------------------

  String get homeDevicesTitle => _english ? 'Home devices' : '家中设备';

  String get devicesOnlineTrailing => _english ? '3 online' : '3 台在线';

  String get livingRoomCameraTitle => _english ? 'Living room camera' : '客厅摄像头';

  String petInLivingRoomLive(String petName) => _english
      ? '$petName is in the living room · LIVE'
      : '$petName正在客厅活动 · LIVE';

  String get viewLiveFeedAction => _english ? 'View live feed' : '查看实时画面';

  String get smartFeederTitle => _english ? 'Smart feeder' : '智能喂食器';

  String get feederStatusSubtitle =>
      _english ? '72% left · fed 2 times today' : '余粮 72% · 今日已喂食 2 次';

  String get waterFountainOnlineLabel => _english
      ? 'Water fountain online · 4 drinks today'
      : '智能饮水机在线 · 今日饮水 4 次';

  String get feedNowAction => _english ? 'Feed now' : '立即加餐';

  String get confirmDispenseLabel => _english ? 'Dispense' : '确认出粮';

  String get preparingSendLabel => _english ? 'Preparing…' : '准备发送…';

  String get deviceExecutingLabel => _english ? 'Dispensing…' : '设备执行中…';

  String get dispenseSuccessLabel => _english ? 'Dispensed' : '出粮成功';

  String extraMealTitle(String petName) =>
      _english ? 'Extra meal for $petName' : '给$petName加餐';

  String get fedTodaySummary =>
      _english ? 'Fed 2 times today · 85g total' : '今日已喂食 2 次，共 85g';

  String get feederLevelLabel => _english ? 'Feeder level' : '喂食器余粮';

  String get cancelLabel => _english ? 'Cancel' : '取消';

  // ---------------------------------------------------------------------------
  // 首页日常详情（`widgets/home_daily_detail_widgets.dart`、`pages/home_detail_pages.dart`）
  // ---------------------------------------------------------------------------

  String get todayRangeLabel => _english ? 'Today' : '今天';

  String get yesterdayRangeLabel => _english ? 'Yesterday' : '昨天';

  /// 数据卡「总毫升数 / 总克数」：按饮水 / 进食口径取量词。
  String totalVolumeCaption({required bool water}) {
    if (_english) return water ? 'Total ml' : 'Total g';
    return water ? '总毫升数' : '总克数';
  }

  String get validCountCaption => _english ? 'Valid count' : '有效次数';

  String get averagePerTimeCaption => _english ? 'Average' : '平均每次';

  String get latestOnceCaption => _english ? 'Latest' : '最近一次';

  String timesCount(int count) => timesCountText('$count');

  /// 「N 次」的通用写法：计数缺失时上游会传占位符（`—`），一样要带上量词。
  String timesCountText(String value) => _english ? '$value times' : '$value 次';

  String deviceEventLabel(String device) =>
      _english ? '$device · Device event' : '$device · 设备事件';

  String get validTagLabel => _english ? 'Valid' : '有效';

  String get sevenDaysAgoLabel => _english ? '7 days ago' : '7 天前';

  /// 每日详情的数据名（与 `home_detail_controller_notifier.dart` 的 [waterLabel] /
  /// [foodLabel] 同一组词）。
  String get waterLabel => _english ? 'Water' : '饮水';

  String get foodLabel => _english ? 'Food' : '进食';

  String get fenceLoadFailedRouteShown => _english
      ? 'Could not load fences — showing the route instead'
      : '电子围栏加载失败，已展示路线';

  String dailyDetailTitle({required bool water}) => _english
      ? '${water ? 'Water' : 'Food'} details'
      : '${water ? '饮水' : '进食'}详情';

  String recent7DayTrendTitle({required bool water}) => _english
      ? 'Last 7 days · ${water ? 'water' : 'food'} trend'
      : '近 7 日${water ? '饮水' : '进食'}趋势';

  String get todayDeviceEventsTitle =>
      _english ? "Today's device events" : '今天的设备事件';

  String get yesterdayDeviceEventsTitle =>
      _english ? "Yesterday's device events" : '昨天的设备事件';

  String get last7DaysLabel => _english ? 'Last 7 days' : '近 7 天';

  // ---------------------------------------------------------------------------
  // 首页功能宫格（`widgets/home_feature_grid.dart`）
  // ---------------------------------------------------------------------------

  String get askSendSemantic => _english ? 'Send question' : '发送问题';

  String get smartCollarTitle => _english ? 'Furball smart collar' : '毛球智能项圈';

  // ---------------------------------------------------------------------------
  // 首页指标卡 / 卡片（`pages/home_page.dart`、`widgets/home_dashboard.dart`）
  // ---------------------------------------------------------------------------

  String get petProfileLoadingLabel =>
      _english ? 'Loading pet profile' : '宠物资料加载中';

  String get petGenericName => _english ? 'Your pet' : '宠物';

  String switchedToHouseToast(String petName) =>
      _english ? "Switched to $petName's Furball House" : '已切换到$petName的毛球小屋';

  String petProfileCreatedToast(String petName) =>
      _english ? 'Created a profile for $petName' : '已创建$petName的宠物档案';

  String get loadingLabel => _english ? 'Loading' : '加载中';

  String get tapToRetryLabel => _english ? 'Tap to retry' : '点一下重试';

  String get stayTunedLabel => _english ? 'Stay tuned' : '敬请期待';

  // ——— 宠物卡下方那排快捷入口（用户口径 2026-10-16：「在毛球小屋的宠物卡片下面
  //     加一排这个按钮」，现为五个入口，见 `widgets/home_quick_entries.dart`）———

  /// 宠物翻译入口（2026-11-27）：放在新手指南左侧的第五枚快捷入口。
  String get quickEntryTranslator => _english ? 'Pet talk' : '宠物翻译';

  String get quickEntryGuide => _english ? 'Getting started' : '新手指南';

  /// 首页快捷入口名（用户口径 2026-10-21：「我的今日吃什么需要改为 7 日营养套餐推荐」；
  /// 2026-10-22：「7日营养餐的入口名称和里面的页面的顶部标题都改为营养搭配」；
  /// 2026-10-23 再改：「营养搭配的入口名称改为：能不能吃，里面的顶部标题也是能不能吃」）。
  /// 4 等分格子只有 12dp 单行，4 个字在窄屏也不挤；二级页顶栏同名，
  /// 页内区块用「为您推荐」（`PetFoodMessageCatalog.mealPlansTitle`）。
  String get quickEntryCanEat => _english ? 'Can they eat' : '能不能吃';

  String get quickEntryPolicy => _english ? 'Pet policies' : '养宠政策';

  String get quickEntryBreedWiki => _english ? 'Breed wiki' : '品种百科';

  String get careDataLoadingToast => _english
      ? 'Care data is still loading. Try again later'
      : '照护数据正在加载，请稍后再试';

  /// 指标卡的「N 次 · HH:mm」（首页与自己成长卡共用同一口径）。
  String timesWithClock(int count, String clock) =>
      _english ? '$count times · $clock' : '$count 次 · $clock';

  String get loadingDataLabel => _english ? 'Loading data' : '数据加载中';

  String get connectToViewLabel => _english ? 'Connect to view' : '接入后查看';

  String get waitingDeviceDataLabel =>
      _english ? 'Waiting for device data' : '等待设备数据';

  String get syncedLabel => _english ? 'Synced' : '已同步';

  String get notConnectedLabel => _english ? 'Not connected' : '未接入';

  String get waterDeviceLabel => _english ? 'Water device' : '饮水设备';

  String get foodDeviceLabel => _english ? 'Food device' : '进食设备';

  /// 预览 / 兜底用的演示设备名（真机上设备名来自用户自己绑定，属数据不译）。
  String get demoWaterDeviceName => _english ? 'Living room fountain' : '客厅饮水机';

  String get demoFoodDeviceName => _english ? 'Kitchen feeder' : '厨房喂食器';

  String get happyTimeTitle => _english ? 'Happy Time' : '快乐时光';

  String get fingertipMomentsTitle => _english ? 'Fingertip Moments' : '指尖时光';

  String get fingertipMomentsSubtitle =>
      _english ? 'Log meals, deworming and vaccines here' : '喂食、驱虫、疫苗，记在这里';

  String get fingertipMomentsSemantic =>
      _english ? 'Open Fingertip Moments care calendar' : '打开指尖时光照护日历';

  /// 指尖时光入口卡的一行状态：先说今天，再说下一件；没有就如实说没有。
  String fingertipRecordsToday(int count) => _english
      ? '$count care ${count == 1 ? 'record' : 'records'} logged today'
      : '今天记了 $count 条照护记录';

  String fingertipPlansToday(int count) => _english
      ? '$count care ${count == 1 ? 'plan' : 'plans'} today'
      : '今天有 $count 件照护安排';

  String fingertipNext(String date) => _english ? 'Next: $date' : '下次：$date';

  String get fingertipEmpty => _english ? 'No records yet today' : '今天还没有记录';

  String get happyTimeOpenTodaySemantic => _english
      ? 'Open Happy Time — your private pet memories'
      : '打开快乐时光，查看私人的宠物回忆';

  String openDetailSemantic(String title) =>
      _english ? 'Open $title details' : '打开$title详情';

  String recommendedDeviceSemantic({required bool water}) => _english
      ? (water
            ? 'Recommended smart water fountain'
            : 'Recommended smart feeder')
      : (water ? '推荐智能饮水机' : '推荐智能喂食器');

  String get frozenBadgeLabel => _english ? 'Frozen' : '冻结';

  String get deviceTypeFeederLabel => _english ? 'Feeder' : '喂食器';

  String get deviceTypeLitterBoxLabel => _english ? 'Litter box' : '猫砂盆';

  String get deviceTypeCollarLabel => _english ? 'Collar' : '项圈';

  String get deviceTypeWaterFountainLabel =>
      _english ? 'Water fountain' : '饮水机';

  String get deviceTypeCameraLabel => _english ? 'Camera' : '摄像机';

  String viewDeviceSemantic(String deviceName) =>
      _english ? 'View $deviceName' : '查看$deviceName';

  String buyDeviceSemantic(String deviceName) => _english
      ? '$deviceName is not added yet — learn more and buy'
      : '$deviceName未添加，了解并购买';

  String get sharePetLabel => _english ? 'Share pet' : '分享宠物';
}
