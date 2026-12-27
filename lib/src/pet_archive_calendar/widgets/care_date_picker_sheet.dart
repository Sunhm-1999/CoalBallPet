import 'package:flutter/material.dart';

import '../../theme/pet_archive_calendar_tokens.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import '../../widgets/pet_birth_month_picker.dart';
import '../../widgets/pet_bottom_sheet_surface.dart';
import '../../widgets/pet_pressable.dart';
import '../care_archive_messages.dart';
import '../care_archive_models.dart';

/// 煤球小日子的年月日选择弹层：三列滚轮 + 取消 / 确定底栏。
Future<DateTime?> showCareDatePickerSheet(
  BuildContext context, {
  required DateTime initialDate,
  required DateTime today,
  required PetArchiveCalendarMessages messages,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    builder: (sheetContext) {
      final bottom = MediaQuery.paddingOf(sheetContext).bottom;
      return Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: _CareDatePickerSheet(
            initialDate: initialDate,
            today: today,
            messages: messages,
            safeBottom: bottom,
          ),
        ),
      );
    },
  );
}

class _CareDatePickerSheet extends StatefulWidget {
  const _CareDatePickerSheet({
    required this.initialDate,
    required this.today,
    required this.messages,
    required this.safeBottom,
  });

  final DateTime initialDate;
  final DateTime today;
  final PetArchiveCalendarMessages messages;
  final double safeBottom;

  @override
  State<_CareDatePickerSheet> createState() => _CareDatePickerSheetState();
}

class _CareDatePickerSheetState extends State<_CareDatePickerSheet> {
  static const int _firstYear = 2000;

  late final int _lastYear;
  late int _year;
  late int _month;
  late int _day;
  late final FixedExtentScrollController _yearController;
  late final FixedExtentScrollController _monthController;
  late final FixedExtentScrollController _dayController;

  int get _dayCount => daysInMonth(_year, _month);

  DateTime get _selectedDate => DateTime(_year, _month, _day);

  @override
  void initState() {
    super.initState();
    _lastYear = widget.today.year + 10;
    final initial = dateOnly(widget.initialDate);
    _year = _clampYear(initial.year);
    _month = initial.month;
    _day = initial.day > daysInMonth(_year, _month)
        ? daysInMonth(_year, _month)
        : initial.day;
    _yearController = FixedExtentScrollController(
      initialItem: _year - _firstYear,
    );
    _monthController = FixedExtentScrollController(initialItem: _month - 1);
    _dayController = FixedExtentScrollController(initialItem: _day - 1);
  }

  @override
  void dispose() {
    _yearController.dispose();
    _monthController.dispose();
    _dayController.dispose();
    super.dispose();
  }

  int _clampYear(int year) {
    if (year < _firstYear) return _firstYear;
    if (year > _lastYear) return _lastYear;
    return year;
  }

  void _selectYear(int index) {
    final year = _firstYear + index;
    if (year == _year) return;
    final maxDay = daysInMonth(year, _month);
    final clampedDay = _day > maxDay;
    setState(() {
      _year = year;
      if (clampedDay) _day = maxDay;
    });
    if (clampedDay) _jumpDayAfterFrame();
  }

  void _selectMonth(int index) {
    final month = index + 1;
    if (month == _month) return;
    final maxDay = daysInMonth(_year, month);
    final clampedDay = _day > maxDay;
    setState(() {
      _month = month;
      if (clampedDay) _day = maxDay;
    });
    if (clampedDay) _jumpDayAfterFrame();
  }

