import 'package:flutter/material.dart';

import '../theme/pet_profile_completion_tokens.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'pet_birth_month_picker.dart';
import 'pet_weight_picker.dart';

/// 「继续完善」体重步骤的**页内**单列滚轮。
///
/// 版式与生日步骤的 [PetBirthDatePicker] 一致：左对齐标题 + 一条圆角选中高亮，
/// 选中行深墨加粗、相邻行浅灰；不再经过底部弹层，直接在当前内容区上下滑动选择。
/// 档位与展示口径复用 `pet_weight_picker.dart` 里的共享定义（0.5–150.0 kg、
/// 步长 0.5 kg）。
class PetWeightPicker extends StatefulWidget {
  const PetWeightPicker({
    required this.title,
    required this.initialKg,
    required this.onChanged,
    this.enabled = true,
    super.key,
  });

  final String title;

  /// 初始选中的体重；`null` = 停在默认档 [petWeightDefaultKg]。
  final double? initialKg;

  final ValueChanged<double> onChanged;
  final bool enabled;

  @override
  State<PetWeightPicker> createState() => _PetWeightPickerState();
}

class _PetWeightPickerState extends State<PetWeightPicker> {
  late final FixedExtentScrollController _controller;
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = petWeightOptionIndex(
      widget.initialKg ?? petWeightDefaultKg,
    );
    _controller = FixedExtentScrollController(initialItem: _selectedIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _selectWeight(int index) {
    if (index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
    widget.onChanged(petWeightOptionValue(index));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          widget.title,
          key: const ValueKey('pet-weight-picker-title'),
          style: PetTypography.pageTitle,
        ),
        const SizedBox(height: PetSpacing.s8),
        Opacity(
          opacity: widget.enabled
              ? 1
              : PetBirthDatePickerVisuals.disabledOpacity,
          child: IgnorePointer(
            ignoring: !widget.enabled,
            child: SizedBox(
              height: PetBirthDatePickerVisuals.wheelHeight,
              child: Stack(
                children: <Widget>[
                  Positioned(
                    left: 0,
                    right: 0,
                    top:
                        (PetBirthDatePickerVisuals.wheelHeight -
                            PetBirthDatePickerVisuals.itemExtent) /
                        2,
                    height: PetBirthDatePickerVisuals.itemExtent,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: PetBirthDatePickerVisuals.highlightFill,
                        borderRadius: BorderRadius.circular(PetRadius.round),
                      ),
                    ),
                  ),
                  PetListWheel(
                    key: const ValueKey('pet-weight-wheel'),
                    controller: _controller,
                    itemCount: petWeightOptionCount,
                    selectedIndex: _selectedIndex,
                    showHighlight: false,
                    itemExtent: PetBirthDatePickerVisuals.itemExtent,
                    diameterRatio: PetBirthDatePickerVisuals.diameterRatio,
                    perspective: PetBirthDatePickerVisuals.perspective,
                    onSelectedItemChanged: _selectWeight,
                    itemBuilder: (context, index, isSelected) {
                      return Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            petWeightLabel(petWeightOptionValue(index)),
                            maxLines: 1,
                            softWrap: false,
                            textScaler: TextScaler.noScaling,
                            style: isSelected
                                ? PetTypography.numberSmall.copyWith(
                                    color:
                                        PetBirthDatePickerVisuals.selectedInk,
                                  )
                                : PetTypography.bodyLarge.copyWith(
                                    color:
                                        PetBirthDatePickerVisuals.inactiveInk,
                                    fontWeight: PetTextWeight.medium,
                                  ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
