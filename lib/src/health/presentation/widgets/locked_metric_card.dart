import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/metric_trend.dart';
import 'metric_display.dart';

/// 「数据积累中」的指标卡。
///
/// 对齐调研图 1 的「未解锁趋势」：锁图标 + 指标名 + 明确的解锁条件与进度，
/// 而不是灰掉或者干脆不显示。
class LockedMetricCard extends StatelessWidget {
  const LockedMetricCard({
    super.key,
    required this.trend,
    this.onTap,
    this.actionLabel,
  });

  final MetricTrend trend;
  final VoidCallback? onTap;

  /// 可录入指标的 CTA 文案；设备类指标不给假承诺，留空。
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final HealthMetric metric = trend.metric;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: HealthReportColors.homeCard,
          borderRadius: BorderRadius.circular(HealthReportSpacing.radiusLg),
          border: Border.all(color: HealthReportColors.homeHairline),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              LucideIcons.lock,
              size: 18,
              color: HealthReportColors.textSecondary.withValues(alpha: 0.7),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    metric.label(l10n),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: HealthReportColors.homeInk,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    actionLabel != null
                        ? l10n.healthTrendAccumulating(
                            trend.window.availableDays,
                            trend.window.requiredDays,
                          )
                        : l10n.dataCatalogSource(metric.sourceDevice(l10n)),
                    style: const TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: HealthReportColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (actionLabel != null) ...<Widget>[
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                child: Center(
                  child: Text(
                    actionLabel!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: HealthReportColors.homeInk,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
