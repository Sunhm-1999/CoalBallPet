/// 报告的「建议」：把分析结果按「先处理最急 → 再处理没达标 → 回看」
/// 落成 1–3 条可执行动作。
library;

import '../../../l10n/generated/app_localizations.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/metric_baseline.dart';
import '../../domain/entities/report_analysis.dart';
import '../widgets/finding_copy.dart';
import '../widgets/metric_display.dart';

/// 建议：先处理最急的，再处理没达标的，最后给回看。
///
/// `primary` 由分析层先算好，这里只排版动作顺序。
List<String> buildAdviceLines(
  AppLocalizations l10n,
  ReportAnalysis analysis, {
  required MetricAudit? primary,
}) {
  final List<String> actions = <String>[];
  if (analysis.hasRecentUrgent) {
    actions.add(
      l10n.reportAdviceUrgentFirst(
        analysis.urgentEvents.first.code.title(l10n),
      ),
    );
  }
  if (primary != null) {
    final String? line = actionForMetric(l10n, primary);
    if (line != null) actions.add(line);
  }

  // 不满 14 天先不谈体重：样本太短，先把异常观察清楚。
  final MetricAudit? weight = analysis.hasEnoughForRate
      ? _weightProblem(analysis)
      : null;
  if (weight != null &&
      weight.metric != primary?.metric &&
      actions.length < 2) {
    final String? line = actionForMetric(l10n, weight);
    if (line != null) actions.add(line);
  }

  if (actions.isEmpty) {
    if (!analysis.hasEnoughForRate) {
      actions.add(l10n.reportAdviceShortObserve);
    } else if (analysis.events.isNotEmpty) {
      actions.add(l10n.reportAdviceObserveEvents);
    } else {
      actions.add(l10n.reportAdviceStable);
    }
  }

  if (actions.length < 3) {
    if (!analysis.hasEnoughForRate) {
      actions.add(l10n.reportAdviceReviewAfterDays);
    } else if (primary != null) {
      actions.add(l10n.reportAdviceReview(primary.metric.label(l10n)));
    } else {
      actions.add(l10n.reportAdviceReviewStable);
    }
  }
  return actions.take(3).toList();
}

/// 体重是手动记录，先核对档案；单独拎出来，避免被「最差指标」挤掉。
MetricAudit? _weightProblem(ReportAnalysis analysis) {
  final MetricAudit? audit = analysis.auditOf(HealthMetric.weightKg);
  final MetricStandard? standard = audit?.standard;
  final double? average = audit?.average;
  if (audit == null || standard == null || average == null) return null;
  return standard.contains(average) ? null : audit;
}

/// 一个指标按维度落到已有的动作模板；对不上返回 null。
String? actionForMetric(AppLocalizations l10n, MetricAudit audit) {
  final MetricStandard? standard = audit.standard;
  final double? average = audit.average;
  if (standard == null || average == null) return null;
  final HealthMetric metric = audit.metric;
  final String label = metric.label(l10n);
  final String unit = metric.unit(l10n);
  if (average < standard.min) {
    final String gap = formatMetricValue(
      (standard.min - average).abs(),
      metric,
    );
    if (metric == HealthMetric.weightKg) {
      return l10n.reportAdviceWeight(label, gap, unit);
    }
    if (metric.isActivity || metric == HealthMetric.gaitSymmetry) {
      return l10n.reportAdviceActivity(label, gap, unit);
    }
    if (metric.isSleep) return l10n.reportAdviceSleep(label, gap, unit);
    if (metric.isIntake) return l10n.reportAdviceIntake(label, gap, unit);
    if (metric.isExcretion) {
      return l10n.reportAdviceExcretion(label, gap, unit);
    }
    return null;
  }
  if (average > standard.max && !metric.isOneSided) {
    if (metric == HealthMetric.weightKg) {
      final String gap = formatMetricValue(
        (average - standard.max).abs(),
        metric,
      );
      return l10n.reportAdviceWeight(label, gap, unit);
    }
    return l10n.reportAdviceAbove(label);
  }
  return null;
}
