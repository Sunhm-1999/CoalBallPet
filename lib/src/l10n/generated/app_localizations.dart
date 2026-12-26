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

  /// No description provided for @healthMetricSteps.
  ///
  /// In zh, this message translates to:
  /// **'步数'**
  String get healthMetricSteps;

  /// No description provided for @healthMetricDistance.
  ///
  /// In zh, this message translates to:
  /// **'距离'**
  String get healthMetricDistance;

  /// No description provided for @healthMetricActiveMinutes.
  ///
  /// In zh, this message translates to:
  /// **'活动时长'**
  String get healthMetricActiveMinutes;

  /// No description provided for @healthMetricFood.
  ///
  /// In zh, this message translates to:
  /// **'进食'**
  String get healthMetricFood;

  /// No description provided for @healthMetricWater.
  ///
  /// In zh, this message translates to:
  /// **'饮水'**
  String get healthMetricWater;

  /// No description provided for @healthMetricMeals.
  ///
  /// In zh, this message translates to:
  /// **'喂食次数'**
  String get healthMetricMeals;

  /// No description provided for @healthMetricSleep.
  ///
  /// In zh, this message translates to:
  /// **'睡眠时长'**
  String get healthMetricSleep;

  /// No description provided for @healthUnitSteps.
  ///
  /// In zh, this message translates to:
  /// **'步'**
  String get healthUnitSteps;

  /// No description provided for @healthUnitKm.
  ///
  /// In zh, this message translates to:
  /// **'km'**
  String get healthUnitKm;

  /// No description provided for @healthUnitMinutes.
  ///
  /// In zh, this message translates to:
  /// **'分钟'**
  String get healthUnitMinutes;

  /// No description provided for @healthUnitGram.
  ///
  /// In zh, this message translates to:
  /// **'g'**
  String get healthUnitGram;

  /// No description provided for @healthUnitMl.
  ///
  /// In zh, this message translates to:
  /// **'ml'**
  String get healthUnitMl;

  /// No description provided for @healthUnitTimes.
  ///
  /// In zh, this message translates to:
  /// **'次'**
  String get healthUnitTimes;

  /// No description provided for @healthUnitHours.
  ///
  /// In zh, this message translates to:
  /// **'小时'**
  String get healthUnitHours;

  /// No description provided for @healthTrendTabSport.
  ///
  /// In zh, this message translates to:
  /// **'运动'**
  String get healthTrendTabSport;

  /// No description provided for @healthTrendTabDiet.
  ///
  /// In zh, this message translates to:
  /// **'饮食'**
  String get healthTrendTabDiet;

  /// No description provided for @healthTrendTabSleep.
  ///
  /// In zh, this message translates to:
  /// **'睡眠'**
  String get healthTrendTabSleep;

  /// No description provided for @healthTrendLockedGroup.
  ///
  /// In zh, this message translates to:
  /// **'数据积累中'**
  String get healthTrendLockedGroup;

  /// No description provided for @healthSourceLitter.
  ///
  /// In zh, this message translates to:
  /// **'如厕次数与停留时长由猫砂盆自动记录；没有设备时先绑定，不在报告里编造次数。'**
  String get healthSourceLitter;

  /// No description provided for @healthSourceVitals.
  ///
  /// In zh, this message translates to:
  /// **'体重可以手动记一笔，体温由项圈上报；没有设备时先绑定。'**
  String get healthSourceVitals;

  /// No description provided for @healthSourceCamera.
  ///
  /// In zh, this message translates to:
  /// **'呕吐、软便、抓挠、叫声由摄像头识别；没有设备时先绑定。'**
  String get healthSourceCamera;

  /// No description provided for @chartLegendTarget.
  ///
  /// In zh, this message translates to:
  /// **'健康指标'**
  String get chartLegendTarget;

  /// No description provided for @chartLegendBelowRange.
  ///
  /// In zh, this message translates to:
  /// **'低于健康指标'**
  String get chartLegendBelowRange;

  /// No description provided for @healthTrendUnlockIn.
  ///
  /// In zh, this message translates to:
  /// **'再 {days} 天解锁'**
  String healthTrendUnlockIn(int days);

  /// No description provided for @healthTrendPetFallback.
  ///
  /// In zh, this message translates to:
  /// **'宠物'**
  String get healthTrendPetFallback;

  /// No description provided for @healthTrendLast7Avg.
  ///
  /// In zh, this message translates to:
  /// **'过去 7 天，您的{pet}的日均{metric}达到 {value} {unit}。'**
  String healthTrendLast7Avg(
    String pet,
    String metric,
    String value,
    String unit,
  );

  /// No description provided for @healthTrendLast7Empty.
  ///
  /// In zh, this message translates to:
  /// **'过去 7 天，您的{pet}还没有{metric}记录。'**
  String healthTrendLast7Empty(String pet, String metric);

  /// No description provided for @weekdayMonShort.
  ///
  /// In zh, this message translates to:
  /// **'一'**
  String get weekdayMonShort;

  /// No description provided for @weekdayTueShort.
  ///
  /// In zh, this message translates to:
  /// **'二'**
  String get weekdayTueShort;

  /// No description provided for @weekdayWedShort.
  ///
  /// In zh, this message translates to:
  /// **'三'**
  String get weekdayWedShort;

  /// No description provided for @weekdayThuShort.
  ///
  /// In zh, this message translates to:
  /// **'四'**
  String get weekdayThuShort;

  /// No description provided for @weekdayFriShort.
  ///
  /// In zh, this message translates to:
  /// **'五'**
  String get weekdayFriShort;

  /// No description provided for @weekdaySatShort.
  ///
  /// In zh, this message translates to:
  /// **'六'**
  String get weekdaySatShort;

  /// No description provided for @weekdaySunShort.
  ///
  /// In zh, this message translates to:
  /// **'日'**
  String get weekdaySunShort;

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

  /// No description provided for @healthTrendAccumulating.
  ///
  /// In zh, this message translates to:
  /// **'已记录 {days}/{total} 天，攒够 7 天才能和「平时」比'**
  String healthTrendAccumulating(int days, int total);

  /// No description provided for @healthTrendAbnormalDays.
  ///
  /// In zh, this message translates to:
  /// **'{count} 天低于平时'**
  String healthTrendAbnormalDays(int count);

  /// No description provided for @healthReportEntryTitle.
  ///
  /// In zh, this message translates to:
  /// **'健康报告'**
  String get healthReportEntryTitle;

  /// No description provided for @healthReportHeroHint.
  ///
  /// In zh, this message translates to:
  /// **'看这段时间的变化、需要关注的事和下一步建议'**
  String get healthReportHeroHint;

  String get healthNoPetTitle;
  String get healthNoPetBody;

  /// No description provided for @healthReportEntrySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'{year} 年度报告 · 已记录 {days} 天'**
  String healthReportEntrySubtitle(int year, int days);

  /// No description provided for @findingActivityDropLight.
  ///
  /// In zh, this message translates to:
  /// **'活动比平时少'**
  String get findingActivityDropLight;

  /// No description provided for @findingActivityDropHeavy.
  ///
  /// In zh, this message translates to:
  /// **'活动明显偏少'**
  String get findingActivityDropHeavy;

  /// No description provided for @findingIntakeDrop.
  ///
  /// In zh, this message translates to:
  /// **'吃得比平时少'**
  String get findingIntakeDrop;

  /// No description provided for @findingDualDrop.
  ///
  /// In zh, this message translates to:
  /// **'吃动双降'**
  String get findingDualDrop;

  /// No description provided for @findingSleepSurge.
  ///
  /// In zh, this message translates to:
  /// **'睡眠明显变长'**
  String get findingSleepSurge;

  /// No description provided for @findingNightWaking.
  ///
  /// In zh, this message translates to:
  /// **'夜里醒得多'**
  String get findingNightWaking;

  /// No description provided for @findingMealSkip.
  ///
  /// In zh, this message translates to:
  /// **'漏了一餐'**
  String get findingMealSkip;

  /// No description provided for @findingLongStillness.
  ///
  /// In zh, this message translates to:
  /// **'长时间没动'**
  String get findingLongStillness;

  /// No description provided for @findingFenceExit.
  ///
  /// In zh, this message translates to:
  /// **'出了围栏'**
  String get findingFenceExit;

  /// No description provided for @findingNoIntake.
  ///
  /// In zh, this message translates to:
  /// **'长时间没吃'**
  String get findingNoIntake;

  /// No description provided for @findingGaitAsymmetry.
  ///
  /// In zh, this message translates to:
  /// **'走路步态不对称'**
  String get findingGaitAsymmetry;

  /// No description provided for @findingActivityUp.
  ///
  /// In zh, this message translates to:
  /// **'活动比平时多'**
  String get findingActivityUp;

  /// No description provided for @findingAllNormal.
  ///
  /// In zh, this message translates to:
  /// **'各项都在平时范围内'**
  String get findingAllNormal;

  /// No description provided for @findingNextDualDrop.
  ///
  /// In zh, this message translates to:
  /// **'先确认出粮正常、项圈在线，再观察 24 小时；没有好转就去医院。'**
  String get findingNextDualDrop;

  /// No description provided for @findingNextActivityHeavy.
  ///
  /// In zh, this message translates to:
  /// **'连续 3 天不回升，建议咨询兽医并带上这份报告。'**
  String get findingNextActivityHeavy;

  /// No description provided for @findingNextActivityLight.
  ///
  /// In zh, this message translates to:
  /// **'可能只是今天没出门，陪它玩一会儿再观察。'**
  String get findingNextActivityLight;

  /// No description provided for @findingNextIntakeDrop.
  ///
  /// In zh, this message translates to:
  /// **'确认是否换粮、挑食或多宠共食；持续下降到第 3 天建议咨询兽医。'**
  String get findingNextIntakeDrop;

  /// No description provided for @findingNextSleepSurge.
  ///
  /// In zh, this message translates to:
  /// **'观察精神状态和活动量一起看，别只看睡眠时长。'**
  String get findingNextSleepSurge;

  /// No description provided for @findingNextNightWaking.
  ///
  /// In zh, this message translates to:
  /// **'先排除发情、环境噪音和光线；连续两周建议做认知障碍筛查。'**
  String get findingNextNightWaking;

  /// No description provided for @findingNextMealSkip.
  ///
  /// In zh, this message translates to:
  /// **'确认出粮是否失败、粮仓是否有粮，再判断是不是食欲问题。'**
  String get findingNextMealSkip;

  /// No description provided for @findingNextAllNormal.
  ///
  /// In zh, this message translates to:
  /// **'按平常节奏继续记录就好。'**
  String get findingNextAllNormal;

  /// No description provided for @findingNextActivityUp.
  ///
  /// In zh, this message translates to:
  /// **'保持当前的活动节奏，注意别突然加量。'**
  String get findingNextActivityUp;

  /// No description provided for @findingLevelUrgent.
  ///
  /// In zh, this message translates to:
  /// **'异常'**
  String get findingLevelUrgent;

  /// No description provided for @findingLevelWatch.
  ///
  /// In zh, this message translates to:
  /// **'需注意'**
  String get findingLevelWatch;

  /// No description provided for @findingLevelNormal.
  ///
  /// In zh, this message translates to:
  /// **'正常'**
  String get findingLevelNormal;

  /// No description provided for @findingConsecutiveDays.
  ///
  /// In zh, this message translates to:
  /// **'连续 {days} 天'**
  String findingConsecutiveDays(int days);

  /// No description provided for @findingCurrentOnly.
  ///
  /// In zh, this message translates to:
  /// **'今天 {current}'**
  String findingCurrentOnly(String current);

  /// No description provided for @findingLowerThanBaseline.
  ///
  /// In zh, this message translates to:
  /// **'{current}，平时 {baseline}，低了 {percent}%'**
  String findingLowerThanBaseline(String current, String baseline, int percent);

  /// No description provided for @findingHigherThanBaseline.
  ///
  /// In zh, this message translates to:
  /// **'{current}，平时 {baseline}，高了 {percent}%'**
  String findingHigherThanBaseline(
    String current,
    String baseline,
    int percent,
  );

  /// No description provided for @reportTitle.
  ///
  /// In zh, this message translates to:
  /// **'健康报告'**
  String get reportTitle;

  /// No description provided for @reportLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'报告生成失败，请稍后重试'**
  String get reportLoadFailed;

  /// No description provided for @reportSectionOverview.
  ///
  /// In zh, this message translates to:
  /// **'概览'**
  String get reportSectionOverview;

  /// No description provided for @reportSectionReason.
  ///
  /// In zh, this message translates to:
  /// **'原因'**
  String get reportSectionReason;

  /// No description provided for @reportPeriodLabel.
  ///
  /// In zh, this message translates to:
  /// **'{y1} 年 {m1} 月 – {y2} 年 {m2} 月'**
  String reportPeriodLabel(int y1, int m1, int y2, int m2);

  /// No description provided for @reportCoverageTitle.
  ///
  /// In zh, this message translates to:
  /// **'数据完整度'**
  String get reportCoverageTitle;

  /// No description provided for @reportStandardLabel.
  ///
  /// In zh, this message translates to:
  /// **'判定依据：{family}（品种族）'**
  String reportStandardLabel(String family);

  /// No description provided for @reportStandardFallback.
  ///
  /// In zh, this message translates to:
  /// **'暂未收录该品种，按物种与年龄的通用区间判定'**
  String get reportStandardFallback;

  /// No description provided for @reportVerdictAction.
  ///
  /// In zh, this message translates to:
  /// **'有 {count} 项异常'**
  String reportVerdictAction(int count);

  /// No description provided for @reportVerdictWatch.
  ///
  /// In zh, this message translates to:
  /// **'有 {count} 项需注意'**
  String reportVerdictWatch(int count);

  /// No description provided for @reportVerdictStable.
  ///
  /// In zh, this message translates to:
  /// **'整体平稳，各项都在平时范围内'**
  String get reportVerdictStable;

  /// No description provided for @reportCurrentLabel.
  ///
  /// In zh, this message translates to:
  /// **'本期'**
  String get reportCurrentLabel;

  /// No description provided for @reportBaselineLabel.
  ///
  /// In zh, this message translates to:
  /// **'平时'**
  String get reportBaselineLabel;

  /// No description provided for @reportStandardMainLabel.
  ///
  /// In zh, this message translates to:
  /// **'健康区间'**
  String get reportStandardMainLabel;

  /// No description provided for @reportNoData.
  ///
  /// In zh, this message translates to:
  /// **'暂无数据'**
  String get reportNoData;

  /// No description provided for @reportAvailabilityAccumulating.
  ///
  /// In zh, this message translates to:
  /// **'数据积累中'**
  String get reportAvailabilityAccumulating;

  /// No description provided for @reportAvailabilityLocked.
  ///
  /// In zh, this message translates to:
  /// **'缺设备'**
  String get reportAvailabilityLocked;

  /// No description provided for @reportAvailabilityEstimated.
  ///
  /// In zh, this message translates to:
  /// **'估算'**
  String get reportAvailabilityEstimated;

  /// No description provided for @reportAvailabilityUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'暂不支持'**
  String get reportAvailabilityUnsupported;

  /// No description provided for @reportConfidenceHigh.
  ///
  /// In zh, this message translates to:
  /// **'高'**
  String get reportConfidenceHigh;

  /// No description provided for @reportConfidenceMedium.
  ///
  /// In zh, this message translates to:
  /// **'中'**
  String get reportConfidenceMedium;

  /// No description provided for @reportConfidenceLow.
  ///
  /// In zh, this message translates to:
  /// **'低'**
  String get reportConfidenceLow;

  /// No description provided for @reportConfidenceLabel.
  ///
  /// In zh, this message translates to:
  /// **'可信度：{level}'**
  String reportConfidenceLabel(String level);

  /// No description provided for @gapCollarOffline.
  ///
  /// In zh, this message translates to:
  /// **'项圈离线'**
  String get gapCollarOffline;

  /// No description provided for @gapFeederOffline.
  ///
  /// In zh, this message translates to:
  /// **'喂食器离线'**
  String get gapFeederOffline;

  /// No description provided for @gapNoBaseline.
  ///
  /// In zh, this message translates to:
  /// **'基线不足'**
  String get gapNoBaseline;

  /// No description provided for @gapEstimatedIntake.
  ///
  /// In zh, this message translates to:
  /// **'摄入为估算'**
  String get gapEstimatedIntake;

  /// No description provided for @gapMultiPet.
  ///
  /// In zh, this message translates to:
  /// **'多宠共食'**
  String get gapMultiPet;

  /// No description provided for @gapDeviceNotBound.
  ///
  /// In zh, this message translates to:
  /// **'设备未绑定'**
  String get gapDeviceNotBound;

  /// No description provided for @gapUnsupportedSensor.
  ///
  /// In zh, this message translates to:
  /// **'缺传感器'**
  String get gapUnsupportedSensor;

  /// No description provided for @gapMissingWeight.
  ///
  /// In zh, this message translates to:
  /// **'缺体重'**
  String get gapMissingWeight;

  /// No description provided for @reportVerdictInsufficient.
  ///
  /// In zh, this message translates to:
  /// **'数据还不够做对比，先把这几天看住；攒够 7 天会给「比平时」的结论。'**
  String get reportVerdictInsufficient;

  /// No description provided for @reportCenterTitle.
  ///
  /// In zh, this message translates to:
  /// **'报告中心'**
  String get reportCenterTitle;

  /// No description provided for @reportCenterOpen.
  ///
  /// In zh, this message translates to:
  /// **'查看报告'**
  String get reportCenterOpen;

  /// No description provided for @dataCatalogRecordedDays.
  ///
  /// In zh, this message translates to:
  /// **'累计记录 {days} 天'**
  String dataCatalogRecordedDays(int days);

  /// No description provided for @dataCatalogSource.
  ///
  /// In zh, this message translates to:
  /// **'来源：{device}'**
  String dataCatalogSource(String device);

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

  /// No description provided for @deviceFountain.
  ///
  /// In zh, this message translates to:
  /// **'智能饮水机'**
  String get deviceFountain;

  /// No description provided for @deviceLitterBox.
  ///
  /// In zh, this message translates to:
  /// **'智能猫砂盆'**
  String get deviceLitterBox;

  /// No description provided for @metricDetailPetFallback.
  ///
  /// In zh, this message translates to:
  /// **'宠物'**
  String get metricDetailPetFallback;

  /// No description provided for @metricDetailSummaryTab.
  ///
  /// In zh, this message translates to:
  /// **'摘要'**
  String get metricDetailSummaryTab;

  /// No description provided for @metricDetailTrendTab.
  ///
  /// In zh, this message translates to:
  /// **'趋势'**
  String get metricDetailTrendTab;

  /// No description provided for @metricDetailWeeklyTitle.
  ///
  /// In zh, this message translates to:
  /// **'每周摘要'**
  String get metricDetailWeeklyTitle;

  /// No description provided for @metricDetailMonthlyTitle.
  ///
  /// In zh, this message translates to:
  /// **'月度摘要'**
  String get metricDetailMonthlyTitle;

  /// No description provided for @metricDetailYearlyTitle.
  ///
  /// In zh, this message translates to:
  /// **'年度摘要'**
  String get metricDetailYearlyTitle;

  /// No description provided for @metricDetailLast30Title.
  ///
  /// In zh, this message translates to:
  /// **'最近 30 天'**
  String get metricDetailLast30Title;

  /// No description provided for @metricDetailHalfYearTitle.
  ///
  /// In zh, this message translates to:
  /// **'最近半年'**
  String get metricDetailHalfYearTitle;

  /// No description provided for @metricDetailOneYearTitle.
  ///
  /// In zh, this message translates to:
  /// **'最近 1 年'**
  String get metricDetailOneYearTitle;

  /// No description provided for @metricDetailDailyAverage.
  ///
  /// In zh, this message translates to:
  /// **'日均'**
  String get metricDetailDailyAverage;

  /// No description provided for @metricDetailThisMonth.
  ///
  /// In zh, this message translates to:
  /// **'本月'**
  String get metricDetailThisMonth;

  /// No description provided for @metricDetailLastMonth.
  ///
  /// In zh, this message translates to:
  /// **'上月'**
  String get metricDetailLastMonth;

  /// No description provided for @metricDetailThisYear.
  ///
  /// In zh, this message translates to:
  /// **'今年'**
  String get metricDetailThisYear;

  /// No description provided for @metricDetailLastYear.
  ///
  /// In zh, this message translates to:
  /// **'去年'**
  String get metricDetailLastYear;

  /// No description provided for @metricDetailLast5Weeks.
  ///
  /// In zh, this message translates to:
  /// **'5 周平均'**
  String get metricDetailLast5Weeks;

  /// No description provided for @monthJanShort.
  ///
  /// In zh, this message translates to:
  /// **'1月'**
  String get monthJanShort;

  /// No description provided for @monthFebShort.
  ///
  /// In zh, this message translates to:
  /// **'2月'**
  String get monthFebShort;

  /// No description provided for @monthMarShort.
  ///
  /// In zh, this message translates to:
  /// **'3月'**
  String get monthMarShort;

  /// No description provided for @monthAprShort.
  ///
  /// In zh, this message translates to:
  /// **'4月'**
  String get monthAprShort;

  /// No description provided for @monthMayShort.
  ///
  /// In zh, this message translates to:
  /// **'5月'**
  String get monthMayShort;

  /// No description provided for @monthJunShort.
  ///
  /// In zh, this message translates to:
  /// **'6月'**
  String get monthJunShort;

  /// No description provided for @monthJulShort.
  ///
  /// In zh, this message translates to:
  /// **'7月'**
  String get monthJulShort;

  /// No description provided for @monthAugShort.
  ///
  /// In zh, this message translates to:
  /// **'8月'**
  String get monthAugShort;

  /// No description provided for @monthSepShort.
  ///
  /// In zh, this message translates to:
  /// **'9月'**
  String get monthSepShort;

  /// No description provided for @monthOctShort.
  ///
  /// In zh, this message translates to:
  /// **'10月'**
  String get monthOctShort;

  /// No description provided for @monthNovShort.
  ///
  /// In zh, this message translates to:
  /// **'11月'**
  String get monthNovShort;

  /// No description provided for @monthDecShort.
  ///
  /// In zh, this message translates to:
  /// **'12月'**
  String get monthDecShort;

  /// No description provided for @metricDetailLast3Months.
  ///
  /// In zh, this message translates to:
  /// **'最近 3 个月'**
  String get metricDetailLast3Months;

  /// No description provided for @metricDetailPrior9Months.
  ///
  /// In zh, this message translates to:
  /// **'之前 9 个月'**
  String get metricDetailPrior9Months;

  /// No description provided for @metricDetailPrior21Weeks.
  ///
  /// In zh, this message translates to:
  /// **'21 周平均'**
  String get metricDetailPrior21Weeks;

  /// No description provided for @metricDetailWeekSentence.
  ///
  /// In zh, this message translates to:
  /// **'过去 7 天，您的{pet}的日均{metric}达到 {value} {unit}。'**
  String metricDetailWeekSentence(
    String pet,
    String metric,
    String value,
    String unit,
  );

  /// No description provided for @metricDetailMonthUp.
  ///
  /// In zh, this message translates to:
  /// **'您的{pet}本月日均{metric}比上个月多 {amount} {unit}。'**
  String metricDetailMonthUp(
    String pet,
    String metric,
    String amount,
    String unit,
  );

  /// No description provided for @metricDetailMonthDown.
  ///
  /// In zh, this message translates to:
  /// **'您的{pet}本月日均{metric}比上个月少 {amount} {unit}。'**
  String metricDetailMonthDown(
    String pet,
    String metric,
    String amount,
    String unit,
  );

  /// No description provided for @metricDetailMonthSame.
  ///
  /// In zh, this message translates to:
  /// **'您的{pet}本月日均{metric}和上个月相仿。'**
  String metricDetailMonthSame(String pet, String metric);

  /// No description provided for @metricDetailYearUp.
  ///
  /// In zh, this message translates to:
  /// **'平均而言，您的{pet}今年的{metric}比去年多 {amount} {unit}。'**
  String metricDetailYearUp(
    String pet,
    String metric,
    String amount,
    String unit,
  );

  /// No description provided for @metricDetailYearDown.
  ///
  /// In zh, this message translates to:
  /// **'平均而言，您的{pet}今年的{metric}比去年少 {amount} {unit}。'**
  String metricDetailYearDown(
    String pet,
    String metric,
    String amount,
    String unit,
  );

  /// No description provided for @metricDetailYearSame.
  ///
  /// In zh, this message translates to:
  /// **'平均而言，您的{pet}今年的{metric}和去年相仿。'**
  String metricDetailYearSame(String pet, String metric);

  /// No description provided for @metricDetailLast30Sentence.
  ///
  /// In zh, this message translates to:
  /// **'过去 30 天，您的{pet}的日均{metric}为 {value} {unit}。'**
  String metricDetailLast30Sentence(
    String pet,
    String metric,
    String value,
    String unit,
  );

  /// No description provided for @metricDetailHalfYearUp.
  ///
  /// In zh, this message translates to:
  /// **'您的{pet}过去 5 周的日均{metric}比之前 21 周有所上升。'**
  String metricDetailHalfYearUp(String pet, String metric);

  /// No description provided for @metricDetailHalfYearDown.
  ///
  /// In zh, this message translates to:
  /// **'您的{pet}过去 5 周的日均{metric}比之前 21 周有所下降。'**
  String metricDetailHalfYearDown(String pet, String metric);

  /// No description provided for @metricDetailHalfYearSame.
  ///
  /// In zh, this message translates to:
  /// **'您的{pet}过去 5 周的日均{metric}和之前 21 周相仿。'**
  String metricDetailHalfYearSame(String pet, String metric);

  /// No description provided for @metricDetailQuarterUp.
  ///
  /// In zh, this message translates to:
  /// **'您的{pet}最近 3 个月的日均{metric}比之前 9 个月有所上升。'**
  String metricDetailQuarterUp(String pet, String metric);

  /// No description provided for @metricDetailQuarterDown.
  ///
  /// In zh, this message translates to:
  /// **'您的{pet}最近 3 个月的日均{metric}比之前 9 个月有所下降。'**
  String metricDetailQuarterDown(String pet, String metric);

  /// No description provided for @metricDetailQuarterSame.
  ///
  /// In zh, this message translates to:
  /// **'您的{pet}最近 3 个月的日均{metric}和之前 9 个月相仿。'**
  String metricDetailQuarterSame(String pet, String metric);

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

  /// No description provided for @metricDetailNoData.
  ///
  /// In zh, this message translates to:
  /// **'还没有足够记录'**
  String get metricDetailNoData;

  /// No description provided for @metricDetailRecord.
  ///
  /// In zh, this message translates to:
  /// **'记一笔'**
  String get metricDetailRecord;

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

  /// No description provided for @statusTitle.
  ///
  /// In zh, this message translates to:
  /// **'今日状态'**
  String get statusTitle;

  /// No description provided for @statusD1.
  ///
  /// In zh, this message translates to:
  /// **'今天很精神：动够了、吃得正常，没有异常。'**
  String get statusD1;

  /// No description provided for @statusD2.
  ///
  /// In zh, this message translates to:
  /// **'一切正常，今天比较安静。'**
  String get statusD2;

  /// No description provided for @statusD3.
  ///
  /// In zh, this message translates to:
  /// **'今天动得比平时少，先看看吃饭和睡觉是否正常。'**
  String get statusD3;

  /// No description provided for @statusD4.
  ///
  /// In zh, this message translates to:
  /// **'今天比平时少动了不少，先观察一天。'**
  String get statusD4;

  /// No description provided for @statusD5.
  ///
  /// In zh, this message translates to:
  /// **'这两天吃得少、动得也少，观察 24 小时，没好转就去医院。'**
  String get statusD5;

  /// No description provided for @statusD6.
  ///
  /// In zh, this message translates to:
  /// **'走路有点不对称，可能有疼痛，建议让医生看一下。'**
  String get statusD6;

  /// No description provided for @statusD7.
  ///
  /// In zh, this message translates to:
  /// **'有情况需要马上处理，先看定位和最后更新时间。'**
  String get statusD7;

  /// No description provided for @statusD8.
  ///
  /// In zh, this message translates to:
  /// **'昨晚醒了好几次，可能不舒服，也可能作息乱了。'**
  String get statusD8;

  /// No description provided for @statusInsufficient.
  ///
  /// In zh, this message translates to:
  /// **'还看不出状态：数据不足 7 天，先把今天记完。'**
  String get statusInsufficient;

  /// No description provided for @healthMetricNightAwake.
  ///
  /// In zh, this message translates to:
  /// **'夜醒次数'**
  String get healthMetricNightAwake;

  /// No description provided for @healthMetricFeedingSpeed.
  ///
  /// In zh, this message translates to:
  /// **'进食速度'**
  String get healthMetricFeedingSpeed;

  /// No description provided for @healthMetricWaterCount.
  ///
  /// In zh, this message translates to:
  /// **'饮水次数'**
  String get healthMetricWaterCount;

  /// No description provided for @healthMetricGait.
  ///
  /// In zh, this message translates to:
  /// **'步态对称性'**
  String get healthMetricGait;

  /// No description provided for @healthMetricLitter.
  ///
  /// In zh, this message translates to:
  /// **'如厕次数'**
  String get healthMetricLitter;

  /// No description provided for @healthMetricLitterDuration.
  ///
  /// In zh, this message translates to:
  /// **'如厕时长'**
  String get healthMetricLitterDuration;

  /// No description provided for @healthMetricUrine.
  ///
  /// In zh, this message translates to:
  /// **'尿团数'**
  String get healthMetricUrine;

  /// No description provided for @healthMetricStool.
  ///
  /// In zh, this message translates to:
  /// **'排便次数'**
  String get healthMetricStool;

  /// No description provided for @healthUnitGramPerMin.
  ///
  /// In zh, this message translates to:
  /// **'g/min'**
  String get healthUnitGramPerMin;

  /// No description provided for @healthUnitPercent.
  ///
  /// In zh, this message translates to:
  /// **'%'**
  String get healthUnitPercent;

  /// No description provided for @healthUnitPieces.
  ///
  /// In zh, this message translates to:
  /// **'个'**
  String get healthUnitPieces;

  /// No description provided for @healthTrendTabExcretion.
  ///
  /// In zh, this message translates to:
  /// **'如厕'**
  String get healthTrendTabExcretion;

  /// No description provided for @healthTrendStandard.
  ///
  /// In zh, this message translates to:
  /// **'健康区间'**
  String get healthTrendStandard;

  /// No description provided for @metricStandardLine.
  ///
  /// In zh, this message translates to:
  /// **'健康区间 {min}–{max} {unit}'**
  String metricStandardLine(String min, String max, String unit);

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

  /// No description provided for @findingBelowStandard.
  ///
  /// In zh, this message translates to:
  /// **'活动量低于健康区间'**
  String get findingBelowStandard;

  /// No description provided for @findingNextBelowStandard.
  ///
  /// In zh, this message translates to:
  /// **'每天增加 15–20 分钟活动，分 2–3 次完成；两周后复查这条趋势。'**
  String get findingNextBelowStandard;

  /// No description provided for @reportCenterCoverage.
  ///
  /// In zh, this message translates to:
  /// **'有效 {covered}/{period} 天'**
  String reportCenterCoverage(int covered, int period);

  /// No description provided for @reportAdviceActivity.
  ///
  /// In zh, this message translates to:
  /// **'「{metric}」比健康区间低 {gap} {unit}：本周每天多安排 10–15 分钟散步或互动，拆成 2–3 次，下周再看这条趋势。'**
  String reportAdviceActivity(String metric, String gap, String unit);

  /// No description provided for @reportAdviceSleep.
  ///
  /// In zh, this message translates to:
  /// **'「{metric}」比健康区间少 {gap} {unit}：先查夜间是否被打断（环境噪音、起夜次数），连续一周偏少再咨询兽医。'**
  String reportAdviceSleep(String metric, String gap, String unit);

  /// No description provided for @reportAdviceIntake.
  ///
  /// In zh, this message translates to:
  /// **'「{metric}」比健康区间少 {gap} {unit}：先确认粮量、换粮或剩粮情况，别急着加餐。'**
  String reportAdviceIntake(String metric, String gap, String unit);

  /// No description provided for @reportAdviceExcretion.
  ///
  /// In zh, this message translates to:
  /// **'「{metric}」偏少 {gap} {unit}：结合饮水量一起看，连续两天异常再考虑就医。'**
  String reportAdviceExcretion(String metric, String gap, String unit);

  /// No description provided for @reportSpanTitle.
  ///
  /// In zh, this message translates to:
  /// **'{span}'**
  String reportSpanTitle(String span);

  /// No description provided for @reportSpanYear.
  ///
  /// In zh, this message translates to:
  /// **'这一年怎么样'**
  String get reportSpanYear;

  /// No description provided for @reportSpanHalfYear.
  ///
  /// In zh, this message translates to:
  /// **'近半年怎么样'**
  String get reportSpanHalfYear;

  /// No description provided for @reportSpanQuarter.
  ///
  /// In zh, this message translates to:
  /// **'近 3 个月怎么样'**
  String get reportSpanQuarter;

  /// No description provided for @reportSpanMonth.
  ///
  /// In zh, this message translates to:
  /// **'近 30 天怎么样'**
  String get reportSpanMonth;

  /// No description provided for @reportSpanWeek.
  ///
  /// In zh, this message translates to:
  /// **'近 7 天怎么样'**
  String get reportSpanWeek;

  /// No description provided for @reportComplianceHeadline.
  ///
  /// In zh, this message translates to:
  /// **'有记录的日子里，{rate}% 的时间处于健康区间。'**
  String reportComplianceHeadline(int rate);

  /// No description provided for @reportStatOngoing.
  ///
  /// In zh, this message translates to:
  /// **'项一直没达标'**
  String get reportStatOngoing;

  /// No description provided for @reportStatEvents.
  ///
  /// In zh, this message translates to:
  /// **'次事件记录'**
  String get reportStatEvents;

  /// No description provided for @reportStatWell.
  ///
  /// In zh, this message translates to:
  /// **'项做得不错'**
  String get reportStatWell;

  /// No description provided for @reportStatDays.
  ///
  /// In zh, this message translates to:
  /// **'天有记录'**
  String get reportStatDays;

  /// No description provided for @reportOngoingTitle.
  ///
  /// In zh, this message translates to:
  /// **'一直没达标'**
  String get reportOngoingTitle;

  /// No description provided for @reportOngoingDetail.
  ///
  /// In zh, this message translates to:
  /// **'记录了 {recorded} 天，其中 {below} 天偏低，连续最长 {streak} 天'**
  String reportOngoingDetail(int recorded, int below, int streak);

  /// No description provided for @reportWellDoneTitle.
  ///
  /// In zh, this message translates to:
  /// **'做得不错'**
  String get reportWellDoneTitle;

  /// No description provided for @reportWellDoneDetail.
  ///
  /// In zh, this message translates to:
  /// **'达标率 {rate}%'**
  String reportWellDoneDetail(int rate);

  /// No description provided for @reportEventsTitle.
  ///
  /// In zh, this message translates to:
  /// **'异常记录'**
  String get reportEventsTitle;

  /// No description provided for @reportEventsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'这段时间没有触发异常，保持现在的节奏就好。'**
  String get reportEventsEmpty;

  /// No description provided for @reportEventsCount.
  ///
  /// In zh, this message translates to:
  /// **'共 {count} 次'**
  String reportEventsCount(int count);

  /// No description provided for @reportTitleYear.
  ///
  /// In zh, this message translates to:
  /// **'{year} 年度报告'**
  String reportTitleYear(int year);

  /// No description provided for @reportTitleHalfYear.
  ///
  /// In zh, this message translates to:
  /// **'近半年报告'**
  String get reportTitleHalfYear;

  /// No description provided for @reportTitleQuarter.
  ///
  /// In zh, this message translates to:
  /// **'近 3 个月报告'**
  String get reportTitleQuarter;

  /// No description provided for @reportTitleMonth.
  ///
  /// In zh, this message translates to:
  /// **'近 30 天报告'**
  String get reportTitleMonth;

  /// No description provided for @reportTitleWeek.
  ///
  /// In zh, this message translates to:
  /// **'近 7 天报告'**
  String get reportTitleWeek;

  /// No description provided for @reportCenterNeedDays.
  ///
  /// In zh, this message translates to:
  /// **'再记录 {days} 天即可生成第一份报告'**
  String reportCenterNeedDays(int days);

  /// No description provided for @reportSpanBiennium.
  ///
  /// In zh, this message translates to:
  /// **'近 2 年怎么样'**
  String get reportSpanBiennium;

  /// No description provided for @reportSpanSnapshot.
  ///
  /// In zh, this message translates to:
  /// **'近 {days} 天记录'**
  String reportSpanSnapshot(int days);

  /// No description provided for @reportTitleBiennium.
  ///
  /// In zh, this message translates to:
  /// **'近 2 年报告'**
  String get reportTitleBiennium;

  /// No description provided for @reportPresetLastDays.
  ///
  /// In zh, this message translates to:
  /// **'近 {days} 天'**
  String reportPresetLastDays(int days);

  /// No description provided for @reportPresetLastMonths.
  ///
  /// In zh, this message translates to:
  /// **'近 {months} 个月'**
  String reportPresetLastMonths(int months);

  /// No description provided for @reportPresetLastYears.
  ///
  /// In zh, this message translates to:
  /// **'近 {years} 年'**
  String reportPresetLastYears(int years);

  /// No description provided for @reportDayRange.
  ///
  /// In zh, this message translates to:
  /// **'{m1} 月 {d1} 日 – {m2} 月 {d2} 日'**
  String reportDayRange(int m1, int d1, int m2, int d2);

  /// No description provided for @reportCoverDevices.
  ///
  /// In zh, this message translates to:
  /// **'{count} 台设备'**
  String reportCoverDevices(int count);

  /// No description provided for @reportCoverAccuracy.
  ///
  /// In zh, this message translates to:
  /// **'有效 {covered}/{total} 天'**
  String reportCoverAccuracy(int covered, int total);

  /// No description provided for @reportConclusionAction.
  ///
  /// In zh, this message translates to:
  /// **'这段时间有 {count} 次需要马上处理的情况，最近一次在 {month} 月 {day} 日'**
  String reportConclusionAction(int count, int month, int day);

  /// No description provided for @reportConclusionWatch.
  ///
  /// In zh, this message translates to:
  /// **'{names}明显偏离健康区间；其余各项没有持续偏离'**
  String reportConclusionWatch(String names);

  /// No description provided for @reportConclusionWatchSoft.
  ///
  /// In zh, this message translates to:
  /// **'没有持续偏离的项，但偏离的天数偏多'**
  String get reportConclusionWatchSoft;

  /// No description provided for @reportConclusionStable.
  ///
  /// In zh, this message translates to:
  /// **'没有持续偏离的项，记录基本都在健康区间'**
  String get reportConclusionStable;

  /// No description provided for @reportConclusionSnapshot.
  ///
  /// In zh, this message translates to:
  /// **'本期有需要留意的记录'**
  String get reportConclusionSnapshot;

  /// No description provided for @reportEvidence.
  ///
  /// In zh, this message translates to:
  /// **'基于 {days} 天记录，{devices} 台设备，判定依据：{standard}'**
  String reportEvidence(int days, int devices, String standard);

  /// No description provided for @reportEvidenceFallback.
  ///
  /// In zh, this message translates to:
  /// **'基于 {days} 天记录，{devices} 台设备，判定依据：通用区间'**
  String reportEvidenceFallback(int days, int devices);

  /// No description provided for @reportStatOutOfRange.
  ///
  /// In zh, this message translates to:
  /// **'项偏离区间'**
  String get reportStatOutOfRange;

  /// No description provided for @reportStatInRange.
  ///
  /// In zh, this message translates to:
  /// **'处于区间'**
  String get reportStatInRange;

  /// No description provided for @reportCardFocus.
  ///
  /// In zh, this message translates to:
  /// **'关注项'**
  String get reportCardFocus;

  /// No description provided for @reportFocusEmpty.
  ///
  /// In zh, this message translates to:
  /// **'这段时间没有需要特别关注的项'**
  String get reportFocusEmpty;

  /// No description provided for @reportFocusAllGood.
  ///
  /// In zh, this message translates to:
  /// **'做得不错：{names}'**
  String reportFocusAllGood(String names);

  /// No description provided for @reportHighlightEvent.
  ///
  /// In zh, this message translates to:
  /// **'{metric}（{date}）'**
  String reportHighlightEvent(String metric, String date);

  /// No description provided for @reportHighlightEventFact.
  ///
  /// In zh, this message translates to:
  /// **'当时 {value} {unit}，平时 {baseline} {unit}'**
  String reportHighlightEventFact(String value, String unit, String baseline);

  /// No description provided for @reportHighlightBelowFact.
  ///
  /// In zh, this message translates to:
  /// **'{days} 天里有 {below} 天低于 {min} {unit}'**
  String reportHighlightBelowFact(int days, int below, String min, String unit);

  /// No description provided for @reportHighlightAboveFact.
  ///
  /// In zh, this message translates to:
  /// **'{days} 天里有 {above} 天高于 {max} {unit}'**
  String reportHighlightAboveFact(int days, int above, String max, String unit);

  /// No description provided for @reportHighlightStreak.
  ///
  /// In zh, this message translates to:
  /// **'连续 {streak} 天'**
  String reportHighlightStreak(int streak);

  /// No description provided for @reportChangeColumnPrevious.
  ///
  /// In zh, this message translates to:
  /// **'上一期'**
  String get reportChangeColumnPrevious;

  /// No description provided for @reportChangeColumnYearAgo.
  ///
  /// In zh, this message translates to:
  /// **'去年同期'**
  String get reportChangeColumnYearAgo;

  /// No description provided for @reportChangeUp.
  ///
  /// In zh, this message translates to:
  /// **'↑ {rate}%'**
  String reportChangeUp(int rate);

  /// No description provided for @reportChangeDown.
  ///
  /// In zh, this message translates to:
  /// **'↓ {rate}%'**
  String reportChangeDown(int rate);

  /// No description provided for @reportChangeFlat.
  ///
  /// In zh, this message translates to:
  /// **'基本持平'**
  String get reportChangeFlat;

  /// No description provided for @reportChangeNoPrevious.
  ///
  /// In zh, this message translates to:
  /// **'上一期数据不够，先不做对比'**
  String get reportChangeNoPrevious;

  /// No description provided for @reportChangeRhythmTitle.
  ///
  /// In zh, this message translates to:
  /// **'{metric}的节奏'**
  String reportChangeRhythmTitle(String metric);

  /// No description provided for @reportChangeRhythmHint.
  ///
  /// In zh, this message translates to:
  /// **'每根柱是一个时间段的均值，横带是健康区间'**
  String get reportChangeRhythmHint;

  /// No description provided for @reportRhythmEmpty.
  ///
  /// In zh, this message translates to:
  /// **'这段时间没有触发异常'**
  String get reportRhythmEmpty;

  /// No description provided for @reportRhythmTotal.
  ///
  /// In zh, this message translates to:
  /// **'共 {count} 次'**
  String reportRhythmTotal(int count);

  /// No description provided for @reportRhythmRecent.
  ///
  /// In zh, this message translates to:
  /// **'最近几次'**
  String get reportRhythmRecent;

  /// No description provided for @reportRhythmAll.
  ///
  /// In zh, this message translates to:
  /// **'查看全部 {count} 次'**
  String reportRhythmAll(int count);

  /// No description provided for @reportDimSport.
  ///
  /// In zh, this message translates to:
  /// **'运动'**
  String get reportDimSport;

  /// No description provided for @reportDimDiet.
  ///
  /// In zh, this message translates to:
  /// **'饮食'**
  String get reportDimDiet;

  /// No description provided for @reportDimSleep.
  ///
  /// In zh, this message translates to:
  /// **'睡眠'**
  String get reportDimSleep;

  /// No description provided for @reportDimExcretion.
  ///
  /// In zh, this message translates to:
  /// **'如厕'**
  String get reportDimExcretion;

  /// No description provided for @reportDimRate.
  ///
  /// In zh, this message translates to:
  /// **'达标 {rate}%'**
  String reportDimRate(int rate);

  /// No description provided for @reportDimOnTrack.
  ///
  /// In zh, this message translates to:
  /// **'{total} 项里 {onTrack} 项在范围内'**
  String reportDimOnTrack(int total, int onTrack);

  /// No description provided for @reportDimNoStandard.
  ///
  /// In zh, this message translates to:
  /// **'这一类暂不做区间判定'**
  String get reportDimNoStandard;

  /// No description provided for @reportDimAccumulating.
  ///
  /// In zh, this message translates to:
  /// **'数据积累中'**
  String get reportDimAccumulating;

  /// No description provided for @reportCardAnalysis.
  ///
  /// In zh, this message translates to:
  /// **'分析与建议'**
  String get reportCardAnalysis;

  /// No description provided for @reportAdviceSection.
  ///
  /// In zh, this message translates to:
  /// **'建议'**
  String get reportAdviceSection;

  /// No description provided for @reportAdviceStable.
  ///
  /// In zh, this message translates to:
  /// **'保持现在的作息和饮食节奏，不用额外调整。'**
  String get reportAdviceStable;

  /// No description provided for @reportAnalysisShort.
  ///
  /// In zh, this message translates to:
  /// **'记录还没满 {need} 天，先看单日变化；满 {need} 天再判断持续偏离。'**
  String reportAnalysisShort(int need);

  /// No description provided for @reportAnalysisOngoing.
  ///
  /// In zh, this message translates to:
  /// **'这期没达标的主要是{names}。'**
  String reportAnalysisOngoing(String names);

  /// No description provided for @reportAnalysisOngoingGood.
  ///
  /// In zh, this message translates to:
  /// **'这期没达标的主要是{names}；{goodNames}没有持续偏低。'**
  String reportAnalysisOngoingGood(String names, String goodNames);

  /// No description provided for @reportAnalysisSlipping.
  ///
  /// In zh, this message translates to:
  /// **'没有持续未达标的项，但{names}的达标率偏低，已经在观察范围。'**
  String reportAnalysisSlipping(String names);

  /// No description provided for @reportAnalysisNoOngoing.
  ///
  /// In zh, this message translates to:
  /// **'没有持续未达标的项。'**
  String get reportAnalysisNoOngoing;

  /// No description provided for @reportAnalysisNoOngoingGood.
  ///
  /// In zh, this message translates to:
  /// **'没有持续未达标的项，{goodNames}也没有持续偏低。'**
  String reportAnalysisNoOngoingGood(String goodNames);

  /// No description provided for @reportAnalysisEventsNone.
  ///
  /// In zh, this message translates to:
  /// **'本期没有触发异常。'**
  String get reportAnalysisEventsNone;

  /// No description provided for @reportAnalysisEventsSame.
  ///
  /// In zh, this message translates to:
  /// **'异常都是{type}。'**
  String reportAnalysisEventsSame(String type);

  /// No description provided for @reportAnalysisEventsMixed.
  ///
  /// In zh, this message translates to:
  /// **'异常以{type}为主（{topCount} 次）。'**
  String reportAnalysisEventsMixed(String type, int topCount);

  /// No description provided for @reportAnalysisEventWindow.
  ///
  /// In zh, this message translates to:
  /// **'集中在 {month1} 月 {day1} 日到 {month2} 月 {day2} 日。'**
  String reportAnalysisEventWindow(int month1, int day1, int month2, int day2);

  /// No description provided for @reportAnalysisEventWindowDay.
  ///
  /// In zh, this message translates to:
  /// **'集中在 {month} 月 {day} 日。'**
  String reportAnalysisEventWindowDay(int month, int day);

  /// No description provided for @reportAnalysisLinkHigh.
  ///
  /// In zh, this message translates to:
  /// **'{metric}大部分时间仍在区间内，更像几次短期低谷，先按关注项观察。'**
  String reportAnalysisLinkHigh(String metric);

  /// No description provided for @reportAnalysisLinkLow.
  ///
  /// In zh, this message translates to:
  /// **'{metric}有一半时间不在区间内，异常和它是同一条线。'**
  String reportAnalysisLinkLow(String metric);

  /// No description provided for @reportAdviceUrgentFirst.
  ///
  /// In zh, this message translates to:
  /// **'先处理{type}：按上面关注项里的下一步做，稳定后再调整其他指标。'**
  String reportAdviceUrgentFirst(String type);

  /// No description provided for @reportAdviceObserveEvents.
  ///
  /// In zh, this message translates to:
  /// **'这几次异常先观察 3 天，活动、进食和精神状态一起看；没有好转再就医。'**
  String get reportAdviceObserveEvents;

  /// No description provided for @reportAdviceShortObserve.
  ///
  /// In zh, this message translates to:
  /// **'先观察 3 天：活动、进食和精神状态一起看；出现持续不吃或精神差，直接就医。'**
  String get reportAdviceShortObserve;

  /// No description provided for @reportAdviceReview.
  ///
  /// In zh, this message translates to:
  /// **'两周后再看这份报告，确认{metric}有没有回升。'**
  String reportAdviceReview(String metric);

  /// No description provided for @reportAdviceReviewStable.
  ///
  /// In zh, this message translates to:
  /// **'下个周期再看一次，确认是否一直稳定。'**
  String get reportAdviceReviewStable;

  /// No description provided for @reportAdviceReviewAfterDays.
  ///
  /// In zh, this message translates to:
  /// **'等记录满两周后再看这份报告，判断是否持续偏低。'**
  String get reportAdviceReviewAfterDays;

  /// No description provided for @reportAdviceAbove.
  ///
  /// In zh, this message translates to:
  /// **'「{metric}」高于健康区间：先复核这几天的记录，连续一周偏高再咨询兽医。'**
  String reportAdviceAbove(String metric);

  /// No description provided for @reportAdviceRecordCta.
  ///
  /// In zh, this message translates to:
  /// **'去记录今天'**
  String get reportAdviceRecordCta;

  /// No description provided for @reportMetricPageTitle.
  ///
  /// In zh, this message translates to:
  /// **'分项解读'**
  String get reportMetricPageTitle;

  /// No description provided for @reportMetricCompliance.
  ///
  /// In zh, this message translates to:
  /// **'{recorded} 天里 {inRange} 天处于健康区间'**
  String reportMetricCompliance(int recorded, int inRange);

  /// No description provided for @reportMetricDistribution.
  ///
  /// In zh, this message translates to:
  /// **'这段时间的分布'**
  String get reportMetricDistribution;

  /// No description provided for @reportMetricBelow.
  ///
  /// In zh, this message translates to:
  /// **'低于下限'**
  String get reportMetricBelow;

  /// No description provided for @reportMetricInRange.
  ///
  /// In zh, this message translates to:
  /// **'在范围内'**
  String get reportMetricInRange;

  /// No description provided for @reportMetricAbove.
  ///
  /// In zh, this message translates to:
  /// **'高于上限'**
  String get reportMetricAbove;

  /// No description provided for @reportDays.
  ///
  /// In zh, this message translates to:
  /// **'{days} 天'**
  String reportDays(int days);

  /// No description provided for @reportBucketDay.
  ///
  /// In zh, this message translates to:
  /// **'天'**
  String get reportBucketDay;

  /// No description provided for @reportBucketWeek.
  ///
  /// In zh, this message translates to:
  /// **'周'**
  String get reportBucketWeek;

  /// No description provided for @reportBucketMonth.
  ///
  /// In zh, this message translates to:
  /// **'月'**
  String get reportBucketMonth;

  /// No description provided for @reportMetricSeriesTitle.
  ///
  /// In zh, this message translates to:
  /// **'按{bucket}看'**
  String reportMetricSeriesTitle(String bucket);

  /// No description provided for @reportMetricNoStandard.
  ///
  /// In zh, this message translates to:
  /// **'这一项只看变化，不做区间判定'**
  String get reportMetricNoStandard;

  /// No description provided for @reportMetricNoData.
  ///
  /// In zh, this message translates to:
  /// **'这段时间没有这一项的记录'**
  String get reportMetricNoData;

  /// No description provided for @reportDimensionPageTitle.
  ///
  /// In zh, this message translates to:
  /// **'维度解读'**
  String get reportDimensionPageTitle;

  /// No description provided for @reportDimensionConclusion.
  ///
  /// In zh, this message translates to:
  /// **'{name}：{total} 项里 {onTrack} 项处于健康区间'**
  String reportDimensionConclusion(String name, int total, int onTrack);

  /// No description provided for @reportDimensionNoRate.
  ///
  /// In zh, this message translates to:
  /// **'还不满 {need} 天，先看单日记录'**
  String reportDimensionNoRate(int need);

  /// No description provided for @reportEventsPageTitle.
  ///
  /// In zh, this message translates to:
  /// **'异常记录'**
  String get reportEventsPageTitle;

  /// No description provided for @reportEventsPageEmpty.
  ///
  /// In zh, this message translates to:
  /// **'这段时间没有触发异常'**
  String get reportEventsPageEmpty;

  /// No description provided for @reportEventContinuous.
  ///
  /// In zh, this message translates to:
  /// **'连续 {days} 天'**
  String reportEventContinuous(int days);

  /// No description provided for @reportDayMonth.
  ///
  /// In zh, this message translates to:
  /// **'{month} 月 {day} 日'**
  String reportDayMonth(int month, int day);

  /// No description provided for @reportMonthYear.
  ///
  /// In zh, this message translates to:
  /// **'{year} 年 {month} 月'**
  String reportMonthYear(int month, int year);

  /// No description provided for @healthMetricCalories.
  ///
  /// In zh, this message translates to:
  /// **'活动热量'**
  String get healthMetricCalories;

  /// No description provided for @healthMetricBodyTemp.
  ///
  /// In zh, this message translates to:
  /// **'体温'**
  String get healthMetricBodyTemp;

  /// No description provided for @healthMetricWeight.
  ///
  /// In zh, this message translates to:
  /// **'体重'**
  String get healthMetricWeight;

  /// No description provided for @healthMetricVomit.
  ///
  /// In zh, this message translates to:
  /// **'呕吐'**
  String get healthMetricVomit;

  /// No description provided for @healthMetricLooseStool.
  ///
  /// In zh, this message translates to:
  /// **'软便'**
  String get healthMetricLooseStool;

  /// No description provided for @healthMetricVocalization.
  ///
  /// In zh, this message translates to:
  /// **'叫声'**
  String get healthMetricVocalization;

  /// No description provided for @healthMetricScratch.
  ///
  /// In zh, this message translates to:
  /// **'抓挠'**
  String get healthMetricScratch;

  /// No description provided for @healthUnitKcal.
  ///
  /// In zh, this message translates to:
  /// **'千卡'**
  String get healthUnitKcal;

  /// No description provided for @healthUnitCelsius.
  ///
  /// In zh, this message translates to:
  /// **'℃'**
  String get healthUnitCelsius;

  /// No description provided for @healthUnitKg.
  ///
  /// In zh, this message translates to:
  /// **'kg'**
  String get healthUnitKg;

  /// No description provided for @deviceCamera.
  ///
  /// In zh, this message translates to:
  /// **'摄像头'**
  String get deviceCamera;

  /// No description provided for @deviceManual.
  ///
  /// In zh, this message translates to:
  /// **'手动记录'**
  String get deviceManual;

  /// No description provided for @reportDimVitals.
  ///
  /// In zh, this message translates to:
  /// **'体征'**
  String get reportDimVitals;

  /// No description provided for @reportBehaviorAvg.
  ///
  /// In zh, this message translates to:
  /// **'日均 {value} {unit}（平时 {baseline}）'**
  String reportBehaviorAvg(String value, String unit, String baseline);

  /// No description provided for @reportBehaviorTotal.
  ///
  /// In zh, this message translates to:
  /// **'合计 {total} {unit}'**
  String reportBehaviorTotal(int total, String unit);

  /// No description provided for @reportBehaviorNone.
  ///
  /// In zh, this message translates to:
  /// **'这段时间没有拍到异常'**
  String get reportBehaviorNone;

  /// No description provided for @reportAdviceWeight.
  ///
  /// In zh, this message translates to:
  /// **'「{metric}」与健康区间差 {gap} {unit}：先确认档案里的体重和最近一次称重，再决定要不要调饮食。'**
  String reportAdviceWeight(String metric, String gap, String unit);

  /// No description provided for @findingVomit.
  ///
  /// In zh, this message translates to:
  /// **'呕吐'**
  String get findingVomit;

  /// No description provided for @findingLooseStool.
  ///
  /// In zh, this message translates to:
  /// **'软便'**
  String get findingLooseStool;

  /// No description provided for @findingFever.
  ///
  /// In zh, this message translates to:
  /// **'体温偏高'**
  String get findingFever;

  /// No description provided for @findingScratchIncrease.
  ///
  /// In zh, this message translates to:
  /// **'抓挠明显增多'**
  String get findingScratchIncrease;

  /// No description provided for @findingVocalizationSpike.
  ///
  /// In zh, this message translates to:
  /// **'叫声明显增多'**
  String get findingVocalizationSpike;

  /// No description provided for @findingNextVomit.
  ///
  /// In zh, this message translates to:
  /// **'记录呕吐的次数与时间；连续两天或伴随不吃，直接就医。'**
  String get findingNextVomit;

  /// No description provided for @findingNextLooseStool.
  ///
  /// In zh, this message translates to:
  /// **'先看是否换粮；连续两天软便或带血，直接就医。'**
  String get findingNextLooseStool;

  /// No description provided for @findingNextFever.
  ///
  /// In zh, this message translates to:
  /// **'复测体温并观察精神与饮水；持续偏高或精神差，直接就医。'**
  String get findingNextFever;

  /// No description provided for @findingNextScratch.
  ///
  /// In zh, this message translates to:
  /// **'检查皮肤、耳朵与跳蚤；连续三天抓挠不减，直接就医。'**
  String get findingNextScratch;

  /// No description provided for @findingNextVocalization.
  ///
  /// In zh, this message translates to:
  /// **'先确认是否独处时间变长或环境有变化；持续三天再考虑行为咨询。'**
  String get findingNextVocalization;

  /// No description provided for @healthTrendTabVitals.
  ///
  /// In zh, this message translates to:
  /// **'体征'**
  String get healthTrendTabVitals;

  /// No description provided for @healthTrendTabCamera.
  ///
  /// In zh, this message translates to:
  /// **'摄像头'**
  String get healthTrendTabCamera;

  /// No description provided for @weightRecordTitle.
  ///
  /// In zh, this message translates to:
  /// **'记录体重'**
  String get weightRecordTitle;

  /// No description provided for @weightRecordHint.
  ///
  /// In zh, this message translates to:
  /// **'体重只能手动填写；同一天记多次以最后一次为准。'**
  String get weightRecordHint;

  /// No description provided for @weightRecordSave.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get weightRecordSave;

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

  /// No description provided for @metricStatusNormal.
  ///
  /// In zh, this message translates to:
  /// **'正常'**
  String get metricStatusNormal;

  /// No description provided for @metricStatusImproving.
  ///
  /// In zh, this message translates to:
  /// **'明显提升'**
  String get metricStatusImproving;

  /// No description provided for @metricStatusLow.
  ///
  /// In zh, this message translates to:
  /// **'偏低'**
  String get metricStatusLow;

  /// No description provided for @metricStatusClearlyLow.
  ///
  /// In zh, this message translates to:
  /// **'明显偏低'**
  String get metricStatusClearlyLow;

  /// No description provided for @metricStatusHigh.
  ///
  /// In zh, this message translates to:
  /// **'偏高'**
  String get metricStatusHigh;

  /// No description provided for @metricStatusClearlyHigh.
  ///
  /// In zh, this message translates to:
  /// **'明显偏高'**
  String get metricStatusClearlyHigh;

  /// No description provided for @metricStatusImprovingDetail.
  ///
  /// In zh, this message translates to:
  /// **'比平时多 {rate}%'**
  String metricStatusImprovingDetail(int rate);

  /// No description provided for @healthRangeOneSided.
  ///
  /// In zh, this message translates to:
  /// **'健康区间 {min} {unit}以上'**
  String healthRangeOneSided(String min, String unit);

  /// No description provided for @healthEvidence.
  ///
  /// In zh, this message translates to:
  /// **'判定依据：{basis}'**
  String healthEvidence(String basis);

  /// No description provided for @dailyGoalTitle.
  ///
  /// In zh, this message translates to:
  /// **'每日目标'**
  String get dailyGoalTitle;

  /// No description provided for @dailyGoalHint.
  ///
  /// In zh, this message translates to:
  /// **'目标是你希望它每天做到的；是否健康看的是健康区间，两者互不影响。'**
  String get dailyGoalHint;

  /// No description provided for @dailyGoalSuggested.
  ///
  /// In zh, this message translates to:
  /// **'建议 {value}（健康区间下限）'**
  String dailyGoalSuggested(String value);

  /// No description provided for @dailyGoalUseSuggested.
  ///
  /// In zh, this message translates to:
  /// **'用建议值'**
  String get dailyGoalUseSuggested;

  /// No description provided for @dailyGoalSave.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get dailyGoalSave;

  /// No description provided for @dailyGoalUpdated.
  ///
  /// In zh, this message translates to:
  /// **'目标已更新'**
  String get dailyGoalUpdated;

  /// No description provided for @dailyGoalInvalid.
  ///
  /// In zh, this message translates to:
  /// **'目标需要大于 0'**
  String get dailyGoalInvalid;

  /// No description provided for @dailyGoalButton.
  ///
  /// In zh, this message translates to:
  /// **'目标 {value}'**
  String dailyGoalButton(String value);

  /// No description provided for @dailyGoalEntry.
  ///
  /// In zh, this message translates to:
  /// **'健康目标'**
  String get dailyGoalEntry;

  /// No description provided for @dailyGoalEntrySub.
  ///
  /// In zh, this message translates to:
  /// **'步数、距离、活动时长、进食、饮水、睡眠的每日目标'**
  String get dailyGoalEntrySub;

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

  /// No description provided for @healthAgeYoung.
  ///
  /// In zh, this message translates to:
  /// **'幼年'**
  String get healthAgeYoung;

  /// No description provided for @healthAgeAdult.
  ///
  /// In zh, this message translates to:
  /// **'成年'**
  String get healthAgeAdult;

  /// No description provided for @healthAgeSenior.
  ///
  /// In zh, this message translates to:
  /// **'老年'**
  String get healthAgeSenior;

  /// No description provided for @healthBasisGeneric.
  ///
  /// In zh, this message translates to:
  /// **'通用区间'**
  String get healthBasisGeneric;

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

  /// No description provided for @healthRangeAboveValue.
  ///
  /// In zh, this message translates to:
  /// **'{min} {unit}以上'**
  String healthRangeAboveValue(String min, String unit);

  /// No description provided for @reportValueNone.
  ///
  /// In zh, this message translates to:
  /// **'—'**
  String get reportValueNone;

  /// No description provided for @reportCoverPeriod.
  ///
  /// In zh, this message translates to:
  /// **'{range}，{devices}'**
  String reportCoverPeriod(String range, String devices);

  /// No description provided for @reportNextStep.
  ///
  /// In zh, this message translates to:
  /// **'下一步：{step}'**
  String reportNextStep(String step);

  /// No description provided for @reportFocusEmptyClean.
  ///
  /// In zh, this message translates to:
  /// **'{days} 天记录里没有持续偏离健康区间的项，也没有触发异常事件'**
  String reportFocusEmptyClean(int days);

  /// No description provided for @reportFocusEmptyInsufficient.
  ///
  /// In zh, this message translates to:
  /// **'只记录了 {days} 天，满 {need} 天才判断持续偏离'**
  String reportFocusEmptyInsufficient(int days, int need);

  /// No description provided for @reportConclusionSnapshotNoEvents.
  ///
  /// In zh, this message translates to:
  /// **'本期没有触发异常'**
  String get reportConclusionSnapshotNoEvents;

  /// No description provided for @reportCardOverview.
  ///
  /// In zh, this message translates to:
  /// **'全貌'**
  String get reportCardOverview;

  /// No description provided for @reportOverviewDimensions.
  ///
  /// In zh, this message translates to:
  /// **'各维度'**
  String get reportOverviewDimensions;

  /// No description provided for @reportOverviewChange.
  ///
  /// In zh, this message translates to:
  /// **'和上一期比'**
  String get reportOverviewChange;

  /// No description provided for @reportOverviewRhythm.
  ///
  /// In zh, this message translates to:
  /// **'异常记录'**
  String get reportOverviewRhythm;

  /// No description provided for @reportOverviewCamera.
  ///
  /// In zh, this message translates to:
  /// **'摄像头看到的'**
  String get reportOverviewCamera;

  /// No description provided for @reportChangePair.
  ///
  /// In zh, this message translates to:
  /// **'本期 {current}，上一期 {previous}'**
  String reportChangePair(String current, String previous);

  /// No description provided for @reportPresetAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get reportPresetAll;

  /// No description provided for @reportSpanLocked.
  ///
  /// In zh, this message translates to:
  /// **'满 {days} 天可选'**
  String reportSpanLocked(int days);

  /// No description provided for @reportCenterAdaptive.
  ///
  /// In zh, this message translates to:
  /// **'已有 {days} 天记录'**
  String reportCenterAdaptive(int days);

  /// No description provided for @reportCenterEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有可生成的报告'**
  String get reportCenterEmptyTitle;

  /// No description provided for @reportEmptyNoRecords.
  ///
  /// In zh, this message translates to:
  /// **'记录步数、进食或睡眠后，就能生成这段时间的报告'**
  String get reportEmptyNoRecords;

  /// No description provided for @reportEventsFilteredEmpty.
  ///
  /// In zh, this message translates to:
  /// **'这段时间没有记录'**
  String get reportEventsFilteredEmpty;

  /// No description provided for @reportMetricCardTitle.
  ///
  /// In zh, this message translates to:
  /// **'{metric}：{span}'**
  String reportMetricCardTitle(String metric, String span);

  /// No description provided for @reportMetricComplianceShort.
  ///
  /// In zh, this message translates to:
  /// **'只记录了 {days} 天，先看趋势；满 {need} 天再谈达标率'**
  String reportMetricComplianceShort(int days, int need);

  /// No description provided for @reportMetricConclusion.
  ///
  /// In zh, this message translates to:
  /// **'{base}，{change}'**
  String reportMetricConclusion(String base, String change);

  /// No description provided for @reportCardFocusCount.
  ///
  /// In zh, this message translates to:
  /// **'最该看的 {count} 项'**
  String reportCardFocusCount(int count);

  /// No description provided for @reportDimAvgOnTrack.
  ///
  /// In zh, this message translates to:
  /// **'{total} 项里 {onTrack} 项本期均值在范围内'**
  String reportDimAvgOnTrack(int total, int onTrack);

  /// No description provided for @reportMetricChangeSummary.
  ///
  /// In zh, this message translates to:
  /// **'比上一期 {change}'**
  String reportMetricChangeSummary(String change);

  /// No description provided for @reportRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get reportRetry;

  /// No description provided for @reportEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'这段时间还没有记录'**
  String get reportEmptyTitle;

  /// No description provided for @reportCenterFull.
  ///
  /// In zh, this message translates to:
  /// **'记录完整，没有缺口'**
  String get reportCenterFull;

  /// No description provided for @reportChangeVsPrevious.
  ///
  /// In zh, this message translates to:
  /// **'比上一期'**
  String get reportChangeVsPrevious;

  /// No description provided for @reportAnalysisEventsFocus.
  ///
  /// In zh, this message translates to:
  /// **'异常里最该先看的是{type}（{count} 次）。'**
  String reportAnalysisEventsFocus(String type, int count);

  /// No description provided for @reportAnalysisLinkUrgent.
  ///
  /// In zh, this message translates to:
  /// **'{metric}整期大部分时间仍在区间内，异常没有拖低整期达标率，先按关注项处理。'**
  String reportAnalysisLinkUrgent(String metric);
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
