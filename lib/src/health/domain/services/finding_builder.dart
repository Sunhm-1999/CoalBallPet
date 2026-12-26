/// 从逐日记录生成「发现」。
///
/// 阈值直接取《双设备状态方案》§05 判定规则，集中放在 [FindingThresholds] 里，
/// 方便后续用真实数据校准，不要在调用处散落魔法数字。
library;

import '../entities/daily_metrics.dart';
import '../entities/daily_metrics_series.dart';
import '../entities/health_common.dart';
import '../entities/health_finding.dart';
import '../entities/metric_baseline.dart';
import 'baseline_calculator.dart';

/// 判定阈值。默认值对应方案 §05。
class FindingThresholds {
  const FindingThresholds({
    this.lightDrop = 0.20,
    this.heavyDrop = 0.50,
    this.intakeDrop = 0.30,
    this.sleepSurge = 0.30,
    this.nightWakingFactor = 2.0,
    this.activityUp = 0.30,
    this.consecutiveDays = 2,
    this.gaitSymmetryMin = 90,
  });

  /// D3：活动低于基线 20%。
  final double lightDrop;

  /// D4 / D5：活动低于基线 50%。
  final double heavyDrop;

  /// 摄入低于基线 30%（方案：低于基线 70%，即降幅 30%）。
  final double intakeDrop;

  /// D4：睡眠高于基线 30%。
  final double sleepSurge;

  /// D8：夜醒次数超过基线倍数。
  final double nightWakingFactor;

  /// 正向阈值：活动高于基线 30%。
  final double activityUp;

  /// 连续天数要求。
  final int consecutiveDays;

  /// 步态左右对称性下限（%），低于此判为行动异常。
  final double gaitSymmetryMin;
}

class FindingBuilder {
  const FindingBuilder({
    this.thresholds = const FindingThresholds(),
    this.calculator = const BaselineCalculator(),
  });

  final FindingThresholds thresholds;
  final BaselineCalculator calculator;

