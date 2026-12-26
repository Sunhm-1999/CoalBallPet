import '../config/app_config.dart';
import 'care_models.dart';

/// 日常护理复刻原型的文案目录（页面不散写业务文案）。
///
/// 中文逐字对齐两份 HTML 原型；英文给同一句话的简短对应，避免英文环境整屏中文。
/// 数值 / 门店 / 宠物名由调用方拼接，目录只给句式。
final class CareFlowMessages {
  const CareFlowMessages(this.language);

  const CareFlowMessages.chinese() : language = AppLanguage.chinese;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  /// 页面里需要按语言分支（物种称呼等）时读它，不直接比较枚举名。
  bool get isEnglish => _english;

  String get homeTitle => _english ? 'Daily care' : '日常护理';
  String get noticeTitle => _english ? 'Reminder' : '提醒详情';
  String get storeTitle => _english ? 'Store' : '门店详情';
  String get timeTitle => _english ? 'Pick a time' : '选择时间';
  String get checkoutTitle => _english ? 'Checkout' : '收银台';
  String get orderTitle => _english ? 'Booking' : '预约单';
  String get myAppointmentsTitle => _english ? 'My bookings' : '我的预约';
  String get appointmentsEmptyTitle => _english ? 'No bookings yet' : '还没有预约';
  String get appointmentsEmptyHint => _english
      ? 'Pick a nearby store and book a care visit; it will show up here.'
      : '在附近门店选一项护理并完成预约后，会在这里看到预约信息。';
  String get appointmentsLoadFailed =>
      _english ? 'Bookings are unavailable' : '预约暂时打不开';
  String get appointmentsLoadFailedHint =>
      _english ? 'Check your connection and try again.' : '检查一下网络，再试一次。';
  String get appointmentsLoadMore => _english ? 'Load more' : '加载更多';
  String get appointmentsLoadMoreFailed =>
      _english ? 'Could not load more' : '加载更多失败';
  String appointmentCount(int total) =>
      _english ? '$total bookings' : '共 $total 个预约';

  /// 「我的预约」列表的小节标题（与右侧的 [appointmentCount] 同一行）。
  String get appointmentsSectionTitle => _english ? 'Bookings' : '预约记录';
  String get verifyTitle => _english ? 'Check-in' : '到店核销';
  String get receiptTitle => _english ? 'Receipt' : '服务回执';

  String get backLabel => _english ? 'Back' : '返回';
  String get retry => _english ? 'Retry' : '重试';

  // ---------------------------------------------- 日常护理 · 护理笔记（2026-10-25）
  //
  // 用户口径 2026-10-25：按 `产出文件/日常护理-演示.html` + `日常护理-spec.json`
  // （`copy.new` 的 19 个 key 逐条落在这里）重做护理分签——7 条护理项 → 护理笔记 →
  // 附近门店。页面不散写文案；知识正文属编辑内容，放在 `care_knowledge.dart`。

  /// 护理项名称（与原型 7 条列表一致；「推荐」不是护理项，退回洗澡）。
  String careItemTitle(CareCategory category) => switch (category) {
    CareCategory.nails => _english ? 'Nail trim' : '剪指甲',
    CareCategory.ears => _english ? 'Ear cleaning' : '耳部清洁',
    CareCategory.dental => _english ? 'Dental cleaning' : '口腔洁牙',
    CareCategory.deworm => _english ? 'Deworming' : '驱虫',
    CareCategory.checkup => _english ? 'Annual checkup' : '年度体检',
    CareCategory.vaccine => _english ? 'Vaccines' : '疫苗',
    CareCategory.all ||
    CareCategory.bath => _english ? 'Bath & grooming' : '洗澡美容',
  };

  /// 状态胶囊：`已超 9 天`。
  String careStateOverdue(int days) =>
      _english ? '$days days late' : '已超 $days 天';

  /// 状态胶囊：`今天到期`。
  String get careStateDueToday => _english ? 'Due today' : '今天到期';

  /// 状态胶囊：`3 天后到期`。
  String careStateInDays(int days) =>
      _english ? 'Due in $days days' : '$days 天后到期';

  /// 状态胶囊：`按医嘱`（驱虫没有可量化周期）。
  String get careStateAsAdvice => _english ? 'Per vet' : '按医嘱';

  /// 状态胶囊：`7 个月前做过`（年周期项不显示倒计时）。
  String careStateMonthsAgo(int months) =>
      _english ? '$months months ago' : '$months 个月前做过';

  /// 状态胶囊：`还没记录`。
  String get careStateNoRecord => _english ? 'No record' : '还没记录';

  /// 状态胶囊：`本月已记录`。
  ///
  /// 只服务年周期项（疫苗）：以前没有记录真源时这个分支走不到，现在用户在疫苗页
  /// 记下今天的接种后，状态卡不应再写「还没记录」。
  String get careStateThisMonth => _english ? 'Logged this month' : '本月已记录';

  /// 护理项列表里那枚推荐标签：`建议先做`。
  String get careRecommendTag => _english ? 'Suggested' : '建议先做';

