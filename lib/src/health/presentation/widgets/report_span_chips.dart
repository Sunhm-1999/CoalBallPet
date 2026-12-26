import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/report_span.dart';

/// 报告详情页页头的跨度切换：全部 / 6 天 / 3 个月 / 1 年 / 2 年。
///
/// 数据天数不够的档位不可选（按实际跨度天数判断），选中即换一份报告请求；
/// 芯片高 44、横向可滚，200% 字号下也不会被裁成省略号。
class ReportSpanChips extends StatefulWidget {
  const ReportSpanChips({
    super.key,
    required this.recordedDays,
    required this.currentWindow,
    required this.onSelect,
  });

  /// 累计记录天数（决定哪些档位可选）。
  final int recordedDays;

  /// 当前周期对应的档位；自适应周期为 null。
  final ReportWindow? currentWindow;

  /// 选中回调；null 表示「按全部记录自适应」。
  final void Function(ReportWindow? window) onSelect;

  @override
  State<ReportSpanChips> createState() => _ReportSpanChipsState();
}

class _ReportSpanChipsState extends State<ReportSpanChips> {
  final ScrollController _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    _scheduleRevealSelected();
  }

  @override
  void didUpdateWidget(covariant ReportSpanChips oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentWindow != widget.currentWindow) {
      _scheduleRevealSelected();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 选中档位在右侧时自动滚进可视区，避免「近 2 年」被裁掉一半。
  void _scheduleRevealSelected() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final ReportWindow? current = widget.currentWindow;
      final int index = current == null
          ? 0
          : ReportWindow.values.indexOf(current) + 1;
      final double target = (index * 84.0).clamp(
        0.0,
        _controller.position.maxScrollExtent,
      );
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.jumpTo(target);
        return;
      }
      _controller.animateTo(
        target,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      controller: _controller,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: HealthReportSpacing.pagePadding,
      ),
      child: Row(
        children: <Widget>[
          _Chip(
            label: l10n.reportPresetAll,
            selected: widget.currentWindow == null,
            enabled: true,
            onTap: () => widget.onSelect(null),
          ),
          for (final ReportWindow window in ReportWindow.values)
            _Chip(
              label: _label(l10n, window),
              selected: widget.currentWindow == window,
              enabled: window.isAvailable(widget.recordedDays),
              lockedDays: window.isAvailable(widget.recordedDays)
                  ? null
                  : l10n.reportSpanLocked(window.days),
              onTap: () => widget.onSelect(window),
            ),
        ],
      ),
    );
  }

  static String _label(AppLocalizations l10n, ReportWindow window) =>
      switch (window) {
        ReportWindow.last6Days => l10n.reportPresetLastDays(6),
        ReportWindow.last90Days => l10n.reportPresetLastMonths(3),
        ReportWindow.lastYear => l10n.reportPresetLastYears(1),
        ReportWindow.lastTwoYears => l10n.reportPresetLastYears(2),
      };
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
    this.lockedDays,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final String? lockedDays;

  @override
  Widget build(BuildContext context) {
    final Color border = selected
        ? HealthReportColors.homeInk
        : HealthReportColors.homeHairline;
    final Color background = selected
        ? HealthReportColors.cream
        : (enabled
              ? HealthReportColors.homeCard
              : HealthReportColors.surfaceMuted);

    return Padding(
      padding: const EdgeInsets.only(right: HealthReportSpacing.sm),
      child: Semantics(
        button: true,
        selected: selected,
        enabled: enabled,
        label: lockedDays == null ? label : '$label，$lockedDays',
        child: Material(
          color: background,
          borderRadius: BorderRadius.circular(HealthReportSpacing.radiusFull),
          child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(HealthReportSpacing.radiusFull),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(
                  HealthReportSpacing.radiusFull,
                ),
                border: Border.all(color: border, width: selected ? 1.5 : 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (!enabled) ...<Widget>[
                    const Icon(
                      LucideIcons.lock,
                      size: 12,
                      color: HealthReportColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected
                          ? HealthReportColors.homeInk
                          : HealthReportColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