  /// 生成今天的发现。
  ///
  /// 基线没攒够时返回空列表：此时界面应该展示「数据积累中」，而不是
  /// 「一切正常」。
  List<HealthFinding> build({
    required List<DailyMetrics> records,
    required DateTime today,
    required Confidence confidence,
    BreedStandard? standard,
  }) {
    final BaselineStats? activityBaseline = calculator.forMetric(
      records,
      HealthMetric.activeMinutes,
      today: today,
    );
    final BaselineStats? intakeBaseline = calculator.forMetric(
      records,
      HealthMetric.foodGrams,
      today: today,
    );
    final BaselineStats? sleepBaseline = calculator.forMetric(
      records,
      HealthMetric.sleepMinutes,
      today: today,
    );
    if (activityBaseline == null || !activityBaseline.isReady) {
      return const <HealthFinding>[];
    }

    final DailyMetrics? todayRecord = findDay(records, today);
    final List<DataGap> gaps = <DataGap>[
      if (todayRecord == null) DataGap.collarOffline,
      if (todayRecord?.estimated ?? false) DataGap.estimatedIntake,
    ];

    final List<HealthFinding> findings = <HealthFinding>[];

    final double? todayActivity = todayRecord?.activeMinutes?.toDouble();
    final double? todayIntake = todayRecord?.foodGrams?.toDouble();

    final int heavyDays = _consecutive(
      records,
      HealthMetric.activeMinutes,
      today,
      (double rate) => rate <= -thresholds.heavyDrop,
    );
    final int lightDays = _consecutive(
      records,
      HealthMetric.activeMinutes,
      today,
      (double rate) => rate <= -thresholds.lightDrop,
    );
    final int intakeDays = _consecutive(
      records,
      HealthMetric.foodGrams,
      today,
      (double rate) => rate <= -thresholds.intakeDrop,
    );

    final double? activityRate = _rate(todayActivity, activityBaseline.median);
    final double? intakeRate = _rate(todayIntake, intakeBaseline?.median);

    // D5 吃动双降：最需要警惕的一格，双信号同向才算。
    if (activityRate != null &&
        intakeRate != null &&
        activityRate <= -thresholds.heavyDrop &&
        intakeRate <= -thresholds.intakeDrop) {
      final int days = _min(heavyDays, intakeDays);
      findings.add(
        HealthFinding(
          code: FindingCode.dualDrop,
          level: days >= thresholds.consecutiveDays
              ? FindingLevel.urgent
              : FindingLevel.watch,
          dimension: FindingDimension.activity,
          confidence: confidence,
          metric: HealthMetric.activeMinutes,
          currentValue: todayActivity,
          baselineValue: activityBaseline.median,
          consecutiveDays: days,
          gaps: <DataGap>[
            ...gaps,
            if (intakeBaseline?.isReady != true) DataGap.noBaseline,
          ],
        ),
      );
    } else if (activityRate != null && activityRate <= -thresholds.heavyDrop) {
      // D4 精神不佳。
      findings.add(
        HealthFinding(
          code: FindingCode.activityDropHeavy,
          level: FindingLevel.watch,
          dimension: FindingDimension.activity,
          confidence: confidence,
          metric: HealthMetric.activeMinutes,
          currentValue: todayActivity,
          baselineValue: activityBaseline.median,
          consecutiveDays: heavyDays,
          gaps: gaps,
        ),
      );
    } else if (activityRate != null && activityRate <= -thresholds.lightDrop) {
      // D3 活动偏少。
      findings.add(
        HealthFinding(
          code: FindingCode.activityDropLight,
          level: FindingLevel.watch,
          dimension: FindingDimension.activity,
          confidence: confidence,
          metric: HealthMetric.activeMinutes,
          currentValue: todayActivity,
          baselineValue: activityBaseline.median,
          consecutiveDays: lightDays,
          gaps: gaps,
        ),
      );
    } else if (activityRate != null && activityRate >= thresholds.activityUp) {
      findings.add(
        HealthFinding(
          code: FindingCode.activityUp,
          level: FindingLevel.normal,
          dimension: FindingDimension.activity,
          confidence: confidence,
          metric: HealthMetric.activeMinutes,
          currentValue: todayActivity,
          baselineValue: activityBaseline.median,
          consecutiveDays: lightDays,
        ),
      );
    }

    // 食欲下降：D5 已经包含时不重复报。
    if (intakeRate != null &&
        intakeRate <= -thresholds.intakeDrop &&
        !findings.any((HealthFinding f) => f.code == FindingCode.dualDrop)) {
      findings.add(
        HealthFinding(
          code: FindingCode.intakeDrop,
          level: FindingLevel.watch,
          dimension: FindingDimension.intake,
          confidence: confidence,
          metric: HealthMetric.foodGrams,
          currentValue: todayIntake,
          baselineValue: intakeBaseline?.median,
          consecutiveDays: intakeDays,
          gaps: gaps,
        ),
      );
    }

    // 睡眠明显变长。
    final double? todaySleep = todayRecord?.sleepMinutes?.toDouble();
    final double? sleepRate = _rate(todaySleep, sleepBaseline?.median);
    if (sleepRate != null && sleepRate >= thresholds.sleepSurge) {
      findings.add(
        HealthFinding(
          code: FindingCode.sleepSurge,
          level: FindingLevel.watch,
          dimension: FindingDimension.sleep,
          confidence: confidence,
          metric: HealthMetric.sleepMinutes,
          currentValue: todaySleep,
          baselineValue: sleepBaseline?.median,
          consecutiveDays: 1,
          gaps: gaps,
        ),
      );
    }

    // 步态左右不对称：D6 疼痛 / 行动不便的唯一直接信号。
    final double? gait = todayRecord?.gaitSymmetry;
    if (gait != null && gait < thresholds.gaitSymmetryMin) {
      findings.add(
        HealthFinding(
          code: FindingCode.gaitAsymmetry,
          level: FindingLevel.watch,
          dimension: FindingDimension.gait,
          confidence: confidence,
          metric: HealthMetric.gaitSymmetry,
          currentValue: gait,
          baselineValue: thresholds.gaitSymmetryMin,
          consecutiveDays: 1,
          gaps: gaps,
        ),
      );
    }

    // 夜间醒来次数超过基线倍数。
    final int? awake = todayRecord?.nightAwakeCount;
    if (awake != null) {
      final BaselineStats? awakeBaseline = calculator.fromValues(
        _awakeSeries(records, today),
      );
      if (awakeBaseline != null &&
          awake > awakeBaseline.median * thresholds.nightWakingFactor) {
        findings.add(
          HealthFinding(
            code: FindingCode.nightWaking,
            level: FindingLevel.watch,
            dimension: FindingDimension.sleep,
            confidence: confidence,
            currentValue: awake.toDouble(),
            baselineValue: awakeBaseline.median,
            consecutiveDays: 1,
            gaps: gaps,
          ),
        );
      }
    }

    // 低于品种/年龄参考范围：结论层必须用到「原因」层的第三列，
    // 否则用户看到「低于标准」却读到「整体平稳」。
    final MetricStandard? activeStandard = standard?.activeMinutes;
    if (todayActivity != null &&
        activeStandard != null &&
        todayActivity < activeStandard.min) {
      findings.add(
        HealthFinding(
          code: FindingCode.belowStandard,
          level: FindingLevel.watch,
          dimension: FindingDimension.activity,
          confidence: confidence,
          metric: HealthMetric.activeMinutes,
          currentValue: todayActivity,
          baselineValue: activeStandard.min,
          consecutiveDays: 1,
          gaps: gaps,
        ),
      );
    }

    if (findings.isEmpty) {
      findings.add(
        HealthFinding(
          code: FindingCode.allNormal,
          level: FindingLevel.normal,
          dimension: FindingDimension.activity,
          confidence: confidence,
          metric: HealthMetric.activeMinutes,
          currentValue: todayActivity,
          baselineValue: activityBaseline.median,
        ),
      );
    }

    return sortFindings(findings);
  }

  List<double?> _awakeSeries(List<DailyMetrics> records, DateTime today) {
    final List<double?> values = <double?>[];
    for (int i = 7; i >= 1; i--) {
      final DateTime day = DateTime(
        today.year,
        today.month,
        today.day,
      ).subtract(Duration(days: i));
      final int? count = findDay(records, day)?.nightAwakeCount;
      values.add(count?.toDouble());
    }
    return values;
  }

  /// 连续满足条件的天数（每天用自己前 7 天当基线）。
  int _consecutive(
    List<DailyMetrics> records,
    HealthMetric metric,
    DateTime today,
    bool Function(double rate) matches,
  ) {
    int days = 0;
    for (int i = 0; i <= 7; i++) {
      final DateTime day = DateTime(
        today.year,
        today.month,
        today.day,
      ).subtract(Duration(days: i));
      final double? value = findDay(records, day)?.valueOf(metric);
      final BaselineStats? baseline = calculator.forMetric(
        records,
        metric,
        today: day,
      );
      if (value == null || baseline == null || !baseline.isReady) break;
      final double? rate = _rate(value, baseline.median);
      if (rate == null || !matches(rate)) break;
      days++;
    }
    return days;
  }

  static double? _rate(double? value, double? baseline) {
    if (value == null || baseline == null || baseline <= 0) return null;
    return (value - baseline) / baseline;
  }

  static int _min(int a, int b) => a < b ? a : b;
}
