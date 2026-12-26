import '../config/app_config.dart';
import '../home/home_models.dart';
import 'orders_models.dart';
import 'pet_daily_plan.dart';
import 'orders_repository.dart';
import 'task_reward_economy.dart';

final class OrdersMessageCatalog {
  const OrdersMessageCatalog(this.language);

  const OrdersMessageCatalog.chinese() : language = AppLanguage.chinese;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  /// iOS App Store 内购入口的统一展示文案：中文「App Store 支付」/ 英文 `Subscribe`。
  ///
  /// 用词依据（2026-10-12 查证）：
  /// * 这条链路是 **App Store 内购（In-App Purchase / StoreKit）**，不是 Apple Pay（钱包刷卡）
  ///   ——Apple 开发者中文站把 In-App Purchase 译作「App 内购买项目」
  ///   （<https://developer.apple.com/cn/in-app-purchase/>）；
  /// * 「苹果支付」并非 Apple 官方中文名：Apple Pay 在中国大陆的官方物料一直直接写
  ///   “Apple Pay”（苹果多年未给它官方中文名）；
  /// * 本工程既有中文口径就是「App Store 支付」（如 [tierAppStoreUnsupportedToast] 那句
  ///   「该档位暂不支持 App Store 支付」）。
  ///
  /// 各 feature 的文案目录（`ProfileMessageCatalog.applePayLabel` /
  /// `DeviceMessageCatalog.applePayLabel`）取同值，供不持有本目录的组件使用。
  String get appleSubscriptionLabel => _english ? 'Subscribe' : 'App Store 支付';

  /// 「每日必做」清单标题（哈士奇口径的历史文案，与分签同一套名字）。
  String get huskyPlanTitle =>
      _english ? 'Daily must-dos with your Husky' : '哈士奇的每日必做';

  /// 「每日必做」清单底那行注释：说清「手动记录落到哪」与「设备替你记」两件事。
  ///
  /// 用户口径（2026-10-15 续十三起，见 `dailyProgressWithDevice`）：项圈自动记的那一截
  /// **已经计入任务进度并参与奖励结算**，所以原来那句「设备记录暂不参与毛球奖励结算」
  /// 与卡上的「项圈已自动记录 7/20 分钟」自相矛盾；这一版后半句换成推送方案里那条口径
  /// （「绑了项圈之后，出门运动由项圈自动计入任务进度，不需要你手动补记」）。
  String get dailyLocalNote => _english
      ? 'Manual records are saved to this pet and synced with your account. With a collar bound, outdoor activity counts into the task automatically — no manual entry needed.'
      : '手动记录按当前宠物记到账号上（离线时先存本机，联网自动同步）；'
            '绑了项圈之后，出门运动由项圈自动计入任务进度，不需要你手动补记。';
  String get dailyOfflineNote => _english
      ? 'You are offline. The list follows this device for now and syncs automatically once you are back online.'
      : '当前网络不可用，先按本机规则显示；联网后会自动同步。';
  String get dailyWalkDuration =>
      _english ? 'How long did you walk today?' : '今天遛了多久';
  String get dailyWalkAmount => _english ? 'Walk duration' : '遛狗时长';
  String get dailyWalkAmountHint => _english ? 'Enter duration' : '请输入时长';
  String dailyRecordTitle(PetDailyActivity activity) => switch (activity) {
    PetDailyActivity.walk => dailyWalkDuration,
    PetDailyActivity.sniff =>
      _english ? 'How long did you search today?' : '今天闻闻找找多久',
    PetDailyActivity.play =>
      _english ? 'How long did you play today?' : '今天玩了多久',
    PetDailyActivity.meals => _english ? 'How many meals today?' : '今天吃了几餐',
    PetDailyActivity.water =>
      _english ? 'Did you refresh the water today?' : '今天换水了吗',
    PetDailyActivity.toilet => _english ? 'How is its stool today?' : '今天便便怎么样',
  };
  String dailyAmountLabel(PetDailyActivity activity) => switch (activity) {
    PetDailyActivity.walk => dailyWalkAmount,
    PetDailyActivity.sniff => _english ? 'Sniffing duration' : '嗅闻时长',
    PetDailyActivity.play => _english ? 'Play duration' : '玩耍时长',
    PetDailyActivity.meals => _english ? 'Meals this time' : '本次餐数',
    PetDailyActivity.water => _english ? 'Refills this time' : '本次换水次数',
    PetDailyActivity.toilet => _english ? 'Stools this time' : '本次排便次数',
  };

  /// 输入框占位文案：[unit] 用服务端下发的单位（解析处已兜底），
  /// 分钟类与计数类的提示不同。
  String dailyAmountHint(PetDailyPlanUnit unit) =>
      unit == PetDailyPlanUnit.minute
      ? dailyWalkAmountHint
      : (_english ? 'Enter count' : '请输入数量');
  String get dailyManualEntry => _english ? 'Manual' : '手动录入';
  String get dailyAutomaticEntry => _english ? 'Automatic' : '自动录入';
  String get dailyWalkLocalNote => _english
      ? 'Walk records are saved to this pet and synced with your account; offline records sync later.'
      : '遛狗记录按当前宠物记到账号上，离线时先存本机、联网后自动同步。';
  String get dailyAutomaticMissingTitle =>
      _english ? 'No compatible device found' : '未检测到对应设备';
  String dailyAutomaticMissingBody(String deviceName) => _english
      ? 'Automatic recording for this item requires $deviceName. Buy one or bind a device you already own.'
      : '这项自动记录需要$deviceName。可以先选购，已有设备也可以直接绑定。';
  String dailyAutomaticReadyTitle(String deviceName) =>
      _english ? '$deviceName connected' : '已检测到$deviceName';
  String dailyAutomaticReadyBody(String deviceName) => _english
      ? '$deviceName is linked to this pet and its data is available. Counting device events into this list will open in a later version.'
      : '$deviceName已关联当前宠物，设备数据可用；把设备事件自动计入这份清单将在后续版本开放。';
  String dailyBuyDevice(String deviceName) =>
      _english ? 'Shop $deviceName' : '选购$deviceName';
  String get dailyBindDevice => _english ? 'Bind a device I own' : '已有设备，去绑定';
  String dailyDeviceName(HomeDeviceType type) => switch (type) {
    HomeDeviceType.feeder => _english ? 'smart feeder' : '智能喂食器',
    HomeDeviceType.litterBox => _english ? 'smart litter box' : '智能猫砂盆',
    HomeDeviceType.collar => _english ? 'smart collar' : '智能项圈',
    HomeDeviceType.waterFountain => _english ? 'smart water fountain' : '智能饮水机',
    HomeDeviceType.camera => _english ? 'pet camera' : '看护摄像机',
    HomeDeviceType.unknown => _english ? 'compatible device' : '对应设备',
  };
  String get dailySave => _english ? 'Save record' : '保存记录';
  String get dailyInvalid =>
      _english ? 'Enter a whole number in the allowed range.' : '请填写范围内的正整数';
  String get dailySaveError => _english
      ? 'Could not save. Your progress is unchanged. Try again.'
      : '保存失败，进度未改变，请重试';
  String get dailySavedOffline => _english
      ? 'Saved on this device; it syncs to your account once you are back online.'
      : '已先存在本机，联网后会自动同步到账号。';
  String get dailySaveRejected => _english
      ? 'The server did not accept this record. Check the number and try again.'
      : '服务端没有接受这次记录，请核对数值后重试。';
  String get dailySaveDenied => _english
      ? 'This pet is not available on your account, so the record was not saved.'
      : '这只宠物不在当前账号下，记录没有保存。';
  String get dailySavePetMissing => _english
      ? 'The server no longer has this pet. Go back and try again.'
      : '服务端已找不到这只宠物，请返回后重试。';
  String get dailySaveConflict => _english
      ? 'This record conflicts with one already saved. Submit it again.'
      : '这次记录与已保存的记录冲突，请重新提交。';
  String get dailyLoadError =>
      _english ? 'Could not read your records.' : '暂时无法读取陪伴记录';
  String get dailyDeviceCare => _english
      ? 'Device output does not confirm eating or drinking. Record what you observed.'
      : '设备出粮不代表吃完，运行不代表喝水，请按实际观察记录。';
  String get dailyRecorded => _english ? 'Recorded today' : '今天已记录';
  String dailyPlanTitle(PetDailyActivity activity) => switch (activity) {
    PetDailyActivity.walk => _english ? 'Walk your pet' : '陪它遛弯',
    PetDailyActivity.sniff => _english ? 'Play a sniffing game' : '陪它闻闻找找',
    PetDailyActivity.play => _english ? 'Play with your pet' : '陪它玩耍',
    PetDailyActivity.meals => _english ? 'Feed your pet' : '给它吃饭',
    PetDailyActivity.water => _english ? 'Refresh the water' : '给它换水',
    PetDailyActivity.toilet => _english ? 'Check its stool' : '看看它的便便',
  };

  /// 任务中心页头副标题：`哈士奇 · 今天也要一起长大`。
  ///
  /// 品种为空时退回物种称呼（狗狗 / 猫咪）；不在这里猜品种。
  String taskCenterSubtitle(String breed, {required bool isCat}) {
    final trimmed = breed.trim();
    final subject = trimmed.isNotEmpty
        ? trimmed
        : (isCat ? (_english ? 'Cat' : '猫咪') : (_english ? 'Dog' : '狗狗'));
    return _english
        ? '$subject · Growing up together today'
        : '$subject · 今天也要一起长大';
  }

  // ---------------------------------------------------------------- 每日必做（复刻总纲）
  //
  // 2026-10-22 按 `deliverables/App-复刻总纲` 的每日必做原型新增：汇总卡、紧凑任务卡、
  // 手动补记弹层与消息详情。可见文案逐字对齐 HTML；旧的一批方法保留给记录页 / 规则弹层 /
  // 其它调用点，不做删除（§52：只改任务范围内文件，不顺手重构无关文案）。