  /// 日期短句：`9 月 2 日`。
  String careDate(DateTime day) =>
      _english ? '${day.month}/${day.day}' : '${day.month} 月 ${day.day} 日';

  /// 需要跨年时带年份的日期：同年 `11 月 25 日`，跨年 `2025/11/25`。
  ///
  /// 日期条与记录卡的最大范围是 15 年，跨年日期只写月日会读不出是哪一年；
  /// 带年份时用紧凑的斜杠格式，320 窄屏的两栏也放得下。
  String careDateFor(DateTime day, DateTime reference) =>
      day.year == reference.year
      ? careDate(day)
      : (_english
            ? '${day.month}/${day.day}/${day.year}'
            : '${day.year}/${day.month}/${day.day}');

  /// 护理笔记顶部状态卡的次行：`上次 9 月 2 日 · 建议 4-6 周`。
  String careLastMeta(String last, String cadence) =>
      _english ? 'Last $last · $cadence' : '上次 $last · $cadence';

  /// 疫苗 / 体检这类只有「下次」的事项：`下次 11 月 2 日 · 按免疫计划`。
  String careNextMeta(String next, String cadence) =>
      _english ? 'Next $next · $cadence' : '下次 $next · $cadence';

  /// 护理笔记首屏唯一的主按钮：`记录`（打开手动记录弹层）。
  ///
  /// 2026-11-23 用户口径：首屏只留「用户自己记录」这一颗按钮，「跟着做 N 步」不再
  /// 出现（步骤区就在按钮下面）。2026-11-24 用户口径（逐字）：「就叫记录，不要叫做
  /// 完了记一笔」——文案收成一个动词，不再替用户断言「这次做完了」。
  String get careRecordAction => _english ? 'Log' : '记录';

  // ---------------------------------------------- 记录卡（2026-11-24 改版）
  //
  // 用户口径 2026-11-24：「重点放在记录的时间上，记录是核心……该多久洗一次，
  // 上次是什么时候」。护理笔记首屏因此只剩一张记录卡：上次 → 下次的时间轴 +
  // 多久一次 + 主按钮。下面几句只服务这张卡，步骤与知识正文都在二级页。

  /// 记录卡第一行：`上次洗澡` / `Last bath`。
  ///
  /// 用**短名**（洗澡 / 剪指甲 / 驱虫…）而不是顶栏的全名（「洗澡美容」），
  /// 「上次洗澡美容」读起来不通。短名只在这里出现，列表与顶栏仍用
  /// [careItemTitle]。
  String careLastLabel(CareCategory category) => _english
      ? 'Last ${_careItemShort(category).toLowerCase()}'
      : '上次${_careItemShort(category)}';

  /// 记录卡：一次都没记过时的主句：`还没有记录`。
  String get careNoRecordTitle => _english ? 'No record yet' : '还没有记录';

  /// 记录卡：一次都没记过时的补充句：`记一笔，下次就有数了`。
  String get careNoRecordHint => _english
      ? 'Log it once and we will keep the date for you.'
      : '记录一次，下次就有数了';

  /// 记录卡事实行的标签：`多久一次`（值取知识表里的建议周期）。
  String get careCadenceLabel => _english ? 'How often' : '多久一次';

  /// 记录卡事实行的标签：`下次`（值是算出来的到期日）。
  String get careNextLabel => _english ? 'Next' : '下次';

  /// 记录卡事实行的标签（到期日已过时）：`到期`。
  ///
  /// 过期后仍写「下次」会读成未来时间（「下次 10 月 14 日」而今天已经 11 月 24 日），
  /// 所以过期时标签换成「到期」，逾期几天由卡头的状态胶囊说。
  String get careDueLabel => _english ? 'Due' : '到期';

  /// 记录卡：还没有任何日期可算时的「下次」：`记录后自动算`。
  String get careNextAfterRecord =>
      _english ? 'Calculated after you log' : '记录后自动算';

  /// 记录卡：体检没有护理记录项，「下次」只来自档案提醒：`按档案提醒`。
  String get careNextFromProfileReminder =>
      _english ? 'From profile reminder' : '按档案提醒';

  /// 记录卡：疫苗的下一针来自免疫计划（本页下方的清单）：`按免疫计划`。
  String get careNextFromVaccinePlan =>
      _english ? 'From the vaccine plan' : '按免疫计划';

  /// 记录卡：距下次还有几天：`还有 12 天`（接在日期后面）。
  String careInDays(int days) => _english ? 'in $days days' : '还有 $days 天';

