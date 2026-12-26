import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../health_record/health_record_messages.dart';
import '../health_record/health_record_models.dart';
import '../health_record/health_record_style.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'pet_action_button.dart';
import 'pet_bottom_sheet_surface.dart';
import 'pet_flat_button.dart';
import 'pet_pressable.dart';
import 'prototype_dialog_close_button.dart';

/// 打开某一项的「记一笔」弹层；返回这次记下的数量（空输入 / 关闭 / 非法值返回
/// null），单位与详情页一致（步 / 克 / 毫升 / 小时）。
///
/// 用户口径 2026-11-25：详情页底部「记录」→ 输入数量 → 记下；不弹成功弹窗，
/// 返回详情页后进度与「今天的记录」直接刷新。
Future<double?> showHealthRecordAmountSheet({
  required BuildContext context,
  required HealthRecordKind kind,
  required HealthRecordMessages messages,
  required double todayTotal,
}) {
  return showModalBottomSheet<double>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    constraints: const BoxConstraints(maxWidth: 600),
    sheetAnimationStyle: const AnimationStyle(
      duration: PetMotion.slow,
      reverseDuration: PetMotion.normal,
    ),
    builder: (_) => _HealthRecordAmountSheet(
      kind: kind,
      messages: messages,
      todayTotal: todayTotal,
    ),
  );
}

/// 数量录入面：标题 + 今日已记 + 数字输入 + 快速填写 + 主按钮。
///
/// 用输入框而不是「每日必做」那颗加减步进器：步数一笔可能上千，靠点加号记满
/// 10000 步不现实；这里直接用数字键盘，再用三个快捷值兜住常见量。快捷值是**累加**
/// 到当前输入上的（连点就是连续加），超过单项上限时停在上限。
class _HealthRecordAmountSheet extends StatefulWidget {
  const _HealthRecordAmountSheet({
    required this.kind,
    required this.messages,
    required this.todayTotal,
  });

  final HealthRecordKind kind;
  final HealthRecordMessages messages;
  final double todayTotal;

  @override
  State<_HealthRecordAmountSheet> createState() =>
      _HealthRecordAmountSheetState();
}

class _HealthRecordAmountSheetState extends State<_HealthRecordAmountSheet> {
  final TextEditingController _controller = TextEditingController();

  double get _max => healthRecordAmountMax(widget.kind);

  bool get _allowsDecimal => healthRecordAllowsDecimal(widget.kind);

  double? get _amount {
    final text = _controller.text.trim();
    if (text.isEmpty) return null;
    final value = double.tryParse(text);
    if (value == null || !value.isFinite || value <= 0) return null;
    return value;
  }

  bool get _canSubmit {
    final value = _amount;
    return value != null && value <= _max;
  }

  String? get _error {
    if (_controller.text.trim().isEmpty) return null;
    final value = _amount;
    if (value == null || value > _max) {
      return widget.messages.invalidAmount(healthRecordAmountText(_max));
    }
    return null;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setAmount(double value) {
    final text = healthRecordAmountText(value);
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() {});
  }

  void _addQuick(double value) {
    final next = (_amount ?? 0) + value;
    _setAmount(next > _max ? _max : next);
  }