  /// 进行中的事实行：`今天 35/90 分钟 · 还在记` / `今天 0/10 分钟`。
  String dailyMustDoProgressLine(
    int total,
    int target,
    String unit, {
    required bool recording,
  }) {
    final base = _english
        ? '$total/$target $unit today'
        : '今天 $total/$target $unit';
    if (!recording) return base;
    return _english ? '$base · still recording' : '$base · 还在记';
  }

  // ------------------------------------------------------- 每日必做 · 快速记录弹层
  //
  // 2026-10-22 用户口径「点击手动记录的流程和 html 的不一样」：列表卡上的
  // 「手动记录」不再跳整页表单，改为就地弹底部快速记录层（原型
  // `deliverables/每日必做手动记录-流程方案/每日必做-手动与设备记录-原型.html`）。
  // 下面这一组只服务那个弹层；整页记录页（看历史 / 说明）继续用上面那批旧文案。

  /// 记录弹层的主按钮：`记录`。
  ///
  /// 用户口径 2026-10-28：「记录就行了，不用记下xxx」——按钮只写动作，不再把
  /// 这次记的数量 / 单位拼进按钮（数量在步进器和底部进度行里已经看得见）。
  String get dailySheetSubmit => _english ? 'Log' : '记录';

  /// 步进器右钮的读屏语义：`增加`。
  String get dailySheetIncrease => _english ? 'Increase' : '增加';

  /// 步进器左钮的读屏语义：`减少`。
  String get dailySheetDecrease => _english ? 'Decrease' : '减少';

  /// 自定义值还没填时的主按钮。
  String get dailyMustDoQuickRecordEmptyCta =>
      _english ? 'Enter an amount' : '输入数量';

  /// 项圈已经记过一截时的提示：`项圈自动记录 35 分钟，手动补记会累加`。
  String dailyMustDoQuickRecordDeviceHint(int device, String unit) => _english
      ? 'Collar logged $device $unit; manual records add up'
      : '项圈自动记录 $device $unit，手动补记会累加';

  // ------------------------------------------- 每日必做 · 记录与全勤（2026-10-25）
  //
  // 用户口径 2026-10-25：按 `产出文件/每日必做-记录与全勤-演示.html` 改「每日必做」分签。
  // 这一组的可见文案逐字对齐 HTML（今日进度卡 / 清单头脚 / 记录仪式弹窗 / 全勤卡），
  // 六句金句也在这里登记，页面不散写（§51）。

  /// 记录仪式弹窗用的短名（HTML `short`）：`遛弯 / 闻闻找找 / 玩耍 / 吃饭 / 换水 / 便便`。
  ///
  /// 仪式卡里塞不下整句标题（`陪它遛弯 30 分钟` 会换行），原型也是用短名拼的；
  /// 清单卡与推送仍然用 [dailyPlanTitle] 的全名。
  String dailyPlanShortTitle(PetDailyActivity activity) => switch (activity) {
    PetDailyActivity.walk => _english ? 'Walk' : '遛弯',
    PetDailyActivity.sniff => _english ? 'Sniffing' : '闻闻找找',
    PetDailyActivity.play => _english ? 'Play' : '玩耍',
    PetDailyActivity.meals => _english ? 'Meals' : '吃饭',
    PetDailyActivity.water => _english ? 'Water' : '换水',
    PetDailyActivity.toilet => _english ? 'Stool' : '便便',
  };

  /// 主标题里数字前后的两截（页面要把中间的数字单独放大一档，所以拆开给）。
  String get dailyHeroRemainingLead => _english ? '' : '今天还差 ';
  String get dailyHeroRemainingTail =>
      _english ? ' small things left today' : ' 件小事';

  /// 今日进度卡主标题整句（读屏用，含数字）。
  String dailyHeroRemainingSemantic(int remaining, int total) => _english
      ? '$remaining of $total left today'
      : '今天还差 $remaining 件，共 $total 件';

  /// 今日进度卡副行：`下一件：陪它遛弯`。
  String dailyHeroNext(String title) =>
      _english ? 'Next: $title' : '下一件：$title';

  /// 清单标题：`今天的小事`。
  String get dailyListTitle => _english ? 'Today’s small things' : '今天的小事';

  /// 清单底（全部完成）：`今天全部记好啦 · 明天见`。
  String get dailyListFootAll =>
      _english ? 'All logged today · see you tomorrow' : '今天全部记好啦 · 明天见';

  /// 任务卡标题右侧的目标胶囊：`90 分钟` / `2 餐`（原型 `.target`，逐字对齐 HTML）。
  String dailyCardTarget(int target, String unit) => '$target $unit';

  /// 任务卡行尾固定动作：`记录`（不再随进度变成「再记」）。
  String get dailyCardRecordAction => _english ? 'Record' : '记录';

  /// 已完成卡的副行：`已记好 · 今天 90/90 分钟`。
  String dailyCardDoneLine(int progress, int target, String unit) => _english
      ? 'Logged · $progress/$target $unit today'
      : '已记好 · 今天 $progress/$target $unit';

  // ---------------------------------------------- 每日必做 · 任务详情页（2026-10-27）
  //
  // 用户口径 2026-10-27：「每日必做的每个任务需要增加一个详情页……点击记录是直接
  // 拉起记录弹窗，点击内容就跳转至二级页面」。详情页只回答「这一项怎么回事」：
  // 大图 + 玩法说明 + 今日进度 + **今天的每一笔记录**，底部仍是一颗直达记录弹窗的
  // 按钮。列表页那一屏的文案（卡片 / 清单 / 记录仪式）不受影响。

  /// 详情页「今天的记录」标题。
  String get dailyDetailRecordsTitle => _english ? 'Today’s records' : '今天的记录';

  /// 「今天的记录」条数胶囊：`3 笔`。
  String dailyDetailRecordsCount(int count) =>
      _english ? '$count log${count == 1 ? '' : 's'}' : '$count 笔';

  /// 今日还没有记录时的标题。
  String get dailyDetailEmptyRecords =>
      _english ? 'Nothing logged yet' : '今天还没记过';

  /// 进度全部来自项圈、今天还没有手动记录时的标题。
  String get dailyDetailDeviceOnly =>
      _english ? 'Today’s progress comes from the collar' : '今天的进度来自项圈自动记录';

  /// 记录明细的来源：自己记录（[dailyHistory] 的前半句）。
  String get dailyEntryManualLabel => _english ? 'Manual' : '自己记录';

  /// 记录明细的来源：项圈自动记录（[dailyHistoryDevice] 的前半句）。
  String get dailyEntryDeviceLabel => _english ? 'Collar' : '项圈自动记录';

  /// 记录明细的来源：服务端下发了未识别的来源码（不猜具体来源，也不写成手动）。
  String get dailyEntryUnknownLabel => _english ? 'Recorded' : '自动记录';

  /// 记录仪式弹窗标题第一行：`遛弯 30 分钟`。
  String dailyCeremonyValue(String shortTitle, int amount, String unit) =>
      '$shortTitle $amount $unit';

  /// 记录仪式弹窗标题第二行：`记好啦`。
  String get dailyCeremonyTitleTail => _english ? 'Logged' : '记好啦';

  /// 全勤那一档的仪式标题：`六件小事`。
  String dailyCeremonyAllTitle(int total) => _english
      ? '${dailyChineseNumber(total)} small things'
      : '${dailyChineseNumber(total)} 件小事';

  /// 全勤那一档的仪式标题第二行：`全部完成`。
  String get dailyCeremonyAllTail => _english ? 'all done' : '全部完成';

  /// 仪式弹窗里单项进度：`30 / 90 分钟`。
  String dailyCeremonyItemValue(int progress, int target, String unit) =>
      '$progress / $target $unit';

  /// 仪式弹窗里的全勤点列读屏语义：`今天已记好 4 项，共 6 项`。
  String dailyCeremonyDotsSemantic(int done, int total) =>
      _english ? '$done of $total logged today' : '今天已记好 $done 项，共 $total 项';

  /// 仪式弹窗主按钮：`确认`。
  String get dailyCeremonyConfirm => _english ? 'Done' : '确认';

  /// 记录后金句（按清单项）。
  String dailyCeremonyQuote(PetDailyActivity activity) => switch (activity) {
    PetDailyActivity.walk =>
      _english
          ? 'Every step you take together, it remembers.'
          : '你陪它走的每一步，它都记得。',
    PetDailyActivity.sniff =>
      _english
          ? 'Letting it sniff is the cheapest joy there is.'
          : '让它闻个够，是最便宜的快乐。',
    PetDailyActivity.play =>
      _english ? 'A tired dog sleeps best.' : '玩累的它，睡得最香。',
    PetDailyActivity.meals =>
      _english
          ? 'Eating well is how it stays with you longer.'
          : '好好吃饭，才能陪你更久。',
    PetDailyActivity.water =>
      _english ? 'The water is clean, and so is your care.' : '水是干净的，你也是用心的。',
    PetDailyActivity.toilet =>
      _english
          ? 'One more look from you, one less risk for it.'
          : '你多看一眼，它就少一分风险。',
  };

  /// 全部完成那一档的金句：`明天 0 点，我们再一起长大。`
  String get dailyCeremonyAllQuote => _english
      ? 'Tomorrow at midnight, we grow up together again.'
      : '明天 0 点，我们再一起长大。';

  /// 全勤卡上的缎带：`今日全勤`。
  String get dailyDoneRibbon => _english ? 'All done' : '今日全勤';

  /// 全勤卡日期眉标：`2026.10.23 · FRI`。
  String dailyDoneDate(DateTime day) {
    final weekday = const <String>[
      'MON',
      'TUE',
      'WED',
      'THU',
      'FRI',
      'SAT',
      'SUN',
    ][day.weekday - 1];
    final month = day.month.toString().padLeft(2, '0');
    final date = day.day.toString().padLeft(2, '0');
    return '${day.year}.$month.$date · $weekday';
  }

  /// 「六件小事」里的中文数字：原型用 `CN[6] = 六` 拼句子，这里只到十。
  String dailyChineseNumber(int value) {
    const digits = <String>[
      '零',
      '一',
      '两',
      '三',
      '四',
      '五',
      '六',
      '七',
      '八',
      '九',
      '十',
    ];
    if (value < 0 || value >= digits.length) return '$value';
    return digits[value];
  }