  /// 记录卡：上次记录距离今天多久：`今天` / `昨天` / `5 天前` / `3 周前` / `2 个月前`。
  ///
  /// 只按日历日算（`DateTime.utc` 取年月日再相减），不受时区 / 夏令时影响；
  /// 一周以内按天、五周以内按周、再往上按月 / 年，读起来才像人话——「23 天前」
  /// 对养宠人没有意义，「3 周前」才有。
  String careAgoLabel(DateTime day, DateTime now) {
    final from = DateTime.utc(day.year, day.month, day.day);
    final to = DateTime.utc(now.year, now.month, now.day);
    final days = to.difference(from).inDays;
    if (days <= 0) return _english ? 'today' : '今天';
    if (days == 1) return _english ? 'yesterday' : '昨天';
    if (days < 7) return _english ? '$days days ago' : '$days 天前';
    final weeks = days ~/ 7;
    if (weeks < 5) return _english ? '$weeks wk ago' : '$weeks 周前';
    var months = (to.year - from.year) * 12 + (to.month - from.month);
    if (to.day < from.day) months -= 1;
    if (months < 12) return _english ? '$months mo ago' : '$months 个月前';
    final years = months ~/ 12;
    return _english ? '$years yr ago' : '$years 年前';
  }

  // ---------------------------------------------- 日期条 / 记录二级页（2026-11-25）
  //
  // 用户口径（逐字）：「参考一下 keep……日期也是在最上面，然后底部也会悬浮记录，
  // 中间放了记录的细节……点击添加记录的时候，起一个单独的页面，选择日期，上传照片，
  // 也可以不传，然后底部是记录」。首屏因此多了一颗可左右切换的日期、底部悬浮「记录」，
  // 记录本身搬进独立二级页。下面这些文案只服务这两处。

  /// 记录页与日期条用的完整日期：`2026 年 11 月 25 日` / `Nov 25, 2026`。
  String careFullDate(DateTime day) => _english
      ? '${_englishMonths[day.month - 1]} ${day.day}, ${day.year}'
      : '${day.year} 年 ${day.month} 月 ${day.day} 日';

  /// 记录卡标题：`洗澡记录`（短名 + 记录，与顶栏全名区分）。
  String careRecordCardTitle(CareCategory category) => _english
      ? '${_careItemShort(category)} log'
      : '${_careItemShort(category)}记录';

  /// 记录卡右列标签：`下次洗澡`。
  String careNextLabelFor(CareCategory category) => _english
      ? 'Next ${_careItemShort(category).toLowerCase()}'
      : '下次${_careItemShort(category)}';

  /// 日期条左箭头读屏：`前一天`。
  String get careDatePrevious => _english ? 'Previous day' : '前一天';

  /// 日期条右箭头读屏：`后一天`。
  String get careDateNext => _english ? 'Next day' : '后一天';

  /// 日期条中间那颗日期的读屏文案。
  String careDateBarSemantic(String date) =>
      _english ? '$date. Tap to choose a date.' : '$date，点按选择日期';

  /// 查看历史日期时的「回到今天」。
  String get careDateBackToToday => _english ? 'Back to today' : '回到今天';

  /// 记录二级页标题：`记录洗澡` / `Log bath`。
  String careRecordPageTitle(CareCategory category) => _english
      ? 'Log ${_careItemShort(category).toLowerCase()}'
      : '记录${_careItemShort(category)}';

  /// 记录二级页「记录一次」按钮的读屏文案：`记录一次洗澡`。
  String careRecordActionSemantic(CareCategory category) => _english
      ? 'Log one ${_careItemShort(category).toLowerCase()}'
      : '记录一次${_careItemShort(category)}';

  /// 记录二级页日期卡标签：`日期`。
  String get careRecordDateLabel => _english ? 'Date' : '日期';

  /// 记录二级页日期日历弹层标题：`选择记录日期`。
  String get careRecordDateSheetTitle =>
      _english ? 'Pick the record date' : '选择记录日期';

  /// 首屏日期条的日历标题（只改查看日期，不写记录）：`选择日期`。
  String get careDateSheetTitle => _english ? 'Pick a date' : '选择日期';

  /// 首屏日期条日历的确认按钮：`确定`（只是切换查看日期，不是写记录）。
  String get careDateConfirm => _english ? 'Done' : '确定';

  /// 日期卡下方那句：记录后会自动算下次时间。
  String get careRecordDateHint =>
      _english ? 'The next date is calculated after you log.' : '记录后自动计算下次时间';

  /// 记录二级页照片卡标题：`照片`。
  String get careRecordPhotoLabel => _english ? 'Photo' : '照片';

  /// 照片可传可不传：`可选`。
  String get careRecordPhotoOptional => _english ? 'Optional' : '可选';

  /// 空照片格：`添加照片`。
  String get careRecordPhotoAdd => _english ? 'Add a photo' : '添加照片';

  /// 已选照片的角标：`更换`。
  String get careRecordPhotoChange => _english ? 'Change' : '更换';

  /// 照片右上角删除：`移除照片`。
  String get careRecordPhotoRemove => _english ? 'Remove photo' : '移除照片';

  /// 记录成功弹窗的标题：`记录成功`（用户口径 2026-11-25：记录成功要**中部弹窗**，
  /// 不再用底部 toast）。
  String get careRecordSaved => _english ? 'Record saved' : '记录成功';

