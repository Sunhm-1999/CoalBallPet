/// 报告实体：一份报告 = 周期 + 覆盖度 + 发现 + 逐项对比。
///
/// 结构对齐 docs/design/health-report-design.md：结论 → 关注项 → 全貌 →
/// 分析与建议。实体里只保留数据，文案在 presentation。
library;

import 'daily_metrics.dart';
import 'health_common.dart';
import 'health_finding.dart';
import 'metric_baseline.dart';
import 'report_span.dart';

/// 报告类型。
enum ReportKind {
  /// 自然年年度报告。
  annual,

  /// 数据满 28 / 90 / 180 天解锁的阶段报告。
  stage,
}

/// 报告周期。
class ReportPeriod {
  const ReportPeriod({
    required this.kind,
    required this.start,
    required this.end,
  });

  final ReportKind kind;
  final DateTime start;
  final DateTime end;

  /// 覆盖天数（含首尾）。
  int get dayCount => end.difference(start).inDays + 1;

  /// 月份序号，从 1 开始；用于封面编号。
  String get code {
    final String from = _ymd(start);
    final String to = _ymd(end);
    return '${kind == ReportKind.annual ? 'A' : 'S'}-$from-$to';
  }

  static String _ymd(DateTime date) =>
      '${date.year}${date.month.toString().padLeft(2, '0')}'
      '${date.day.toString().padLeft(2, '0')}';
}

/// 报告覆盖度。
class ReportCoverage {
  const ReportCoverage({
    required this.coveredDays,
    required this.totalDays,
    required this.gaps,
    this.collarOfflineDays = 0,
    this.feederOfflineDays = 0,
  });

  /// 有记录的天数。
  final int coveredDays;

  /// 周期总天数。
  final int totalDays;

  final List<DataGap> gaps;

  /// 项圈离线天数。
  final int collarOfflineDays;

  /// 喂食器离线天数。
  final int feederOfflineDays;

  int get missingDays => (totalDays - coveredDays).clamp(0, totalDays);

  double get ratio =>
      totalDays <= 0 ? 0 : (coveredDays / totalDays).clamp(0, 1).toDouble();

  /// 报告是否可以生成（与报告中心同一个门槛）。
  bool get isReportable => coveredDays >= minDaysForReport;

  static const int minimumReportableDays = minDaysForReport;
}

/// 某一项指标在报告里的对比行。
///
/// 「原因」层就是把这三列并排：本期 / 个体基线 / 品种标准。
class MetricComparison {
  const MetricComparison({
    required this.metric,
    required this.availability,
    this.periodAverage,
    this.baseline,
    this.standard,
    this.sampleDays = 0,
    this.gaps = const <DataGap>[],
  });

  final HealthMetric metric;
  final DataAvailability availability;

  /// 本期内有记录日的均值。
  final double? periodAverage;

  /// 个体基线（前 N 天中位数 / MAD）。
  final BaselineStats? baseline;

  /// 品种同龄同体重标准。
  final MetricStandard? standard;

  /// 参与均值计算的天数。
  final int sampleDays;

  final List<DataGap> gaps;

  /// 相对基线的变化率；缺基线返回 null。
  double? get changeRate {
    final double? average = periodAverage;
    final BaselineStats? base = baseline;
    if (average == null || base == null) return null;
    return base.changeRate(average);
  }

  /// 是否偏离个体基线。
  bool get isDeviated {
    final double? average = periodAverage;
    final BaselineStats? base = baseline;
    if (average == null || base == null || !base.isReady) return false;
    return !base.contains(average);
  }
}

/// 一份健康报告。
class HealthReport {
  const HealthReport({
    required this.period,
    required this.coverage,
    required this.findings,
    required this.comparisons,
    required this.standard,
    required this.confidence,
    this.generatedAt,
  });

  final ReportPeriod period;
  final ReportCoverage coverage;
  final List<HealthFinding> findings;
  final List<MetricComparison> comparisons;

  /// 用于「原因」层对比的外标准。
  final BreedStandard standard;

  final Confidence confidence;
  final DateTime? generatedAt;

  /// 顶部结论：有急症 → action；有需留意 → watch；否则 stable。
  ReportVerdict get verdict {
    if (findings.any((HealthFinding f) => f.level == FindingLevel.urgent)) {
      return ReportVerdict.action;
    }
    if (findings.any((HealthFinding f) => f.level == FindingLevel.watch)) {
      return ReportVerdict.watch;
    }
    return ReportVerdict.stable;
  }

  /// 概览层要展示的 Top N 发现（已排序）。
  List<HealthFinding> topFindings([int limit = 3]) =>
      sortFindings(findings).take(limit).toList();

  /// 各等级的数量，用于概览的数字行。
  int countOf(FindingLevel level) =>
      findings.where((HealthFinding f) => f.level == level).length;

  /// 报告能否生成。
  bool get isReportable => coverage.isReportable;

  /// 取某项的对比行。
  MetricComparison? comparisonOf(HealthMetric metric) {
    for (final MetricComparison item in comparisons) {
      if (item.metric == metric) return item;
    }
    return null;
  }
}
