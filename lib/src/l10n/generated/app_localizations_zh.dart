// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get deviceSignalTitle => '设备信号';

  @override
  String get deviceSignalGps => 'GPS 信号';

  @override
  String get deviceSignalCell => '4G 网络';

  @override
  String get deviceSignalWifi => 'WiFi 信号';

  @override
  String get deviceSignalShort => '4G';

  @override
  String get deviceSignalNoData => '暂无数据';

  @override
  String deviceSignalUpdatedAt(String time) {
    return '更新于 $time';
  }

  @override
  String get deviceSignalUnavailable => '暂时无法获取，请稍后重试';

  @override
  String get deviceSignalSessionExpired => '登录已过期，请重新登录';

  @override
  String get collarCardTrack => '运动轨迹';

  @override
  String get collarCardFence => '安全围栏';

  @override
  String get deviceSignalRetry => '重试';

  @override
  String get deviceSignalLevelExcellent => '极佳';

  @override
  String get deviceSignalLevelGood => '良好';

  @override
  String get deviceSignalLevelFair => '一般';

  @override
  String get deviceSignalLevelWeak => '较弱';

  @override
  String get deviceSignalLevelNone => '无信号';

  @override
  String get deviceGpsLocated => '已定位';

  @override
  String get deviceGpsSearching => '正在定位';

  @override
  String get deviceGpsNoFix => '未定位';

  @override
  String get healthMetricSteps => '步数';

  @override
  String get healthMetricDistance => '距离';

  @override
  String get healthMetricActiveMinutes => '活动时长';

  @override
  String get healthMetricFood => '进食';

  @override
  String get healthMetricWater => '饮水';

  @override
  String get healthMetricMeals => '喂食次数';

  @override
  String get healthMetricSleep => '睡眠时长';

  @override
  String get healthUnitSteps => '步';

  @override
  String get healthUnitKm => 'km';

  @override
  String get healthUnitMinutes => '分钟';

  @override
  String get healthUnitGram => 'g';

  @override
  String get healthUnitMl => 'ml';

  @override
  String get healthUnitTimes => '次';

  @override
  String get healthUnitHours => '小时';

  @override
  String get healthTrendTabSport => '运动';

  @override
  String get healthTrendTabDiet => '饮食';

  @override
  String get healthTrendTabSleep => '睡眠';

  @override
  String get healthTrendLockedGroup => '数据积累中';

  @override
  String get healthSourceLitter => '如厕次数与停留时长由猫砂盆自动记录；没有设备时先绑定，不在报告里编造次数。';

  @override
  String get healthSourceVitals => '体重可以手动记一笔，体温由项圈上报；没有设备时先绑定。';

  @override
  String get healthSourceCamera => '呕吐、软便、抓挠、叫声由摄像头识别；没有设备时先绑定。';

  @override
  String get chartLegendTarget => '健康指标';

  @override
  String get chartLegendBelowRange => '低于健康指标';

  @override
  String healthTrendUnlockIn(int days) {
    return '再 $days 天解锁';
  }

  @override
  String get healthTrendPetFallback => '宠物';

  @override
  String healthTrendLast7Avg(
    String pet,
    String metric,
    String value,
    String unit,
  ) {
    return '过去 7 天，您的$pet的日均$metric达到 $value $unit。';
  }

  @override
  String healthTrendLast7Empty(String pet, String metric) {
    return '过去 7 天，您的$pet还没有$metric记录。';
  }

  @override
  String get weekdayMonShort => '一';

  @override
  String get weekdayTueShort => '二';

  @override
  String get weekdayWedShort => '三';

  @override
  String get weekdayThuShort => '四';

  @override
  String get weekdayFriShort => '五';

  @override
  String get weekdaySatShort => '六';

  @override
  String get weekdaySunShort => '日';

  @override
  String get healthTrendThisWeek => '本周平均';

  @override
  String get healthTrendLastWeek => '上周平均';

  @override
  String get healthTrendLongTerm => '12 周基线';

  @override
  String healthTrendAccumulating(int days, int total) {
    return '已记录 $days/$total 天，攒够 7 天才能和「平时」比';
  }

  @override
  String healthTrendAbnormalDays(int count) {
    return '$count 天低于平时';
  }

  @override
  String get healthReportEntryTitle => '健康报告';

  @override
  String get healthReportHeroHint => '看这段时间的变化、需要关注的事和下一步建议';

  @override
  String get healthNoPetTitle => '还没有宠物档案';

  @override
  String get healthNoPetBody => '添加宠物后，这里会显示它的健康趋势和健康报告。';

  @override
  String healthReportEntrySubtitle(int year, int days) {
    return '$year 年度报告 · 已记录 $days 天';
  }

  @override
  String get findingActivityDropLight => '活动比平时少';

  @override
  String get findingActivityDropHeavy => '活动明显偏少';

  @override
  String get findingIntakeDrop => '吃得比平时少';

  @override
  String get findingDualDrop => '吃动双降';

  @override
  String get findingSleepSurge => '睡眠明显变长';

  @override
  String get findingNightWaking => '夜里醒得多';

  @override
  String get findingMealSkip => '漏了一餐';

  @override
  String get findingLongStillness => '长时间没动';

  @override
  String get findingFenceExit => '出了围栏';

  @override
  String get findingNoIntake => '长时间没吃';

  @override
  String get findingGaitAsymmetry => '走路步态不对称';

  @override
  String get findingActivityUp => '活动比平时多';

  @override
  String get findingAllNormal => '各项都在平时范围内';

  @override
  String get findingNextDualDrop => '先确认出粮正常、项圈在线，再观察 24 小时；没有好转就去医院。';

  @override
  String get findingNextActivityHeavy => '连续 3 天不回升，建议咨询兽医并带上这份报告。';

  @override
  String get findingNextActivityLight => '可能只是今天没出门，陪它玩一会儿再观察。';

  @override
  String get findingNextIntakeDrop => '确认是否换粮、挑食或多宠共食；持续下降到第 3 天建议咨询兽医。';

  @override
  String get findingNextSleepSurge => '观察精神状态和活动量一起看，别只看睡眠时长。';

  @override
  String get findingNextNightWaking => '先排除发情、环境噪音和光线；连续两周建议做认知障碍筛查。';

  @override
  String get findingNextMealSkip => '确认出粮是否失败、粮仓是否有粮，再判断是不是食欲问题。';

  @override
  String get findingNextAllNormal => '按平常节奏继续记录就好。';

  @override
  String get findingNextActivityUp => '保持当前的活动节奏，注意别突然加量。';

  @override
  String get findingLevelUrgent => '异常';

  @override
  String get findingLevelWatch => '需注意';

  @override
  String get findingLevelNormal => '正常';

  @override
  String findingConsecutiveDays(int days) {
    return '连续 $days 天';
  }

  @override
  String findingCurrentOnly(String current) {
    return '今天 $current';
  }

  @override
  String findingLowerThanBaseline(
    String current,
    String baseline,
    int percent,
  ) {
    return '$current，平时 $baseline，低了 $percent%';
  }

  @override
  String findingHigherThanBaseline(
    String current,
    String baseline,
    int percent,
  ) {
    return '$current，平时 $baseline，高了 $percent%';
  }

  @override
  String get reportTitle => '健康报告';

  @override
  String get reportLoadFailed => '报告生成失败，请稍后重试';

  @override
  String get reportSectionOverview => '概览';

  @override
  String get reportSectionReason => '原因';

  @override
  String reportPeriodLabel(int y1, int m1, int y2, int m2) {
    return '$y1 年 $m1 月 – $y2 年 $m2 月';
  }

  @override
  String get reportCoverageTitle => '数据完整度';

  @override
  String reportStandardLabel(String family) {
    return '判定依据：$family（品种族）';
  }

  @override
  String get reportStandardFallback => '暂未收录该品种，按物种与年龄的通用区间判定';

  @override
  String reportVerdictAction(int count) {
    return '有 $count 项异常';
  }

  @override
  String reportVerdictWatch(int count) {
    return '有 $count 项需注意';
  }

  @override
  String get reportVerdictStable => '整体平稳，各项都在平时范围内';

  @override
  String get reportCurrentLabel => '本期';

  @override
  String get reportBaselineLabel => '平时';

  @override
  String get reportStandardMainLabel => '健康区间';

  @override
  String get reportNoData => '暂无数据';

  @override
  String get reportAvailabilityAccumulating => '数据积累中';

  @override
  String get reportAvailabilityLocked => '缺设备';

  @override
  String get reportAvailabilityEstimated => '估算';

  @override
  String get reportAvailabilityUnsupported => '暂不支持';

  @override
  String get reportConfidenceHigh => '高';

  @override
  String get reportConfidenceMedium => '中';

  @override
  String get reportConfidenceLow => '低';

  @override
  String reportConfidenceLabel(String level) {
    return '可信度：$level';
  }

  @override
  String get gapCollarOffline => '项圈离线';

  @override
  String get gapFeederOffline => '喂食器离线';

  @override
  String get gapNoBaseline => '基线不足';

  @override
  String get gapEstimatedIntake => '摄入为估算';

  @override
  String get gapMultiPet => '多宠共食';

  @override
  String get gapDeviceNotBound => '设备未绑定';

  @override
  String get gapUnsupportedSensor => '缺传感器';

  @override
  String get gapMissingWeight => '缺体重';

  @override
  String get reportVerdictInsufficient => '数据还不够做对比，先把这几天看住；攒够 7 天会给「比平时」的结论。';

  @override
  String get reportCenterTitle => '报告中心';

  @override
  String get reportCenterOpen => '查看报告';

  @override
  String dataCatalogRecordedDays(int days) {
    return '累计记录 $days 天';
  }

  @override
  String dataCatalogSource(String device) {
    return '来源：$device';
  }

  @override
  String get deviceCollar => '智能项圈';

  @override
  String get deviceFeeder => '智能喂食器';

  @override
  String get deviceFountain => '智能饮水机';

  @override
  String get deviceLitterBox => '智能猫砂盆';

  @override
  String get metricDetailPetFallback => '宠物';

  @override
  String get metricDetailSummaryTab => '摘要';

  @override
  String get metricDetailTrendTab => '趋势';

  @override
  String get metricDetailWeeklyTitle => '每周摘要';

  @override
  String get metricDetailMonthlyTitle => '月度摘要';

  @override
  String get metricDetailYearlyTitle => '年度摘要';

  @override
  String get metricDetailLast30Title => '最近 30 天';

  @override
  String get metricDetailHalfYearTitle => '最近半年';

  @override
  String get metricDetailOneYearTitle => '最近 1 年';

  @override
  String get metricDetailDailyAverage => '日均';

  @override
  String get metricDetailThisMonth => '本月';

  @override
  String get metricDetailLastMonth => '上月';

  @override
  String get metricDetailThisYear => '今年';

  @override
  String get metricDetailLastYear => '去年';

  @override
  String get metricDetailLast5Weeks => '5 周平均';

  @override
  String get monthJanShort => '1月';

  @override
  String get monthFebShort => '2月';

  @override
  String get monthMarShort => '3月';

  @override
  String get monthAprShort => '4月';

  @override
  String get monthMayShort => '5月';

  @override
  String get monthJunShort => '6月';

  @override
  String get monthJulShort => '7月';

  @override
  String get monthAugShort => '8月';

  @override
  String get monthSepShort => '9月';

  @override
  String get monthOctShort => '10月';

  @override
  String get monthNovShort => '11月';

  @override
  String get monthDecShort => '12月';

  @override
  String get metricDetailLast3Months => '最近 3 个月';

  @override
  String get metricDetailPrior9Months => '之前 9 个月';

  @override
  String get metricDetailPrior21Weeks => '21 周平均';

  @override
  String metricDetailWeekSentence(
    String pet,
    String metric,
    String value,
    String unit,
  ) {
    return '过去 7 天，您的$pet的日均$metric达到 $value $unit。';
  }

  @override
  String metricDetailMonthUp(
    String pet,
    String metric,
    String amount,
    String unit,
  ) {
    return '您的$pet本月日均$metric比上个月多 $amount $unit。';
  }

  @override
  String metricDetailMonthDown(
    String pet,
    String metric,
    String amount,
    String unit,
  ) {
    return '您的$pet本月日均$metric比上个月少 $amount $unit。';
  }

  @override
  String metricDetailMonthSame(String pet, String metric) {
    return '您的$pet本月日均$metric和上个月相仿。';
  }

  @override
  String metricDetailYearUp(
    String pet,
    String metric,
    String amount,
    String unit,
  ) {
    return '平均而言，您的$pet今年的$metric比去年多 $amount $unit。';
  }

  @override
  String metricDetailYearDown(
    String pet,
    String metric,
    String amount,
    String unit,
  ) {
    return '平均而言，您的$pet今年的$metric比去年少 $amount $unit。';
  }

  @override
  String metricDetailYearSame(String pet, String metric) {
    return '平均而言，您的$pet今年的$metric和去年相仿。';
  }

  @override
  String metricDetailLast30Sentence(
    String pet,
    String metric,
    String value,
    String unit,
  ) {
    return '过去 30 天，您的$pet的日均$metric为 $value $unit。';
  }

  @override
  String metricDetailHalfYearUp(String pet, String metric) {
    return '您的$pet过去 5 周的日均$metric比之前 21 周有所上升。';
  }

  @override
  String metricDetailHalfYearDown(String pet, String metric) {
    return '您的$pet过去 5 周的日均$metric比之前 21 周有所下降。';
  }

  @override
  String metricDetailHalfYearSame(String pet, String metric) {
    return '您的$pet过去 5 周的日均$metric和之前 21 周相仿。';
  }

  @override
  String metricDetailQuarterUp(String pet, String metric) {
    return '您的$pet最近 3 个月的日均$metric比之前 9 个月有所上升。';
  }

  @override
  String metricDetailQuarterDown(String pet, String metric) {
    return '您的$pet最近 3 个月的日均$metric比之前 9 个月有所下降。';
  }

  @override
  String metricDetailQuarterSame(String pet, String metric) {
    return '您的$pet最近 3 个月的日均$metric和之前 9 个月相仿。';
  }

  @override
  String metricDetailLastYearSentence(
    String pet,
    String metric,
    String value,
    String unit,
  ) {
    return '过去 1 年，您的$pet的日均$metric为 $value $unit。';
  }

  @override
  String get metricDetailNoData => '还没有足够记录';

  @override
  String get metricDetailRecord => '记一笔';

  @override
  String get metricDetailWeek => '周';

  @override
  String get metricDetailMonth => '月';

  @override
  String get metricDetailYear => '年';

  @override
  String get metricDetailDefinitionTitle => '这一项怎么来的';

  @override
  String get metricDetailBoundaryActivity =>
      '边界：项圈离线或没戴的时段不算进统计；缺的时段会标出来，不会按 0 处理。';

  @override
  String get metricDetailBoundaryIntake =>
      '边界：碗内余量由重量变化推算，湿粮、多宠共食、碗被拱翻都会影响精度，所以摄入是估算值。';

  @override
  String get statusTitle => '今日状态';

  @override
  String get statusD1 => '今天很精神：动够了、吃得正常，没有异常。';

  @override
  String get statusD2 => '一切正常，今天比较安静。';

  @override
  String get statusD3 => '今天动得比平时少，先看看吃饭和睡觉是否正常。';

  @override
  String get statusD4 => '今天比平时少动了不少，先观察一天。';

  @override
  String get statusD5 => '这两天吃得少、动得也少，观察 24 小时，没好转就去医院。';

  @override
  String get statusD6 => '走路有点不对称，可能有疼痛，建议让医生看一下。';

  @override
  String get statusD7 => '有情况需要马上处理，先看定位和最后更新时间。';

  @override
  String get statusD8 => '昨晚醒了好几次，可能不舒服，也可能作息乱了。';

  @override
  String get statusInsufficient => '还看不出状态：数据不足 7 天，先把今天记完。';

  @override
  String get healthMetricNightAwake => '夜醒次数';

  @override
  String get healthMetricFeedingSpeed => '进食速度';

  @override
  String get healthMetricWaterCount => '饮水次数';

  @override
  String get healthMetricGait => '步态对称性';

  @override
  String get healthMetricLitter => '如厕次数';

  @override
  String get healthMetricLitterDuration => '如厕时长';

  @override
  String get healthMetricUrine => '尿团数';

  @override
  String get healthMetricStool => '排便次数';

  @override
  String get healthUnitGramPerMin => 'g/min';

  @override
  String get healthUnitPercent => '%';

  @override
  String get healthUnitPieces => '个';

  @override
  String get healthTrendTabExcretion => '如厕';

  @override
  String get healthTrendStandard => '健康区间';

  @override
  String metricStandardLine(String min, String max, String unit) {
    return '健康区间 $min–$max $unit';
  }

  @override
  String metricBelowStandard(String gap, String unit) {
    return '偏低 $gap $unit';
  }

  @override
  String get metricAboveStandard => '偏高';

  @override
  String get metricWithinStandard => '正常';

  @override
  String get findingBelowStandard => '活动量低于健康区间';

  @override
  String get findingNextBelowStandard => '每天增加 15–20 分钟活动，分 2–3 次完成；两周后复查这条趋势。';

  @override
  String reportCenterCoverage(int covered, int period) {
    return '有效 $covered/$period 天';
  }

  @override
  String reportAdviceActivity(String metric, String gap, String unit) {
    return '「$metric」比健康区间低 $gap $unit：本周每天多安排 10–15 分钟散步或互动，拆成 2–3 次，下周再看这条趋势。';
  }

  @override
  String reportAdviceSleep(String metric, String gap, String unit) {
    return '「$metric」比健康区间少 $gap $unit：先查夜间是否被打断（环境噪音、起夜次数），连续一周偏少再咨询兽医。';
  }

  @override
  String reportAdviceIntake(String metric, String gap, String unit) {
    return '「$metric」比健康区间少 $gap $unit：先确认粮量、换粮或剩粮情况，别急着加餐。';
  }

  @override
  String reportAdviceExcretion(String metric, String gap, String unit) {
    return '「$metric」偏少 $gap $unit：结合饮水量一起看，连续两天异常再考虑就医。';
  }

  @override
  String reportSpanTitle(String span) {
    return '$span';
  }

  @override
  String get reportSpanYear => '这一年怎么样';

  @override
  String get reportSpanHalfYear => '近半年怎么样';

  @override
  String get reportSpanQuarter => '近 3 个月怎么样';

  @override
  String get reportSpanMonth => '近 30 天怎么样';

  @override
  String get reportSpanWeek => '近 7 天怎么样';

  @override
  String reportComplianceHeadline(int rate) {
    return '有记录的日子里，$rate% 的时间处于健康区间。';
  }

  @override
  String get reportStatOngoing => '项一直没达标';

  @override
  String get reportStatEvents => '次事件记录';

  @override
  String get reportStatWell => '项做得不错';

  @override
  String get reportStatDays => '天有记录';

  @override
  String get reportOngoingTitle => '一直没达标';

  @override
  String reportOngoingDetail(int recorded, int below, int streak) {
    return '记录了 $recorded 天，其中 $below 天偏低，连续最长 $streak 天';
  }

  @override
  String get reportWellDoneTitle => '做得不错';

  @override
  String reportWellDoneDetail(int rate) {
    return '达标率 $rate%';
  }

  @override
  String get reportEventsTitle => '异常记录';

  @override
  String get reportEventsEmpty => '这段时间没有触发异常，保持现在的节奏就好。';

  @override
  String reportEventsCount(int count) {
    return '共 $count 次';
  }

  @override
  String reportTitleYear(int year) {
    return '$year 年度报告';
  }

  @override
  String get reportTitleHalfYear => '近半年报告';

  @override
  String get reportTitleQuarter => '近 3 个月报告';

  @override
  String get reportTitleMonth => '近 30 天报告';

  @override
  String get reportTitleWeek => '近 7 天报告';

  @override
  String reportCenterNeedDays(int days) {
    return '再记录 $days 天即可生成第一份报告';
  }

  @override
  String get reportSpanBiennium => '近 2 年怎么样';

  @override
  String reportSpanSnapshot(int days) {
    return '近 $days 天记录';
  }

  @override
  String get reportTitleBiennium => '近 2 年报告';

  @override
  String reportPresetLastDays(int days) {
    return '近 $days 天';
  }

  @override
  String reportPresetLastMonths(int months) {
    return '近 $months 个月';
  }

  @override
  String reportPresetLastYears(int years) {
    return '近 $years 年';
  }

  @override
  String reportDayRange(int m1, int d1, int m2, int d2) {
    return '$m1 月 $d1 日 – $m2 月 $d2 日';
  }

  @override
  String reportCoverDevices(int count) {
    return '$count 台设备';
  }

  @override
  String reportCoverAccuracy(int covered, int total) {
    return '有效 $covered/$total 天';
  }

  @override
  String reportConclusionAction(int count, int month, int day) {
    return '这段时间有 $count 次需要马上处理的情况，最近一次在 $month 月 $day 日';
  }

  @override
  String reportConclusionWatch(String names) {
    return '$names明显偏离健康区间；其余各项没有持续偏离';
  }

  @override
  String get reportConclusionWatchSoft => '没有持续偏离的项，但偏离的天数偏多';

  @override
  String get reportConclusionStable => '没有持续偏离的项，记录基本都在健康区间';

  @override
  String get reportConclusionSnapshot => '本期有需要留意的记录';

  @override
  String reportEvidence(int days, int devices, String standard) {
    return '基于 $days 天记录，$devices 台设备，判定依据：$standard';
  }

  @override
  String reportEvidenceFallback(int days, int devices) {
    return '基于 $days 天记录，$devices 台设备，判定依据：通用区间';
  }

  @override
  String get reportStatOutOfRange => '项偏离区间';

  @override
  String get reportStatInRange => '处于区间';

  @override
  String get reportCardFocus => '关注项';

  @override
  String get reportFocusEmpty => '这段时间没有需要特别关注的项';

  @override
  String reportFocusAllGood(String names) {
    return '做得不错：$names';
  }

  @override
  String reportHighlightEvent(String metric, String date) {
    return '$metric（$date）';
  }

  @override
  String reportHighlightEventFact(String value, String unit, String baseline) {
    return '当时 $value $unit，平时 $baseline $unit';
  }

  @override
  String reportHighlightBelowFact(
    int days,
    int below,
    String min,
    String unit,
  ) {
    return '$days 天里有 $below 天低于 $min $unit';
  }

  @override
  String reportHighlightAboveFact(
    int days,
    int above,
    String max,
    String unit,
  ) {
    return '$days 天里有 $above 天高于 $max $unit';
  }

  @override
  String reportHighlightStreak(int streak) {
    return '连续 $streak 天';
  }

  @override
  String get reportChangeColumnPrevious => '上一期';

  @override
  String get reportChangeColumnYearAgo => '去年同期';

  @override
  String reportChangeUp(int rate) {
    return '↑ $rate%';
  }

  @override
  String reportChangeDown(int rate) {
    return '↓ $rate%';
  }

  @override
  String get reportChangeFlat => '基本持平';

  @override
  String get reportChangeNoPrevious => '上一期数据不够，先不做对比';

  @override
  String reportChangeRhythmTitle(String metric) {
    return '$metric的节奏';
  }

  @override
  String get reportChangeRhythmHint => '每根柱是一个时间段的均值，横带是健康区间';

  @override
  String get reportRhythmEmpty => '这段时间没有触发异常';

  @override
  String reportRhythmTotal(int count) {
    return '共 $count 次';
  }

  @override
  String get reportRhythmRecent => '最近几次';

  @override
  String reportRhythmAll(int count) {
    return '查看全部 $count 次';
  }

  @override
  String get reportDimSport => '运动';

  @override
  String get reportDimDiet => '饮食';

  @override
  String get reportDimSleep => '睡眠';

  @override
  String get reportDimExcretion => '如厕';

  @override
  String reportDimRate(int rate) {
    return '达标 $rate%';
  }

  @override
  String reportDimOnTrack(int total, int onTrack) {
    return '$total 项里 $onTrack 项在范围内';
  }

  @override
  String get reportDimNoStandard => '这一类暂不做区间判定';

  @override
  String get reportDimAccumulating => '数据积累中';

  @override
  String get reportCardAnalysis => '分析与建议';

  @override
  String get reportAdviceSection => '建议';

  @override
  String get reportAdviceStable => '保持现在的作息和饮食节奏，不用额外调整。';

  @override
  String reportAnalysisShort(int need) {
    return '记录还没满 $need 天，先看单日变化；满 $need 天再判断持续偏离。';
  }

  @override
  String reportAnalysisOngoing(String names) {
    return '这期没达标的主要是$names。';
  }

  @override
  String reportAnalysisOngoingGood(String names, String goodNames) {
    return '这期没达标的主要是$names；$goodNames没有持续偏低。';
  }

  @override
  String reportAnalysisSlipping(String names) {
    return '没有持续未达标的项，但$names的达标率偏低，已经在观察范围。';
  }

  @override
  String get reportAnalysisNoOngoing => '没有持续未达标的项。';

  @override
  String reportAnalysisNoOngoingGood(String goodNames) {
    return '没有持续未达标的项，$goodNames也没有持续偏低。';
  }

  @override
  String get reportAnalysisEventsNone => '本期没有触发异常。';

  @override
  String reportAnalysisEventsSame(String type) {
    return '异常都是$type。';
  }

  @override
  String reportAnalysisEventsMixed(String type, int topCount) {
    return '异常以$type为主（$topCount 次）。';
  }

  @override
  String reportAnalysisEventWindow(int month1, int day1, int month2, int day2) {
    return '集中在 $month1 月 $day1 日到 $month2 月 $day2 日。';
  }

  @override
  String reportAnalysisEventWindowDay(int month, int day) {
    return '集中在 $month 月 $day 日。';
  }

  @override
  String reportAnalysisLinkHigh(String metric) {
    return '$metric大部分时间仍在区间内，更像几次短期低谷，先按关注项观察。';
  }

  @override
  String reportAnalysisLinkLow(String metric) {
    return '$metric有一半时间不在区间内，异常和它是同一条线。';
  }

  @override
  String reportAdviceUrgentFirst(String type) {
    return '先处理$type：按上面关注项里的下一步做，稳定后再调整其他指标。';
  }

  @override
  String get reportAdviceObserveEvents => '这几次异常先观察 3 天，活动、进食和精神状态一起看；没有好转再就医。';

  @override
  String get reportAdviceShortObserve =>
      '先观察 3 天：活动、进食和精神状态一起看；出现持续不吃或精神差，直接就医。';

  @override
  String reportAdviceReview(String metric) {
    return '两周后再看这份报告，确认$metric有没有回升。';
  }

  @override
  String get reportAdviceReviewStable => '下个周期再看一次，确认是否一直稳定。';

  @override
  String get reportAdviceReviewAfterDays => '等记录满两周后再看这份报告，判断是否持续偏低。';

  @override
  String reportAdviceAbove(String metric) {
    return '「$metric」高于健康区间：先复核这几天的记录，连续一周偏高再咨询兽医。';
  }

  @override
  String get reportAdviceRecordCta => '去记录今天';

  @override
  String get reportMetricPageTitle => '分项解读';

  @override
  String reportMetricCompliance(int recorded, int inRange) {
    return '$recorded 天里 $inRange 天处于健康区间';
  }

  @override
  String get reportMetricDistribution => '这段时间的分布';

  @override
  String get reportMetricBelow => '低于下限';

  @override
  String get reportMetricInRange => '在范围内';

  @override
  String get reportMetricAbove => '高于上限';

  @override
  String reportDays(int days) {
    return '$days 天';
  }

  @override
  String get reportBucketDay => '天';

  @override
  String get reportBucketWeek => '周';

  @override
  String get reportBucketMonth => '月';

  @override
  String reportMetricSeriesTitle(String bucket) {
    return '按$bucket看';
  }

  @override
  String get reportMetricNoStandard => '这一项只看变化，不做区间判定';

  @override
  String get reportMetricNoData => '这段时间没有这一项的记录';

  @override
  String get reportDimensionPageTitle => '维度解读';

  @override
  String reportDimensionConclusion(String name, int total, int onTrack) {
    return '$name：$total 项里 $onTrack 项处于健康区间';
  }

  @override
  String reportDimensionNoRate(int need) {
    return '还不满 $need 天，先看单日记录';
  }

  @override
  String get reportEventsPageTitle => '异常记录';

  @override
  String get reportEventsPageEmpty => '这段时间没有触发异常';

  @override
  String reportEventContinuous(int days) {
    return '连续 $days 天';
  }

  @override
  String reportDayMonth(int month, int day) {
    return '$month 月 $day 日';
  }

  @override
  String reportMonthYear(int month, int year) {
    return '$year 年 $month 月';
  }

  @override
  String get healthMetricCalories => '活动热量';

  @override
  String get healthMetricBodyTemp => '体温';

  @override
  String get healthMetricWeight => '体重';

  @override
  String get healthMetricVomit => '呕吐';

  @override
  String get healthMetricLooseStool => '软便';

  @override
  String get healthMetricVocalization => '叫声';

  @override
  String get healthMetricScratch => '抓挠';

  @override
  String get healthUnitKcal => '千卡';

  @override
  String get healthUnitCelsius => '℃';

  @override
  String get healthUnitKg => 'kg';

  @override
  String get deviceCamera => '摄像头';

  @override
  String get deviceManual => '手动记录';

  @override
  String get reportDimVitals => '体征';

  @override
  String reportBehaviorAvg(String value, String unit, String baseline) {
    return '日均 $value $unit（平时 $baseline）';
  }

  @override
  String reportBehaviorTotal(int total, String unit) {
    return '合计 $total $unit';
  }

  @override
  String get reportBehaviorNone => '这段时间没有拍到异常';

  @override
  String reportAdviceWeight(String metric, String gap, String unit) {
    return '「$metric」与健康区间差 $gap $unit：先确认档案里的体重和最近一次称重，再决定要不要调饮食。';
  }

  @override
  String get findingVomit => '呕吐';

  @override
  String get findingLooseStool => '软便';

  @override
  String get findingFever => '体温偏高';

  @override
  String get findingScratchIncrease => '抓挠明显增多';

  @override
  String get findingVocalizationSpike => '叫声明显增多';

  @override
  String get findingNextVomit => '记录呕吐的次数与时间；连续两天或伴随不吃，直接就医。';

  @override
  String get findingNextLooseStool => '先看是否换粮；连续两天软便或带血，直接就医。';

  @override
  String get findingNextFever => '复测体温并观察精神与饮水；持续偏高或精神差，直接就医。';

  @override
  String get findingNextScratch => '检查皮肤、耳朵与跳蚤；连续三天抓挠不减，直接就医。';

  @override
  String get findingNextVocalization => '先确认是否独处时间变长或环境有变化；持续三天再考虑行为咨询。';

  @override
  String get healthTrendTabVitals => '体征';

  @override
  String get healthTrendTabCamera => '摄像头';

  @override
  String get weightRecordTitle => '记录体重';

  @override
  String get weightRecordHint => '体重只能手动填写；同一天记多次以最后一次为准。';

  @override
  String get weightRecordSave => '保存';

  @override
  String get metricDetailBoundaryVital =>
      '体温由项圈红外测得，运动后、天热或刚睡醒时会偏高；体重由用户手动填写，反映的是当天最后一次称重。';

  @override
  String get metricDetailBoundaryCamera =>
      '由摄像头抓拍 / 麦克风识别；光线暗、被遮挡或宠物不在画面里会漏拍，漏拍不代表没发生。';

  @override
  String get metricDetailBoundaryCalories =>
      '按当天步数与体重推算，品种消耗取的是均值；只适合看趋势，不适合逐日比对。';

  @override
  String get deviceHomeTitle => '设备';

  @override
  String get deviceHomeManage => '管理';

  @override
  String get deviceHomeAllDevices => '全部设备';

  @override
  String deviceHomeGeneration(int generation) {
    return '第 $generation 代';
  }

  @override
  String get deviceHomeCommon => '常用功能';

  @override
  String get deviceHomeAllFunctions => '全部功能';

  @override
  String get deviceHomeFirmware => '固件更新';

  @override
  String get deviceHomeFirmwareLatest => '已是最新';

  @override
  String get deviceHomeFirmwareChecking => '检查中…';

  @override
  String get deviceHomeFirmwareNew => '新';

  @override
  String get deviceHomeNotifications => '通知设置';

  @override
  String get deviceHomeOn => '已开启';

  @override
  String get deviceHomeOff => '已关闭';

  @override
  String get deviceHomeAddDevice => '添加设备';

  @override
  String deviceHomeStatusWithTime(String status, String time) {
    return '$status，$time上报';
  }

  @override
  String get deviceHomeEmptyTitle => '还没有设备';

  @override
  String get deviceHomeEmptyBody => '添加后，这里会变成它的主页';

  @override
  String get deviceHomeEmptySupport => '支持项圈、喂食器、饮水机、猫砂盆、摄像头';

  @override
  String get deviceHomeLoadFailed => '设备列表加载失败';

  @override
  String get deviceHomeRetry => '重试';

  @override
  String get deviceHomeMetricLocation => '定位';

  @override
  String get deviceHomeMetricFences => '围栏';

  @override
  String get deviceHomeMetricTemperature => '体温';

  @override
  String get deviceHomeMetricFeedStock => '余粮';

  @override
  String get deviceHomeMetricFedToday => '今日出粮';

  @override
  String get deviceHomeMetricFeedTimes => '今日喂食';

  @override
  String get deviceHomeMetricWater => '水量';

  @override
  String get deviceHomeMetricWaterTemp => '水温';

  @override
  String get deviceHomeMetricWaterQuality => '水质';

  @override
  String get deviceHomeMetricStatus => '状态';

  @override
  String get deviceHomeMetricFirmware => '固件';

  @override
  String get deviceHomeMetricLastReport => '最近上报';

  @override
  String get deviceHomeSettingsHint => '固件、通知与解绑';

  @override
  String get deviceHomeCommerceTitle => '耗材与服务';

  @override
  String get deviceHomeCommerceRecommend => '推荐';

  @override
  String get deviceHomeCommerceView => '去看看';

  @override
  String get deviceHomeCommerceBuy => '购买';

  @override
  String get deviceHomeCommerceRenew => '续费';

  @override
  String deviceHomeCommerceRemaining(int percent, int days) {
    return '剩余 $percent%，约 $days 天';
  }

  @override
  String deviceHomeCommerceRemainingDays(int days) {
    return '剩余 $days 天';
  }

  @override
  String get deviceHomeCommerceMockToast => '演示入口，购买与跳转暂未接入';

  @override
  String get deviceHomeCommerceConsumableCollar => '项圈保护套';

  @override
  String get deviceHomeCommerceConsumableFeeder => '干燥剂';

  @override
  String get deviceHomeCommerceConsumableWater => '滤芯';

  @override
  String get deviceHomeCommerceConsumableLitter => '除臭盒';

  @override
  String get deviceHomeCommerceConsumableCamera => '云存储';

  @override
  String deviceHomeCommerceNextGen(String product) {
    return '$product 2 代';
  }

  @override
  String get deviceHomeCommerceCollarPromoDetail => '轻 18%，续航 7 天';

  @override
  String get deviceHomeCommerceFeederPromoDetail => '双仓设计，出差也不怕';

  @override
  String get deviceHomeCommerceLitterPromoDetail => '自动打包，少闻一点';

  @override
  String get deviceHomeCommerceWaterPromo => 'UV 杀菌模块';

  @override
  String get deviceHomeCommerceWaterPromoDetail => '加装 UV，减少细菌滋生';

  @override
  String get deviceHomeCommerceCameraPromo => 'AI 看护会员';

  @override
  String get deviceHomeCommerceCameraPromoDetail => '异常行为自动标记，回看 30 天';

  @override
  String deviceHomeFenceCount(int count) {
    return '$count 个';
  }

  @override
  String get deviceHomeFenceNone => '未设置';

  @override
  String get deviceHomeLocated => '已定位';

  @override
  String get deviceHomeNotLocated => '未定位';

  @override
  String get deviceHomeActionLocate => '实时定位';

  @override
  String get deviceHomeActionTrack => '运动轨迹';

  @override
  String get deviceHomeActionFence => '安全围栏';

  @override
  String get deviceHomeActionTemperature => '当前体温';

  @override
  String get deviceHomeActionSettings => '设备设置';

  @override
  String get deviceHomeActionFeedNow => '立即喂食';

  @override
  String get deviceHomeActionFeedPlan => '喂食计划';

  @override
  String get deviceHomeActionFeedRecords => '喂食记录';

  @override
  String get deviceHomeActionVoice => '语音对讲';

  @override
  String get deviceHomeActionWaterDetail => '水位与清洁';

  @override
  String get deviceHomeActionWaterRecords => '饮水记录';

  @override
  String get deviceHomeActionLitterClean => '清理猫砂';

  @override
  String get deviceHomeActionLitterPlans => '清洁计划';

  @override
  String get deviceHomeActionLitterRecords => '如厕记录';

  @override
  String get deviceHomeActionLive => '实时画面';

  @override
  String get deviceHomeActionMessages => '消息';

  @override
  String get deviceProductCollar => '毛球项圈';

  @override
  String get deviceProductFeeder => '毛球喂食器';

  @override
  String get deviceProductFountain => '毛球饮水机';

  @override
  String get deviceProductLitter => '毛球猫砂盆';

  @override
  String get deviceProductCamera => '毛球摄像头';

  @override
  String get deviceHomeNoFirmware => '检查更新';

  @override
  String get deviceProductUnknown => '毛球设备';

  @override
  String get deviceHomeUnitTimes => '次';

  @override
  String get deviceHomeBattery => '电量';

  @override
  String get deviceHomeActionPlayback => '回看';

  @override
  String get deviceHomeActionAi => 'AI 看护';

  @override
  String get metricStatusNormal => '正常';

  @override
  String get metricStatusImproving => '明显提升';

  @override
  String get metricStatusLow => '偏低';

  @override
  String get metricStatusClearlyLow => '明显偏低';

  @override
  String get metricStatusHigh => '偏高';

  @override
  String get metricStatusClearlyHigh => '明显偏高';

  @override
  String metricStatusImprovingDetail(int rate) {
    return '比平时多 $rate%';
  }

  @override
  String healthRangeOneSided(String min, String unit) {
    return '健康区间 $min $unit以上';
  }

  @override
  String healthEvidence(String basis) {
    return '判定依据：$basis';
  }

  @override
  String get dailyGoalTitle => '每日目标';

  @override
  String get dailyGoalHint => '目标是你希望它每天做到的；是否健康看的是健康区间，两者互不影响。';

  @override
  String dailyGoalSuggested(String value) {
    return '建议 $value（健康区间下限）';
  }

  @override
  String get dailyGoalUseSuggested => '用建议值';

  @override
  String get dailyGoalSave => '保存';

  @override
  String get dailyGoalUpdated => '目标已更新';

  @override
  String get dailyGoalInvalid => '目标需要大于 0';

  @override
  String dailyGoalButton(String value) {
    return '目标 $value';
  }

  @override
  String get dailyGoalEntry => '健康目标';

  @override
  String get dailyGoalEntrySub => '步数、距离、活动时长、进食、饮水、睡眠的每日目标';

  @override
  String get dailyGoalNoStandard => '这一项还没有健康区间，先不设目标';

  @override
  String get goalEmpty => '还没有设置每日目标';

  @override
  String get dailyGoalAdjust => '调整';

  @override
  String get healthAgeYoung => '幼年';

  @override
  String get healthAgeAdult => '成年';

  @override
  String get healthAgeSenior => '老年';

  @override
  String get healthBasisGeneric => '通用区间';

  @override
  String get deviceHomePetBinding => '绑定宠物';

  @override
  String get deviceHomePetUnbound => '未绑定';

  @override
  String get deviceHomePetUnknown => '已绑定宠物';

  @override
  String get deviceHomePetChange => '更换';

  @override
  String get deviceHomePetBind => '去绑定';

  @override
  String healthRangeAboveValue(String min, String unit) {
    return '$min $unit以上';
  }

  @override
  String get reportValueNone => '—';

  @override
  String reportCoverPeriod(String range, String devices) {
    return '$range，$devices';
  }

  @override
  String reportNextStep(String step) {
    return '下一步：$step';
  }

  @override
  String reportFocusEmptyClean(int days) {
    return '$days 天记录里没有持续偏离健康区间的项，也没有触发异常事件';
  }

  @override
  String reportFocusEmptyInsufficient(int days, int need) {
    return '只记录了 $days 天，满 $need 天才判断持续偏离';
  }

  @override
  String get reportConclusionSnapshotNoEvents => '本期没有触发异常';

  @override
  String get reportCardOverview => '全貌';

  @override
  String get reportOverviewDimensions => '各维度';

  @override
  String get reportOverviewChange => '和上一期比';

  @override
  String get reportOverviewRhythm => '异常记录';

  @override
  String get reportOverviewCamera => '摄像头看到的';

  @override
  String reportChangePair(String current, String previous) {
    return '本期 $current，上一期 $previous';
  }

  @override
  String get reportPresetAll => '全部';

  @override
  String reportSpanLocked(int days) {
    return '满 $days 天可选';
  }

  @override
  String reportCenterAdaptive(int days) {
    return '已有 $days 天记录';
  }

  @override
  String get reportCenterEmptyTitle => '还没有可生成的报告';

  @override
  String get reportEmptyNoRecords => '记录步数、进食或睡眠后，就能生成这段时间的报告';

  @override
  String get reportEventsFilteredEmpty => '这段时间没有记录';

  @override
  String reportMetricCardTitle(String metric, String span) {
    return '$metric：$span';
  }

  @override
  String reportMetricComplianceShort(int days, int need) {
    return '只记录了 $days 天，先看趋势；满 $need 天再谈达标率';
  }

  @override
  String reportMetricConclusion(String base, String change) {
    return '$base，$change';
  }

  @override
  String reportCardFocusCount(int count) {
    return '最该看的 $count 项';
  }

  @override
  String reportDimAvgOnTrack(int total, int onTrack) {
    return '$total 项里 $onTrack 项本期均值在范围内';
  }

  @override
  String reportMetricChangeSummary(String change) {
    return '比上一期 $change';
  }

  @override
  String get reportRetry => '重试';

  @override
  String get reportEmptyTitle => '这段时间还没有记录';

  @override
  String get reportCenterFull => '记录完整，没有缺口';

  @override
  String get reportChangeVsPrevious => '比上一期';

  @override
  String reportAnalysisEventsFocus(String type, int count) {
    return '异常里最该先看的是$type（$count 次）。';
  }

  @override
  String reportAnalysisLinkUrgent(String metric) {
    return '$metric整期大部分时间仍在区间内，异常没有拖低整期达标率，先按关注项处理。';
  }
}