  /// 记录成功弹窗的正文：`已记录 11 月 25 日的洗澡`。
  String careRecordSavedMessage(DateTime day, CareCategory category) => _english
      ? '${_careItemShort(category)} logged for ${careFullDate(day)}'
      : '已记录${careFullDate(day)}的${_careItemShort(category)}';

  /// 记录成功弹窗的主按钮：`好的`。
  String get careRecordSavedConfirm => _english ? 'OK' : '好的';

  /// 保存失败：`没保存上，再试一次`。
  String get careRecordSaveFailed =>
      _english ? 'Could not save. Please try again.' : '没保存上，再试一次';

  /// `Nov 25, 2026` 用的月份缩写（只服务 [careFullDate] 的英文）。
  static const List<String> _englishMonths = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// 「在家怎么做」入口副标题里的步骤数：`4 个步骤`。
  String careHowSteps(int count) => _english ? '$count steps' : '$count 个步骤';

  /// 护理项短名（记录卡上的「上次洗澡」用）。
  String _careItemShort(CareCategory category) => switch (category) {
    CareCategory.bath || CareCategory.all => _english ? 'Bath' : '洗澡',
    CareCategory.nails => _english ? 'Nail trim' : '剪指甲',
    CareCategory.ears => _english ? 'Ear care' : '耳部清洁',
    CareCategory.dental => _english ? 'Dental care' : '口腔洁牙',
    CareCategory.deworm => _english ? 'Deworming' : '驱虫',
    CareCategory.checkup => _english ? 'Checkup' : '体检',
    CareCategory.vaccine => _english ? 'Vaccine' : '疫苗',
  };

  /// 步骤卡序号的无障碍读法：`第 2 步`。
  String careStepIndex(int index) => _english ? 'Step $index' : '第 $index 步';

  /// 步骤卡警示条的无障碍前缀：`注意：`。
  String get careStepWarningPrefix => _english ? 'Heads up: ' : '注意：';

  /// 回执里的下次建议：`21 天后（11 月 14 日）`。
  String careNextSuggestion(int days, String date) =>
      _english ? 'In $days days ($date)' : '$days 天后（$date）';

  /// 知识分区标题：`为什么做`。
  String get knowledgeWhy => _english ? 'Why it matters' : '为什么做';

  /// 知识分区标题（默认）：`在家怎么做`。
  String get knowledgeHow => _english ? 'How to do it at home' : '在家怎么做';

  /// 知识分区标题，**按护理项**取（用户口径 2026-10-27：「应该是根据护理类型，
  /// 疫苗这种在家做不了的就不要在家注意了」）。
  ///
  /// 洗澡 / 指甲 / 耳部 / 口腔 / 驱虫都能在家做，仍写「在家怎么做」；体检 / 疫苗只能
  /// 到院完成，标题换成当天或接种前后的配合与注意——内容还是那份内容，但不再假装
  /// 是居家护理。
  String knowledgeHowFor(CareCategory category) => switch (category) {
    CareCategory.checkup => _english ? 'On checkup day' : '体检当天怎么做',
    CareCategory.vaccine => _english ? 'Before and after the shot' : '接种前后怎么做',
    _ => knowledgeHow,
  };

  /// 知识分区标题：`别踩坑 · 就医信号`。
  String get knowledgeTips =>
      _english ? 'Avoid · When to see a vet' : '别踩坑 · 就医信号';

  /// 知识分区小标题：`容易做错`。
  String get knowledgeMistakes => _english ? 'Common mistakes' : '容易做错';

  /// 知识分区小标题：`出现这些要看医生`。
  String get knowledgeVet => _english ? 'See a vet if' : '出现这些要看医生';

  /// 知识卡脚注：`以上为日常照护建议，不替代兽医诊断。`。
  String get knowledgeDisclaimer => _english
      ? 'General care guidance only — not a diagnosis.'
      : '以上为日常照护建议，不替代兽医诊断。';

  /// 需要准备：`需要准备`。
  String get knowledgeGear => _english ? 'What you need' : '需要准备';

  /// 家长实测的署名：`小满妈`。
  String careQuoteAuthor(String petName) =>
      _english ? '${petName.isEmpty ? 'A' : petName}’s human' : '$petName妈';

  /// 软广按钮：`看看附近 2 家门店`（护理笔记底部悬浮条的标题）。
  String careStoreCta(int count) => _english
      ? 'See $count nearby ${count == 1 ? 'store' : 'stores'}'
      : '看看附近 $count 家门店';

  /// 软广按钮（新链路 merchant_rpc）：不报门店数——那个数来自旧 `care/*` 台账，
  /// 与 `/furball_home/merchants/stores` 的结果不是一回事，写出来只会误导。
  String get careStoreCtaGeneric => _english ? 'See nearby stores' : '看看附近门店';

  /// 软广按钮下一行：`到店做更省心，也可以先电话问问`（悬浮条的副标题）。
  String get careStoreCtaNote =>
      _english ? 'In-store is easier — you can call first.' : '到店做更省心，也可以先电话问问';

  /// 附近门店页的标题。
  String get storesTitle => _english ? 'Nearby stores' : '附近门店';