  /// 全勤卡标题：`六件小事，全部完成`。
  String dailyDoneTitle(int total) => _english
      ? '${dailyChineseNumber(total)} small things, all done'
      : '${dailyChineseNumber(total)}件小事，全部完成';

  /// 全勤卡副文案：`今天，你把它照顾得很好。`
  String get dailyDoneSub =>
      _english ? 'You took good care of it today.' : '今天，你把它照顾得很好。';

  /// 消息详情页标题。
  String get dailyMessageTitle => _english ? 'Message' : '消息详情';

  /// 消息发送者。
  String get dailyMessageSender => _english ? 'Meiqiu Pet' : '煤球宠物';

  /// 发送者副行：`19:42 · 每日必做`。
  String dailyMessageMeta(String time) =>
      _english ? '$time · Daily must-dos' : '$time · 每日必做';

  /// 消息标签：进度提醒 / 奖励待领取 / 全部完成。
  String get dailyMessageTagProgress => _english ? 'Progress' : '进度提醒';
  String get dailyMessageTagClaimable => _english ? 'Reward ready' : '奖励待领取';
  String get dailyMessageTagAllDone => _english ? 'All done' : '全部完成';

  /// 遛弯进度推送：`布丁今天运动了 35 分钟`。
  String dailyWalkPushTitle(String petName, int total) => _english
      ? '$petName has exercised $total min today'
      : '$petName今天运动了 $total 分钟';

  /// 遛弯达标：`布丁的遛弯完成啦`（清单未到时的兜底标题）。
  String dailyWalkClaimableTitle(String petName) =>
      _english ? '$petName’s walk is done' : '$petName的遛弯完成啦';

  /// 遛弯 0 进度：`布丁今天还没记遛弯`。
  String dailyWalkEmptyPushTitle(String petName) =>
      _english ? '$petName has no walk logged yet' : '$petName今天还没记遛弯';

  /// 遛弯进度正文：`还差 55 分钟就完成今天的遛弯啦`。
  String dailyWalkPushBody(int remaining) => _english
      ? '$remaining min to finish today’s walk'
      : '还差 $remaining 分钟就完成今天的遛弯啦';

  /// 遛弯 0 进度正文。
  String get dailyWalkEmptyPushBody => _english
      ? 'Log it when you are back — takes 30 seconds'
      : '做完回来顺手记一下，30 秒就够';

  /// 达标正文：`遛弯完成啦，点击领取 +1 毛球`。
  String dailyClaimPushBody(int coins) => _english
      ? 'Walk done — tap to claim +$coins Furball'
      : '遛弯完成啦，点击领取 +$coins 毛球';

  /// 非遛弯事项的达标正文：`陪它闻闻找找完成啦，点击领取 +1 毛球`。
  String dailyTaskClaimPushBody(String taskTitle, int coins) => _english
      ? '$taskTitle done — tap to claim +$coins Furball'
      : '$taskTitle完成啦，点击领取 +$coins 毛球';

  /// 非遛弯事项的进度正文：`今天还差 5 分钟，记上就完成啦`。
  String dailyGenericPushBody(int remaining, String unit) =>
      _english ? '$remaining $unit left today' : '今天还差 $remaining $unit，记上就完成啦';

  /// 晚间兜底：`布丁今天还差 55 分钟遛弯`。
  String dailyEveningTitle(String petName, int remaining) => _english
      ? '$petName still needs $remaining min of walk'
      : '$petName今天还差 $remaining 分钟遛弯';

  /// 晚间兜底正文 / 手动进度版。
  String get dailyEveningBody => _english
      ? 'Now is a good time — two laps downstairs is enough'
      : '现在出门正合适，楼下两圈就够';
  String dailyEveningBodyManual(int remaining) =>
      _english ? 'Log $remaining min to finish today’s walk' : '记上就完成今天的遛弯啦';

  /// 沉默挽回：`布丁 3 天没有遛弯记录了`。
  String dailyStreakTitle(String petName, int days) => _english
      ? '$petName has no walk logged for $days days'
      : '$petName $days 天没有遛弯记录了';
  String get dailyStreakBody =>
      _english ? 'Start with 15 minutes today and log it' : '今天先走 15 分钟，记上就有进度';

  /// 设备低电 / 离线。
  String dailyBatteryTitle(String petName, int level) =>
      _english ? '$petName’s collar is at $level%' : '$petName的项圈电量只剩 $level%';
  String get dailyBatteryBody => _english
      ? 'Charge it tonight or tomorrow’s walk will not be logged'
      : '今晚记得充电，否则明天出门记不上运动';
  String dailyOfflineTitle(String petName, int hours) => _english
      ? '$petName’s collar has been offline for $hours hours'
      : '$petName的项圈 $hours 小时没联系上了';
  String get dailyOfflineBody => _english
      ? 'It may be off, out of battery or out of range'
      : '可能没戴、没电或不在信号范围';
  String get dailyDeviceTag => _english ? 'Device' : '设备提醒';
  String get dailyDeviceCta => _english ? 'View device' : '查看设备状态';

  /// 全部完成标题 / 正文。
  String dailyAllDonePushTitle(int total) =>
      _english ? 'All $total done today 🎉' : '今天 $total 项全部完成 🎉';
  String dailyAllDonePushBody(int bonus) => _english
      ? 'Bonus +$bonus Furballs; keep it up tomorrow'
      : '额外奖励 +$bonus 毛球，明天继续照顾它';

  /// 消息里的任务摘要：`今天 35/90 分钟 · 项圈 35 + 手动 0`。
  String dailyMessageTaskLine(
    int total,
    int target,
    String unit, {
    required int device,
    required int manual,
  }) => _english
      ? '$total/$target $unit today · collar $device + manual $manual'
      : '今天 $total/$target $unit · 项圈 $device + 手动 $manual';

  /// 消息主按钮：去完成 / 去领取。
  String dailyMessageCta({required bool claimable}) => claimable
      ? (_english ? 'Claim reward' : '去领取')
      : (_english ? 'Go finish' : '去完成');

  /// 消息提示：`进入每日必做，看完整 6 项`。
  String dailyMessageHint(int total) => _english
      ? 'Open daily must-dos to see all $total items'
      : '进入每日必做，看完整 $total 项';

  /// 消息脚注两行。
  String get dailyMessageFootTriggered => _english
      ? 'This message was triggered by collar progress; it is not a broadcast.'
      : '这条消息由项圈进度触发；不是群发。';
  String get dailyMessageFootRouting => _english
      ? 'Every push lands here first, then the next step opens the detail page.'
      : '所有推送都先到这里，再点下一步去具体页面。';

  /// 非遛弯事项的通用标题（消息页只做兜底，主力场景仍是遛弯）。
  String dailyGenericPushTitle(
    String petName,
    String taskTitle,
    int total,
    String unit,
  ) => _english
      ? '$petName · $taskTitle · $total $unit'
      : '$petName · $taskTitle · $total $unit';

  /// 事项说明。
  ///
  /// [activityStyle] / [toyStyle] 是服务端下发的风格码（契约 8.32）；为 null 表示
  /// 本机兜底清单（或调用方没传），此时按本机品种档案渲染，文案口径与升级前一致。
  /// **服务端不下发中文**：句子一律在这里按 activity + 风格码 + 目标值现场拼。
  String dailyPlanDescription(
    PetDailyActivity activity, {
    HomePet? pet,
    HomePetSpecies species = HomePetSpecies.dog,
    DateTime? now,
    int? target,
    PetDailyBreedActivityStyle? activityStyle,
    PetDailyToyStyle? toyStyle,
  }) {
    final resolvedSpecies = pet?.species ?? species;
    if (resolvedSpecies == HomePetSpecies.cat) {
      switch (activity) {
        case PetDailyActivity.sniff:
          return _english
              ? 'Hide a toy for indoor exploration at its own pace.'
              : '在室内藏好玩具，让它按自己的节奏闻闻找找。';
        case PetDailyActivity.play:
          return _english
              ? 'Play with a wand toy in short sessions, with rest breaks.'
              : '用逗猫棒陪它追逐扑抓，分次玩耍，也留出休息。';
        case PetDailyActivity.toilet:
          return _english
              ? 'Clean the litter box and watch for changes in urine or stool.'
              : '清理猫砂盆，留意尿团和便便，有异常及时关注。';
        default:
          break;
      }
    } else if (resolvedSpecies == HomePetSpecies.unknown &&
        activity == PetDailyActivity.play) {
      return _english
          ? 'Choose a familiar activity it enjoys and follow its pace.'
          : '选择它熟悉、喜欢的互动，按它的状态安排陪伴。';
    }
    if (pet != null && resolvedSpecies == HomePetSpecies.dog) {
      return _dogDailyPlanDescription(
        activity,
        pet: pet,
        now: now ?? DateTime.now(),
        target: target,
        activityStyle: activityStyle,
        toyStyle: toyStyle,
      );
    }
    return switch (activity) {
      PetDailyActivity.walk =>
        _english
            ? 'Sniff outdoors; split walks and avoid heat.'
            : '满足探索欲，可分次散步，避开炎热时段。',
      PetDailyActivity.sniff =>
        _english
            ? 'Hide a toy or a little food for a thinking game.'
            : '藏玩具或少量零食，让爱探索的它动动脑。',
      PetDailyActivity.play =>
        _english
            ? 'Try tug or finding toys, with rest breaks.'
            : '拔河、找玩具，释放精力，也记得休息。',
      PetDailyActivity.meals =>
        _english
            ? 'Adjust meal count to its existing feeding plan.'
            : '按已有喂养计划调整餐数，观察食欲。',
      PetDailyActivity.water =>
        _english
            ? 'Refresh water; never restrict access to drinking water.'
            : '清洗水碗、补充新鲜水，随时可喝。',
      PetDailyActivity.toilet =>
        _english
            ? 'Observe stool and note unusual changes.'
            : '留意排便状态，有异常及时关注。',
    };
  }

