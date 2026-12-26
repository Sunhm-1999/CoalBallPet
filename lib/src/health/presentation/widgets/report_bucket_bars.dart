/// 报告里的柱条：一条时间序列 + 可选的参考范围带。
///
/// 只有两种用法：①「变好还是变坏」的节奏条（指标均值 + 参考范围带）；
/// ②「什么时候出的问题」的事件柱（每个桶的事件数）。都不带坐标轴刻度，
/// 只在首尾标日期——报告不是分析工具，读的是形状不是精确值。
library;

import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/metric_baseline.dart';
import '../../domain/entities/report_insights.dart';
import 'report_copy.dart';

/// 指标均值节奏条（带参考范围带）。
class ReportValueBars extends StatelessWidget {
  const ReportValueBars({
    super.key,
    required this.series,
    required this.bucketDays,
    this.height = 76,
  });

  final MetricBucketSeries series;
  final int bucketDays;
  final double height;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<double?> values = <double?>[
      for (final MetricBucketPoint point in series.points) point.value,
    ];
    final MetricStandard? standard = series.standard;
    final double maxValue = _maxOf(values, standard);
    final double bandTop = standard == null
        ? 1
        : (1 - standard.max / maxValue).clamp(0.0, 1.0);
    final double bandBottom = standard == null
        ? 0
        : (1 - standard.min / maxValue).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          height: height,
          child: Stack(
            children: <Widget>[
              if (standard != null)
                Positioned.fill(
                  child: FractionallySizedBox(
                    alignment: Alignment.bottomCenter,
                    heightFactor: (bandBottom - bandTop).clamp(0.0, 1.0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        // 参考范围带：用成功浅底，和「在范围内」同一个语义色。
                        color: HealthReportColors.successSurface,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              if (standard != null) ...<Widget>[
                Positioned(
                  left: 0,
                  right: 0,
                  top: (bandTop * height).clamp(0.0, height - 1),
                  child: Container(height: 1, color: _referenceLineColor),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: (bandBottom * height).clamp(0.0, height - 1),
                  child: Container(height: 1, color: _referenceLineColor),
                ),
              ],
              Positioned.fill(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    for (final double? value in values)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 1.5),
                          child: value == null
                              ? const SizedBox.shrink()
                              : FractionallySizedBox(
                                  alignment: Alignment.bottomCenter,
                                  heightFactor: (value / maxValue).clamp(
                                    0.02,
                                    1.0,
                                  ),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: HealthReportColors.success,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: <Widget>[
            Text(
              reportBucketLabel(l10n, series.points.first.start, bucketDays),
              style: const TextStyle(
                fontSize: 11,
                color: HealthReportColors.textSecondary,
              ),
            ),
            const Spacer(),
            Text(
              reportBucketLabel(l10n, series.points.last.end, bucketDays),
              style: const TextStyle(
                fontSize: 11,
                color: HealthReportColors.textSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// 参考范围的上下沿：颜色要够淡，只做提示，不抢柱子的注意力。
  static final Color _referenceLineColor = HealthReportColors.success
      .withValues(alpha: 0.45);

  static double _maxOf(List<double?> values, MetricStandard? standard) {
    double max = standard?.max ?? 0;
    for (final double? value in values) {
      if (value != null && value > max) max = value;
    }
    return max <= 0 ? 1 : max * 1.1;
  }
}

/// 事件计数柱：每个桶一根，最高的一根标数字。
class ReportCountBars extends StatelessWidget {
  const ReportCountBars({
    super.key,
    required this.buckets,
    required this.bucketDays,
    this.height = 58,
  });

  final List<EventBucket> buckets;
  final int bucketDays;
  final double height;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int maxCount = buckets.fold(
      1,
      (int best, EventBucket b) => b.count > best ? b.count : best,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              for (final EventBucket bucket in buckets)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                    child: Column(
                      children: <Widget>[
                        if (bucket.count > 0 && bucket.count == maxCount)
                          Text(
                            '${bucket.count}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              // 10px 正文用 warning 只有 4.26:1，用深一档。
                              color: HealthReportColors.warningDeep,
                            ),
                          ),
                        Expanded(
                          // 0 次事件不画柱：原来画一条 4% 高的灰条，看起来像
                          // 「有但很少」，实际是「没有」。
                          child: bucket.count == 0
                              ? const SizedBox.shrink()
                              : Align(
                                  alignment: Alignment.bottomCenter,
                                  child: FractionallySizedBox(
                                    heightFactor: (bucket.count / maxCount)
                                        .clamp(0.12, 1.0),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: HealthReportColors.warning,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: <Widget>[
            Text(
              reportBucketLabel(l10n, buckets.first.start, bucketDays),
              style: const TextStyle(
                fontSize: 11,
                color: HealthReportColors.textSecondary,
              ),
            ),
            const Spacer(),
            Text(
              reportBucketLabel(l10n, buckets.last.end, bucketDays),
              style: const TextStyle(
                fontSize: 11,
                color: HealthReportColors.textSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 三色堆叠条：低于下限 / 在范围内 / 高于上限。
class ReportDistributionBar extends StatelessWidget {
  const ReportDistributionBar({
    super.key,
    required this.below,
    required this.inRange,
    required this.above,
  });

  final int below;
  final int inRange;
  final int above;

  @override
  Widget build(BuildContext context) {
    final int total = below + inRange + above;
    if (total == 0) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: 8,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (below > 0)
              Expanded(
                flex: below,
                child: const ColoredBox(color: HealthReportColors.warning),
              ),
            if (inRange > 0)
              Expanded(
                flex: inRange,
                child: const ColoredBox(color: HealthReportColors.success),
              ),
            if (above > 0)
              Expanded(
                flex: above,
                child: const ColoredBox(color: HealthReportColors.warningDeep),
              ),
          ],
        ),
      ),
    );
  }
}
