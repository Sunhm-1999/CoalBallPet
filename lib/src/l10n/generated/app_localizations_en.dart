// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get deviceSignalTitle => 'Device signal';

  @override
  String get deviceSignalGps => 'GPS signal';

  @override
  String get deviceSignalCell => '4G network';

  @override
  String get deviceSignalWifi => 'WiFi signal';

  @override
  String get deviceSignalShort => '4G';

  @override
  String get deviceSignalNoData => 'No data';

  @override
  String deviceSignalUpdatedAt(String time) {
    return 'Updated at $time';
  }

  @override
  String get deviceSignalUnavailable =>
      'Unable to load, please try again later';

  @override
  String get deviceSignalSessionExpired =>
      'Your session has expired. Please sign in again.';

  @override
  String get collarCardTrack => 'Activity';

  @override
  String get collarCardFence => 'Safe zone';

  @override
  String get deviceSignalRetry => 'Retry';

  @override
  String get deviceSignalLevelExcellent => 'Excellent';

  @override
  String get deviceSignalLevelGood => 'Good';

  @override
  String get deviceSignalLevelFair => 'Fair';

  @override
  String get deviceSignalLevelWeak => 'Weak';

  @override
  String get deviceSignalLevelNone => 'No signal';

  @override
  String get deviceGpsLocated => 'Located';

  @override
  String get deviceGpsSearching => 'Locating';

  @override
  String get deviceGpsNoFix => 'No fix';

  @override
  String get healthMetricSteps => 'Steps';

  @override
  String get healthMetricDistance => 'Distance';

  @override
  String get healthMetricActiveMinutes => 'Active time';

  @override
  String get healthMetricFood => 'Food';

  @override
  String get healthMetricWater => 'Water';

  @override
  String get healthMetricMeals => 'Meals';

  @override
  String get healthMetricSleep => 'Sleep';

  @override
  String get healthUnitSteps => 'steps';

  @override
  String get healthUnitKm => 'km';

  @override
  String get healthUnitMinutes => 'min';

  @override
  String get healthUnitGram => 'g';

  @override
  String get healthUnitMl => 'ml';

  @override
  String get healthUnitTimes => 'times';

  @override
  String get healthUnitHours => 'h';

  @override
  String get healthTrendTabSport => 'Activity';

  @override
  String get healthTrendTabDiet => 'Diet';

  @override
  String get healthTrendTabSleep => 'Sleep';

  @override
  String get healthTrendLockedGroup => 'Building baseline';

  @override
  String get healthSourceLitter =>
      'Litter visits and duration come from the litter box. Bind one instead of inventing counts.';

  @override
  String get healthSourceVitals =>
      'Weight can be logged manually; temperature comes from the collar. Bind one to start.';

  @override
  String get healthSourceCamera =>
      'Vomiting, loose stool, scratching and vocalization come from the camera. Bind one to start.';

  @override
  String get chartLegendTarget => 'Healthy target';

  @override
  String get chartLegendBelowRange => 'Below healthy target';

  @override
  String healthTrendUnlockIn(int days) {
    return '$days days to unlock';
  }

  @override
  String get healthTrendPetFallback => 'your pet';

  @override
  String healthTrendLast7Avg(
    String pet,
    String metric,
    String value,
    String unit,
  ) {
    return 'Over the last 7 days, your $pet\'s daily average $metric reached $value $unit.';
  }

  @override
  String healthTrendLast7Empty(String pet, String metric) {
    return 'No $metric recorded for $pet in the last 7 days.';
  }

  @override
  String get weekdayMonShort => 'Mon';

  @override
  String get weekdayTueShort => 'Tue';

  @override
  String get weekdayWedShort => 'Wed';

  @override
  String get weekdayThuShort => 'Thu';

  @override
  String get weekdayFriShort => 'Fri';

  @override
  String get weekdaySatShort => 'Sat';

  @override
  String get weekdaySunShort => 'Sun';

  @override
  String get healthTrendThisWeek => 'This week avg';

  @override
  String get healthTrendLastWeek => 'Last week avg';

  @override
  String get healthTrendLongTerm => '12-week base';

  @override
  String healthTrendAccumulating(int days, int total) {
    return 'Recorded $days/$total days; 7 days needed to compare with usual';
  }

  @override
  String healthTrendAbnormalDays(int count) {
    return '$count days below usual';
  }

  @override
  String get healthReportEntryTitle => 'Health report';

  @override
  String get healthReportHeroHint =>
      'Changes, things to watch, and what to do next';

  @override
  String get healthNoPetTitle => 'No pet profile yet';

  @override
  String get healthNoPetBody =>
      'Add a pet to see its health trends and health report here.';

  @override
  String healthReportEntrySubtitle(int year, int days) {
    return '$year annual report · $days days recorded';
  }

  @override
  String get findingActivityDropLight => 'Less active than usual';

  @override
  String get findingActivityDropHeavy => 'Much less active';

  @override
  String get findingIntakeDrop => 'Eating less than usual';

  @override
  String get findingDualDrop => 'Eating and activity both down';

  @override
  String get findingSleepSurge => 'Sleeping much longer';

  @override
  String get findingNightWaking => 'Waking up more at night';

  @override
  String get findingMealSkip => 'A meal was missed';

  @override
  String get findingLongStillness => 'Still for a long time';

  @override
  String get findingFenceExit => 'Left the safe zone';

  @override
  String get findingNoIntake => 'No food for a long time';

  @override
  String get findingGaitAsymmetry => 'Asymmetric gait';

  @override
  String get findingActivityUp => 'More active than usual';

  @override
  String get findingAllNormal => 'Everything within the usual range';

  @override
  String get findingNextDualDrop =>
      'Confirm the feeder dispensed and the collar is online, then watch for 24 hours; see a vet if it does not improve.';

  @override
  String get findingNextActivityHeavy =>
      'If it does not recover within 3 days, consult a vet and bring this report.';

  @override
  String get findingNextActivityLight =>
      'It may just have stayed indoors today; play with it and watch.';

  @override
  String get findingNextIntakeDrop =>
      'Check for a food change, picky eating or multi-pet sharing; consult a vet on day 3 if it keeps dropping.';

  @override
  String get findingNextSleepSurge =>
      'Read this together with mood and activity, not sleep alone.';

  @override
  String get findingNextNightWaking =>
      'Rule out heat, noise and light first; screen for cognitive decline after two weeks.';

  @override
  String get findingNextMealSkip =>
      'Check whether the feeder failed or the hopper is empty before judging appetite.';

  @override
  String get findingNextAllNormal => 'Keep the current recording routine.';

  @override
  String get findingNextActivityUp => 'Keep it up, but avoid sudden increases.';

  @override
  String get findingLevelUrgent => 'Abnormal';

  @override
  String get findingLevelWatch => 'Watch';

  @override
  String get findingLevelNormal => 'Normal';

  @override
  String findingConsecutiveDays(int days) {
    return '$days days in a row';
  }

  @override
  String findingCurrentOnly(String current) {
    return '$current today';
  }

  @override
  String findingLowerThanBaseline(
    String current,
    String baseline,
    int percent,
  ) {
    return '$current vs $baseline usual, $percent% lower';
  }

  @override
  String findingHigherThanBaseline(
    String current,
    String baseline,
    int percent,
  ) {
    return '$current vs $baseline usual, $percent% higher';
  }

  @override
  String get reportTitle => 'Health report';

  @override
  String get reportLoadFailed => 'Could not build the report, try again later';

  @override
  String get reportSectionOverview => 'Overview';

  @override
  String get reportSectionReason => 'Why';

  @override
  String reportPeriodLabel(int y1, int m1, int y2, int m2) {
    return '$m1/$y1 – $m2/$y2';
  }

  @override
  String get reportCoverageTitle => 'Data completeness';

  @override
  String reportStandardLabel(String family) {
    return 'Basis: $family';
  }

  @override
  String get reportStandardFallback =>
      'Breed not covered — judged against the species/age range';

  @override
  String reportVerdictAction(int count) {
    return '$count abnormal';
  }

  @override
  String reportVerdictWatch(int count) {
    return '$count to watch';
  }

  @override
  String get reportVerdictStable => 'Stable, everything within the usual range';

  @override
  String get reportCurrentLabel => 'This period';

  @override
  String get reportBaselineLabel => 'Usual';

  @override
  String get reportStandardMainLabel => 'Healthy range';

  @override
  String get reportNoData => 'No data';

  @override
  String get reportAvailabilityAccumulating => 'Building baseline';

  @override
  String get reportAvailabilityLocked => 'Device missing';

  @override
  String get reportAvailabilityEstimated => 'Estimated';

  @override
  String get reportAvailabilityUnsupported => 'Not supported';

  @override
  String get reportConfidenceHigh => 'high';

  @override
  String get reportConfidenceMedium => 'medium';

  @override
  String get reportConfidenceLow => 'low';

  @override
  String reportConfidenceLabel(String level) {
    return 'Confidence: $level';
  }

  @override
  String get gapCollarOffline => 'collar offline';

  @override
  String get gapFeederOffline => 'feeder offline';

  @override
  String get gapNoBaseline => 'baseline short';

  @override
  String get gapEstimatedIntake => 'intake estimated';

  @override
  String get gapMultiPet => 'multi-pet';

  @override
  String get gapDeviceNotBound => 'device not bound';

  @override
  String get gapUnsupportedSensor => 'no sensor';

  @override
  String get gapMissingWeight => 'no weight';

  @override
  String get reportVerdictInsufficient =>
      'Not enough history for comparisons yet — keep watching these days; conclusions come once 7 days are in.';

  @override
  String get reportCenterTitle => 'Reports';

  @override
  String get reportCenterOpen => 'Open report';

  @override
  String dataCatalogRecordedDays(int days) {
    return '$days days recorded';
  }

  @override
  String dataCatalogSource(String device) {
    return 'Source: $device';
  }

  @override
  String get deviceCollar => 'Smart collar';

  @override
  String get deviceFeeder => 'Smart feeder';

  @override
  String get deviceFountain => 'Smart fountain';

  @override
  String get deviceLitterBox => 'Smart litter box';

  @override
  String get metricDetailPetFallback => 'pet';

  @override
  String get metricDetailSummaryTab => 'Summary';

  @override
  String get metricDetailTrendTab => 'Trends';

  @override
  String get metricDetailWeeklyTitle => 'Weekly summary';

  @override
  String get metricDetailMonthlyTitle => 'Monthly summary';

  @override
  String get metricDetailYearlyTitle => 'Yearly summary';

  @override
  String get metricDetailLast30Title => 'Last 30 days';

  @override
  String get metricDetailHalfYearTitle => 'Last 6 months';

  @override
  String get metricDetailOneYearTitle => 'Last year';

  @override
  String get metricDetailDailyAverage => 'daily avg';

  @override
  String get metricDetailThisMonth => 'This month';

  @override
  String get metricDetailLastMonth => 'Last month';

  @override
  String get metricDetailThisYear => 'This year';

  @override
  String get metricDetailLastYear => 'Last year';

  @override
  String get metricDetailLast5Weeks => '5-week avg';

  @override
  String get monthJanShort => 'Jan';

  @override
  String get monthFebShort => 'Feb';

  @override
  String get monthMarShort => 'Mar';

  @override
  String get monthAprShort => 'Apr';

  @override
  String get monthMayShort => 'May';

  @override
  String get monthJunShort => 'Jun';

  @override
  String get monthJulShort => 'Jul';

  @override
  String get monthAugShort => 'Aug';

  @override
  String get monthSepShort => 'Sep';

  @override
  String get monthOctShort => 'Oct';

  @override
  String get monthNovShort => 'Nov';

  @override
  String get monthDecShort => 'Dec';

  @override
  String get metricDetailLast3Months => 'Last 3 months';

  @override
  String get metricDetailPrior9Months => 'Previous 9 months';

  @override
  String get metricDetailPrior21Weeks => '21-week avg';

  @override
  String metricDetailWeekSentence(
    String pet,
    String metric,
    String value,
    String unit,
  ) {
    return 'Over the last 7 days, your $pet\'s daily average $metric reached $value $unit.';
  }

  @override
  String metricDetailMonthUp(
    String pet,
    String metric,
    String amount,
    String unit,
  ) {
    return 'Your $pet\'s daily average $metric this month is $amount $unit higher than last month.';
  }

  @override
  String metricDetailMonthDown(
    String pet,
    String metric,
    String amount,
    String unit,
  ) {
    return 'Your $pet\'s daily average $metric this month is $amount $unit lower than last month.';
  }

  @override
  String metricDetailMonthSame(String pet, String metric) {
    return 'Your $pet\'s daily average $metric this month is similar to last month.';
  }

  @override
  String metricDetailYearUp(
    String pet,
    String metric,
    String amount,
    String unit,
  ) {
    return 'On average, your $pet\'s $metric this year is $amount $unit higher than last year.';
  }

  @override
  String metricDetailYearDown(
    String pet,
    String metric,
    String amount,
    String unit,
  ) {
    return 'On average, your $pet\'s $metric this year is $amount $unit lower than last year.';
  }

  @override
  String metricDetailYearSame(String pet, String metric) {
    return 'On average, your $pet\'s $metric this year is similar to last year.';
  }

  @override
  String metricDetailLast30Sentence(
    String pet,
    String metric,
    String value,
    String unit,
  ) {
    return 'Over the last 30 days, your $pet\'s daily average $metric is $value $unit.';
  }

  @override
  String metricDetailHalfYearUp(String pet, String metric) {
    return 'Your $pet\'s daily average $metric over the last 5 weeks is up from the previous 21 weeks.';
  }

  @override
  String metricDetailHalfYearDown(String pet, String metric) {
    return 'Your $pet\'s daily average $metric over the last 5 weeks is down from the previous 21 weeks.';
  }

  @override
  String metricDetailHalfYearSame(String pet, String metric) {
    return 'Your $pet\'s daily average $metric over the last 5 weeks is similar to the previous 21 weeks.';
  }

  @override
  String metricDetailQuarterUp(String pet, String metric) {
    return 'Your $pet\'s daily average $metric over the last 3 months is up from the previous 9 months.';
  }

  @override
  String metricDetailQuarterDown(String pet, String metric) {
    return 'Your $pet\'s daily average $metric over the last 3 months is down from the previous 9 months.';
  }

  @override
  String metricDetailQuarterSame(String pet, String metric) {
    return 'Your $pet\'s daily average $metric over the last 3 months is similar to the previous 9 months.';
  }

  @override
  String metricDetailLastYearSentence(
    String pet,
    String metric,
    String value,
    String unit,
  ) {
    return 'Over the last year, your $pet\'s daily average $metric is $value $unit.';
  }

  @override
  String get metricDetailNoData => 'Not enough records yet';

  @override
  String get metricDetailRecord => 'Add record';

  @override
  String get metricDetailWeek => 'Week';

  @override
  String get metricDetailMonth => 'Month';

  @override
  String get metricDetailYear => 'Year';

  @override
  String get metricDetailDefinitionTitle => 'Where this comes from';

  @override
  String get metricDetailBoundaryActivity =>
      'Boundary: hours when the collar was offline or not worn are excluded, and gaps are marked — never counted as zero.';

  @override
  String get metricDetailBoundaryIntake =>
      'Boundary: intake is derived from bowl weight changes. Wet food, multi-pet sharing and knocked-over bowls all hurt accuracy, so intake is an estimate.';

  @override
  String get statusTitle => 'Today';

  @override
  String get statusD1 =>
      'Bright today: enough activity, eating fine, nothing unusual.';

  @override
  String get statusD2 => 'All normal, a quiet day.';

  @override
  String get statusD3 =>
      'Less active than usual — check whether eating and sleeping are fine.';

  @override
  String get statusD4 => 'Much less active than usual. Watch for a day.';

  @override
  String get statusD5 =>
      'Eating and activity both down for two days. Watch for 24 hours; see a vet if it does not improve.';

  @override
  String get statusD6 =>
      'Gait looks asymmetric, possibly pain — worth a vet check.';

  @override
  String get statusD7 =>
      'Something needs immediate attention. Check the location and last update first.';

  @override
  String get statusD8 =>
      'Woke up several times last night — discomfort or a disrupted routine.';

  @override
  String get statusInsufficient =>
      'No state yet: fewer than 7 days of data. Finish today\'s record first.';

  @override
  String get healthMetricNightAwake => 'Night waking';

  @override
  String get healthMetricFeedingSpeed => 'Eating speed';

  @override
  String get healthMetricWaterCount => 'Drinking sessions';

  @override
  String get healthMetricGait => 'Gait symmetry';

  @override
  String get healthMetricLitter => 'Litter visits';

  @override
  String get healthMetricLitterDuration => 'Litter time';

  @override
  String get healthMetricUrine => 'Urine clumps';

  @override
  String get healthMetricStool => 'Stools';

  @override
  String get healthUnitGramPerMin => 'g/min';

  @override
  String get healthUnitPercent => '%';

  @override
  String get healthUnitPieces => 'pcs';

  @override
  String get healthTrendTabExcretion => 'Litter';

  @override
  String get healthTrendStandard => 'Healthy range';

  @override
  String metricStandardLine(String min, String max, String unit) {
    return 'Healthy range $min–$max $unit';
  }

  @override
  String metricBelowStandard(String gap, String unit) {
    return '$gap $unit low';
  }

  @override
  String get metricAboveStandard => 'High';

  @override
  String get metricWithinStandard => 'Normal';

  @override
  String get findingBelowStandard => 'Activity below the healthy range';

  @override
  String get findingNextBelowStandard =>
      'Add 15–20 minutes of activity a day, split into 2–3 sessions, and re-check this trend in two weeks.';

  @override
  String reportCenterCoverage(int covered, int period) {
    return 'Valid on $covered/$period days';
  }

  @override
  String reportAdviceActivity(String metric, String gap, String unit) {
    return '$metric is $gap $unit below the healthy range — add 10–15 minutes of walking or play a day in 2–3 sessions and check again next week';
  }

  @override
  String reportAdviceSleep(String metric, String gap, String unit) {
    return '$metric is $gap $unit short of the healthy range — check for night interruptions first; if it stays low for a week, ask a vet';
  }

  @override
  String reportAdviceIntake(String metric, String gap, String unit) {
    return '$metric is $gap $unit below the healthy range — check portions, food changes or leftovers before adding more';
  }

  @override
  String reportAdviceExcretion(String metric, String gap, String unit) {
    return '$metric is $gap $unit below normal — read it together with water intake, and consider a vet visit if it stays off for two days.';
  }

  @override
  String reportSpanTitle(String span) {
    return '$span';
  }

  @override
  String get reportSpanYear => 'How the year went';

  @override
  String get reportSpanHalfYear => 'How the last 6 months went';

  @override
  String get reportSpanQuarter => 'How the last 3 months went';

  @override
  String get reportSpanMonth => 'How the last 30 days went';

  @override
  String get reportSpanWeek => 'How the last 7 days went';

  @override
  String reportComplianceHeadline(int rate) {
    return '$rate% of recorded days were inside the healthy range.';
  }

  @override
  String get reportStatOngoing => 'below reference';

  @override
  String get reportStatEvents => 'episodes';

  @override
  String get reportStatWell => 'doing well';

  @override
  String get reportStatDays => 'days recorded';

  @override
  String get reportOngoingTitle => 'Consistently below reference';

  @override
  String reportOngoingDetail(int recorded, int below, int streak) {
    return '$recorded days recorded, $below of them low, longest run $streak days';
  }

  @override
  String get reportWellDoneTitle => 'Doing well';

  @override
  String reportWellDoneDetail(int rate) {
    return '$rate% within reference';
  }

  @override
  String get reportEventsTitle => 'Flagged events';

  @override
  String get reportEventsEmpty =>
      'Nothing was flagged this period — keep the current routine.';

  @override
  String reportEventsCount(int count) {
    return '$count total';
  }

  @override
  String reportTitleYear(int year) {
    return '$year annual report';
  }

  @override
  String get reportTitleHalfYear => 'Last 6 months report';

  @override
  String get reportTitleQuarter => 'Last 3 months report';

  @override
  String get reportTitleMonth => 'Last 30 days report';

  @override
  String get reportTitleWeek => 'Last 7 days report';

  @override
  String reportCenterNeedDays(int days) {
    return '$days more days until your first report';
  }

  @override
  String get reportSpanBiennium => 'How the last 2 years look';

  @override
  String reportSpanSnapshot(int days) {
    return 'The last $days days';
  }

  @override
  String get reportTitleBiennium => 'Last 2 years report';

  @override
  String reportPresetLastDays(int days) {
    return 'Last $days days';
  }

  @override
  String reportPresetLastMonths(int months) {
    return 'Last $months months';
  }

  @override
  String reportPresetLastYears(int years) {
    return 'Last $years years';
  }

  @override
  String reportDayRange(int m1, int d1, int m2, int d2) {
    return '$m1/$d1 – $m2/$d2';
  }

  @override
  String reportCoverDevices(int count) {
    return '$count devices';
  }

  @override
  String reportCoverAccuracy(int covered, int total) {
    return '$covered/$total days with data';
  }

  @override
  String reportConclusionAction(int count, int month, int day) {
    return '$count episodes needed prompt action in this period; the latest was on $month/$day';
  }

  @override
  String reportConclusionWatch(String names) {
    return '$names clearly off the healthy range; the rest did not deviate persistently.';
  }

  @override
  String get reportConclusionWatchSoft =>
      'Nothing persistently off, but off days are frequent.';

  @override
  String get reportConclusionStable =>
      'Nothing persistently off; records stay mostly in the healthy range.';

  @override
  String get reportConclusionSnapshot =>
      'There are records worth noting this period.';

  @override
  String reportEvidence(int days, int devices, String standard) {
    return 'Based on $days days and $devices devices; basis: $standard';
  }

  @override
  String reportEvidenceFallback(int days, int devices) {
    return 'Based on $days days and $devices devices; basis: generic range';
  }

  @override
  String get reportStatOutOfRange => 'metrics off range';

  @override
  String get reportStatInRange => 'in range';

  @override
  String get reportCardFocus => 'Focus';

  @override
  String get reportFocusEmpty =>
      'Nothing needs special attention in this period';

  @override
  String reportFocusAllGood(String names) {
    return 'Doing well: $names';
  }

  @override
  String reportHighlightEvent(String metric, String date) {
    return '$metric ($date)';
  }

  @override
  String reportHighlightEventFact(String value, String unit, String baseline) {
    return '$value $unit at the time, usually $baseline $unit';
  }

  @override
  String reportHighlightBelowFact(
    int days,
    int below,
    String min,
    String unit,
  ) {
    return '$below of $days days under $min $unit';
  }

  @override
  String reportHighlightAboveFact(
    int days,
    int above,
    String max,
    String unit,
  ) {
    return '$above of $days days above $max $unit';
  }

  @override
  String reportHighlightStreak(int streak) {
    return '$streak days in a row';
  }

  @override
  String get reportChangeColumnPrevious => 'Previous';

  @override
  String get reportChangeColumnYearAgo => 'A year ago';

  @override
  String reportChangeUp(int rate) {
    return '↑ $rate%';
  }

  @override
  String reportChangeDown(int rate) {
    return '↓ $rate%';
  }

  @override
  String get reportChangeFlat => 'About the same';

  @override
  String get reportChangeNoPrevious => 'Not enough data in the previous period';

  @override
  String reportChangeRhythmTitle(String metric) {
    return 'Rhythm of $metric';
  }

  @override
  String get reportChangeRhythmHint =>
      'Each bar is one period\'s average; the band is the healthy range';

  @override
  String get reportRhythmEmpty => 'No episodes triggered in this period';

  @override
  String reportRhythmTotal(int count) {
    return '$count in total';
  }

  @override
  String get reportRhythmRecent => 'Most recent';

  @override
  String reportRhythmAll(int count) {
    return 'See all $count';
  }

  @override
  String get reportDimSport => 'Activity';

  @override
  String get reportDimDiet => 'Diet';

  @override
  String get reportDimSleep => 'Sleep';

  @override
  String get reportDimExcretion => 'Litter';

  @override
  String reportDimRate(int rate) {
    return '$rate% in range';
  }

  @override
  String reportDimOnTrack(int total, int onTrack) {
    return '$onTrack of $total metrics in range';
  }

  @override
  String get reportDimNoStandard => 'No range judgement for this category';

  @override
  String get reportDimAccumulating => 'Still collecting';

  @override
  String get reportCardAnalysis => 'Analysis and advice';

  @override
  String get reportAdviceSection => 'What to do';

  @override
  String get reportAdviceStable =>
      'Keep the current routine; no extra changes needed.';

  @override
  String reportAnalysisShort(int need) {
    return 'Less than $need days recorded. Judge day-to-day changes for now; wait until $need days to judge a sustained deviation.';
  }

  @override
  String reportAnalysisOngoing(String names) {
    return 'The main miss this period is $names.';
  }

  @override
  String reportAnalysisOngoingGood(String names, String goodNames) {
    return 'The main miss this period is $names; $goodNames show no sustained dip.';
  }

  @override
  String reportAnalysisSlipping(String names) {
    return 'No sustained misses, but $names is slipping and worth watching.';
  }

  @override
  String get reportAnalysisNoOngoing => 'No sustained misses this period.';

  @override
  String reportAnalysisNoOngoingGood(String goodNames) {
    return 'No sustained misses; $goodNames show no sustained dip either.';
  }

  @override
  String get reportAnalysisEventsNone => 'No anomaly events this period.';

  @override
  String reportAnalysisEventsSame(String type) {
    return 'The anomalies are all $type.';
  }

  @override
  String reportAnalysisEventsMixed(String type, int topCount) {
    return 'The anomalies are mostly $type ($topCount).';
  }

  @override
  String reportAnalysisEventWindow(int month1, int day1, int month2, int day2) {
    return 'concentrated between $month1/$day1 and $month2/$day2.';
  }

  @override
  String reportAnalysisEventWindowDay(int month, int day) {
    return 'concentrated on $month/$day.';
  }

  @override
  String reportAnalysisLinkHigh(String metric) {
    return '$metric stays in range most of the time, so these read as short dips; follow the focus card first.';
  }

  @override
  String reportAnalysisLinkLow(String metric) {
    return '$metric is out of range half the time; the anomaly and the trend are the same issue.';
  }

  @override
  String reportAdviceUrgentFirst(String type) {
    return 'Handle $type first: follow the next step in the focus card, then adjust other metrics once it settles.';
  }

  @override
  String get reportAdviceObserveEvents =>
      'Watch these events for 3 days and check activity, intake and mood together; see a vet if they do not improve.';

  @override
  String get reportAdviceShortObserve =>
      'Watch for 3 days: activity, intake and mood together; see a vet if your pet stops eating or seems dull.';

  @override
  String reportAdviceReview(String metric) {
    return 'Check this report again in two weeks to see whether $metric has recovered.';
  }

  @override
  String get reportAdviceReviewStable =>
      'Check again next period to confirm it stays stable.';

  @override
  String get reportAdviceReviewAfterDays =>
      'Come back to this report after two weeks of records to judge whether the dip is sustained.';

  @override
  String reportAdviceAbove(String metric) {
    return '$metric is above the healthy range: recheck the last few days of records; consult a vet if it stays high for a week.';
  }

  @override
  String get reportAdviceRecordCta => 'Log today';

  @override
  String get reportMetricPageTitle => 'Metric detail';

  @override
  String reportMetricCompliance(int recorded, int inRange) {
    return '$inRange of $recorded days inside the healthy range';
  }

  @override
  String get reportMetricDistribution => 'How the days split';

  @override
  String get reportMetricBelow => 'Below floor';

  @override
  String get reportMetricInRange => 'In range';

  @override
  String get reportMetricAbove => 'Above ceiling';

  @override
  String reportDays(int days) {
    return '$days days';
  }

  @override
  String get reportBucketDay => 'day';

  @override
  String get reportBucketWeek => 'week';

  @override
  String get reportBucketMonth => 'month';

  @override
  String reportMetricSeriesTitle(String bucket) {
    return 'By $bucket';
  }

  @override
  String get reportMetricNoStandard =>
      'This metric is read by trend only — no range judgement';

  @override
  String get reportMetricNoData => 'No records for this metric in the period';

  @override
  String get reportDimensionPageTitle => 'Dimension detail';

  @override
  String reportDimensionConclusion(String name, int total, int onTrack) {
    return '$name: $onTrack of $total metrics inside the healthy range';
  }

  @override
  String reportDimensionNoRate(int need) {
    return 'Fewer than $need days here — check the daily records first';
  }

  @override
  String get reportEventsPageTitle => 'Episodes';

  @override
  String get reportEventsPageEmpty => 'No episodes triggered in this period';

  @override
  String reportEventContinuous(int days) {
    return '$days days in a row';
  }

  @override
  String reportDayMonth(int month, int day) {
    return '$month/$day';
  }

  @override
  String reportMonthYear(int month, int year) {
    return '$month/$year';
  }

  @override
  String get healthMetricCalories => 'Active calories';

  @override
  String get healthMetricBodyTemp => 'Body temperature';

  @override
  String get healthMetricWeight => 'Weight';

  @override
  String get healthMetricVomit => 'Vomiting';

  @override
  String get healthMetricLooseStool => 'Loose stool';

  @override
  String get healthMetricVocalization => 'Vocalization';

  @override
  String get healthMetricScratch => 'Scratching';

  @override
  String get healthUnitKcal => 'kcal';

  @override
  String get healthUnitCelsius => '℃';

  @override
  String get healthUnitKg => 'kg';

  @override
  String get deviceCamera => 'Camera';

  @override
  String get deviceManual => 'Manual entry';

  @override
  String get reportDimVitals => 'Vitals';

  @override
  String reportBehaviorAvg(String value, String unit, String baseline) {
    return '$value $unit/day (usually $baseline)';
  }

  @override
  String reportBehaviorTotal(int total, String unit) {
    return '$total $unit';
  }

  @override
  String get reportBehaviorNone =>
      'Nothing unusual was captured in this period';

  @override
  String reportAdviceWeight(String metric, String gap, String unit) {
    return '$metric is $gap $unit away from the healthy range — check the saved weight and the last weigh-in before changing the diet';
  }

  @override
  String get findingVomit => 'Vomiting';

  @override
  String get findingLooseStool => 'Loose stool';

  @override
  String get findingFever => 'Elevated temperature';

  @override
  String get findingScratchIncrease => 'Scratching increased';

  @override
  String get findingVocalizationSpike => 'Vocalization increased';

  @override
  String get findingNextVomit =>
      'Note how often it vomits; two days in a row or refusal to eat means a vet visit';

  @override
  String get findingNextLooseStool =>
      'Check whether the food changed; two days of loose stool or any blood means a vet visit';

  @override
  String get findingNextFever =>
      'Re-check the temperature and watch appetite; if it stays high or the pet seems dull, see a vet';

  @override
  String get findingNextScratch =>
      'Check skin, ears and fleas; if it lasts three days, see a vet';

  @override
  String get findingNextVocalization =>
      'Check whether time alone or the environment changed; if it lasts three days, consider a behaviour consult';

  @override
  String get healthTrendTabVitals => 'Vitals';

  @override
  String get healthTrendTabCamera => 'Camera';

  @override
  String get weightRecordTitle => 'Log weight';

  @override
  String get weightRecordHint =>
      'Weight is entered by hand; if you log twice in one day the last one wins.';

  @override
  String get weightRecordSave => 'Save';

  @override
  String get metricDetailBoundaryVital =>
      'Temperature comes from the collar\'s IR sensor and reads high after exercise, in hot weather or just after waking; weight is entered by hand and reflects the last weigh-in of the day.';

  @override
  String get metricDetailBoundaryCamera =>
      'Captured by the camera / microphone; poor light, occlusion or your pet being out of frame can miss events — a missed event does not mean it did not happen.';

  @override
  String get metricDetailBoundaryCalories =>
      'Estimated from the day\'s steps and body weight; the breed factor is an average, so read the trend rather than single days.';

  @override
  String get deviceHomeTitle => 'Devices';

  @override
  String get deviceHomeManage => 'Manage';

  @override
  String get deviceHomeAllDevices => 'All devices';

  @override
  String deviceHomeGeneration(int generation) {
    return 'Gen $generation';
  }

  @override
  String get deviceHomeCommon => 'Features';

  @override
  String get deviceHomeAllFunctions => 'All features';

  @override
  String get deviceHomeFirmware => 'Firmware';

  @override
  String get deviceHomeFirmwareLatest => 'Up to date';

  @override
  String get deviceHomeFirmwareChecking => 'Checking…';

  @override
  String get deviceHomeFirmwareNew => 'New';

  @override
  String get deviceHomeNotifications => 'Notifications';

  @override
  String get deviceHomeOn => 'On';

  @override
  String get deviceHomeOff => 'Off';

  @override
  String get deviceHomeAddDevice => 'Add device';

  @override
  String deviceHomeStatusWithTime(String status, String time) {
    return '$status, $time reported';
  }

  @override
  String get deviceHomeEmptyTitle => 'No devices yet';

  @override
  String get deviceHomeEmptyBody => 'Add one and this page becomes its home';

  @override
  String get deviceHomeEmptySupport =>
      'Works with collar, feeder, fountain, litter box and camera';

  @override
  String get deviceHomeLoadFailed => 'Couldn\'t load devices';

  @override
  String get deviceHomeRetry => 'Retry';

  @override
  String get deviceHomeMetricLocation => 'Location';

  @override
  String get deviceHomeMetricFences => 'Fences';

  @override
  String get deviceHomeMetricTemperature => 'Temp';

  @override
  String get deviceHomeMetricFeedStock => 'Food left';

  @override
  String get deviceHomeMetricFedToday => 'Dispensed today';

  @override
  String get deviceHomeMetricFeedTimes => 'Feedings today';

  @override
  String get deviceHomeMetricWater => 'Water';

  @override
  String get deviceHomeMetricWaterTemp => 'Temp';

  @override
  String get deviceHomeMetricWaterQuality => 'Quality';

  @override
  String get deviceHomeMetricStatus => 'Status';

  @override
  String get deviceHomeMetricFirmware => 'Firmware';

  @override
  String get deviceHomeMetricLastReport => 'Last report';

  @override
  String get deviceHomeSettingsHint => 'Firmware, alerts and unbind';

  @override
  String get deviceHomeCommerceTitle => 'Consumables & services';

  @override
  String get deviceHomeCommerceRecommend => 'Recommended';

  @override
  String get deviceHomeCommerceView => 'View';

  @override
  String get deviceHomeCommerceBuy => 'Buy';

  @override
  String get deviceHomeCommerceRenew => 'Renew';

  @override
  String deviceHomeCommerceRemaining(int percent, int days) {
    return '$percent% left, about $days days';
  }

  @override
  String deviceHomeCommerceRemainingDays(int days) {
    return '$days days left';
  }

  @override
  String get deviceHomeCommerceMockToast =>
      'Demo only — buying and links aren\'t connected yet';

  @override
  String get deviceHomeCommerceConsumableCollar => 'Collar cover';

  @override
  String get deviceHomeCommerceConsumableFeeder => 'Desiccant';

  @override
  String get deviceHomeCommerceConsumableWater => 'Filter';

  @override
  String get deviceHomeCommerceConsumableLitter => 'Deodorizer';

  @override
  String get deviceHomeCommerceConsumableCamera => 'Cloud storage';

  @override
  String deviceHomeCommerceNextGen(String product) {
    return '$product (2nd gen)';
  }

  @override
  String get deviceHomeCommerceCollarPromoDetail =>
      '18% lighter, 7-day battery';

  @override
  String get deviceHomeCommerceFeederPromoDetail =>
      'Dual hopper for trips away';

  @override
  String get deviceHomeCommerceLitterPromoDetail => 'Self-seals, less odor';

  @override
  String get deviceHomeCommerceWaterPromo => 'UV sterilizer';

  @override
  String get deviceHomeCommerceWaterPromoDetail => 'Add UV to reduce bacteria';

  @override
  String get deviceHomeCommerceCameraPromo => 'AI Care membership';

  @override
  String get deviceHomeCommerceCameraPromoDetail =>
      'Flags unusual behavior, 30-day playback';

  @override
  String deviceHomeFenceCount(int count) {
    return '$count';
  }

  @override
  String get deviceHomeFenceNone => 'Not set';

  @override
  String get deviceHomeLocated => 'Located';

  @override
  String get deviceHomeNotLocated => 'No fix';

  @override
  String get deviceHomeActionLocate => 'Locate';

  @override
  String get deviceHomeActionTrack => 'Activity';

  @override
  String get deviceHomeActionFence => 'Geofence';

  @override
  String get deviceHomeActionTemperature => 'Temperature';

  @override
  String get deviceHomeActionSettings => 'Settings';

  @override
  String get deviceHomeActionFeedNow => 'Feed now';

  @override
  String get deviceHomeActionFeedPlan => 'Schedule';

  @override
  String get deviceHomeActionFeedRecords => 'Records';

  @override
  String get deviceHomeActionVoice => 'Talk';

  @override
  String get deviceHomeActionWaterDetail => 'Water & cleaning';

  @override
  String get deviceHomeActionWaterRecords => 'Water log';

  @override
  String get deviceHomeActionLitterClean => 'Clean';

  @override
  String get deviceHomeActionLitterPlans => 'Cleaning plan';

  @override
  String get deviceHomeActionLitterRecords => 'Litter log';

  @override
  String get deviceHomeActionLive => 'Live view';

  @override
  String get deviceHomeActionMessages => 'Messages';

  @override
  String get deviceProductCollar => 'Furball collar';

  @override
  String get deviceProductFeeder => 'Furball feeder';

  @override
  String get deviceProductFountain => 'Furball fountain';

  @override
  String get deviceProductLitter => 'Furball litter box';

  @override
  String get deviceProductCamera => 'Furball camera';

  @override
  String get deviceHomeNoFirmware => 'Check update';

  @override
  String get deviceProductUnknown => 'Furball device';

  @override
  String get deviceHomeUnitTimes => 'times';

  @override
  String get deviceHomeBattery => 'Battery';

  @override
  String get deviceHomeActionPlayback => 'Playback';

  @override
  String get deviceHomeActionAi => 'AI care';

  @override
  String get metricStatusNormal => 'Normal';

  @override
  String get metricStatusImproving => 'Clearly up';

  @override
  String get metricStatusLow => 'Low';

  @override
  String get metricStatusClearlyLow => 'Well below';

  @override
  String get metricStatusHigh => 'High';

  @override
  String get metricStatusClearlyHigh => 'Well above';

  @override
  String metricStatusImprovingDetail(int rate) {
    return '$rate% above usual';
  }

  @override
  String healthRangeOneSided(String min, String unit) {
    return 'Healthy range: $min+ $unit';
  }

  @override
  String healthEvidence(String basis) {
    return 'Basis: $basis';
  }

  @override
  String get dailyGoalTitle => 'Daily goal';

  @override
  String get dailyGoalHint =>
      'The goal is what you want your pet to hit each day; health is judged against the healthy range — the two never affect each other.';

  @override
  String dailyGoalSuggested(String value) {
    return 'Suggested $value (lower end of the healthy range)';
  }

  @override
  String get dailyGoalUseSuggested => 'Use suggestion';

  @override
  String get dailyGoalSave => 'Save';

  @override
  String get dailyGoalUpdated => 'Goal updated';

  @override
  String get dailyGoalInvalid => 'Goal must be greater than 0';

  @override
  String dailyGoalButton(String value) {
    return 'Goal $value';
  }

  @override
  String get dailyGoalEntry => 'Daily goals';

  @override
  String get dailyGoalEntrySub =>
      'Steps, distance, active minutes, food, water and sleep';

  @override
  String get dailyGoalNoStandard =>
      'No healthy range yet — no goal for this metric';

  @override
  String get goalEmpty => 'No daily goals set yet';

  @override
  String get dailyGoalAdjust => 'Adjust';

  @override
  String get healthAgeYoung => 'young';

  @override
  String get healthAgeAdult => 'adult';

  @override
  String get healthAgeSenior => 'senior';

  @override
  String get healthBasisGeneric => 'generic range';

  @override
  String get deviceHomePetBinding => 'Bound pet';

  @override
  String get deviceHomePetUnbound => 'Not bound';

  @override
  String get deviceHomePetUnknown => 'Pet bound';

  @override
  String get deviceHomePetChange => 'Change';

  @override
  String get deviceHomePetBind => 'Bind';

  @override
  String healthRangeAboveValue(String min, String unit) {
    return '$min+ $unit';
  }

  @override
  String get reportValueNone => '—';

  @override
  String reportCoverPeriod(String range, String devices) {
    return '$range, $devices';
  }

  @override
  String reportNextStep(String step) {
    return 'Next: $step';
  }

  @override
  String reportFocusEmptyClean(int days) {
    return 'No sustained deviation or triggered events across $days days of records.';
  }

  @override
  String reportFocusEmptyInsufficient(int days, int need) {
    return 'Only $days days recorded; sustained deviation needs $need days.';
  }

  @override
  String get reportConclusionSnapshotNoEvents => 'No events this period.';

  @override
  String get reportCardOverview => 'Overview';

  @override
  String get reportOverviewDimensions => 'By dimension';

  @override
  String get reportOverviewChange => 'vs previous period';

  @override
  String get reportOverviewRhythm => 'Events';

  @override
  String get reportOverviewCamera => 'From the camera';

  @override
  String reportChangePair(String current, String previous) {
    return 'This period $current, previous $previous';
  }

  @override
  String get reportPresetAll => 'All';

  @override
  String reportSpanLocked(int days) {
    return 'Needs $days days';
  }

  @override
  String reportCenterAdaptive(int days) {
    return '$days days recorded so far';
  }

  @override
  String get reportCenterEmptyTitle => 'No report yet';

  @override
  String get reportEmptyNoRecords =>
      'Record steps, food or sleep and a report will be built for this period.';

  @override
  String get reportEventsFilteredEmpty => 'No records in this period.';

  @override
  String reportMetricCardTitle(String metric, String span) {
    return '$metric: $span';
  }

  @override
  String reportMetricComplianceShort(int days, int need) {
    return 'Only $days days recorded; trends only until $need days.';
  }

  @override
  String reportMetricConclusion(String base, String change) {
    return '$base, $change';
  }

  @override
  String reportCardFocusCount(int count) {
    return 'Top $count to watch';
  }

  @override
  String reportDimAvgOnTrack(int total, int onTrack) {
    return '$onTrack of $total metrics have an in-range average this period';
  }

  @override
  String reportMetricChangeSummary(String change) {
    return '$change vs the previous period';
  }

  @override
  String get reportRetry => 'Retry';

  @override
  String get reportEmptyTitle => 'No records for this period yet';

  @override
  String get reportCenterFull => 'Complete records, no gaps';

  @override
  String get reportChangeVsPrevious => 'vs previous period';

  @override
  String reportAnalysisEventsFocus(String type, int count) {
    return 'The anomaly to look at first is $type ($count).';
  }

  @override
  String reportAnalysisLinkUrgent(String metric) {
    return '$metric stays in range for most of the period; the anomalies did not drag down the overall rate, so follow the focus card first.';
  }
}