  String get locationLine => _english ? 'Nanjing · Jiangning' : '南京 · 江宁区';

  /// 附近门店页的定位行前缀：服务端目录没有城市名，展示「附近门店」而不是写死城市。
  String get locationNearby => _english ? 'Nearby stores' : '附近门店';

  String get searchHint =>
      _english ? 'Search: bath, deworm, checkup…' : '搜服务：洗澡、驱虫、体检…';
  String get manualRecordLink =>
      _english ? 'Already did it? Log it' : '做过啦？补记一次';

  /// 底部悬浮主按钮上的文案：**不带尾部箭头**（2026-10-29 用户口径：「不要箭头」）。
  String get manualRecordButton =>
      _english ? 'Already done? Log it' : '已经做过了？手动记一次';

  // ---- 护理奖励条 / 奖励弹层（2026-12-03） ---------------------------------
  //
  // 奖励发的是毛球（`TaskRewardEconomy.pointsPerTask`），文案不再用「份」这个
  // 实物量词；金额放在「护理奖励」与「待领取」之间，视线先读到价值。

  String get careRewardTitleLabel => _english ? 'Care reward' : '护理奖励';

  /// `+1 毛球` / `+2 毛球`。
  String careRewardAmount(int points) =>
      _english ? '+$points Furball${points == 1 ? '' : 's'}' : '+$points 毛球';

  String get careRewardPendingSuffix => _english ? ' to claim' : '待领取';

  /// 多项待领取的主文案（单项走「护理奖励 +N 毛球待领取」的富文本）。
  String careRewardMultiTitle(int count) => _english
      ? '$count care reward${count == 1 ? '' : 's'} to claim'
      : '$count 项护理奖励待领取';

  String get careRewardSingleNote =>
      _english ? 'Log care today, claim today' : '今天记的护理，今天领';

  String careRewardMultiNote(int points) => _english
      ? '+$points Furball${points == 1 ? '' : 's'} in total · claim one by one'
      : '共 +$points 毛球 · 可分别领取';

  String get careRewardClaimAction => _english ? 'Claim' : '领取';

  String get careRewardClaimedAction => _english ? 'Claimed' : '已领取';

  String get careRewardClaimHint => _english ? 'Double tap to claim' : '双击领取';

  String get careRewardClaimListHint =>
      _english ? 'Double tap to view rewards' : '双击查看并领取';

  String get careRewardClaiming => _english ? 'Claiming…' : '领取中';

  String careRewardClaimedTitle(int points) => _english
      ? 'Care reward +$points Furball${points == 1 ? '' : 's'} claimed'
      : '护理奖励 +$points 毛球已领取';

  String get careRewardAllClaimedTitle =>
      _english ? 'All care rewards claimed today' : '今天的护理奖励已领完';

  String get careRewardClaimedNote =>
      _english ? 'Log care again tomorrow' : '明天再记还有';

  String get careRewardSheetTitle => _english ? 'Care rewards' : '今日护理奖励';

  String careRewardSheetSubtitle(int count, int points) => _english
      ? '$count reward${count == 1 ? '' : 's'} · '
            '+$points Furball${points == 1 ? '' : 's'}'
      : '$count 项 · +$points 毛球';

  String get careRewardSheetNote =>
      _english ? 'Furballs arrive shortly after you claim' : '领取后毛球稍后到账';

  String get careRewardSheetDone => _english ? 'Done' : '完成';
  String get emptyOffers =>
      _english ? 'No matching services nearby' : '附近暂时没有匹配的服务';
  String get selectPackage => _english ? 'Packages' : '选套餐';

  /// 门店的评价数文案：与评分**同一行**（`★ 4.9  128 条评价`，见
  /// `pages/care_common.dart` 的 `CareStoreRatingLine`），门店卡与门店页共用。
  String storeReviewCount(int count) =>
      _english ? '$count ${count == 1 ? 'review' : 'reviews'}' : '$count 条评价';

  /// 门店当前营业状态（服务端营业时间能解析出时段时才展示）。
  String get storeOpenNow => _english ? 'Open now' : '营业中';
  String get storeClosedNow => _english ? 'Closed' : '休息中';

  /// 营业时间解析不出来时的前缀：`营业时间 10:00-21:00`。
  String get storeHoursLabel => _english ? 'Hours' : '营业时间';

  String get storeService => _english ? 'In-store service' : '到店服务';
  String get packagesTitle => _english ? 'Packages' : '服务套餐';
  String get packagesHint => _english ? 'Upgrade in store' : '到店可升级';
  String get packagesFootnote => _english
      ? 'Free reschedule up to 2 hours before; refundable before use.'
      : '预约成功后可在服务前 2 小时免费改约；未消费随时退。';

  /// 费用说明卡里的加粗前缀：`费用包含：`。
  String get packageIncludesLead => _english ? 'Includes:' : '费用包含：';

  /// 费用说明卡的正文（前缀之后的那段）。
  String packageIncludesBody(String description) => _english
      ? '$description. The store will confirm any change before service.'
      : '$description。到店后如服务内容有调整，门店会先说明并确认。';

