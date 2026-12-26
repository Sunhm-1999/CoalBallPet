import 'package:flutter/material.dart';

import '../../../theme/health_report_tokens.dart';
import 'report_shell.dart';

/// 报告中心唯一的入口卡：一份按实际数据跨度自适应的报告 + 生成条件。
///
/// 不再列四个跨度样张（那是设计阶段的对比入口），跨度切换在详情页页头。
class ReportEntryCard extends StatelessWidget {
  const ReportEntryCard({
    super.key,
    required this.title,
    required this.period,
    required this.ratio,
    required this.actionLabel,
    this.onTap,
  });

  final String title;

  /// 周期区间（按实际记录天数算出）。
  final String period;

  /// 进度条比例（0–1）。
  final double ratio;

  final String actionLabel;

  /// 为空时按钮不可点（条件未满足），不渲染假按钮。
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ReportSurface(
      shadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: HealthReportColors.homeInk,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            period,
            style: const TextStyle(
              fontSize: 11.5,
              height: 1.4,
              color: HealthReportColors.textSecondary,
            ),
          ),
          const SizedBox(height: HealthReportSpacing.md),
          ReportBar(value: ratio),
          if (onTap != null) ...<Widget>[
            const SizedBox(height: HealthReportSpacing.md),
            ReportPrimaryButton(label: actionLabel, onPressed: onTap!),
          ],
        ],
      ),
    );
  }
}