  String _dogDailyPlanDescription(
    PetDailyActivity activity, {
    required HomePet pet,
    required DateTime now,
    int? target,
    PetDailyBreedActivityStyle? activityStyle,
    PetDailyToyStyle? toyStyle,
  }) {
    // 服务端没下发风格码（本机兜底清单、或还没接服务端的旧调用）时，
    // 仍按本机品种档案渲染，保证离线与预览的文案与升级前一致。
    final profile = dailyBreedProfileFor(pet);
    final style = activityStyle ?? profile.activityStyle;
    final toy = toyStyle ?? profile.toyStyle;
    final subject = _dogDailyPlanSubject(pet);
    final resolvedTarget = target ?? dailyDefaultTarget(activity, pet, now);
    return switch (activity) {
      PetDailyActivity.walk => _dogWalkPlan(
        style,
        subject: subject,
        target: resolvedTarget,
      ),
      PetDailyActivity.sniff => _dogSniffPlan(
        style,
        subject: subject,
        target: resolvedTarget,
      ),
      PetDailyActivity.play => _dogPlayPlan(
        toy,
        subject: subject,
        target: resolvedTarget,
      ),
      PetDailyActivity.meals => _dogMealPlan(style, subject: subject),
      PetDailyActivity.water =>
        _english
            ? 'Refresh the water, keep it available, and watch how much it drinks.'
            : '清洗水碗、补充新鲜水，随时可喝，并留意饮水量变化。',
      PetDailyActivity.toilet =>
        _english
            ? 'Watch its stool and note unusual changes.'
            : '留意排便状态，有异常及时关注。',
    };
  }

  String _dogWalkPlan(
    PetDailyBreedActivityStyle style, {
    required String subject,
    required int target,
  }) {
    if (_english) {
      return switch (style) {
        PetDailyBreedActivityStyle.dwarf =>
          '$subject has a long back and short legs. Do two slow walks today, about $target minutes in all; avoid repeated jumps, stairs and hard landings.',
        PetDailyBreedActivityStyle.sled =>
          '$subject has high energy. Split brisk walks or easy jogs into 2-3 sessions, about $target minutes in all; keep the lead on and avoid hot hours.',
        PetDailyBreedActivityStyle.herding =>
          '$subject needs movement and thinking. Plan about $target minutes today, then add short fetch or cue games.',
        PetDailyBreedActivityStyle.retriever =>
          '$subject does best with steady walking and retrieving, about $target minutes today; split the play and avoid all-out sprinting.',
        PetDailyBreedActivityStyle.scentHound =>
          '$subject needs time to use its nose. Walk for about $target minutes and let it sniff at its own pace.',
        PetDailyBreedActivityStyle.brachycephalic =>
          'Because of $subject\'s shorter airway, do 2-3 slow walks totaling about $target minutes; stop at once if breathing becomes noisy or the weather is muggy.',
        PetDailyBreedActivityStyle.terrier =>
          '$subject gets busy quickly. Aim for about $target minutes with short brisk walks and searching games, not long repeated chasing.',
        PetDailyBreedActivityStyle.toyCompanion =>
          '$subject is small. Split short walks into 2-3 sessions, about $target minutes in all, and add sniffing or indoor play.',
        PetDailyBreedActivityStyle.sighthound =>
          '$subject needs calm walking and short sprints, about $target minutes today; sprint only in a fully enclosed, non-slip area.',
        PetDailyBreedActivityStyle.giantGuardian =>
          '$subject carries more weight on its joints. Take a slow walk of about $target minutes; avoid hard stops, jumps and long flights of stairs.',
        PetDailyBreedActivityStyle.independentSpitz =>
          'Let $subject set the pace and sniff today, about $target minutes; give it space instead of forcing greetings.',
        PetDailyBreedActivityStyle.generic =>
          'Take $subject out in short sessions, about $target minutes today, and rest whenever its breathing or mood changes.',
      };
    }
    return switch (style) {
      PetDailyBreedActivityStyle.dwarf =>
        '$subject腰长腿短，今天分 2 次慢走，共约 $target 分钟；少跑跳和上下楼梯，草地比硬地更合适。',
      PetDailyBreedActivityStyle.sled =>
        '$subject精力旺，今天分 2–3 次快走或慢跑，共约 $target 分钟；全程牵绳，炎热时段减少。',
      PetDailyBreedActivityStyle.herding =>
        '$subject需要运动和动脑，今天约 $target 分钟；先散步，再穿插飞盘或指令游戏。',
      PetDailyBreedActivityStyle.retriever =>
        '$subject适合寻回和中速散步，今天约 $target 分钟；分 2 次玩，别只做爆发冲刺。',
      PetDailyBreedActivityStyle.scentHound =>
        '$subject嗅觉需求强，今天约 $target 分钟散步；留出慢慢闻的时间，别一路催着走。',
      PetDailyBreedActivityStyle.brachycephalic =>
        '$subject鼻腔较短，今天分 2–3 次慢走，共约 $target 分钟；喘得急或天气闷热就立刻休息。',
      PetDailyBreedActivityStyle.terrier =>
        '$subject精力来得快，今天约 $target 分钟；短途快走加找玩具，别长时间重复追跑。',
      PetDailyBreedActivityStyle.toyCompanion =>
        '$subject体型小，今天分 2–3 次短走，共约 $target 分钟；用嗅闻和室内互动补足。',
      PetDailyBreedActivityStyle.sighthound =>
        '$subject适合安静慢走和短时冲刺，今天约 $target 分钟；冲刺只在封闭、防滑的安全场地。',
      PetDailyBreedActivityStyle.giantGuardian =>
        '$subject关节负担大，今天约 $target 分钟慢走；避免急停、跳跃和长距离爬楼。',
      PetDailyBreedActivityStyle.independentSpitz =>
        '$subject先按自己的节奏慢慢嗅闻，今天约 $target 分钟；散步时给它选择空间，不强拉社交。',
      PetDailyBreedActivityStyle.generic =>
        '$subject适合分次散步，今天共约 $target 分钟；每次按呼吸和状态休息。',
    };
  }

  String _dogSniffPlan(
    PetDailyBreedActivityStyle style, {
    required String subject,
    required int target,
  }) {
    if (_english) {
      final placement =
          style == PetDailyBreedActivityStyle.dwarf ||
              style == PetDailyBreedActivityStyle.brachycephalic
          ? 'Keep the game low to the ground. '
          : '';
      return '${placement}Give $subject about $target minutes of sniffing with hidden treats or a snuffle toy, then let the pace settle.';
    }
    final placement = style == PetDailyBreedActivityStyle.dwarf
        ? '把零食藏在低处，'
        : style == PetDailyBreedActivityStyle.brachycephalic
        ? '只在低处慢慢找，'
        : '';
    return '$placement用漏食玩具或藏食游戏让$subject闻 $target 分钟；找到后先慢下来，别连续加难度。';
  }

  String _dogPlayPlan(
    PetDailyToyStyle toyStyle, {
    required String subject,
    required int target,
  }) {
    final toys = _dogToyRecommendation(toyStyle);
    final rest = switch (toyStyle) {
      PetDailyToyStyle.fetchTug ||
      PetDailyToyStyle.fetchPuzzle ||
      PetDailyToyStyle.tugPuzzle ||
      PetDailyToyStyle.ropePuzzle ||
      PetDailyToyStyle.generic =>
        _english
            ? 'break the session into short rounds with rest between them.'
            : '分成几轮玩，中间一定休息。',
      PetDailyToyStyle.snufflePuzzle =>
        _english
            ? 'let the nose do most of the work before any tug game.'
            : '先让它用鼻子找，再短时玩拔河。',
      PetDailyToyStyle.softIndoor =>
        _english
            ? 'keep each round short and stop if breathing becomes noisy.'
            : '每轮短一点，喘粗气就停。',
      PetDailyToyStyle.safeThrow || PetDailyToyStyle.lure =>
        _english
            ? 'sprint or throw only on non-slip ground and cool down afterwards.'
            : '只在防滑地面短时冲刺，结束后慢走降温。',
      PetDailyToyStyle.gentleIndoor =>
        _english
            ? 'play gently on non-slip ground and avoid jumps or hard stops.'
            : '在防滑地面慢玩，避免跳跃和急停。',
    };
    if (_english) {
      return 'Try $toys with $subject for about $target minutes today; $rest';
    }
    return '推荐$subject玩$toys；今天约 $target 分钟，$rest';
  }

  String _dogMealPlan(
    PetDailyBreedActivityStyle style, {
    required String subject,
  }) {
    if (_english) {
      return switch (style) {
        PetDailyBreedActivityStyle.dwarf =>
          '$subject gains weight easily. Measure each meal and count treats in the daily total.',
        PetDailyBreedActivityStyle.brachycephalic =>
          'Let $subject eat slowly and rest after meals instead of running or jumping.',
        PetDailyBreedActivityStyle.toyCompanion =>
          'Measure food for $subject by weight and use smaller, regular meals.',
        PetDailyBreedActivityStyle.giantGuardian =>
          'Keep $subject on a measured feeding plan and protect its joints by avoiding extra weight.',
        _ =>
          'Follow $subject\'s existing feeding plan, adjust meal count as needed, and watch appetite.',
      };
    }
    return switch (style) {
      PetDailyBreedActivityStyle.dwarf => '$subject容易发胖，按定量分餐，零食也要算进当天总量。',
      PetDailyBreedActivityStyle.brachycephalic =>
        '$subject饭后先安静休息，少量慢吃，别立即跑跳。',
      PetDailyBreedActivityStyle.toyCompanion =>
        '$subject按体重定量，少量多餐更稳，别用零食替代正餐。',
      PetDailyBreedActivityStyle.giantGuardian => '$subject按定量喂养，控制体重能减轻关节负担。',
      _ => '按已有喂养计划调整$subject的餐数，观察食欲，不乱补零食。',
    };
  }

  /// 清单文案里对犬种的称呼：中文环境直接显示品种；英文环境只在拉丁名可读时显示，
  /// 否则退回 this dog，避免中英混排。
  String _dogDailyPlanSubject(HomePet pet) {
    final breed = pet.breed?.trim();
    if (breed == null || breed.isEmpty) return _english ? 'this dog' : '狗狗';
    if (!_english) return breed;
    return RegExp(r'^[A-Za-z][A-Za-z .\-]*$').hasMatch(breed)
        ? breed
        : 'this dog';
  }