  void _jumpDayAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_dayController.hasClients) return;
      _dayController.jumpToItem(_day - 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    return PetBottomSheetSurface(
      key: const ValueKey<String>('care-date-picker-sheet'),
      constraints: BoxConstraints.tightFor(
        height:
            PetArchiveCalendarStyle.calendarPickerSheetHeight +
            widget.safeBottom,
      ),
      padding: EdgeInsets.only(bottom: widget.safeBottom),
      child: Column(
        children: [
          const SizedBox(height: PetArchiveCalendarStyle.calendarPickerTopGap),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal:
                    PetArchiveCalendarStyle.calendarPickerHorizontalPadding,
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: PetArchiveCalendarStyle.calendarPickerYearFlex,
                    child: _DateWheel(
                      key: const ValueKey<String>('care-date-picker-year'),
                      controller: _yearController,
                      itemCount: _lastYear - _firstYear + 1,
                      selectedIndex: _year - _firstYear,
                      labelFor: (index) =>
                          messages.calendarPickerYearLabel(_firstYear + index),
                      onSelected: _selectYear,
                    ),
                  ),
                  Expanded(
                    flex: PetArchiveCalendarStyle.calendarPickerMonthFlex,
                    child: _DateWheel(
                      key: const ValueKey<String>('care-date-picker-month'),
                      controller: _monthController,
                      itemCount: 12,
                      selectedIndex: _month - 1,
                      labelFor: (index) =>
                          messages.calendarPickerMonthLabel(index + 1),
                      onSelected: _selectMonth,
                    ),
                  ),
                  Expanded(
                    flex: PetArchiveCalendarStyle.calendarPickerDayFlex,
                    child: _DateWheel(
                      key: ValueKey<String>(
                        'care-date-picker-day-$_year-$_month',
                      ),
                      controller: _dayController,
                      itemCount: _dayCount,
                      selectedIndex: _day - 1,
                      labelFor: (index) =>
                          messages.calendarPickerDayLabel(index + 1),
                      onSelected: (index) => setState(() => _day = index + 1),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(
            height: PetArchiveCalendarStyle.dividerThickness,
            thickness: PetArchiveCalendarStyle.dividerThickness,
            color: PetColors.surfaceBorder,
          ),
          SizedBox(
            height: PetArchiveCalendarStyle.calendarPickerActionHeight,
            child: Row(
              children: [
                Expanded(
                  child: _DatePickerAction(
                    key: const ValueKey<String>('care-date-picker-cancel'),
                    label: messages.cancel,
                    color: PetColors.textSecondary,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ),
                Container(
                  width: PetArchiveCalendarStyle.dividerThickness,
                  height: PetArchiveCalendarStyle.calendarPickerActionHeight,
                  color: PetColors.surfaceBorder,
                ),
                Expanded(
                  child: _DatePickerAction(
                    key: const ValueKey<String>('care-date-picker-confirm'),
                    label: messages.calendarPickerConfirm,
                    color: PetColors.coralDeep,
                    onTap: () => Navigator.of(context).pop(_selectedDate),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DateWheel extends StatelessWidget {
  const _DateWheel({
    required this.controller,
    required this.itemCount,
    required this.selectedIndex,
    required this.labelFor,
    required this.onSelected,
    super.key,
  });

  final FixedExtentScrollController controller;
  final int itemCount;
  final int selectedIndex;
  final String Function(int index) labelFor;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return PetListWheel(
      controller: controller,
      itemCount: itemCount,
      selectedIndex: selectedIndex,
      showHighlight: false,
      itemExtent: PetArchiveCalendarStyle.calendarPickerWheelItemExtent,
      diameterRatio: PetArchiveCalendarStyle.calendarPickerWheelDiameterRatio,
      perspective: PetArchiveCalendarStyle.calendarPickerWheelPerspective,
      onSelectedItemChanged: onSelected,
      itemBuilder: (context, index, selected) => Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            labelFor(index),
            maxLines: 1,
            softWrap: false,
            style: PetTypography.bodyLarge.copyWith(
              color: selected ? PetColors.text : PetColors.textTertiary,
              fontSize: selected
                  ? PetTextSize.numberSmall
                  : PetTextSize.bodyLarge,
              fontWeight: selected ? PetTextWeight.heavy : PetTextWeight.medium,
              height: PetTextHeight.single,
            ),
          ),
        ),
      ),
    );
  }
}

class _DatePickerAction extends StatelessWidget {
  const _DatePickerAction({
    required this.label,
    required this.color,
    required this.onTap,
    super.key,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.xs2,
        child: Center(
          child: Text(
            label,
            style: PetTypography.section.copyWith(
              color: color,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ),
      ),
    );
  }
}