  String get selectedPackage => _english ? 'Selected' : '已选套餐';
  String get packageLabel => _english ? 'Package' : '套餐';
  String get storeLabel => _english ? 'Store' : '门店';
  String get addressLabel => _english ? 'Address' : '地址';
  String get navigate => _english ? 'Navigate' : '导航';
  String navigateToStoreSemantic(String storeName) =>
      _english ? 'Navigate to $storeName' : '导航到门店：$storeName';

  /// 地址行整行可点时的读屏文案：把地址和动作一次读清，不让地址在语义树里丢失。
  String navigateAddressSemantic(String address, String storeName) => _english
      ? 'Address: $address. ${navigateToStoreSemantic(storeName)}'
      : '地址：$address。${navigateToStoreSemantic(storeName)}';
  String get storeLocationUnavailable => _english
      ? 'Store location is unavailable. Try again later.'
      : '暂时无法获取门店位置，请稍后再试';
  String get mapAppUnavailable =>
      _english ? 'No map app available' : '未检测到可用的地图应用';
  String get mapOpenFailed =>
      _english ? 'Could not open the map app' : '地图打开失败，请稍后再试';
  String get orderNoShort => _english ? 'Order no.' : '订单号';

  /// 预约单票券卡里的「下单时间」行标签。
  String get orderPlacedAt => _english ? 'Ordered at' : '下单时间';

  /// 订单号行右侧复制入口的无障碍语义。
  String get copyOrderNo => _english ? 'Copy order number' : '复制订单号';
  String get orderNoCopied => _english ? 'Order number copied' : '订单号已复制';

  /// 预约单进度小节标题（原来的灰底时间轴上方没有标题，重排后补一行）。
  String get progressTitle => _english ? 'Progress' : '预约进度';
  String get slotPickerTitle => _english ? 'Pick a time' : '选一个时间';
  String get noCreditNote => _english
      ? 'No credit lost; future bookings are unaffected'
      : '不扣次数、不影响以后预约';
  String get orderExpired => _english ? 'Order expired' : '订单已失效';
  String get orderCanceled => _english ? 'Booking canceled' : '预约已取消';
  String get notedNext =>
      _english ? 'Saved · next step follows your choice' : '已记录 · 下一步按你的选择来';
  String get refreshCodeToast => _english
      ? 'Code refreshed · the old one is now invalid'
      : '核销码已刷新 · 旧码立即失效';
  String photoLabel(int index) => _english ? 'Photo $index' : '服务照 $index';
  String get chooseTime => _english ? 'Pick a time' : '选时间';
  String get timeSectionTitle => _english ? 'When to come' : '选个到店时间';
  String get timeSectionHint => _english ? 'Live availability' : '门店实时余位';
  String get bookingFor => _english ? 'For' : '为谁预约';
  String get bookingStore => _english ? 'Store' : '门店';
  String get bookingAddress => _english ? 'Address' : '地址';
  String get bookingTime => _english ? 'Time' : '到店时间';
  String get couponLine => _english ? 'New-customer coupon' : '新客券 · 本单可用';
  String get packagePrice => _english ? 'Package' : '套餐价';
  String get total => _english ? 'Total' : '合计';
  String get toPay => _english ? 'Pay' : '去支付';
  String get full => _english ? 'Full' : '约满';
  String slotsLeft(int left) => _english ? '$left left' : '余 $left';
  String get dayFull => _english ? 'This day is full' : '这一天约满了';

  String get pendingPayment => _english ? 'To pay' : '待支付';
  String get payMethodWechat => _english ? 'WeChat Pay' : '微信支付';
  String get payMethodAlipay => _english ? 'Alipay' : '支付宝';

  /// 收银台协议那一行：分段给出，加粗的协议名由页面单独上色（原型 `b`）。
  String get agreementLead =>
      _english ? 'Paying means you accept the ' : '支付即同意';
  String get agreementService => _english ? 'service terms' : '《到店服务协议》';
  String get agreementAnd => _english ? ' and ' : ' 与 ';
  String get agreementRefund => _english ? 'refund terms' : '《退款规则》';
  String get agreementTail =>
      _english ? '. Free reschedule up to 2 hours before.' : '；服务前 2 小时可免费改约。';
  String payNow(int amount) => _english ? 'Pay ¥$amount' : '确认支付 ¥$amount';
  String get paying => _english ? 'Paying…' : '支付中…';
  String get payFailed => _english ? 'Payment did not complete' : '支付没有完成';
  String get payFailedHint =>
      _english ? 'Try again or choose another method' : '可以再试一次，或换一种支付方式';