  String _dogToyRecommendation(PetDailyToyStyle style) {
    if (_english) {
      return switch (style) {
        PetDailyToyStyle.fetchTug => 'a ball, frisbee and tug toy',
        PetDailyToyStyle.fetchPuzzle => 'a ball, frisbee and puzzle toy',
        PetDailyToyStyle.tugPuzzle => 'tug, rope and a treat ball',
        PetDailyToyStyle.snufflePuzzle =>
          'a treat ball, snuffle mat and food towel',
        PetDailyToyStyle.softIndoor =>
          'a soft ball, snuffle mat and indoor tug toy',
        PetDailyToyStyle.safeThrow => 'a soft ball, rope and safe throw toy',
        PetDailyToyStyle.lure => 'a soft ball, rope and controlled lure toy',
        PetDailyToyStyle.ropePuzzle => 'rope, tug and a treat ball',
        PetDailyToyStyle.gentleIndoor =>
          'a soft ball, rope and gentle indoor tug toy',
        PetDailyToyStyle.generic => 'a ball, frisbee and tug toy',
      };
    }
    return switch (style) {
      PetDailyToyStyle.fetchTug => '皮球、飞盘、拔河',
      PetDailyToyStyle.fetchPuzzle => '皮球、飞盘、益智玩具',
      PetDailyToyStyle.tugPuzzle => '拔河、咬绳、漏食球',
      PetDailyToyStyle.snufflePuzzle => '漏食球、嗅闻垫、藏食毛巾',
      PetDailyToyStyle.softIndoor => '软球、嗅闻垫、室内拔河',
      PetDailyToyStyle.safeThrow => '软球、绳结、安全抛接玩具',
      PetDailyToyStyle.lure => '软球、绳结、可控逗引玩具',
      PetDailyToyStyle.ropePuzzle => '绳结、拔河、漏食球',
      PetDailyToyStyle.gentleIndoor => '软球、绳结、慢速拔河',
      PetDailyToyStyle.generic => '皮球、飞盘、拔河',
    };
  }

  /// 数值单位文案：分钟 / 次由服务端下发的 [unit] 决定（解析处已兜底），
  /// [activity] 只用来把计数类里的「吃饭」写成「餐」、其余写成「次」。
  String dailyUnit(PetDailyActivity activity, PetDailyPlanUnit unit) =>
      unit == PetDailyPlanUnit.minute
      ? (_english ? 'min' : '分钟')
      : activity == PetDailyActivity.meals
      ? (_english ? 'meals' : '餐')
      : (_english ? 'times' : '次');
  String dailyProgress(int value, int target, String unit) {
    final remaining = (target - value).clamp(0, target);
    return _english
        ? '$value/$target $unit · ${remaining == 0 ? 'Goal reached' : '$remaining $unit left'}'
        : '已记录 $value/$target $unit · ${remaining == 0 ? '今天做到了' : '还差 $remaining $unit'}';
  }

  /// 「每日必做」清单卡事实行的**纯事实**口径：只报「现在记到哪了」，
  /// **不带**「还差 N 分钟 / 今天做到了」那半句（[dailyProgress] 那一档的完整口径）。
  ///
  /// 用户口径 2026-10-15 续七（**需求变更**，附「陪他成长 · 每日必做」截图红框）：
  /// 「去掉那个还剩多少 xx，多余的信息」——奖励条挪到这一行右端之后，一行里已经同时
  /// 说了「现在做到哪」与「做完能拿到什么」；而「还差 90 分钟」与同一张卡下面进度条上的
  /// `0%` 读数是**同一件事的倒数**，一屏六条逐条再印一遍只是噪音。记录页 hero 那处
  /// （`PetDailyRecordPage`）读的仍是完整口径 [dailyProgress]，不受这一档影响。
  ///
  /// 与 [dailyProgress] 共用同一个前缀来源：本方法把 [dailyProgress] 的「 · 后半句」
  /// 切掉——「已记录 x/y 单位」这串字只有一个出处，不会两处各写一份。
  String dailyProgressCompact(int value, int target, String unit) {
    final full = dailyProgress(value, target, unit);
    final separator = full.indexOf(' · ');
    return separator < 0 ? full : full.substring(0, separator);
  }

  /// 「每日必做」事实行的**设备口径**：这一项的进度里有设备（项圈）自动记的那一截。
  ///
  /// 用户口径 2026-10-15 续十三（**新增需求**，逐字）：「每日任务是围绕宠物活动的，但是
  /// 确实可能会有人带宠物活动根本懒得经过 App……设备可以自动记录……就算是用户没有自己去
  /// 记录，但是他的宠物带出去遛弯了，我就可以用设备检测到。」
  ///
  /// 进度既然是设备替用户攒的，卡上就必须把这一截说清楚，否则用户会以为 App 记错了。
  /// 两种情形各一句（[device] 已由解析处夹在 `0..value` 内）：
  /// - **整条都是设备记的**：`项圈已自动记录 7/20 分钟`——不重复印「已记录」；
  /// - **设备与手动都有**：`已记录 7/20 分钟 · 其中项圈 3 分钟`——前半句沿用纯事实口径。
  ///
  /// 没有设备那一截（[device] ≤ 0 或服务端未下发）时调用方仍走 [dailyProgressCompact]，
  /// 那一档逐字不变。
  String dailyProgressWithDevice(
    int value,
    int target,
    String unit, {
    required int device,
  }) {
    final fromDevice = device.clamp(0, value < 0 ? 0 : value);
    if (value > 0 && fromDevice >= value) {
      return _english
          ? 'Collar logged $value/$target $unit'
          : '项圈已自动记录 $value/$target $unit';
    }
    final base = dailyProgressCompact(value, target, unit);
    return _english
        ? '$base · $fromDevice $unit from collar'
        : '$base · 其中项圈 $fromDevice $unit';
  }

  String dailyRange(int max, String unit) =>
      _english ? '1–$max $unit; records add up today' : '1～$max $unit，今天可分次累计';
  String dailyHistory(int amount, String unit, String time) =>
      '$dailyEntryManualLabel · $amount $unit · $time';

  /// 明细里**设备自动记的那一笔**的口径（与 [dailyHistory] 的「自己记录」成对）。
  String dailyHistoryDevice(int amount, String unit, String time) =>
      '$dailyEntryDeviceLabel · $amount $unit · $time';

  // ---------- 「再遛一会」推荐卡（推送落地到「还差一点」那一档） ----------
  //
  // 口径来源：`deliverables/推送机制全场景（case演示）.html` 的 `walkProgress` /
  // `walkEvening` 两条场景——推送把人拉回来之后，页面要**给下一步**（「落地必给下一步」），
  // 没达标就给「再遛一会」：一句还差多少 + 一句为什么 + 一个出发动作 + 一个「今天先这样」。
  // 数值一律读那张卡自己的 `progress` / `target`（与卡上事实行同一份），本目录不另算。

  /// 首页照护入口卡底部那行胶囊的**逐帧通用任务描述**：**跟着当前那一帧照片换**。
  ///
  /// 用户口径 2026-11-07（附该胶囊截图）：「每一个轮播图增加一句通用的任务描述，比如
  /// 去玩耍，去洗澡，去医院打疫苗」——每一帧配一句**与照片场景对得上**的短句；
  /// 同日第二轮（用户逐字给的样例：「出门玩耍的这个，要是一种通用的任务形式，别忘了这周
  /// 带它去游山玩水噢，然后去医院的类似于要定期检查身体」）把六句从**场景名**
  /// （去玩耍 / 去洗澡 …）改写成**任务口吻的一句话**：句子本身在邀请用户「这件事该做了」
  /// （「别忘了这周带它去游山玩水噢」），不再是给照片贴一个标签。
  ///
  /// **通用**的含义是：不挑宠物、不挑品种年龄、不读任何进度——同一帧对谁都读同一句；
  /// 因此这里不带数字、日期与完成度（那些属于任务中心），也不是「今天还没做完的那条
  /// 每日必做」的具体任务名（那类清单不再上这张卡，见 `HomeCareEntryCard.captions`）。
  /// 但**通用不等于抽象**：每句都点出照片里正在做的那件事（飞盘 / 洗香香澡 / 打针体检 /
  /// 训练场 / 领奖台 / 自驾出游），照着那一帧写，不写画面里没有的事，也不用
  /// 「任务 / 完成 / 待办」这类催办词（与本页标题「陪他成长」同一语气）。
  ///
  /// 顺序必须与 `PetAssets.homeCarePhotos` 严格一一对应（有聚焦用例守着长度与顺序）：
  /// 玩耍 / 洗澡 / 看病 / 学习 / 比赛 / 出门。
  ///
  /// **长度按胶囊一行能放下的字数控死**：320dp 屏（`PetSizes.pageGutter` 20 ⇒ 卡宽 280）
  /// 上底部那行胶囊的可用宽度 ≈224dp（整行减去左右内缩 18 / 14，再减去胶囊自身的左右
  /// 内距各 12），14 号字下约合 **16 个中文字 / 24 个拉丁字符**；本表中文最长 13 字
  /// （「别忘了这周带它去游山玩水噢」）、英文最长 21 字符，都留了余量，再长就会被
  /// 省略号截断（见 `home_care_entry_card_test.dart` 的「文案不截断」用例）。
  ///
  /// 沿革：2026-09-16 起这一族写的是「主人当时会对毛球说的那句话」（陪你玩个够·陪玩任务 /
  /// 给你洗香香 / 带你拿冠军 …，口径要求是主人带着毛球、不写「咱们比一场」这类对抗说法）；
  /// 2026-11-07 按用户口径整族换成**与照片场景对得上的通用短句**（去玩耍 / 去洗澡 …）；
  /// 同日第二轮再按用户给的样例改成上面这套**任务口吻的邀请句**。
  List<String> get careEntryTitles => _english
      ? const <String>[
          'Play frisbee today',
          'A nice bubbly bath',
          'Don\'t skip check-ups',
          'A new trick this week',
          'Let\'s go win a medal',
          'Time for a trip out',
        ]
      : const <String>[
          '今天陪它玩会儿飞盘',
          '该给它洗个香香澡了',
          '记得定期带它检查身体',
          '这周带它去练练新本领',
          '带它去赛场上露一手',
          '别忘了这周带它去游山玩水噢',
        ];

