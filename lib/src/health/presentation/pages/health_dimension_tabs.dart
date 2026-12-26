import 'package:flutter/material.dart';

import '../../../theme/health_report_tokens.dart';

/// 健康页的维度筛选条。
///
/// 六个数据源分组不是六个任务：这里只做「看哪一组」的筛选，允许横向滚动，
/// 不再把 6 个字挤进等分格；每个 chip 44 高，选中用动作色（白字 4.72:1）。
class HealthDimensionTabs extends StatelessWidget {
  const HealthDimensionTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: labels.length,
        separatorBuilder: (_, _) =>
            const SizedBox(width: HealthReportSpacing.sm),
        itemBuilder: (BuildContext context, int itemIndex) {
          final bool selected = itemIndex == index;
          return Semantics(
            button: true,
            selected: selected,
            label: labels[itemIndex],
            excludeSemantics: true,
            child: Material(
              color: selected
                  ? HealthReportColors.homeInk
                  : HealthReportColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  HealthReportSpacing.radiusFull,
                ),
                side: BorderSide(
                  color: selected
                      ? HealthReportColors.homeInk
                      : HealthReportColors.neutralBorder,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onChanged(itemIndex),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Center(
                    child: Text(
                      labels[itemIndex],
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? HealthReportColors.surface
                            : HealthReportColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