  String get bookingSuccess => _english ? 'Booked' : '预约成功';
  String get serviceDone => _english ? 'Service complete' : '服务完成';
  String get noShowTitle => _english ? 'Did not arrive' : '这次没到店';
  String get refundingTitle => _english ? 'Refund in progress' : '退款处理中';
  String get statusBooked => _english ? 'Booked' : '待服务';
  String get statusCompleted => _english ? 'Completed' : '已完成';
  String get statusNoShow => _english ? 'No-show' : '爽约';
  String get statusRefunding => _english ? 'Refunding' : '退款中';
  String get statusInService => _english ? 'In service' : '服务中';
  String get statusRefunded => _english ? 'Refunded' : '已退款';
  String get statusExpiredRefund => _english ? 'Refunded' : '已退款';
  String get statusClosed => _english ? 'Canceled' : '已取消';

  String get timelinePaid => _english ? 'Paid' : '已支付';
  String get timelineBooked => _english ? 'Booked' : '待服务';
  String get timelineVerify => _english ? 'Check-in' : '到店核销';
  String get timelineDone => _english ? 'Done' : '已完成';
  String get timelineNoShow => _english ? 'No-show' : '爽约';
  String get timelineRebook => _english ? 'Rebook' : '待改约';
  String get timelineRefunding => _english ? 'Refunding' : '退款中';
  String get timelineRefunded => _english ? 'Refunded' : '已退款';
  String get showVerifyCode => _english ? 'Show check-in code' : '出示核销码';
  String get reschedule => _english ? 'Reschedule' : '改约';
  String get requestRefund => _english ? 'Refund' : '申请退款';
  String get viewReceipt => _english ? 'View receipt' : '查看服务回执';
  String get viewRecord => _english ? 'Care record' : '查看护理记录';
  String get contactSupport => _english ? 'Contact support' : '联系客服';
  String get refundProgress => _english ? 'Refund status' : '退款进度';
  String get noShowPrimary => _english ? 'Pick another time' : '改一个时间';
  String get noShowNote => _english
      ? 'No credit lost; you can book again.'
      : '门店不扣次数、不影响以后预约，改个时间就好。';

  /// 预约单底部说明：`到店核销：` 这一截加粗，后接正文。
  String get verifyNoticeLead => _english ? 'Check-in: ' : '到店核销：';
  String get verifyNoticeBody => _english
      ? 'Show this code after the service; the store scans it to complete the order.'
      : '服务完成后向商家出示本单动态码，商家扫码即完成核销。';
  String get refundNotice => _english
      ? 'Refund requested. It will return to the original payment method in 1–3 business days; the slot has been released.'
      : '退款申请已提交，原路退回预计 1-3 个工作日；预约时段已释放。';
  String get refundCompletedHint => _english
      ? 'Refund completed. The money has been returned to the original payment method.'
      : '退款已完成，款项已原路退回。';
  String get orderClosedTitle => _english ? 'Booking closed' : '订单已关闭';
  String get orderClosedHint => _english
      ? 'Unpaid timeout or canceled; the time slot has been released.'
      : '未支付超时或已取消，预约时段已释放。';
  String get completedNotice => _english
      ? 'Care record and +1 Furball landed; review for +5 more.'
      : '护理记录与 +1 毛球已自动到账；评价再得 5 毛球，也可以按建议直接约下次。';
  String get completedNoticeArchive => _english
      ? 'Care plan updated and +1 Furball landed; review for +5 more.'
      : '护理计划与 +1 毛球已自动到账；评价再得 5 毛球，也可以按建议直接约下次。';
  String get footerPolicy => _english
      ? 'Free reschedule up to 2 hours before · refundable before use'
      : '服务前 2 小时可免费改约 · 未消费随时退';

  String get verifyEyebrow =>
      _english ? 'CHECK-IN · THIS ORDER' : '到店核销 · 本单专用';
  String get verifyHeadline => _english ? 'Let the store scan' : '请商家扫此码';
  String get verifySub => _english
      ? 'Show this after the service; the store scans it.'
      : '服务完成后向商家出示，商家扫码即完成核销';
  String codeTtl(int seconds) => _english
      ? 'Refreshes in ${seconds}s · this order only'
      : '核销码 ${seconds}s 后刷新 · 仅限本单';
  String get codeWarning => _english ? 'Do not share' : '请勿转发给他人';
  String get refreshCode => _english ? 'Code blurry? Refresh' : '码看不清？刷新一下';

  /// 预约单票券卡里那枚「核销码」票根的标签。
  String get verifyCodeLabel => _english ? 'Check-in code' : '核销码';

  /// 票根右上角的自动刷新秒数（比全屏页的 [codeTtl] 短一档，票根只有一行）。
  String codeStubHint(int seconds) =>
      _english ? 'Refreshes in ${seconds}s' : '$seconds 秒后自动刷新';

  /// 码还没签出来时票根右上角那句说明。
  String get codeStubCaption => _english ? 'Show it at the store' : '到店后向店员出示';

  /// 码不可用（未签出 / 已过期）时票根里的入口文案。
  String get codeStubIdle => _english ? 'Tap to show code' : '点按出示核销码';
  String get verifyFootnote =>
      _english ? 'Record and reward land after scanning' : '扫码后护理记录与奖励自动到账';
  String get careRecord => _english ? 'Care record' : '护理记录';
  String get reward => _english ? 'Reward' : '奖励';
  String get done => _english ? 'Done' : '完成';