  /// 任务中心页面标题。
  ///
  /// 口径从「任务中心」改成「陪他成长」：这一页不是派给用户的待办清单，而是
  /// 「今天可以陪毛球做的几件事」。页面标题、分组名与任务卡文案统一按这个语气写，
  /// 不再出现「任务 / 完成 / 待办」这类催办词（见 `docs/ui调整日志.md`
  /// 2026-09-16「陪着它长大」条）。
  String get taskCenterTitle => _english ? 'Growing together' : '陪他成长';

  /// 首页「一起长大」照护卡（照片卡）**左上角那枚实色角标**的文案。
  ///
  /// 用户口径 2026-11-05（附首页任务卡截图）：「首页任务卡片左上角增加一个任务中心」
  /// ——那张卡整卡就是一个入口（点哪儿都进任务中心），角标因此直接写**落点的名字**，
  /// 与上面那条入口语义同一个名字、同一个目录（一处文案一个真源，AGENTS §27/§57）。
  ///
  /// ⚠ 挂 / 摘沿革：用户口径 2026-11-06「任务卡片去掉『任务中心』」一度让首页
  /// `HomeCareEntryCard.badgeLabel` 不传；用户口径 **2026-11-07**（「左侧左上角加个任务
  /// 中心，白色文字，不要珊瑚红的底色，任务中心要大，可以加个透明背景啥的」）**重新挂上**
  /// ——现网首页那张卡的左上角用的就是这一条词条（样式见 `HomeEntryBadge`：白字 + 半透
  /// 暖黑底衬、放大一档）。词条与上面那条入口语义共用同一个名字，一处文案一个真源。
  ///
  /// 它是**静态分类标签**（`HomeEntryBadge` 的口径）：不读进度、不挂红点、不带数字，
  /// 也不随照片轮播换帧；卡片底部那行逐帧轮播的**待做任务名**才是内容
  /// （见 `pages/home_page.dart` 的 `_pendingDailyTaskTitles`）。
  String get taskCenterEntryBadgeLabel => _english ? 'Task center' : '任务中心';

  // ---------- 首页任务中心入口卡（2026-10-19 方案 2：不露任务内容） ----------

  /// 首页入口卡标题：与 [taskCenterEntryBadgeLabel] 同词，仍指同一个落点。
  String get homeTaskEntryTitle => _english ? 'Task center' : '任务中心';

  /// 入口卡大标题：今天还差几件（数与文案由调用方拼）。
  String homeTaskEntryRemaining(int count) =>
      _english ? '$count left today' : '还差 $count 件';

  /// 「做完能领多少」：只统计有奖励的每日任务，不含每日必做的护理小事。
  String homeTaskEntryReward(int points) =>
      _english ? 'Earn $points Furballs' : '做完领 $points 毛球币';

  /// 没有可领奖励、但仍有任务时的副文案（不写「+0」）。
  String get homeTaskEntryNoReward =>
      _english ? 'Finish today’s to-dos' : '完成今天的陪伴';

  /// 今日全部完成、还有奖励待领取时的副文案。
  String homeTaskEntryClaimable(int points) =>
      _english ? '$points Furballs to claim' : '还有 $points 毛球币待领取';

  String get homeTaskEntryAllDoneTitle =>
      _english ? 'All done for today' : '今天的任务都完成啦';

  String get homeTaskEntryTomorrow =>
      _english ? 'Come back tomorrow to keep growing' : '明天再来陪它做新的';

  String get homeTaskEntryEmptyTitle =>
      _english ? 'No tasks right now' : '今天暂时没有任务';

  String get homeTaskEntryEmptyHint =>
      _english ? 'Go play with your pet' : '去陪它玩会儿吧';

  String get homeTaskEntrySyncing =>
      _english ? 'Getting today’s tasks ready…' : '正在同步今天的任务…';

  String get homeTaskEntryFailedTitle =>
      _english ? 'Couldn’t load today’s tasks' : '任务清单暂时没拉到';

  String get homeTaskEntryFailedHint =>
      _english ? 'Tap to open the task center' : '点一下去任务中心看看';

  /// 入口卡的**行动文案**（整卡可点，这三条原本是卡内那枚可见 CTA 的文案）。
  ///
  /// ⚠ 2026-11-19 起入口卡**不再渲染卡内 CTA**（用户口径逐字：「把去完成任务的
  /// 按钮去掉，不要这个按钮了」），这三条因此暂时没有生产调用方；保留是因为它们
  /// 描述的是「进任务中心 / 领奖励」这两个落点的标准说法，下一处入口复用时不另立
  /// 第二套文案。
  String get homeTaskEntryAction => _english ? 'Go complete' : '去完成任务';

  String get homeTaskEntryClaimAction => _english ? 'Claim' : '去领取';

  String get homeTaskEntryOpenCenter => _english ? 'Open task center' : '去任务中心';

  /// 入口卡读屏口径：把「今日进度 + 还可得奖励」一次说完，不逐条念任务名。
  String homeTaskEntrySemantic({
    required int done,
    required int total,
    required int points,
  }) => _english
      ? (points > 0
            ? 'Task center, $done of $total done, $points Furballs to earn'
            : 'Task center, $done of $total done')
      : (points > 0
            ? '任务中心，今日已完成 $done/$total，还可得 $points 毛球币'
            : '任务中心，今日已完成 $done/$total');

  String homeTaskEntryAllDoneSemantic({required int points}) => _english
      ? (points > 0
            ? 'Task center, all done today, $points Furballs to claim'
            : 'Task center, all done today')
      : (points > 0 ? '任务中心，今日任务已全部完成，还有 $points 毛球币待领取' : '任务中心，今日任务已全部完成');

  /// 任务中心返回按钮语义：从「我的」进入，返回同一入口。
  String get taskCenterBackLabel => _english ? 'My' : '我的';

  // ---------- 任务中心：概览卡与「每日必做」分组 ----------

  String get taskCenterOverviewTitle =>
      _english ? 'What shall we do together?' : '今天陪它做点什么？';

  /// 分组标题（用户口径 2026-10-13：这一栏统一改叫「每日必做」）。
  String get taskCenterDailySectionTitle =>
      _english ? 'Daily must-dos' : '每日必做';

  /// 分类分签与首页入口卡共用的名字（用户口径 2026-10-13：由「每天小事」改成
  /// 「每日必做」——这一栏是每天必须陪它做完的事，不是可做可不做的小事）。
  String get taskCenterDailyCategory => _english ? 'Daily must-dos' : '每日必做';

  String get taskCenterCareCategory => _english ? 'Daily care' : '日常护理';

  String get taskCenterActionCategory => _english ? 'Action skills' : '动作学习';

  String get retryLabel => _english ? 'Retry' : '重试';

  // ---------- 云回看 / 云存储权益开通页 + 全能 AI 开通页 ----------

  /// 云回看（云存储权益）开通页标题。
  ///
  /// 2026-11-25 用户口径（逐字）：「开通云存储权益页面的标题就是改为云回看服务」
  /// —— 原来写的是「开通云存储权益」，改成「云回看服务」（英文同步 'Cloud
  /// Playback'，与 App 内 `cloudPlaybackLabel` 同一叫法）。
  String get cloudServicePageTitle => _english ? 'Cloud Playback' : '云回看服务';

  /// 云回看开通页返回按钮的无障碍文案（回到设备消息卡的回看入口）。
  String get cloudServiceBackLabel => _english ? 'Back to playback' : '返回卡回看';

  /// 开通页「适用设备」默认展示：账号下有带摄像头设备但用户没显式选择时。
  ///
  /// 2026-11-12：云回看 / 全能 AI 权益都按设备的摄像头能力（`camera_ability=1`）
  /// 绑定，带摄像头的喂食器同样适用，文案不再写死「摄像机」。
  String get cloudCameraOneLabel =>
      _english ? '1 compatible device' : '当前 1 台可用设备';

  /// 开通页「适用设备」在账号下没有带摄像头设备时的提示。
  String get cloudCameraNoneLabel =>
      _english ? 'No compatible device' : '暂无可用设备';

  /// 下单前没有可用带摄像头设备的提示（云回看与全能 AI 开通页共用）。
  String get cameraRequiredNotice => _english
      ? 'No compatible device. Choose a camera-equipped device first'
      : '暂无可用的带摄像头设备，请先选择适用的设备';

  /// 选中的设备不是摄像机（`ORDER_DEVICE_REQUIREMENT_MISMATCH`）时的提示。
  String get cloudDeviceNotCameraNotice => _english
      ? 'This device is not a camera. Pick a camera device'
      : '该设备不是摄像机，请重新选择摄像机设备';

  /// 套餐已下架/目录刷新后原选中套餐不存在时的提示。
  String get cloudPlanCatalogChangedNotice => _english
      ? 'The plan list has changed. Choose a plan again'
      : '套餐目录已更新，请重新选择套餐';

  /// 服务端按目录实时价复核不通过时的提示（不按旧价成交）。
  String get cloudPlanPriceChangedNotice => _english
      ? 'The plan price has changed. Please confirm again'
      : '套餐价格已更新，请重新确认';

  /// 每日必做标题（按稳定机器码本地化，服务端新增任务回退通用名）。
  ///
  /// 全部写成**对毛球的问句 / 邀请**：用户看到的是一句关心（「今天它吃得香吗？」），
  /// 不是一条催办（「记录毛球日常」）。标题即问题，描述给出怎么算做到。
  String dailyTaskTitle(String taskCode) => switch (taskCode) {
    'checkin' => _english ? 'Come see it today?' : '今天也来看它了吗？',
    'login' => _english ? 'Come back to see it' : '回来看看毛球吧',
    'record' => _english ? 'Did it eat well today?' : '今天它吃得香吗？',
    'watch' => _english ? 'Missing it? Take a look' : '想它了就看看它',
    'vlog' => _english ? 'Keep today as a memory' : '今天和它留个纪念吧',
    'activity' => _english ? 'Had enough water today?' : '它今天喝够水了吗？',
    'invite' => _english ? 'Introduce a friend to it' : '介绍朋友认识毛球吧',
    _ => _english ? 'One little thing together' : '陪它做一件小事',
  };

