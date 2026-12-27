import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('zh'),
    Locale('en'),
  ];

  /// No description provided for @deviceSignalTitle.
  ///
  /// In zh, this message translates to:
  /// **'设备信号'**
  String get deviceSignalTitle;

  /// No description provided for @deviceSignalGps.
  ///
  /// In zh, this message translates to:
  /// **'GPS 信号'**
  String get deviceSignalGps;

  /// No description provided for @deviceSignalCell.
  ///
  /// In zh, this message translates to:
  /// **'4G 网络'**
  String get deviceSignalCell;

  /// No description provided for @deviceSignalWifi.
  ///
  /// In zh, this message translates to:
  /// **'WiFi 信号'**
  String get deviceSignalWifi;

  /// No description provided for @deviceSignalShort.
  ///
  /// In zh, this message translates to:
  /// **'4G'**
  String get deviceSignalShort;

  /// No description provided for @deviceSignalNoData.
  ///
  /// In zh, this message translates to:
  /// **'暂无数据'**
  String get deviceSignalNoData;

  /// No description provided for @deviceSignalUpdatedAt.
  ///
  /// In zh, this message translates to:
  /// **'更新于 {time}'**
  String deviceSignalUpdatedAt(String time);

  /// No description provided for @deviceSignalUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法获取，请稍后重试'**
  String get deviceSignalUnavailable;

  /// No description provided for @deviceSignalSessionExpired.
  ///
  /// In zh, this message translates to:
  /// **'登录已过期，请重新登录'**
  String get deviceSignalSessionExpired;

  /// No description provided for @collarCardTrack.
  ///
  /// In zh, this message translates to:
  /// **'运动轨迹'**
  String get collarCardTrack;

  /// No description provided for @collarCardFence.
  ///
  /// In zh, this message translates to:
  /// **'安全围栏'**
  String get collarCardFence;

  /// No description provided for @deviceSignalRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get deviceSignalRetry;

  /// No description provided for @deviceSignalLevelExcellent.
  ///
  /// In zh, this message translates to:
  /// **'极佳'**
  String get deviceSignalLevelExcellent;

  /// No description provided for @deviceSignalLevelGood.
  ///
  /// In zh, this message translates to:
  /// **'良好'**
  String get deviceSignalLevelGood;

  /// No description provided for @deviceSignalLevelFair.
  ///
  /// In zh, this message translates to:
  /// **'一般'**
  String get deviceSignalLevelFair;

  /// No description provided for @deviceSignalLevelWeak.
  ///
  /// In zh, this message translates to:
  /// **'较弱'**
  String get deviceSignalLevelWeak;

  /// No description provided for @deviceSignalLevelNone.
  ///
  /// In zh, this message translates to:
  /// **'无信号'**
  String get deviceSignalLevelNone;

  /// No description provided for @deviceGpsLocated.
  ///
  /// In zh, this message translates to:
  /// **'已定位'**
  String get deviceGpsLocated;

  /// No description provided for @deviceGpsSearching.
  ///
  /// In zh, this message translates to:
  /// **'正在定位'**
  String get deviceGpsSearching;

  /// No description provided for @deviceGpsNoFix.
  ///
  /// In zh, this message translates to:
  /// **'未定位'**
  String get deviceGpsNoFix;

  /// No description provided for @healthTrendUnlockIn.
  ///
  /// In zh, this message translates to:
  /// **'再 {days} 天解锁'**
  String healthTrendUnlockIn(int days);

  /// No description provided for @healthTrendThisWeek.
  ///
  /// In zh, this message translates to:
  /// **'本周平均'**
  String get healthTrendThisWeek;

  /// No description provided for @healthTrendLastWeek.
  ///
  /// In zh, this message translates to:
  /// **'上周平均'**
  String get healthTrendLastWeek;

  /// No description provided for @healthTrendLongTerm.
  ///
  /// In zh, this message translates to:
  /// **'12 周基线'**
  String get healthTrendLongTerm;

  /// No description provided for @healthTrendAbnormalDays.
  ///
  /// In zh, this message translates to:
  /// **'{count} 天低于平时'**
  String healthTrendAbnormalDays(int count);

  String get healthNoPetTitle;
  String get healthNoPetBody;

  /// No description provided for @deviceCollar.
  ///
  /// In zh, this message translates to:
  /// **'智能项圈'**
  String get deviceCollar;

  /// No description provided for @deviceFeeder.
  ///
  /// In zh, this message translates to:
  /// **'智能喂食器'**
  String get deviceFeeder;

  /// No description provided for @metricDetailLastYearSentence.
  ///
  /// In zh, this message translates to:
  /// **'过去 1 年，您的{pet}的日均{metric}为 {value} {unit}。'**
  String metricDetailLastYearSentence(
    String pet,
    String metric,
    String value,
    String unit,
  );

  /// No description provided for @metricDetailWeek.
  ///
  /// In zh, this message translates to:
  /// **'周'**
  String get metricDetailWeek;

  /// No description provided for @metricDetailMonth.
  ///
  /// In zh, this message translates to:
  /// **'月'**
  String get metricDetailMonth;

  /// No description provided for @metricDetailYear.
  ///
  /// In zh, this message translates to:
  /// **'年'**
  String get metricDetailYear;

  /// No description provided for @metricDetailDefinitionTitle.
  ///
  /// In zh, this message translates to:
  /// **'这一项怎么来的'**
  String get metricDetailDefinitionTitle;

  /// No description provided for @metricDetailBoundaryActivity.
  ///
  /// In zh, this message translates to:
  /// **'边界：项圈离线或没戴的时段不算进统计；缺的时段会标出来，不会按 0 处理。'**
  String get metricDetailBoundaryActivity;

  /// No description provided for @metricDetailBoundaryIntake.
  ///
  /// In zh, this message translates to:
  /// **'边界：碗内余量由重量变化推算，湿粮、多宠共食、碗被拱翻都会影响精度，所以摄入是估算值。'**
  String get metricDetailBoundaryIntake;

  /// No description provided for @healthTrendStandard.
  ///
  /// In zh, this message translates to:
  /// **'健康区间'**
  String get healthTrendStandard;

  /// No description provided for @metricBelowStandard.
  ///
  /// In zh, this message translates to:
  /// **'偏低 {gap} {unit}'**
  String metricBelowStandard(String gap, String unit);

  /// No description provided for @metricAboveStandard.
  ///
  /// In zh, this message translates to:
  /// **'偏高'**
  String get metricAboveStandard;

  /// No description provided for @metricWithinStandard.
  ///
  /// In zh, this message translates to:
  /// **'正常'**
  String get metricWithinStandard;

  /// No description provided for @reportDays.
  ///
  /// In zh, this message translates to:
  /// **'{days} 天'**
  String reportDays(int days);

  /// No description provided for @deviceCamera.
  ///
  /// In zh, this message translates to:
  /// **'摄像头'**
  String get deviceCamera;

  /// No description provided for @metricDetailBoundaryVital.
  ///
  /// In zh, this message translates to:
  /// **'体温由项圈红外测得，运动后、天热或刚睡醒时会偏高；体重由用户手动填写，反映的是当天最后一次称重。'**
  String get metricDetailBoundaryVital;

  /// No description provided for @metricDetailBoundaryCamera.
  ///
  /// In zh, this message translates to:
  /// **'由摄像头抓拍 / 麦克风识别；光线暗、被遮挡或宠物不在画面里会漏拍，漏拍不代表没发生。'**
  String get metricDetailBoundaryCamera;

  /// No description provided for @metricDetailBoundaryCalories.
  ///
  /// In zh, this message translates to:
  /// **'按当天步数与体重推算，品种消耗取的是均值；只适合看趋势，不适合逐日比对。'**
  String get metricDetailBoundaryCalories;

  /// No description provided for @deviceHomeTitle.
  ///
  /// In zh, this message translates to:
  /// **'设备'**
  String get deviceHomeTitle;

  /// No description provided for @deviceHomeManage.
  ///
  /// In zh, this message translates to:
  /// **'管理'**
  String get deviceHomeManage;

  /// No description provided for @deviceHomeAllDevices.
  ///
  /// In zh, this message translates to:
  /// **'全部设备'**
  String get deviceHomeAllDevices;

  /// No description provided for @deviceHomeGeneration.
  ///
  /// In zh, this message translates to:
  /// **'第 {generation} 代'**
  String deviceHomeGeneration(int generation);

  /// No description provided for @deviceHomeCommon.
  ///
  /// In zh, this message translates to:
  /// **'常用功能'**
  String get deviceHomeCommon;

  /// No description provided for @deviceHomeAllFunctions.
  ///
  /// In zh, this message translates to:
  /// **'全部功能'**
  String get deviceHomeAllFunctions;

  /// No description provided for @deviceHomeFirmware.
  ///
  /// In zh, this message translates to:
  /// **'固件更新'**
  String get deviceHomeFirmware;

  /// No description provided for @deviceHomeFirmwareLatest.
  ///
  /// In zh, this message translates to:
  /// **'已是最新'**
  String get deviceHomeFirmwareLatest;

  /// No description provided for @deviceHomeFirmwareChecking.
  ///
  /// In zh, this message translates to:
  /// **'检查中…'**
  String get deviceHomeFirmwareChecking;

  /// No description provided for @deviceHomeFirmwareNew.
  ///
  /// In zh, this message translates to:
  /// **'新'**
  String get deviceHomeFirmwareNew;

  /// No description provided for @deviceHomeNotifications.
  ///
  /// In zh, this message translates to:
  /// **'通知设置'**
  String get deviceHomeNotifications;

  /// No description provided for @deviceHomeOn.
  ///
  /// In zh, this message translates to:
  /// **'已开启'**
  String get deviceHomeOn;

  /// No description provided for @deviceHomeOff.
  ///
  /// In zh, this message translates to:
  /// **'已关闭'**
  String get deviceHomeOff;

  /// No description provided for @deviceHomeAddDevice.
  ///
  /// In zh, this message translates to:
  /// **'添加设备'**
  String get deviceHomeAddDevice;

  /// No description provided for @deviceHomeStatusWithTime.
  ///
  /// In zh, this message translates to:
  /// **'{status}，{time}上报'**
  String deviceHomeStatusWithTime(String status, String time);

  /// No description provided for @deviceHomeEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有设备'**
  String get deviceHomeEmptyTitle;

  /// No description provided for @deviceHomeEmptyBody.
  ///
  /// In zh, this message translates to:
  /// **'添加后，这里会变成它的主页'**
  String get deviceHomeEmptyBody;

  /// No description provided for @deviceHomeEmptySupport.
  ///
  /// In zh, this message translates to:
  /// **'支持项圈、喂食器、饮水机、猫砂盆、摄像头'**
  String get deviceHomeEmptySupport;

  /// No description provided for @deviceHomeLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'设备列表加载失败'**
  String get deviceHomeLoadFailed;

  /// No description provided for @deviceHomeRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get deviceHomeRetry;

  /// No description provided for @deviceHomeMetricLocation.
  ///
  /// In zh, this message translates to:
  /// **'定位'**
  String get deviceHomeMetricLocation;

  /// No description provided for @deviceHomeMetricFences.
  ///
  /// In zh, this message translates to:
  /// **'围栏'**
  String get deviceHomeMetricFences;

  /// No description provided for @deviceHomeMetricTemperature.
  ///
  /// In zh, this message translates to:
  /// **'体温'**
  String get deviceHomeMetricTemperature;

  /// No description provided for @deviceHomeMetricFeedStock.
  ///
  /// In zh, this message translates to:
  /// **'余粮'**
  String get deviceHomeMetricFeedStock;

  /// No description provided for @deviceHomeMetricFedToday.
  ///
  /// In zh, this message translates to:
  /// **'今日出粮'**
  String get deviceHomeMetricFedToday;

  /// No description provided for @deviceHomeMetricFeedTimes.
  ///
  /// In zh, this message translates to:
  /// **'今日喂食'**
  String get deviceHomeMetricFeedTimes;

  /// No description provided for @deviceHomeMetricWater.
  ///
  /// In zh, this message translates to:
  /// **'水量'**
  String get deviceHomeMetricWater;

  /// No description provided for @deviceHomeMetricWaterTemp.
  ///
  /// In zh, this message translates to:
  /// **'水温'**
  String get deviceHomeMetricWaterTemp;

  /// No description provided for @deviceHomeMetricWaterQuality.
  ///
  /// In zh, this message translates to:
  /// **'水质'**
  String get deviceHomeMetricWaterQuality;

  /// No description provided for @deviceHomeMetricStatus.
  ///
  /// In zh, this message translates to:
  /// **'状态'**
  String get deviceHomeMetricStatus;

  /// No description provided for @deviceHomeMetricFirmware.
  ///
  /// In zh, this message translates to:
  /// **'固件'**
  String get deviceHomeMetricFirmware;

  /// No description provided for @deviceHomeMetricLastReport.
  ///
  /// In zh, this message translates to:
  /// **'最近上报'**
  String get deviceHomeMetricLastReport;

  /// No description provided for @deviceHomeSettingsHint.
  ///
  /// In zh, this message translates to:
  /// **'固件、通知与解绑'**
  String get deviceHomeSettingsHint;

  /// No description provided for @deviceHomeCommerceTitle.
  ///
  /// In zh, this message translates to:
  /// **'耗材与服务'**
  String get deviceHomeCommerceTitle;

  /// No description provided for @deviceHomeCommerceRecommend.
  ///
  /// In zh, this message translates to:
  /// **'推荐'**
  String get deviceHomeCommerceRecommend;

  /// No description provided for @deviceHomeCommerceView.
  ///
  /// In zh, this message translates to:
  /// **'去看看'**
  String get deviceHomeCommerceView;

  /// No description provided for @deviceHomeCommerceBuy.
  ///
  /// In zh, this message translates to:
  /// **'购买'**
  String get deviceHomeCommerceBuy;

  /// No description provided for @deviceHomeCommerceRenew.
  ///
  /// In zh, this message translates to:
  /// **'续费'**
  String get deviceHomeCommerceRenew;

  /// No description provided for @deviceHomeCommerceRemaining.
  ///
  /// In zh, this message translates to:
  /// **'剩余 {percent}%，约 {days} 天'**
  String deviceHomeCommerceRemaining(int percent, int days);

  /// No description provided for @deviceHomeCommerceRemainingDays.
  ///
  /// In zh, this message translates to:
  /// **'剩余 {days} 天'**
  String deviceHomeCommerceRemainingDays(int days);

  /// No description provided for @deviceHomeCommerceMockToast.
  ///
  /// In zh, this message translates to:
  /// **'演示入口，购买与跳转暂未接入'**
  String get deviceHomeCommerceMockToast;

  /// No description provided for @deviceHomeCommerceConsumableCollar.
  ///
  /// In zh, this message translates to:
  /// **'项圈保护套'**
  String get deviceHomeCommerceConsumableCollar;

  /// No description provided for @deviceHomeCommerceConsumableFeeder.
  ///
  /// In zh, this message translates to:
  /// **'干燥剂'**
  String get deviceHomeCommerceConsumableFeeder;

  /// No description provided for @deviceHomeCommerceConsumableWater.
  ///
  /// In zh, this message translates to:
  /// **'滤芯'**
  String get deviceHomeCommerceConsumableWater;

  /// No description provided for @deviceHomeCommerceConsumableLitter.
  ///
  /// In zh, this message translates to:
  /// **'除臭盒'**
  String get deviceHomeCommerceConsumableLitter;

  /// No description provided for @deviceHomeCommerceConsumableCamera.
  ///
  /// In zh, this message translates to:
  /// **'云存储'**
  String get deviceHomeCommerceConsumableCamera;

  /// No description provided for @deviceHomeCommerceNextGen.
  ///
  /// In zh, this message translates to:
  /// **'{product} 2 代'**
  String deviceHomeCommerceNextGen(String product);

  /// No description provided for @deviceHomeCommerceCollarPromoDetail.
  ///
  /// In zh, this message translates to:
  /// **'轻 18%，续航 7 天'**
  String get deviceHomeCommerceCollarPromoDetail;

  /// No description provided for @deviceHomeCommerceFeederPromoDetail.
  ///
  /// In zh, this message translates to:
  /// **'双仓设计，出差也不怕'**
  String get deviceHomeCommerceFeederPromoDetail;

  /// No description provided for @deviceHomeCommerceLitterPromoDetail.
  ///
  /// In zh, this message translates to:
  /// **'自动打包，少闻一点'**
  String get deviceHomeCommerceLitterPromoDetail;

  /// No description provided for @deviceHomeCommerceWaterPromo.
  ///
  /// In zh, this message translates to:
  /// **'UV 杀菌模块'**
  String get deviceHomeCommerceWaterPromo;

  /// No description provided for @deviceHomeCommerceWaterPromoDetail.
  ///
  /// In zh, this message translates to:
  /// **'加装 UV，减少细菌滋生'**
  String get deviceHomeCommerceWaterPromoDetail;

  /// No description provided for @deviceHomeCommerceCameraPromo.
  ///
  /// In zh, this message translates to:
  /// **'AI 看护会员'**
  String get deviceHomeCommerceCameraPromo;

  /// No description provided for @deviceHomeCommerceCameraPromoDetail.
  ///
  /// In zh, this message translates to:
  /// **'异常行为自动标记，回看 30 天'**
  String get deviceHomeCommerceCameraPromoDetail;

  /// No description provided for @deviceHomeFenceCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个'**
  String deviceHomeFenceCount(int count);

  /// No description provided for @deviceHomeFenceNone.
  ///
  /// In zh, this message translates to:
  /// **'未设置'**
  String get deviceHomeFenceNone;

  /// No description provided for @deviceHomeLocated.
  ///
  /// In zh, this message translates to:
  /// **'已定位'**
  String get deviceHomeLocated;

  /// No description provided for @deviceHomeNotLocated.
  ///
  /// In zh, this message translates to:
  /// **'未定位'**
  String get deviceHomeNotLocated;

  /// No description provided for @deviceHomeActionLocate.
  ///
  /// In zh, this message translates to:
  /// **'实时定位'**
  String get deviceHomeActionLocate;

  /// No description provided for @deviceHomeActionTrack.
  ///
  /// In zh, this message translates to:
  /// **'运动轨迹'**
  String get deviceHomeActionTrack;

  /// No description provided for @deviceHomeActionFence.
  ///
  /// In zh, this message translates to:
  /// **'安全围栏'**
  String get deviceHomeActionFence;

  /// No description provided for @deviceHomeActionTemperature.
  ///
  /// In zh, this message translates to:
  /// **'当前体温'**
  String get deviceHomeActionTemperature;

  /// No description provided for @deviceHomeActionSettings.
  ///
  /// In zh, this message translates to:
  /// **'设备设置'**
  String get deviceHomeActionSettings;

  /// No description provided for @deviceHomeActionFeedNow.
  ///
  /// In zh, this message translates to:
  /// **'立即喂食'**
  String get deviceHomeActionFeedNow;

  /// No description provided for @deviceHomeActionFeedPlan.
  ///
  /// In zh, this message translates to:
  /// **'喂食计划'**
  String get deviceHomeActionFeedPlan;

  /// No description provided for @deviceHomeActionFeedRecords.
  ///
  /// In zh, this message translates to:
  /// **'喂食记录'**
  String get deviceHomeActionFeedRecords;

  /// No description provided for @deviceHomeActionVoice.
  ///
  /// In zh, this message translates to:
  /// **'语音对讲'**
  String get deviceHomeActionVoice;

  /// No description provided for @deviceHomeActionWaterDetail.
  ///
  /// In zh, this message translates to:
  /// **'水位与清洁'**
  String get deviceHomeActionWaterDetail;

  /// No description provided for @deviceHomeActionWaterRecords.
  ///
  /// In zh, this message translates to:
  /// **'饮水记录'**
  String get deviceHomeActionWaterRecords;

  /// No description provided for @deviceHomeActionLitterClean.
  ///
  /// In zh, this message translates to:
  /// **'清理猫砂'**
  String get deviceHomeActionLitterClean;

  /// No description provided for @deviceHomeActionLitterPlans.
  ///
  /// In zh, this message translates to:
  /// **'清洁计划'**
  String get deviceHomeActionLitterPlans;

  /// No description provided for @deviceHomeActionLitterRecords.
  ///
  /// In zh, this message translates to:
  /// **'如厕记录'**
  String get deviceHomeActionLitterRecords;

  /// No description provided for @deviceHomeActionLive.
  ///
  /// In zh, this message translates to:
  /// **'实时画面'**
  String get deviceHomeActionLive;

  /// No description provided for @deviceHomeActionMessages.
  ///
  /// In zh, this message translates to:
  /// **'消息'**
  String get deviceHomeActionMessages;

  /// No description provided for @deviceProductCollar.
  ///
  /// In zh, this message translates to:
  /// **'毛球项圈'**
  String get deviceProductCollar;

  /// No description provided for @deviceProductFeeder.
  ///
  /// In zh, this message translates to:
  /// **'毛球喂食器'**
  String get deviceProductFeeder;

  /// No description provided for @deviceProductFountain.
  ///
  /// In zh, this message translates to:
  /// **'毛球饮水机'**
  String get deviceProductFountain;

  /// No description provided for @deviceProductLitter.
  ///
  /// In zh, this message translates to:
  /// **'毛球猫砂盆'**
  String get deviceProductLitter;

  /// No description provided for @deviceProductCamera.
  ///
  /// In zh, this message translates to:
  /// **'毛球摄像头'**
  String get deviceProductCamera;

  /// No description provided for @deviceHomeNoFirmware.
  ///
  /// In zh, this message translates to:
  /// **'检查更新'**
  String get deviceHomeNoFirmware;

  /// No description provided for @deviceProductUnknown.
  ///
  /// In zh, this message translates to:
  /// **'毛球设备'**
  String get deviceProductUnknown;

  /// No description provided for @deviceHomeUnitTimes.
  ///
  /// In zh, this message translates to:
  /// **'次'**
  String get deviceHomeUnitTimes;

  /// No description provided for @deviceHomeBattery.
  ///
  /// In zh, this message translates to:
  /// **'电量'**
  String get deviceHomeBattery;

  /// No description provided for @deviceHomeActionPlayback.
  ///
  /// In zh, this message translates to:
  /// **'回看'**
  String get deviceHomeActionPlayback;

  /// No description provided for @deviceHomeActionAi.
  ///
  /// In zh, this message translates to:
  /// **'AI 看护'**
  String get deviceHomeActionAi;

  /// No description provided for @dailyGoalSuggested.
  ///
  /// In zh, this message translates to:
  /// **'建议 {value}（健康区间下限）'**
  String dailyGoalSuggested(String value);

  /// No description provided for @dailyGoalButton.
  ///
  /// In zh, this message translates to:
  /// **'目标 {value}'**
  String dailyGoalButton(String value);

  /// No description provided for @dailyGoalNoStandard.
  ///
  /// In zh, this message translates to:
  /// **'这一项还没有健康区间，先不设目标'**
  String get dailyGoalNoStandard;

  /// No description provided for @goalEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有设置每日目标'**
  String get goalEmpty;

  /// No description provided for @dailyGoalAdjust.
  ///
  /// In zh, this message translates to:
  /// **'调整'**
  String get dailyGoalAdjust;

  /// No description provided for @deviceHomePetBinding.
  ///
  /// In zh, this message translates to:
  /// **'绑定宠物'**
  String get deviceHomePetBinding;

  /// No description provided for @deviceHomePetUnbound.
  ///
  /// In zh, this message translates to:
  /// **'未绑定'**
  String get deviceHomePetUnbound;

  /// No description provided for @deviceHomePetUnknown.
  ///
  /// In zh, this message translates to:
  /// **'已绑定宠物'**
  String get deviceHomePetUnknown;

  /// No description provided for @deviceHomePetChange.
  ///
  /// In zh, this message translates to:
  /// **'更换'**
  String get deviceHomePetChange;

  /// No description provided for @deviceHomePetBind.
  ///
  /// In zh, this message translates to:
  /// **'去绑定'**
  String get deviceHomePetBind;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
