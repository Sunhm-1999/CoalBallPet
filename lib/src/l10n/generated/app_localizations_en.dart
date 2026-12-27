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
  String healthTrendUnlockIn(int days) {
    return '$days days to unlock';
  }

  @override
  String get healthTrendThisWeek => 'This week avg';

  @override
  String get healthTrendLastWeek => 'Last week avg';

  @override
  String get healthTrendLongTerm => '12-week base';

  @override
  String healthTrendAbnormalDays(int count) {
    return '$count days below usual';
  }

  @override
  String get healthNoPetTitle => 'No pet profile yet';

  @override
  String get healthNoPetBody => 'Add a pet to see its health trends here.';

  @override
  String get deviceCollar => 'Smart collar';

  @override
  String get deviceFeeder => 'Smart feeder';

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
  String get healthTrendStandard => 'Healthy range';

  @override
  String metricBelowStandard(String gap, String unit) {
    return '$gap $unit low';
  }

  @override
  String get metricAboveStandard => 'High';

  @override
  String get metricWithinStandard => 'Normal';

  @override
  String reportDays(int days) {
    return '$days days';
  }

  @override
  String get deviceCamera => 'Camera';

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
  String dailyGoalSuggested(String value) {
    return 'Suggested $value (lower end of the healthy range)';
  }

  @override
  String dailyGoalButton(String value) {
    return 'Goal $value';
  }

  @override
  String get dailyGoalNoStandard =>
      'No healthy range yet — no goal for this metric';

  @override
  String get goalEmpty => 'No daily goals set yet';

  @override
  String get dailyGoalAdjust => 'Adjust';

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
}