  /// 每日必做「简单描述」：一句话说明怎么算陪到了（卡片与详情页共用同一份）。
  String dailyTaskDescription(String taskCode) => switch (taskCode) {
    'checkin' =>
      _english
          ? 'Drop in and check in — longer streaks bring more'
          : '每天进来看它一眼，顺手续上签到，连着来奖励更多',
    'login' =>
      _english
          ? 'Open “Growing together” — it is waiting right here'
          : '打开「陪他成长」，它一直在这儿等你',
    'record' =>
      _english
          ? 'Log one drink, meal or litter record for it'
          : '记一次饮水、进食或便便，它的小习惯会被记住',
    'watch' =>
      _english
          ? 'Watch the live view once and see what it is up to'
          : '看一眼毛球的实时画面，看它这会儿在做什么',
    'vlog' =>
      _english
          ? 'Keep a happy moment and save how cute it is'
          : '保存一段快乐时光，把它的可爱留下来',
    'activity' =>
      _english
          ? 'Join the 7-day water plan and see if it drinks enough'
          : '参加七天喝水观察，看看毛球每天喝得够不够',
    'invite' =>
      _english
          ? 'Invite one friend to sign up and log its days together'
          : '邀请 1 位新朋友注册，一起记录毛球的日常',
    _ =>
      _english
          ? 'Come back and claim the Furballs when it is done'
          : '做完记得回来，毛球等你领',
  };

  /// 每日必做奖励行：进行中显示陪它做完能领多少，已领取显示到账口径。
  String dailyTaskRewardLine(OrdersTaskItem task) {
    if (task.isClaimed) {
      if (task.taskCode == 'checkin') {
        return _english
            ? 'Checked in · +${task.rewardPoints} Furballs credited'
            : '已签到 · +${task.rewardPoints} 毛球已到账';
      }
      return _english
          ? 'Claimed · +${task.rewardPoints} Furballs'
          : '已领到 +${task.rewardPoints} 毛球';
    }
    return _english
        ? 'Finish it: +${task.rewardPoints} Furballs'
        : '做完领 +${task.rewardPoints} 毛球';
  }

  /// 奖励条上的**紧凑**面额口径：只印面额本身（`+1`），中英一致。
  ///
  /// 用户口径 2026-10-15 续三（**需求变更**，附「陪他成长 · 每日必做」截图红框圈住那串
  /// 「完成 +1 毛球」）：上一轮把奖励升格成独立一条之后，每一张卡上都印着同一句「完成 +1
  /// 毛球」——一屏六条读下来，「完成」与「毛球」各重复六遍。这两截都是重复信息：
  /// 「完成」是这张清单本身的规则（清单就叫每日必做），「毛球」已经由条首那枚毛球硬币
  /// （`FurballIcon`）画出来了。奖励条因此只留面额：**硬币 + `+1`**。
  ///
  /// 2026-10-15 那条口径（奖励要在**第一层**就露出来，用户点进详情前就知道做完能拿到什么）
  /// 不变，本轮只是不再逐卡把同一句话写满；额度仍按每月 2 元的价值反推（推导与唯一数值源
  /// 见 [TaskRewardEconomy]，`completionReward` 仍是这一处的唯一出口）。
  ///
  /// [points] 缺省取任务模块的每项额度：**每天小事 / 日常护理**两族用默认值（服务端还
  /// 没有这两族的奖励字段）；**每日任务**传服务端下发的 `rewardPoints`。
  ///
  /// `points <= 0`（服务端没下发 / 额度不可用）时回落占位口径「完成可得奖励」——这一支
  /// 是「还不知道给多少」，只印 `+0` 会被读成没有奖励，所以仍写成一句话。
  ///
  /// 用户口径 2026-10-15 续六（**需求变更**，附「陪他成长 · 每日必做」截图红框圈住条里的
  /// 「已得 +1」）：「不用写已得吧，直接打钩会不会好点」——**做到之后与未做到共用这一支
  /// 面额**（续五那支单独的「已得 +1」文案作废，见 [completionRewardEarnedSemantic] 仍是
  /// 完成态的读屏口径）。「这枚已经到手」不再写成字，改由奖励条行首那枚对勾与整条的
  /// 成功绿配色表达（`PetTaskCard._rewardStrip` 按 `claimed` 画）。面额仍是这一处的唯一出口。
  String completionReward([int points = TaskRewardEconomy.pointsPerTask]) {
    if (points <= 0) return _english ? 'Reward on completion' : '完成可得奖励';
    return '+$points';
  }

  /// [completionReward] 的**读屏口径**：条里视觉上只剩面额（`+1`），那串字脱离条首那枚
  /// 毛球硬币与「做完才有」的上下文不成句子，所以读屏仍念完整的一句
  /// （§54：不为视觉简洁牺牲无障碍）。[points] 不可用时与 [completionReward] 同一支占位。
  String completionRewardSemantic([
    int points = TaskRewardEconomy.pointsPerTask,
  ]) {
    if (points <= 0) return completionReward(points);
    return _english ? 'Finish it: +$points Furballs' : '做完领 +$points 毛球';
  }

  /// **已做到**那一档的奖励条**读屏口径**：`已得 +1 毛球`。
  ///
  /// 用户口径 2026-10-15 续五（**需求变更**，附「陪他成长 · 每日必做」截图，红框圈住那张
  /// 100% 的「陪它闻闻找找」）：「已经完成的任务需要有已经获得毛球的信息展示，位置的话
  /// 保持和未完成的位置一致」——上一版「做到之后不挂奖励条（余额与流水由服务端记账，
  /// 客户端不替服务端报账）」的口径以本条为准：**做完了照样挂同一条奖励条、占同一个
  /// 位置**，并把「这一枚已经到手」讲出来。
  ///
  /// 用户口径 2026-10-15 续六（**需求变更**）：「直接打钩」——那截**状态从可见文案里下线**
  /// （做到之后与未做到同印纯面额 `+1`，见 [completionReward]），改由奖励条行首那枚对勾与
  /// 整条的成功绿配色表达；但对勾自身进不了语义（装饰性图标），所以「已得」这一截只在这里
  /// 给读屏用户（§54：不为视觉简洁牺牲无障碍）。
  ///
  /// 「毛球」同样不写进可见文案（单位由条首那枚硬币 `FurballIcon` 画出来），但读屏
  /// 必须念出单位，所以这一支把完整一句给全。[points] 不可用时回落「已得奖励」占位
  /// （与 [completionReward] 那支「完成可得奖励」区分：这条读的是**已经到手**）。
  String completionRewardEarnedSemantic([
    int points = TaskRewardEconomy.pointsPerTask,
  ]) {
    if (points <= 0) return _english ? 'Reward earned' : '已得奖励';
    return _english ? 'Earned · +$points Furballs' : '已得 +$points 毛球';
  }

  /// 奖励领取这一步的**动作口径**（「每日必做」与「日常护理」的列表芯片与详情页按钮
  /// 共用一句，AGENTS §27：一处文案一个真源）。
  ///
  /// 不带面额：同屏那张卡的奖励条上就写着 `+1` 与毛球硬币，芯片再印一遍数字只是重复
  /// （与「每日任务」那一族的 `dailyTaskActionLabel` → 「领取 15」区分开：那族的额度由
  /// 服务端按任务下发、量级差异大，数字有信息量；这两族一律 1 毛球）。
  String get taskRewardClaimAction => _english ? 'Claim' : '领取';

  /// 已领取那一档的状态口径（不可点，只能读）。
  String get taskRewardClaimedAction => _english ? 'Claimed' : '已领取';

  /// 待领取那一档的奖励行（领取卡上的主文案）。
  String taskRewardClaimPendingLine([
    int points = TaskRewardEconomy.pointsPerTask,
  ]) {
    if (points <= 0) return _english ? 'Reward ready' : '奖励待领取';
    return _english ? '+$points Furball ready to claim' : '+$points 毛球待领取';
  }

  /// 已领取那一档的奖励行（领取卡上的主文案）。
  String taskRewardClaimedLine([int points = TaskRewardEconomy.pointsPerTask]) {
    if (points <= 0) return _english ? 'Reward claimed' : '奖励已领取';
    return _english ? 'Claimed · +$points Furballs' : '已领取 +$points 毛球';
  }

  /// 领取卡上那行小字：说清「毛球什么时候到」。
  ///
  /// 口径由用户当次确认（本次**只做 UI**）：服务端还没有发奖与领奖接口，所以这里不写
  /// 「已到账」，只承诺「稍后到账」；真的入账要等
  /// `codex_log/后端接口契约修改.md` 里那条发奖需求落地。
  String get taskRewardClaimNote =>
      _english ? 'Furballs arrive shortly after you claim' : '毛球奖励领取后稍后到账';

  /// 领取成功反馈（两族共用一句，与卡片上的「稍后到账」同一口径）。
  String taskRewardClaimSuccess([
    int points = TaskRewardEconomy.pointsPerTask,
  ]) {
    if (points <= 0) return _english ? 'Reward claimed' : '奖励已领取';
    return _english
        ? 'Claimed · +$points Furballs coming'
        : '已领取 +$points 毛球，稍后到账';
  }

  /// 领取失败反馈（一期：接口已就绪，失败要提示且**不置灰**，让用户能再点一次）。
  String get taskRewardClaimFailed =>
      _english ? 'Claim failed. Please try again.' : '领取失败，请稍后再试。';

  /// 未达成 / 已领过 / 服务端判定不够资格时的反馈。
  String get taskRewardClaimNotEligible =>
      _english ? 'Not ready to claim yet.' : '还没达成，暂时不能领取。';