  void _submit() {
    final amount = _amount;
    if (amount == null || amount > _max) return;
    // 睡眠按一位小数落盘：`1.25` 输入在记录列表里也是 `1.3`，不算出「存的是 1.25、
    // 显示的是 1.3」这种对不上的数。其余三项本来就是整数。
    final normalized = _allowsDecimal
        ? (amount * 10).roundToDouble() / 10
        : amount.roundToDouble();
    unawaited(HapticFeedback.selectionClick());
    Navigator.of(context).pop(normalized);
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;
    final accent = healthRecordAccent(widget.kind);
    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets),
      child: Material(
        type: MaterialType.transparency,
        child: PetBottomSheetSurface(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.92,
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              PetSpacing.s5,
              PetSpacing.s4,
              PetSpacing.s5,
              PetSpacing.s5 + safeBottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SizedBox(
                  height: PetSizes.controlSmall,
                  child: Row(
                    children: <Widget>[
                      const SizedBox(width: PetSizes.controlSmall),
                      Expanded(
                        child: Text(
                          messages.kindTitle(widget.kind),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: PetType.fixedTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.pageTitle,
                            height: PetTextHeight.single,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ),
                      PrototypeDialogCloseButton(
                        semanticLabel: messages.closeSemantic,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: PetSpacing.s4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Container(
                      width: PetSpacing.s2,
                      height: PetSpacing.s2,
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: PetSpacing.s1),
                    Text(
                      messages.todayTotalLabel(
                        widget.kind,
                        healthRecordAmountText(widget.todayTotal),
                      ),
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.textSecondary,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.single,
                        fontWeight: PetTextWeight.medium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: PetSpacing.s5),
                Text(
                  messages.amountLabel,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const SizedBox(height: PetSpacing.s2),
                TextField(
                  key: const ValueKey('health-record-amount-input'),
                  controller: _controller,
                  autofocus: true,
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: _allowsDecimal,
                  ),
                  textInputAction: TextInputAction.done,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.allow(
                      RegExp(_allowsDecimal ? r'[0-9.]' : r'[0-9]'),
                    ),
                  ],
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _submit(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.numberLarge,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.heavy,
                  ),
                  decoration: InputDecoration(
                    hintText: '0',
                    hintStyle: const TextStyle(
                      color: PetColors.textTertiary,
                      fontSize: PetTextSize.numberLarge,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.heavy,
                    ),
                    suffixText: messages.unit(widget.kind),
                    suffixStyle: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.label,
                      fontWeight: PetTextWeight.heavy,
                    ),
                    filled: true,
                    fillColor: PetColors.surfaceMuted,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: PetSpacing.s4,
                      vertical: PetSpacing.s3,
                    ),
                    enabledBorder: _inputBorder(PetColors.hairlineWarm),
                    focusedBorder: _inputBorder(PetColors.coral, width: 1.4),
                    border: _inputBorder(PetColors.hairlineWarm),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: PetSpacing.s2),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.danger,
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ],
                const SizedBox(height: PetSpacing.s4),
                Text(
                  messages.quickFillLabel,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const SizedBox(height: PetSpacing.s2),
                Wrap(
                  spacing: PetSpacing.s2,
                  runSpacing: PetSpacing.s2,
                  children: <Widget>[
                    for (final value in healthRecordQuickValues(widget.kind))
                      _QuickAmountChip(
                        label:
                            '+${healthRecordAmountText(value)} '
                            '${messages.unit(widget.kind)}',
                        onTap: () => _addQuick(value),
                      ),
                  ],
                ),
                const SizedBox(height: PetSpacing.s5),
                PetPrimaryActionButton(
                  label: messages.recordAction,
                  onTap: _canSubmit ? _submit : null,
                  height: PetSizes.controlMedium,
                  radius: PetRadius.control,
                  fontSize: PetTextSize.button,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  OutlineInputBorder _inputBorder(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(PetRadius.control),
      borderSide: BorderSide(color: color, width: width),
    );
  }
}

/// 快速填写小胶囊：极淡珊瑚水洗底 + 珊瑚字（与全 App 的 `.chip.on` 同一档）。
class _QuickAmountChip extends StatelessWidget {
  const _QuickAmountChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      onTap: onTap,
      borderRadius: PetRadius.round,
      semanticLabel: label,
      child: PetFlatButtonFace(
        height: PetFlatButtons.heightSmall,
        radius: PetRadius.round,
        minWidth: PetSizes.controlLarge + PetSpacing.s3,
        tone: PetFlatButtonTone.wash,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: PetFlatButtons.washInk,
            fontSize: PetTextSize.caption,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ),
    );
  }
}
