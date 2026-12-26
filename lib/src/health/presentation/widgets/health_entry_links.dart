import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';

/// 健康页首屏的报告主卡：置顶、带阴影、一个明确的主 CTA。
///
/// 报告是健康页最重要的产出；它不是「更多」里的次级入口，也不是数据区的附注。
class HealthReportHero extends StatelessWidget {
  const HealthReportHero({
    super.key,
    required this.recordedDays,
    required this.onTap,
  });

  final int recordedDays;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: HealthReportColors.surface,
        borderRadius: BorderRadius.circular(HealthReportSpacing.radiusLg),
        boxShadow: HealthReportColors.homeCardShadowSoft,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(HealthReportSpacing.radiusLg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(HealthReportSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: HealthReportColors.cream,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.chartLine,
                        size: 20,
                        color: HealthReportColors.homeInk,
                      ),
                    ),
                    const SizedBox(width: HealthReportSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            l10n.healthReportEntryTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                              color: HealthReportColors.homeInk,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.healthReportHeroHint,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              height: 1.4,
                              color: HealthReportColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.dataCatalogRecordedDays(recordedDays),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: HealthReportColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: HealthReportSpacing.xs),
                    const Icon(
                      LucideIcons.chevronRight,
                      size: 20,
                      color: HealthReportColors.textSecondary,
                    ),
                  ],
                ),
                const SizedBox(height: HealthReportSpacing.md),
                SizedBox(
                  height: 44,
                  child: FilledButton(
                    onPressed: onTap,
                    style: FilledButton.styleFrom(
                      backgroundColor: HealthReportColors.homeInk,
                      foregroundColor: HealthReportColors.surface,
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          HealthReportSpacing.radiusSm + 2,
                        ),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(l10n.reportCenterOpen),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