  /// 「每日任务」那一族的奖励条口径：进行中 / 待领取 / 已领取一律只印面额（`+1`，见
  /// [completionReward]）。
  ///
  /// 用户口径 2026-10-15 续六（**需求变更**）：续五那版给已领取单独开的 `已领 +1` 作废
  /// ——**状态不进可见文案**，与前一条奖励条同一口径，改由行首那枚对勾与成功绿配色表达
  /// （`PetTaskCard._rewardStrip` 按 `claimed` 画）；已签到 / 已领到的状态另由行尾动作芯片
  /// 明说，读屏口径见 [dailyTaskRewardBadgeSemantic]。
  ///
  /// 方法名沿用历史（2026-10-09 那轮它是标题右侧那枚**短**奖励标签），改名会波及仓库里
  /// 按此名引用的既有测试，按 §56 测试冻结的口径不动。
  ///
  /// 面额一律取服务端 `rewardPoints`，客户端不另造数字；服务端没给时由
  /// [completionReward] 回落占位。
  String dailyTaskRewardBadge(OrdersTaskItem task) {
    return completionReward(task.rewardPoints);
  }

  /// [dailyTaskRewardBadge] 的**读屏口径**：同 [completionRewardSemantic]——视觉只印面额，
  /// 读屏念完整一句（状态 + 面额 + 单位）。
  String dailyTaskRewardBadgeSemantic(OrdersTaskItem task) {
    if (task.isClaimed) {
      return _english
          ? 'Claimed · +${task.rewardPoints} Furballs'
          : '已领 +${task.rewardPoints} 毛球';
    }
    return completionRewardSemantic(task.rewardPoints);
  }

  /// 每日必做卡动作：签到行未完成时是「去签到」，其余可领取/进行中沿用
  /// 「领取 N / 现在去做」的动作口径。
  String dailyTaskActionLabel(OrdersTaskItem task) {
    if (task.taskCode == 'checkin') {
      return task.isClaimed
          ? (_english ? 'Checked in' : '已签到')
          : (_english ? 'Check in' : '去签到');
    }
    if (task.isClaimed) return _english ? 'Claimed' : '已领到';
    if (task.isClaimable) {
      return _english
          ? 'Claim ${task.rewardPoints}'
          : '领取 ${task.rewardPoints}';
    }
    return _english ? 'Do it now' : '现在去做';
  }

  /// 每日任务进度：`进度 1/3`；目标为 1 的日常任务没有进度意义，返回 null
  /// （卡片不渲染该行，状态由动作芯片表达）。
  String? dailyTaskProgressLine(OrdersTaskItem task) {
    if (task.target <= 1) return null;
    final progress = task.progress > task.target ? task.target : task.progress;
    return _english
        ? 'Progress $progress/${task.target}'
        : '进度 $progress/${task.target}';
  }

  // ---------- 每日必做详情页 ----------

  /// 详情页进度指标：目标为 1 的必做项用「已经做完 / 还没做」表达，
  /// 多目标用 `进度 x/y`（列表卡不渲染单目标任务进度，见
  /// [dailyTaskProgressLine]）。
  String dailyTaskProgressValue(OrdersTaskItem task) =>
      dailyTaskProgressLine(task) ??
      (task.isCompleted
          ? (_english ? 'Already done' : '已经做完')
          : (_english ? 'Not yet' : '还没做'));

  String get taskDetailPageTitle => _english ? 'Do this with it' : '陪它做这件事';

  /// 每日必做详情页返回键的无障碍语义（`返回任务中心`，中文逐字不变）。
  String get taskDetailBackSemantic =>
      _english ? 'Back to Task center' : '返回任务中心';
  String get taskDetailIntroTitle => _english ? 'How to do it' : '陪它这样做';
  String get taskDetailRewardLabel => _english ? 'Your reward' : '陪伴奖励';
  String get taskDetailProgressLabel => _english ? 'How far today' : '今天做到哪了';
  String get taskDetailRule => _english
      ? 'Fresh at 00:00. Once it is done the button lights up — come back and claim.'
      : '每天 0 点重新开始；陪它做完，按钮就会亮起来，记得回来领毛球。';
  String get taskDetailStatusInProgress => _english ? 'In progress' : '进行中';
  String get taskDetailStatusClaimable => _english ? 'Ready to claim' : '待领取';
  String get taskDetailStatusClaimed => _english ? 'Claimed' : '已领取';
  String get taskDetailClaimAction => _english ? 'Claim reward' : '收下奖励';
  String get taskDetailCheckInAction => _english ? 'Check in now' : '去签到';
  String get taskDetailGoAction => _english ? 'Do it now' : '现在去做';
  String get taskDetailClaimedAction => _english ? 'Claimed' : '已经领到';

  /// 奖励数值（详情页奖励指标展示用）。
  String dailyTaskRewardPoints(int points) =>
      _english ? '+$points Furballs' : '+$points 毛球';

  /// 领取成功反馈（任务中心列表与每日任务详情页共用同一句）。
  String taskDetailClaimSuccess(int points) =>
      _english ? '+$points Furballs credited' : '+$points 毛球已到账';

  String presentFailure(OrdersFailure failure) {
    // App Store 交易校验相关错误有专门文案（见 codex/code/code.md 登记），
    // 优先按服务端错误码匹配，再回退按失败类型匹配。
    return switch (failure.serverCode) {
      'ORDER_APPLE_TRANSACTION_INVALID' =>
        _english ? 'Payment verification failed. Try again' : '支付凭证校验失败，请重试',
      'ORDER_APPLE_PRODUCT_NOT_FOUND' =>
        _english ? 'This product is unavailable' : '该商品暂不可用，请稍后重试',
      'ORDER_APPLE_PRODUCT_LEVEL_MISMATCH' => _appleProductLevelMismatchText,
      'ORDER_PAYMENT_CREDENTIAL_MISSING' => _paymentCredentialMissingText,
      'ORDER_PAYMENT_CLOSE_FAILED' =>
        _english ? 'Could not cancel — try again' : '取消失败，请重试',
      'ORDER_EXCHANGE_ITEM_NOT_FOUND' => _exchangeItemGoneText,
      _ => _presentByKind(failure),
    };
  }

  /// 支付宝订单缺少已保存的预下单凭证（`ORDER_PAYMENT_CREDENTIAL_MISSING`，409）时的提示。
  ///
  /// 触发场景：历史遗留或凭证保存环节失败的在途支付宝订单——支付宝不允许对同一商户订单号
  /// 重复预下单，服务端无法再为它生成可拉起的支付参数，重试永远不会成功。此前服务端把它当作
  /// 渠道不可用（503）返回，用户看到的是「服务暂时不可用，请稍后再试」并被引导反复重试；
  /// 现在按业务事实提示：这笔订单已不可支付，重新下单即可。
  String get _paymentCredentialMissingText => _english
      ? 'This order can no longer be paid. Please place a new order'
      : '该订单已无法支付，请重新下单';

  /// 兑换权益码不存在或已停用（[furballExchangeItemNotFoundCode]，404）时的提示：
  /// 客户端已按契约「刷新兑换概览」静默重拉目录（见
  /// `FurballExchangeControllerNotifier.redeem`），所以这里写成「已为你刷新列表」——
  /// 不再沿用 [OrdersFailureKind.notFound] 的通用文案「订单或账户不存在，请刷新后重试」，
  /// 那句既没说是**哪件好物**下架了，也没告诉用户列表已经刷新过。
  String get _exchangeItemGoneText => _english
      ? 'This item is no longer available. The list has been refreshed'
      : '该好物已下架，已为你刷新列表';

  /// 会员档位低于折扣商品档位（如会员到期后仍用缓存折扣商品购买）时的提示：
  /// 引导重新进入增购页拉取当前档位商品（见 codex/code/code.md 登记）。
  String get _appleProductLevelMismatchText => _english
      ? 'Your membership tier has changed. Reopen the top-up page to pick the current option'
      : '会员档位已变化，请重新进入增购页选择当前档位商品';

  String _presentByKind(OrdersFailure failure) {
    return switch (failure.kind) {
      OrdersFailureKind.unauthenticated =>
        _english ? 'Your session has expired. Sign in again' : '登录状态已失效，请重新登录',
      OrdersFailureKind.permissionDenied =>
        _english ? 'You cannot view this order' : '当前账号无权查看该订单',
      OrdersFailureKind.notFound =>
        _english
            ? 'The order or account is no longer available'
            : '订单或账户不存在，请刷新后重试',
      OrdersFailureKind.validation =>
        _english ? 'The request could not be processed' : '请求参数异常，请稍后重试',
      OrdersFailureKind.conflict =>
        _english ? 'The data changed. Refresh and try again' : '数据状态已变化，请刷新后重试',
      OrdersFailureKind.insufficientPoints =>
        _english ? 'Not enough Furballs' : '毛球数量不足',
      OrdersFailureKind.deviceRequirementMismatch =>
        _english
            ? 'The device does not meet the benefit requirement'
            : '该设备不符合此权益的设备要求，请重新选择',
      OrdersFailureKind.rateLimited =>
        _english ? 'Too many requests. Try again later' : '操作过于频繁，请稍后再试',
      OrdersFailureKind.timeout =>
        _english ? 'The request timed out. Try again' : '请求超时，请重试',
      OrdersFailureKind.connection =>
        _english ? 'Unable to connect. Check your network' : '网络连接失败，请检查网络后重试',
      OrdersFailureKind.serviceUnavailable =>
        _english ? 'The service is temporarily unavailable' : '服务暂时不可用，请稍后再试',
      OrdersFailureKind.appleTransactionInvalid =>
        _english ? 'Payment verification failed. Try again' : '支付凭证校验失败，请重试',
      OrdersFailureKind.appleProductLevelMismatch =>
        _appleProductLevelMismatchText,
      OrdersFailureKind.contract =>
        _english
            ? 'The service response could not be processed'
            : '服务响应异常，请稍后再试',
      OrdersFailureKind.unsupportedPlatform =>
        _english
            ? 'This feature is unavailable on this platform'
            : '当前平台暂不支持此功能',
      OrdersFailureKind.sessionStorage =>
        _english
            ? 'The secure session could not be accessed'
            : '无法读取安全登录状态，请重新登录',
      OrdersFailureKind.cancelled => '',
      OrdersFailureKind.unknown =>
        _english ? 'Something went wrong. Try again' : '加载失败，请稍后重试',
    };
  }
}

// hot-reload probe marker
