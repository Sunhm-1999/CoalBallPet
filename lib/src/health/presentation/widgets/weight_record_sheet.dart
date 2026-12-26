import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../domain/entities/daily_metrics.dart';
import '../providers/health_history_provider.dart';
import 'metric_display.dart';
import '../../../theme/health_report_tokens.dart';

/// 手动记体重：体重只来自用户输入，所以给一个最小的录入弹层。
///
/// 同一天多次记录以最后一次为准（`setTodayValue`），不做累加——体重不是「步数」。
Future<void> showWeightRecordSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HealthReportColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(HealthReportSpacing.radiusXl),
      ),
    ),
    builder: (_) => const _WeightRecordSheet(),
  );
}

class _WeightRecordSheet extends ConsumerStatefulWidget {
  const _WeightRecordSheet();

  @override
  ConsumerState<_WeightRecordSheet> createState() => _WeightRecordSheetState();
}

class _WeightRecordSheetState extends ConsumerState<_WeightRecordSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: _initial(),
  );

  /// 预填最近一次记录的体重，省得每次从头输。
  String _initial() {
    final List<DailyMetrics> records = ref.read(healthHistoryProvider);
    for (final DailyMetrics record in records.reversed) {
      final double? weight = record.weightKg;
      if (weight != null) return weight.toStringAsFixed(1);
    }
    return '';
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final double? value = double.tryParse(_controller.text.trim());
    if (value == null || value <= 0 || value > 80) return;
    await ref
        .read(healthHistoryProvider.notifier)
        .setTodayValue(HealthMetric.weightKg, value);
    if (!mounted) return;
    Navigator.of(context).pop();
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
            l10n.weightRecordTitle,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: HealthReportColors.homeInk,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.weightRecordHint,
            style: const TextStyle(
              fontSize: 11.5,
              height: 1.5,
              color: HealthReportColors.homeMuted,
            ),
          ),
          const SizedBox(height: HealthReportSpacing.lg),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: HealthReportColors.homeInk,
                  ),
                  decoration: InputDecoration(
                    hintText: '0.0',
                    suffixText: HealthMetric.weightKg.unit(l10n),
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
            ],
          ),
          const SizedBox(height: HealthReportSpacing.lg),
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
                l10n.weightRecordSave,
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
