import 'package:flutter/material.dart';

import '../../../theme/health_report_tokens.dart';

/// 某个数据分组的来源说明 + 一个真实动作（绑定设备 / 记一笔）。
///
/// 如厕、体征、摄像头不是三个任务，而是三个数据来源；没有设备时把
/// 「需要哪台设备」写清楚，不让用户点进空白页。
class HealthSourceEntry extends StatelessWidget {
  const HealthSourceEntry({
    super.key,
    required this.icon,
    required this.text,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String text;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: HealthReportSpacing.cardGap),
      padding: const EdgeInsets.fromLTRB(
        HealthReportSpacing.md,
        HealthReportSpacing.cardGap,
        HealthReportSpacing.sm,
        HealthReportSpacing.cardGap,
      ),
      decoration: BoxDecoration(
        color: HealthReportColors.surface,
        borderRadius: BorderRadius.circular(HealthReportSpacing.radiusMd),
        border: Border.all(color: HealthReportColors.homeHairline),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: HealthReportColors.textSecondary),
          const SizedBox(width: HealthReportSpacing.cardGap),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.5,
                color: HealthReportColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: HealthReportSpacing.xs + 2),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: HealthReportColors.homeInk,
                padding: const EdgeInsets.symmetric(
                  horizontal: HealthReportSpacing.sm,
                ),
                minimumSize: const Size(44, 44),
                textStyle: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Text(actionLabel),
            ),
          ),
        ],
      ),
    );
  }
}
