import 'package:flutter/material.dart';

import '../first_use/first_use_models.dart';
import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import 'pet_action_button.dart';
import 'pet_birth_month_picker.dart';
import 'pet_bottom_sheet_surface.dart';
import 'pet_pressable.dart';
import 'prototype_dialog_close_button.dart';

import '../theme/pet_typography.dart';

class PetBirthMonthSheet extends StatefulWidget {
  const PetBirthMonthSheet({
    required this.initial,
    required this.now,
    required this.safeBottom,
    required this.messages,
    super.key,
  });

  final PetBirthMonth? initial;
  final DateTime now;
  final double safeBottom;
  final ProfileMessageCatalog messages;

  @override
  State<PetBirthMonthSheet> createState() => _PetBirthMonthSheetState();
}

class _PetBirthMonthSheetState extends State<PetBirthMonthSheet> {
  late final PetBirthMonthPicker _picker;

  @override
  void initState() {
    super.initState();
    final fallback = PetBirthMonth(widget.now.year - 1, widget.now.month);
    _picker = PetBirthMonthPicker(
      now: widget.now,
      initial: widget.initial ?? fallback,
    );
  }

  @override
  void dispose() {
    _picker.dispose();
    super.dispose();
  }

  void _selectYear(int index) {
    setState(() => _picker.selectYear(index));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _picker.monthController.hasClients) {
        _picker.monthController.jumpToItem(_picker.month - 1);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return PetBottomSheetSurface(
      key: const ValueKey('profile-pet-birth-sheet'),
      constraints: BoxConstraints.tightFor(height: 382 + widget.safeBottom),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 18 + widget.safeBottom),
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 42),
              Expanded(
                child: Text(
                  widget.messages.selectBirthMonthLabel,
                  textAlign: TextAlign.center,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    fontSize: PetTextSize.section,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
              PrototypeDialogCloseButton(
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: PetBirthWheel(
                    controller: _picker.yearController,
                    itemCount: 31,
                    selectedIndex: widget.now.year - _picker.year,
                    labelFor: (index) => widget.messages.birthYearWheelLabel(
                      widget.now.year - index,
                    ),
                    onSelected: _selectYear,
                  ),
                ),
                Expanded(
                  child: PetBirthWheel(
                    controller: _picker.monthController,
                    itemCount: _picker.monthLimit,
                    selectedIndex: _picker.month - 1,
                    labelFor: (index) =>
                        widget.messages.birthMonthWheelLabel(index + 1),
                    onSelected: (index) =>
                        setState(() => _picker.selectMonth(index)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: PetPrimaryActionButton(
              key: const ValueKey('profile-pet-birth-confirm'),
              label: widget.messages.confirmLabel,
              onTap: () => Navigator.pop(context, _picker.selected),
              // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，用户口径
              // 2026-10-15「所有这样的按钮都按新按钮规范做」）：几何沿用原值——铺满整
              // 宽、可见高 48、字 14 / w800，圆角并入规范的 PetRadius.control(16)；
              // key / 文案 / 回调一行未动。原实现是 M3 `FilledButton`（默认 labelLarge
              // 字号 14），没有按压缩放，反馈沿用 [PetPressFeedback.none]。
              height: 48,
              fontSize: PetTextSize.button,
              feedback: PetPressFeedback.none,
            ),
          ),
        ],
      ),
    );
  }
}

class PetBirthWheel extends StatelessWidget {
  const PetBirthWheel({
    required this.controller,
    required this.itemCount,
    required this.selectedIndex,
    required this.labelFor,
    required this.onSelected,
    this.shrinkToFit = false,
    super.key,
  });

  final FixedExtentScrollController controller;
  final int itemCount;
  final int selectedIndex;
  final String Function(int index) labelFor;
  final ValueChanged<int> onSelected;

  /// 标签过长时是否等比缩小到列宽以内。
  ///
  /// 出生年月的标签（「2026年」「12月」）本来就短，默认 false 保持原样；
  /// 省市区选择器里会出现「新疆维吾尔自治区」这类长名，传入 true 让标签
  /// 自适应列宽，避免在窄屏上换行溢出滚轮行高。
  final bool shrinkToFit;

  @override
  Widget build(BuildContext context) {
    return PetListWheel(
      controller: controller,
      itemCount: itemCount,
      selectedIndex: selectedIndex,
      diameterRatio: 1.8,
      perspective: 0.003,
      onSelectedItemChanged: onSelected,
      itemBuilder: (context, index, isSelected) {
        final label = Text(
          labelFor(index),
          maxLines: 1,
          softWrap: false,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: PetTextSize.bodyLarge,
            fontWeight: isSelected ? PetTextWeight.heavy : PetTextWeight.bold,
            color: isSelected ? PetColors.text : const Color(0xFF111827),
          ),
        );
        return Center(
          child: AnimatedScale(
            scale: isSelected ? 1.0 : 0.86,
            duration: PetMotion.fast,
            curve: Curves.easeOut,
            child: shrinkToFit
                ? FittedBox(fit: BoxFit.scaleDown, child: label)
                : label,
          ),
        );
      },
    );
  }
}
