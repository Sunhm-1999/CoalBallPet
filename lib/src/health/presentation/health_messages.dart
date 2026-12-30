import '../../config/app_config.dart';
import '../domain/health_models.dart';
import '../domain/health_summary_models.dart';
import '../domain/health_trend_models.dart';

const List<String> _enMonthShort = <String>[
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

const List<String> _enMonthLong = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const List<String> _zhWeekday = <String>['一', '二', '三', '四', '五', '六', '日'];

const List<String> _enWeekdayShort = <String>[
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

/// 健康页专属文案目录。
///
/// 健康页是这次新做的独立模块，App 现有 l10n 没有覆盖这些新组件，所以把
/// 本页文案集中在这里，按 App 语言给出中 / 英两份，不在 Widget 里散写三目。
final class HealthMessages {
  const HealthMessages(this.language);

  final AppLanguage language;

  bool get _en => language == AppLanguage.english;

  String get healthSummary => _en ? 'Health summary' : '健康摘要';
  String get viewDetails => _en ? 'View details' : '查看详情';
  String summaryIntro(String petName, HealthSummaryPeriod period) {
    final name = petName.isEmpty ? (_en ? 'Your pet' : '宠物') : petName;
    return switch (period) {
      HealthSummaryPeriod.week =>
        _en
            ? 'Daily averages for $name over the last 7 days, compared with last week:'
            : '$name近 7 天的日均数据，较上周变化如下：',
      HealthSummaryPeriod.month =>
        _en
            ? 'Daily averages for $name over the last 30 days, compared with last month:'
            : '$name近 30 天的日均数据，较上月变化如下：',
      HealthSummaryPeriod.year =>
        _en
            ? 'Daily averages for $name over the last 12 months, compared with the same period last year:'
            : '$name近 12 个月的日均数据，较去年同期变化如下：',
    };
  }

  String summaryWindowValue(HealthSummaryPeriod period) => switch (period) {
    HealthSummaryPeriod.week => '7',
    HealthSummaryPeriod.month => '30',
    HealthSummaryPeriod.year => '12',
  };

  String summaryWindowUnit(HealthSummaryPeriod period) => switch (period) {
    HealthSummaryPeriod.week => _en ? 'days' : '天',
    HealthSummaryPeriod.month => _en ? 'days' : '天',
    HealthSummaryPeriod.year => _en ? 'months' : '个月',
  };

  String get summaryAverageLabel => _en ? 'Daily average' : '日均值';

  String summaryComparisonLabel(HealthSummaryPeriod period) => switch (period) {
    HealthSummaryPeriod.week => _en ? 'vs last week' : '较上周',
    HealthSummaryPeriod.month => _en ? 'vs last month' : '较上月',
    HealthSummaryPeriod.year => _en ? 'vs same period last year' : '较去年同期',
  };

  String get summaryLoading => _en ? 'Loading health summary…' : '正在加载健康摘要…';
  String get summaryLoadFailed =>
      _en ? 'Could not load the health summary.' : '健康摘要加载失败，请重试。';
  String get summaryEmpty =>
      _en ? 'Not enough history to compare yet.' : '暂无可对比的历史数据。';

  String summaryMetricLabel(HealthSummaryMetricKind kind) => switch (kind) {
    HealthSummaryMetricKind.activeMinutes => _en ? 'Active time' : '活动时长',
    HealthSummaryMetricKind.steps => _en ? 'Step count' : '步数',
    HealthSummaryMetricKind.foodGrams => _en ? 'Food intake' : '进食量',
    HealthSummaryMetricKind.waterMl => _en ? 'Water intake' : '饮水量',
    HealthSummaryMetricKind.sleepMinutes => _en ? 'Sleep duration' : '睡眠时长',
  };

  String summaryMetricComparison(
    HealthSummaryMetric metric,
    HealthSummaryPeriod period,
  ) {
    if (metric.previous == 0) {
      return _en ? 'No prior data to compare' : '暂无上期数据';
    }
    final baseline = _summaryComparisonBaseline(period);
    final label = summaryMetricLabel(metric.kind);
    final delta = metric.current - metric.previous;
    final magnitude = _summaryMagnitude(metric.kind, delta);
    if (magnitude == 0) {
      return _en
          ? 'Average ${label.toLowerCase()} is unchanged vs $baseline'
          : '环比$baseline平均$label持平';
    }
    final amount = _summaryDeltaAmount(metric.kind, magnitude);
    if (_en) {
      final verb = delta > 0 ? 'increased by' : 'decreased by';
      return 'Average ${label.toLowerCase()} $verb $amount vs $baseline';
    }
    final verb = switch (metric.kind) {
      HealthSummaryMetricKind.activeMinutes => delta > 0 ? '上升' : '下降',
      _ => delta > 0 ? '增加' : '减少',
    };
    return '环比$baseline平均$label$verb$amount';
  }

  String _summaryComparisonBaseline(HealthSummaryPeriod period) =>
      switch (period) {
        HealthSummaryPeriod.week => _en ? 'last week' : '上周',
        HealthSummaryPeriod.month => _en ? 'last month' : '上月',
        HealthSummaryPeriod.year => _en ? 'the same period last year' : '去年同期',
      };

  double _summaryMagnitude(HealthSummaryMetricKind kind, double delta) {
    final absolute = delta.abs();
    return switch (kind) {
      HealthSummaryMetricKind.foodGrams => (absolute * 10).round() / 10,
      HealthSummaryMetricKind.activeMinutes ||
      HealthSummaryMetricKind.steps ||
      HealthSummaryMetricKind.waterMl ||
      HealthSummaryMetricKind.sleepMinutes => absolute.roundToDouble(),
    };
  }

  String _summaryDeltaAmount(HealthSummaryMetricKind kind, double magnitude) {
    return switch (kind) {
      HealthSummaryMetricKind.activeMinutes ||
      HealthSummaryMetricKind.sleepMinutes => _formatSummaryMinutes(
        magnitude.round(),
      ),
      HealthSummaryMetricKind.steps =>
        _en
            ? '${formatInt(magnitude.round())} $stepUnit'
            : '${formatInt(magnitude.round())}$stepUnit',
      HealthSummaryMetricKind.foodGrams =>
        _en
            ? '${formatFood(magnitude)} $gramUnit'
            : '${formatFood(magnitude)}$gramUnit',
      HealthSummaryMetricKind.waterMl =>
        _en
            ? '${magnitude.round()} $milliliterUnit'
            : '${magnitude.round()}$milliliterUnit',
    };
  }

  String _formatSummaryMinutes(int minutes) {
    if (!_en) return formatDuration(minutes);
    if (minutes < 60) return '$minutes $minuteUnit';
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return rest == 0
        ? '$hours $hourUnit'
        : '$hours $hourUnit $rest $minuteUnit';
  }

  String get movement => _en ? 'Movement' : '运动';
  String get feeding => _en ? 'Feeding' : '进食';
  String get sleep => _en ? 'Sleep' : '睡眠';
  String get weight => _en ? 'Weight' : '体重';
  String get temperature => _en ? 'Temperature' : '体温';
  String get toilet => _en ? 'Toilet' : '如厕';
  String get camera => _en ? 'Camera' : '摄像头';
  String get gait => _en ? 'Gait' : '步态';

  String get exerciseRecord => _en ? 'Exercise record' : '运动记录';
  String get feedingRecord => _en ? 'Feeding record' : '进食记录';
  String get sleepRecord => _en ? 'Sleep' : '睡眠';
  String get weightManagement => _en ? 'Weight' : '体重管理';
  String get temperatureManagement => _en ? 'Temperature' : '体温管理';
  String get toiletStatus => _en ? 'Toilet use' : '如厕情况';
  String get cameraRecord => _en ? 'Camera' : '摄像头';
  String get gaitSigns => _en ? 'Gait · lameness' : '体征（跛行）';

  String get activeMinutes => _en ? 'Active time' : '活动时长';
  String get activeHours => _en ? 'Active hours' : '活动小时数';
  String get distance => _en ? 'Distance' : '运动距离';
  String get foodIntake => _en ? 'Food intake' : '进食量';
  String get waterIntake => _en ? 'Water intake' : '饮水量';
  String get sleepDuration => _en ? 'Sleep duration' : '睡眠时长';
  String get calories => _en ? 'Active calories' : '活动热量';
  String get mealCount => _en ? 'Meals' : '喂食次数';
  String get feedingSpeed => _en ? 'Eating speed' : '进食速度';
  String get nightAwakenings => _en ? 'Night waking' : '夜醒次数';
  String get bodyWeight => _en ? 'Weight' : '体重';
  String get bodyTemperature => _en ? 'Temperature' : '体温';
  String get boxUses => _en ? 'Litter box uses' : '猫砂盆使用';
  String get dwellTime => _en ? 'Dwell time' : '停留时长';
  String get urineClumps => _en ? 'Urine clumps' : '尿团数';
  String get bowelMovements => _en ? 'Bowel movements' : '排便次数';
  String get vocalizations => _en ? 'Vocalizations' : '叫声次数';
  String get scratchingTime => _en ? 'Scratching' : '抓挠时长';
  String get vomitingCount => _en ? 'Vomiting' : '呕吐次数';
  String get softStoolCount => _en ? 'Soft stool' : '软便次数';
  String get symmetry => _en ? 'Gait symmetry' : '步态对称性';
  String get shortSteps => _en ? 'Steps' : '步数';
  String get shortActive => _en ? 'Active' : '活动';
  String get shortCalories => _en ? 'Used' : '消耗';
  String get shortMeals => _en ? 'Meals' : '喂食';
  String get shortSpeed => _en ? 'Speed' : '速度';
  String get shortAwakenings => _en ? 'Night waking' : '夜醒';
  String get shortDwell => _en ? 'Dwell' : '停留';
  String get shortUrine => _en ? 'Urine' : '尿团';
  String get shortBowel => _en ? 'Stool' : '排便';
  String get shortScratch => _en ? 'Scratch' : '抓挠';
  String get shortVomit => _en ? 'Vomit' : '呕吐';
  String get shortSoftStool => _en ? 'Soft stool' : '软便';

  String get minuteUnit => _en ? 'min' : '分钟';
  String get hourUnit => _en ? 'h' : '小时';
  String get stepUnit => _en ? 'steps' : '步';
  String get kmUnit => 'km';
  String get gramUnit => _en ? 'g' : '克';
  String get milliliterUnit => _en ? 'ml' : '毫升';
  String get kcalUnit => _en ? 'kcal' : '千卡';
  String get countUnit => _en ? 'times' : '次';
  String get clumpUnit => _en ? 'clumps' : '团';
  String get kgUnit => 'kg';
  String get celsiusUnit => '℃';
  String get percentUnit => '%';
  String get speedUnit => _en ? 'g/min' : '克/分';

  String get view => _en ? 'View' : '查看';
  String get setGoals => _en ? 'Set goals' : '设置目标';
  String get setDietGoals => _en ? 'Set diet goals' : '设置饮食目标';
  String get loading => _en ? 'Loading health data…' : '正在加载健康数据…';
  String get loadFailed =>
      _en ? 'Could not load health data. Please try again.' : '健康数据加载失败，请重试。';
  String get retry => _en ? 'Retry' : '重试';
  String get flowerLens => _en ? 'Daily overview' : '今日摘要';
  String get ringsLens => _en ? 'Goal rings' : '目标三环';
  String get addDevice => _en ? 'Add device' : '去添加';
  String get close => _en ? 'Close' : '关闭';
  String get moreActions => _en ? 'More actions' : '更多操作';

  String get goalsTitle => _en ? 'Three-ring goals' : '三环目标';
  String get goalsSubtitle => _en
      ? 'Goals only set the ring scale. They never judge your pet\'s health.'
      : '目标只决定三环的进度比例，不判断宠物健康状态。';
  String get dietGoalsTitle => _en ? 'Diet goals' : '饮食目标';
  String get dietGoalsSubtitle => _en
      ? 'Goals only set the petal scale. They never judge your pet\'s health.'
      : '目标只决定花瓣的进度比例，不判断宠物健康状态。';
  String get caloriesGoal => _en ? 'Active-calorie goal' : '活动热量目标';
  String get distanceGoal => _en ? 'Distance goal' : '运动距离目标';
  String get activeHoursGoal => _en ? 'Active-hours goal' : '活动小时数目标';
  String get waterGoal => _en ? 'Water-intake goal' : '饮水量目标';
  String get foodGoal => _en ? 'Food-intake goal' : '进食量目标';
  String get sleepGoal => _en ? 'Sleep goal' : '睡眠目标';
  String get resetDefaults => _en ? 'Use defaults' : '恢复默认';
  String get save => _en ? 'Save' : '保存';
  String get invalidCalories =>
      _en ? 'Enter a whole number from 1 to 100,000.' : '请输入 1–100,000 的整数。';
  String get invalidDistance =>
      _en ? 'Enter a value from 0.1 to 1,000 km.' : '请输入 0.1–1,000 之间的距离。';
  String get invalidHours =>
      _en ? 'Enter a value from 0.1 to 24 hours.' : '请输入 0.1–24 之间的小时数。';
  String get invalidWater =>
      _en ? 'Enter a whole number from 1 to 10,000.' : '请输入 1–10,000 的整数。';
  String get invalidFood =>
      _en ? 'Enter a value from 0.1 to 2,000 g.' : '请输入 0.1–2,000 之间的克数。';

  String get promoCollarTitle => _en ? 'Add a smart collar' : '添加智能项圈';
  String get promoCollarBody =>
      _en ? 'Track movement, sleep and temperature.' : '记录运动、睡眠与体温';
  String get promoFeederTitle => _en ? 'Add a smart feeder' : '添加智能喂食器';
  String get promoFeederBody =>
      _en ? 'Keep feeding and water records together.' : '记录进食与饮水';
  String get promoBedTitle => _en ? 'Add a cat / dog bed' : '添加猫窝 / 狗窝';
  String get promoBedBody =>
      _en ? 'Record weight from the pet\'s own bed.' : '记录宠物体重';
  String get promoBoxTitle => _en ? 'Add a smart litter box' : '添加智能猫砂盆';
  String get promoBoxBody =>
      _en ? 'See toilet visits and dwell time.' : '记录如厕次数与时长';
  String get promoCameraTitle => _en ? 'Add a smart camera' : '添加智能摄像头';
  String get promoCameraBody =>
      _en ? 'Record vocalizations and behavior events.' : '记录叫声与行为事件';

  String promoTitleFor(HealthDomain domain) => switch (domain) {
    HealthDomain.exercise ||
    HealthDomain.sleep ||
    HealthDomain.temperature ||
    HealthDomain.gait => promoCollarTitle,
    HealthDomain.feeding => promoFeederTitle,
    HealthDomain.weight => promoBedTitle,
    HealthDomain.toilet => promoBoxTitle,
    HealthDomain.camera => promoCameraTitle,
  };

  String promoBodyFor(HealthDomain domain) => switch (domain) {
    HealthDomain.exercise =>
      _en ? 'Track steps, distance and active time.' : '记录步数、运动距离与活动时长',
    HealthDomain.sleep =>
      _en ? 'Track sleep duration and night waking.' : '记录睡眠时长与夜醒',
    HealthDomain.temperature => _en ? 'Track collar temperature.' : '记录项圈体温',
    HealthDomain.gait => _en ? 'Track gait symmetry.' : '记录步态对称性',
    HealthDomain.feeding => promoFeederBody,
    HealthDomain.weight => promoBedBody,
    HealthDomain.toilet => promoBoxBody,
    HealthDomain.camera => promoCameraBody,
  };

  String deviceNameFor(HealthDomain domain) => switch (domain) {
    HealthDomain.exercise ||
    HealthDomain.sleep ||
    HealthDomain.temperature ||
    HealthDomain.gait => _en ? 'collar' : '项圈',
    HealthDomain.feeding => _en ? 'feeder' : '喂食器',
    HealthDomain.weight => _en ? 'bed' : '猫窝 / 狗窝',
    HealthDomain.toilet => _en ? 'litter box' : '猫砂盆',
    HealthDomain.camera => _en ? 'camera' : '摄像头',
  };

  String get lastReported => _en ? 'Last report' : '最近上报';
  String get todayShort => _en ? 'Today' : '今日';

  String formatInt(int value) {
    final text = value.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      if (i > 0 && (text.length - i) % 3 == 0) buffer.write(',');
      buffer.write(text[i]);
    }
    return value < 0 ? '-$buffer' : buffer.toString();
  }

  String formatDistance(double value) => value.toStringAsFixed(1);

  String formatHours(int minutes) => (minutes / 60).toStringAsFixed(1);

  String formatGoalHours(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(1);
  }

  String formatFood(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(1);
  }

  String formatWeight(double value) => value.toStringAsFixed(1);
  String formatTemperature(double value) => value.toStringAsFixed(1);
  String formatSpeed(double value) => value.toStringAsFixed(1);

  String formatDuration(int minutes) {
    if (minutes <= 0) return '0$minuteUnit';
    if (minutes < 60) return '$minutes$minuteUnit';
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return rest == 0 ? '$hours$hourUnit' : '$hours$hourUnit$rest$minuteUnit';
  }

  /// 目标编辑组件里显示数值时用；不附加单位，单位放在输入框尾缀。
  String goalDistanceInput(double value) => value.toStringAsFixed(1);

  String lastReportDate(DateTime? at, {DateTime? now}) {
    if (at == null) return '';
    final local = at.toLocal();
    final current = (now ?? DateTime.now()).toLocal();
    if (local.year == current.year &&
        local.month == current.month &&
        local.day == current.day) {
      return todayShort;
    }
    if (local.year == current.year) return '${local.month}/${local.day}';
    return '${local.year}/${local.month}/${local.day}';
  }

  String lastReportLabel(DateTime? at) {
    if (at == null) return '';
    final date = lastReportDate(at);
    if (date.isEmpty) return '';
    if (date == todayShort) return _en ? 'Reported today' : '今日上报';
    return '$lastReported $date';
  }

  // ---------------------------------------------------------------- 详情标题与主指标

  /// 详情页标题：沿用健康卡片名，不另起一套名字。
  String domainTitle(HealthDomain domain) => switch (domain) {
    HealthDomain.exercise => exerciseRecord,
    HealthDomain.feeding => feedingRecord,
    HealthDomain.sleep => sleepRecord,
    HealthDomain.weight => weightManagement,
    HealthDomain.temperature => temperatureManagement,
    HealthDomain.toilet => toiletStatus,
    HealthDomain.camera => cameraRecord,
    HealthDomain.gait => gaitSigns,
  };

  /// 卡片/详情当前主指标名。详情页不在视觉上显示这行，只用于无障碍语义。
  String domainPrimaryLabel(HealthDomain domain) => switch (domain) {
    HealthDomain.exercise => distance,
    HealthDomain.feeding => foodIntake,
    HealthDomain.sleep => sleepDuration,
    HealthDomain.weight => bodyWeight,
    HealthDomain.temperature => bodyTemperature,
    HealthDomain.toilet => boxUses,
    HealthDomain.camera => vocalizations,
    HealthDomain.gait => symmetry,
  };

  // ---------------------------------------------------------------- 趋势详情页

  String get back => _en ? 'Back' : '返回';

  String trendPeriodLabel(HealthTrendPeriod period) => switch (period) {
    HealthTrendPeriod.day => _en ? 'Day' : '日',
    HealthTrendPeriod.week => _en ? 'Week' : '周',
    HealthTrendPeriod.month => _en ? 'Month' : '月',
    HealthTrendPeriod.year => _en ? 'Year' : '年',
  };

  String get trendDailyAverage => _en ? 'Daily avg' : '日均';
  String get trendChooseDate => _en ? 'Choose date' : '选择日期';
  String get cancel => _en ? 'Cancel' : '取消';
  String get confirm => _en ? 'OK' : '确定';
  String get trendPreviousPeriod => _en ? 'Previous period' : '上一周期';
  String get trendNextPeriod => _en ? 'Next period' : '下一周期';
  String get trendLoading => _en ? 'Loading trend…' : '正在加载趋势…';
  String get trendLoadFailed =>
      _en ? 'Could not load trend data. Please try again.' : '趋势数据加载失败，请重试。';
  String get trendEmpty => _en ? 'No trend data yet.' : '暂无趋势数据。';
  String get trendRetry => _en ? 'Retry' : '重试';
  String get trendChart => _en ? 'Trend chart' : '趋势图';
  String get trendNoValue => '—';

  String get dayTimeRange => '00:00–23:59';

  String monthDay(DateTime date) => _en
      ? '${_enMonthShort[date.month - 1]} ${date.day}'
      : '${date.month}月${date.day}日';

  String monthDayWeekday(DateTime date) => _en
      ? '${_enWeekdayShort[date.weekday - 1]}, ${monthDay(date)}'
      : '${monthDay(date)} ${weekdayShort(date)}';

  String weekRange(DateTime start, DateTime end) {
    if (_en) {
      return '${_enMonthShort[start.month - 1]} ${start.day}, ${start.year}'
          ' – '
          '${_enMonthShort[end.month - 1]} ${end.day}, ${end.year}';
    }
    return '${start.year}年${start.month}月${start.day}日'
        '–'
        '${end.year}年${end.month}月${end.day}日';
  }

  String monthHeading(DateTime date, DateTime now) {
    if (_en) {
      return date.year == now.year
          ? _enMonthLong[date.month - 1]
          : '${_enMonthShort[date.month - 1]} ${date.year}';
    }
    return date.year == now.year
        ? '${date.month}月'
        : '${date.year}年${date.month}月';
  }

  String yearHeading(DateTime date) => _en ? '${date.year}' : '${date.year}年';

  String monthShort(DateTime date) =>
      _en ? _enMonthShort[date.month - 1] : '${date.month}月';

  String shortMonthDay(DateTime date) => '${date.month}/${date.day}';

  String weekdayShort(DateTime date) => _en
      ? _enWeekdayShort[date.weekday - 1]
      : '周${_zhWeekday[date.weekday - 1]}';

  String hourLabel(int hour) => '${hour.toString().padLeft(2, '0')}:00';

  /// 趋势详情页主指标单位；默认主指标与卡片一致。
  String trendUnit(HealthDomain domain) => switch (domain) {
    HealthDomain.exercise => kmUnit,
    HealthDomain.feeding => gramUnit,
    HealthDomain.sleep => hourUnit,
    HealthDomain.weight => kgUnit,
    HealthDomain.temperature => celsiusUnit,
    HealthDomain.toilet || HealthDomain.camera => countUnit,
    HealthDomain.gait => percentUnit,
  };

  /// 趋势详情页主指标数值格式；睡眠按小时显示一位小数。
  String formatTrendValue(HealthDomain domain, double value) {
    return switch (domain) {
      HealthDomain.exercise => formatDistance(value),
      HealthDomain.feeding => formatFood(value),
      HealthDomain.sleep => value.toStringAsFixed(1),
      HealthDomain.weight => formatWeight(value),
      HealthDomain.temperature => formatTemperature(value),
      HealthDomain.toilet ||
      HealthDomain.camera ||
      HealthDomain.gait => formatInt(value.round()),
    };
  }

  String formatTrendAxisValue(double value, {required int decimals}) {
    if (decimals <= 0) return formatInt(value.round());
    return value.toStringAsFixed(decimals);
  }
}
