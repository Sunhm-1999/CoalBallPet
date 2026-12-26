import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../providers/health_history_provider.dart';
import 'metric_display.dart';
import 'weight_record_sheet.dart';

/// 健康页「记一笔」：为可手动录入的指标写今天的记录。
///
/// v2 的录入整页把数据同时写给三套旧存储；当前「清白」App 只保留健康历史这一
/// 份真源（报告/趋势都读它）。这里用同源的小弹层写入 [healthHistoryProvider]，
/// 口径同 v2：[recordToday] 累加当天、体重走 [setTodayValue] 覆盖当天。
Future<void> showHealthRecordSheet(
  BuildContext context, {
  required HealthMetric metric,
}) async {
  if (metric == HealthMetric.weightKg) {
    await showWeightRecordSheet(context);
    return;
  }
  if (!_isManualInputMetric(metric)) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HealthReportColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(HealthReportSpacing.radiusXl),
      ),
    ),
    builder: (_) => _HealthRecordSheet(metric: metric),
  );
}

bool _isManualInputMetric(HealthMetric metric) =>
    metric.isActivity ||
    metric.isIntake ||
    metric.isSleep ||
    metric == HealthMetric.waterMl;

class _HealthRecordSheet extends ConsumerStatefulWidget {
  const _HealthRecordSheet({required this.metric});

  final HealthMetric metric;

  @override
  ConsumerState<_HealthRecordSheet> createState() => _HealthRecordSheetState();
}

class _HealthRecordSheetState extends ConsumerState<_HealthRecordSheet> {
  final TextEditingController _controller = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 输入值是界面单位：睡眠按「小时」录入，存储按分钟。
  double? get _rawValue {
    final double? value = double.tryParse(_controller.text.trim());
    if (value == null || !value.isFinite || value <= 0) return null;
    return value * widget.metric.displayScale;
  }

  Future<void> _save() async {
    final double? raw = _rawValue;
    if (raw == null || _saving) return;
    setState(() => _saving = true);
    await ref
        .read(healthHistoryProvider.notifier)
        .recordToday(widget.metric, raw);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final HealthMetric metric = widget.metric;
    final bool valid = _rawValue != null;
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
            '${l10n.metricDetailRecord} · ${metric.label(l10n)}',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: HealthReportColors.homeInk,
            ),
          ),
          const SizedBox(height: HealthReportSpacing.lg),
          Row(
            children: <Widget>[
              Icon(metric.icon, size: 22, color: metric.color),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  enabled: !_saving,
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
                    suffixText: metric.unit(l10n),
                    filled: true,
                    fillColor: HealthReportColors.cream,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: HealthReportSpacing.md,
                      vertical: HealthReportSpacing.md,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        HealthReportSpacing.radiusMd,
                      ),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: HealthReportSpacing.lg),
          Row(
            children: <Widget>[
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton(
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).maybePop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: HealthReportColors.homeInk,
                      side: const BorderSide(
                        color: HealthReportColors.homeHairline,
                      ),
                    ),
                    child: Text(
                      MaterialLocalizations.of(context).cancelButtonLabel,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: HealthReportSpacing.md),
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: FilledButton(
                    onPressed: valid && !_saving ? _save : null,
                    child: Text(l10n.weightRecordSave),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
