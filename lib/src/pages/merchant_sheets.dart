import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/merchant_providers.dart';
import '../merchant/merchant_messages.dart';
import '../merchant/merchant_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import 'care_common.dart';
import 'merchant_common.dart';

import '../theme/pet_typography.dart';

/// 商户预约流的两个轻量弹层：取消 / 改约。
///
/// 与护理流的 `care_sheets.dart` 同构（同一份 [PetBottomSheetSurface] 壳、同一条
/// 底部弹层转场），但字段按新契约来——旧链路没有 `idempotencyKey`，回调
/// 也不能复用到新接口上。退款弹层随支付体系下线（2026-11-17）已删除。

/// 取消待支付单（契约 §3.10）。
///
/// 返回 `null` = 放弃；`''` = 确认取消但不填原因；非空 = 用户填的原因。
Future<String?> showMerchantCancelSheet({
  required BuildContext context,
  required MerchantMessages messages,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    builder: (_) => _CancelSheet(messages: messages),
  );
}

/// 改约（契约 §3.11）：选未来的日期 + 时段。
///
/// 返回 `null` = 放弃；否则给出选中的日期与时段的 `startTime`。
Future<({DateTime date, String startTime})?> showMerchantRescheduleSheet({
  required BuildContext context,
  required String storeId,
  required MerchantMessages messages,
  String currentDate = '',
  String currentStartTime = '',
}) {
  return showModalBottomSheet<({DateTime date, String startTime})>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    builder: (_) => _RescheduleSheet(
      storeId: storeId,
      messages: messages,
      currentDate: currentDate,
      currentStartTime: currentStartTime,
    ),
  );
}

class _CancelSheet extends StatefulWidget {
  const _CancelSheet({required this.messages});

  final MerchantMessages messages;

  @override
  State<_CancelSheet> createState() => _CancelSheetState();
}

class _CancelSheetState extends State<_CancelSheet> {
  final TextEditingController _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SheetShell(
      title: widget.messages.cancelConfirmTitle,
      children: <Widget>[
        Text(
          widget.messages.cancelConfirmBody,
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: PetColors.textSecondary,
            fontSize: PetTextSize.micro,
            height: PetTextHeight.body,
            fontWeight: PetTextWeight.medium,
          ),
        ),
        const SizedBox(height: PetSpacing.s3),
        _SheetField(
          controller: _reason,
          label: widget.messages.cancelReasonLabel,
        ),
        const SizedBox(height: PetSpacing.s4),
        Row(
          children: <Widget>[
            Expanded(
              child: CarePrimaryButton(
                label: widget.messages.keepBooking,
                secondary: true,
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(width: PetSpacing.s3),
            Expanded(
              child: CarePrimaryButton(
                label: widget.messages.confirmCancel,
                onTap: () => Navigator.of(context).pop(_reason.text.trim()),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RescheduleSheet extends ConsumerStatefulWidget {
  const _RescheduleSheet({
    required this.storeId,
    required this.messages,
    this.currentDate = '',
    this.currentStartTime = '',
  });

  final String storeId;
  final MerchantMessages messages;
  final String currentDate;
  final String currentStartTime;

  @override
  ConsumerState<_RescheduleSheet> createState() => _RescheduleSheetState();
}

class _RescheduleSheetState extends ConsumerState<_RescheduleSheet> {
  String? _date;
  String? _startTime;

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    final request = MerchantStoreRequest(storeId: widget.storeId);
    final slotsAsync = ref.watch(merchantRescheduleSlotsProvider(request));
    final window = slotsAsync.value;
    final List<Widget> body;
    if (window == null) {
      body = <Widget>[
        if (slotsAsync.hasError)
          MerchantFailureView(
            message: messages.loadFailedHint,
            messages: messages,
            onRetry: () =>
                ref.invalidate(merchantRescheduleSlotsProvider(request)),
          )
        else
          const MerchantLoading(),
      ];
    } else if (window.days.isEmpty) {
      body = <Widget>[MerchantEmptyView(title: messages.slotsEmpty)];
    } else {
      final activeDate = _date ?? _firstAvailable(window.days);
      final day = window.days.firstWhere(
        (item) => item.date == activeDate,
        orElse: () => window.days.first,
      );
      body = <Widget>[
        SizedBox(
          height: 46,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: window.days.length,
            separatorBuilder: (_, _) => const SizedBox(width: PetSpacing.s2),
            itemBuilder: (context, index) {
              final item = window.days[index];
              return MerchantDayChip(
                day: item,
                messages: messages,
                selected: item.date == day.date,
                onTap: () => setState(() {
                  _date = item.date;
                  _startTime = null;
                }),
              );
            },
          ),
        ),
        const SizedBox(height: PetSpacing.s3),
        if (day.slots.isEmpty)
          MerchantEmptyView(title: messages.slotsEmpty)
        else
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = PetSpacing.s2;
              final itemWidth = (constraints.maxWidth - gap * 2) / 3;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: <Widget>[
                  for (final slot in day.slots)
                    SizedBox(
                      width: itemWidth,
                      child: MerchantSlotChip(
                        slot: slot,
                        messages: messages,
                        selected: slot.startTime == _startTime,
                        onTap: slot.isSelectable
                            ? () => setState(() => _startTime = slot.startTime)
                            : null,
                      ),
                    ),
                ],
              );
            },
          ),
      ];
    }
    final sameAsCurrent =
        _date == widget.currentDate && _startTime == widget.currentStartTime;
    final canConfirm = _date != null && _startTime != null && !sameAsCurrent;
    return _SheetShell(
      title: messages.rescheduleTitle,
      children: <Widget>[
        ...body,
        const SizedBox(height: PetSpacing.s4),
        CarePrimaryButton(
          label: messages.confirmReschedule,
          enabled: canConfirm,
          onTap: canConfirm
              ? () {
                  final date = merchantParseDate(_date!);
                  final startTime = _startTime;
                  if (date == null || startTime == null) return;
                  Navigator.of(context).pop((date: date, startTime: startTime));
                }
              : null,
        ),
      ],
    );
  }

  static String _firstAvailable(List<MerchantSlotDay> days) {
    for (final day in days) {
      if (day.hasSelectable) return day.date;
    }
    return days.first.date;
  }
}

/// 两个弹层共用的外壳：统一白面 + 顶部圆角 + 键盘避让 + 内容内距。
class _SheetShell extends StatelessWidget {
  const _SheetShell({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return PetBottomSheetSurface(
      padding: EdgeInsets.fromLTRB(
        PetSpacing.s4,
        PetSpacing.s4,
        PetSpacing.s4,
        PetSpacing.s4 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                title,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.body,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
              const SizedBox(height: PetSpacing.s3),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// 弹层里的单行输入（取消原因）。
class _SheetField extends StatelessWidget {
  const _SheetField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      textInputAction: TextInputAction.done,
      style: const TextStyle(
        color: PetColors.text,
        fontSize: PetTextSize.caption,
        fontWeight: PetTextWeight.bold,
      ),
      decoration: InputDecoration(
        hintText: label,
        filled: true,
        fillColor: PetColors.taskSkinCanvas,
        isDense: true,
        contentPadding: const EdgeInsets.all(PetSpacing.s3),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(PetRadius.sm),
          borderSide: const BorderSide(color: PetColors.taskSkinBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(PetRadius.sm),
          borderSide: const BorderSide(color: PetColors.taskSkinBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(PetRadius.sm),
          borderSide: const BorderSide(color: PetColors.coral),
        ),
      ),
    );
  }
}