  String receiptHeadline(String petName) =>
      _english ? '$petName smells great' : '洗香香回来啦';
  String receiptMeta(String completedAt, String store, String staff) => _english
      ? 'Done $completedAt · $store · Groomer $staff'
      : '$completedAt 完成 · $store · 美容师 $staff';
  String get thisReceipt => _english ? 'This visit' : '本次回执';
  String get skinCheck => _english ? 'Skin check' : '皮肤检查';
  String get serviceItems => _english ? 'Services' : '服务项';
  String get nextSuggestion => _english ? 'Next visit' : '下次建议';
  String get recordWritten =>
      _english ? 'Care record written automatically' : '护理记录已自动写入';
  String get archiveUpdated => _english ? 'Care plan updated' : '护理计划已更新';
  String get recordSource => _english ? 'Source: in-store check-in' : '来源：到店核销';
  String recordLine(String completedAt, String store) =>
      _english ? 'Bath · $completedAt · $store' : '洗澡 · $completedAt · $store';
  String rewardLine(int coins) => _english
      ? '+$coins Furball landed · review for +5'
      : '本次 +$coins 毛球已到账 · 评价再得 5 毛球';
  String rebookSuggestion(String date) =>
      _english ? 'Book next · $date' : '按建议约下次 · $date';
  String get reviewAction => _english ? 'Review · +5' : '评价这次服务 · +5 毛球';
  String get reviewedAction =>
      _english ? 'Reviewed · +5 landed' : '已评价 · +5 毛球已到账';
  String rebookedAction(String date) =>
      _english ? 'Next booked · $date' : '已排下次 · $date';

  String get reviewTitle => _english ? 'Review this visit' : '评价这次服务';
  String get starHint => _english ? 'Your rating' : '再选几个标签（可不选）';
  String get submitReview => _english ? 'Submit · +5' : '提交评价 · +5 毛球';
  String get reviewSubmitted => _english ? 'Review submitted' : '评价已提交';
  String get reviewDone => _english ? 'Done' : '完成';
  String starLabel(int stars) => _english
      ? const <String>['', 'Bad', 'Meh', 'Okay', 'Good', 'Great'][stars.clamp(
          0,
          5,
        )]
      : const <String>['', '很不满意', '不太满意', '还行', '满意', '很满意'][stars.clamp(
          0,
          5,
        )];

  String get rebookNextTitle => _english ? 'Book next visit' : '按建议约下次';
  String get rebookChangeTitle => _english ? 'Reschedule' : '改约 · 洗澡';
  String get rebookNoShowTitle => _english ? 'Reschedule' : '改约 · 洗澡';
  String get currentBooking => _english ? 'Current booking' : '当前预约';
  String get rescheduleRule => _english ? 'Free up to 2h before' : '服务前 2 小时免费';
  String get noShowOriginal => _english ? 'Missed visit' : '刚才那次';
  String get noShowStoreNote => _english ? 'No credit lost' : '门店说明';
  String get confirmBooking => _english ? 'Confirm' : '确认预约';
  String get confirmReschedule => _english ? 'Move to this time' : '改到这个时间';
  String get confirmNoShowReschedule => _english ? 'Confirm' : '确认改约';
  String get rescheduled => _english ? 'Rescheduled' : '已改约';
  String get rescheduleFailed => _english ? 'Could not reschedule' : '改约没有成功';

  String get cancelOrder => _english ? 'Cancel booking' : '取消预约';
  String get cancelDismiss => _english ? 'Keep booking' : '暂不取消';
  String get cancelOrderConfirmTitle =>
      _english ? 'Cancel this booking?' : '取消这笔预约？';
  String get cancelOrderConfirmCopy => _english
      ? 'The time slot will be released. This cannot be undone.'
      : '取消后预约时段会释放，操作不可撤销。';
  String get cancelOrderSuccess => _english ? 'Booking canceled' : '预约已取消';
  String get cancelOrderFailed =>
      _english ? 'Could not cancel — try again' : '取消失败，请重试';
  String get refundTitle => _english ? 'Request refund' : '申请退款';
  String get refundableAmount => _english ? 'Refundable' : '可退金额';
  String get refundRuleTitle => _english ? 'Refund rule' : '退款规则';
  String get refundRule =>
      _english ? 'Free cancel up to 2h before' : '服务前 2 小时免费取消';
  String get refundReason => _english ? 'Reason' : '退款原因';
  String get submitRefund => _english ? 'Submit request' : '提交申请';
  String get refundReasons => _english
      ? 'Plans changed|Wrong time|Something came up|Other'
      : '计划有变|约错时间|临时有事|其他原因';
  String get refundSubmitted =>
      _english ? 'Refund requested · slot released' : '退款申请已提交 · 时段已释放';
  String get refundNotAllowed => _english
      ? 'Completed services cannot be refunded directly'
      : '已完成的服务不支持直接退款，请联系客服';

  String get noticeLater => _english ? 'Later' : '稍后再看';
}
