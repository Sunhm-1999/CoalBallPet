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
  String healthTrendUnlockIn(int days) {
    return '再 $days 天解锁';
  }

  @override
  String get healthTrendThisWeek => '本周平均';

  @override
  String get healthTrendLastWeek => '上周平均';

  @override
  String get healthTrendLongTerm => '12 周基线';

  @override
  String healthTrendAbnormalDays(int count) {
    return '$count 天低于平时';
  }

  @override
  String get healthNoPetTitle => '还没有宠物档案';

  @override
  String get healthNoPetBody => '添加宠物后，这里会显示它的健康趋势。';

  @override
  String get deviceCollar => '智能项圈';

  @override
  String get deviceFeeder => '智能喂食器';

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
  String get healthTrendStandard => '健康区间';

  @override
  String metricBelowStandard(String gap, String unit) {
    return '偏低 $gap $unit';
  }

  @override
  String get metricAboveStandard => '偏高';

  @override
  String get metricWithinStandard => '正常';

  @override
  String reportDays(int days) {
    return '$days 天';
  }

  @override
  String get deviceCamera => '摄像头';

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
  String dailyGoalSuggested(String value) {
    return '建议 $value（健康区间下限）';
  }

  @override
  String dailyGoalButton(String value) {
    return '目标 $value';
  }

  @override
  String get dailyGoalNoStandard => '这一项还没有健康区间，先不设目标';

  @override
  String get goalEmpty => '还没有设置每日目标';

  @override
  String get dailyGoalAdjust => '调整';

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
}
