import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/metric_baseline.dart';
import '../../domain/services/goal_resolver.dart';
import '../providers/daily_goal_provider.dart';
import 'metric_display.dart';

/// 每日目标设置弹层：只让用户改「每天要做到多少」。
///
/// 目标与健康区间互不影响：目标决定完成度，健康区间决定是否正常。
/// 默认值取健康区间下限，所以用户一进来就有一个能达成的数字。
Future<void> showDailyGoalSheet(
  BuildContext context, {
  required List<HealthMetric> metrics,
  required BreedStandard standard,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HealthReportColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(HealthReportSpacing.radiusXl),
      ),
    ),
    builder: (_) => _DailyGoalSheet(metrics: metrics, standard: standard),
  );
}

class _DailyGoalSheet extends ConsumerStatefulWidget {
  const _DailyGoalSheet({required this.metrics, required this.standard});

  final List<HealthMetric> metrics;
  final BreedStandard standard;

  @override
  ConsumerState<_DailyGoalSheet> createState() => _DailyGoalSheetState();
}

class _DailyGoalSheetState extends ConsumerState<_DailyGoalSheet> {
  late final Map<HealthMetric, TextEditingController> _controllers =
      <HealthMetric, TextEditingController>{
        for (final HealthMetric metric in widget.metrics)
          metric: TextEditingController(text: _initial(metric)),
      };

  /// 初值：用户设过的值；历史值低于区间下限时抬到下限。
  String _initial(HealthMetric metric) {
    final double? value = effectiveGoal(
      widget.standard,
      metric,
      override: ref.read(dailyGoalOverridesProvider)[metric],
    );
    return value == null ? '' : formatMetricValue(value, metric);
  }

  @override
  void dispose() {
    for (final TextEditingController controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    for (final MapEntry<HealthMetric, TextEditingController> entry
        in _controllers.entries) {
      final double? value = double.tryParse(entry.value.text.trim());
      if (value == null || value <= 0) {
        _toast(l10n.dailyGoalInvalid);
        return;
      }
    }
    for (final MapEntry<HealthMetric, TextEditingController> entry
        in _controllers.entries) {
      await ref
          .read(dailyGoalOverridesProvider.notifier)
          .set(entry.key, double.tryParse(entry.value.text.trim()));
    }
    if (!mounted) return;
    _toast(l10n.dailyGoalUpdated);
    Navigator.of(context).pop();
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _useSuggested(HealthMetric metric) {
    final double? suggestion = suggestedGoal(widget.standard, metric);
    if (suggestion == null) return;
    _controllers[metric]?.text = formatMetricValue(suggestion, metric);
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        HealthReportSpacing.pagePadding,
        HealthReportSpacing.lg,
        HealthReportSpacing.pagePadding,
        MediaQuery.of(context).viewInsets.bottom + HealthReportSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.dailyGoalTitle,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: HealthReportColors.homeInk,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.dailyGoalHint,
            style: const TextStyle(
              fontSize: 11,
              height: 1.5,
              color: HealthReportColors.homeMuted,
            ),
          ),
          const SizedBox(height: HealthReportSpacing.md),
          for (final HealthMetric metric in widget.metrics)
            _GoalField(
              metric: metric,
              controller: _controllers[metric]!,
              suggestion: suggestedGoal(widget.standard, metric),
              onUseSuggested: () => _useSuggested(metric),
            ),
          const SizedBox(height: HealthReportSpacing.md),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(
                backgroundColor: HealthReportColors.welcomeAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    HealthReportSpacing.radiusFull,
                  ),
                ),
              ),
              child: Text(
                l10n.dailyGoalSave,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalField extends StatelessWidget {
  const _GoalField({
    required this.metric,
    required this.controller,
    required this.suggestion,
    required this.onUseSuggested,
  });

  final HealthMetric metric;
  final TextEditingController controller;
  final double? suggestion;
  final VoidCallback onUseSuggested;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: HealthReportSpacing.sm),
      child: Row(
        children: <Widget>[
          Icon(metric.icon, size: 15, color: metric.color),
          const SizedBox(width: 6),
          SizedBox(
            width: 62,
            child: Text(
              metric.label(l10n),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: HealthReportColors.homeInk,
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: HealthReportColors.homeInk,
              ),
              decoration: InputDecoration(
                isDense: true,
                suffixText: metric.unit(l10n),
                filled: true,
                fillColor: HealthReportColors.cream,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    HealthReportSpacing.radiusMd,
                  ),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          if (suggestion != null)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onUseSuggested,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                child: Center(
                  child: Text(
                    l10n.dailyGoalUseSuggested,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: HealthReportColors.welcomeAccentDeep,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
