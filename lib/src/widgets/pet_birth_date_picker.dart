import 'package:flutter/material.dart';

import '../theme/pet_profile_completion_tokens.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'pet_birth_month_picker.dart';

/// 「继续完善」生日步骤的页内三列滚轮（年 / 月 / 日）。
///
/// 版式对齐参考图：左对齐的「选择生日」标题 + 一条横跨三列的圆角选中高亮，
/// 选中行深墨加粗、相邻行浅灰。年列按时间正序排列，可选范围到 [today] 为止；
/// 月和日的可选数量随年份 / 月份自动收窄，避免选出未来日期或不存在的日期。
class PetBirthDatePicker extends StatefulWidget {
  const PetBirthDatePicker({
    required this.title,
    required this.initialDate,
    required this.today,
    required this.minimumYear,
    required this.yearLabel,
    required this.monthLabel,
    required this.dayLabel,
    required this.onChanged,
    this.enabled = true,
    super.key,
  });

  final String title;

  /// 初始选中日期；只读取年月日字段。
  final DateTime initialDate;

  /// 今天（只读取年月日字段），作为可选范围上限。
  final DateTime today;

  final int minimumYear;
  final String Function(int year) yearLabel;
  final String Function(int month) monthLabel;
  final String Function(int day) dayLabel;
  final ValueChanged<DateTime> onChanged;
  final bool enabled;

  @override
  State<PetBirthDatePicker> createState() => _PetBirthDatePickerState();
}

class _PetBirthDatePickerState extends State<PetBirthDatePicker> {
  late final int _firstYear;
  late int _year;
  late int _month;
  late int _day;
  late final FixedExtentScrollController _yearController;
  late final FixedExtentScrollController _monthController;
  late final FixedExtentScrollController _dayController;

  int get _lastYear => widget.today.year;

  int get _yearCount => _lastYear - _firstYear + 1;

  int _monthCountFor(int year) =>
      year == widget.today.year ? widget.today.month : 12;

  int _dayCountFor(int year, int month) {
    final daysInMonth = DateTime(year, month + 1, 0).day;
    if (year == widget.today.year && month == widget.today.month) {
      return widget.today.day < daysInMonth ? widget.today.day : daysInMonth;
    }
    return daysInMonth;
  }

  @override
  void initState() {
    super.initState();
    _firstYear = widget.minimumYear;
    final year = widget.initialDate.year.clamp(_firstYear, _lastYear);
    final monthCount = _monthCountFor(year);
    final month = widget.initialDate.month.clamp(1, monthCount);
    final dayCount = _dayCountFor(year, month);
    final day = widget.initialDate.day.clamp(1, dayCount);
    _year = year;
    _month = month;
    _day = day;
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

  void _notifyChanged() {
    widget.onChanged(DateTime(_year, _month, _day));
  }

  void _jumpAfterFrame({required bool month, required bool day}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (month && _monthController.hasClients) {
        _monthController.jumpToItem(_month - 1);
      }
      if (day && _dayController.hasClients) {
        _dayController.jumpToItem(_day - 1);
      }
    });
  }

  void _selectYear(int index) {
    final year = _firstYear + index;
    if (year == _year) return;
    final monthCount = _monthCountFor(year);
    final month = _month > monthCount ? monthCount : _month;
    final dayCount = _dayCountFor(year, month);
    final day = _day > dayCount ? dayCount : _day;
    final monthChanged = month != _month;
    final dayChanged = day != _day;
    setState(() {
      _year = year;
      _month = month;
      _day = day;
    });
    _jumpAfterFrame(month: monthChanged, day: dayChanged);
    _notifyChanged();
  }

  void _selectMonth(int index) {
    final month = index + 1;
    if (month == _month) return;
    final dayCount = _dayCountFor(_year, month);
    final day = _day > dayCount ? dayCount : _day;
    final dayChanged = day != _day;
    setState(() {
      _month = month;
      _day = day;
    });
    _jumpAfterFrame(month: false, day: dayChanged);
    _notifyChanged();
  }

  void _selectDay(int index) {
    final day = index + 1;
    if (day == _day) return;
    setState(() => _day = day);
    _notifyChanged();
  }

  Widget _wheel({
    required Key key,
    required FixedExtentScrollController controller,
    required int itemCount,
    required int selectedIndex,
    required String Function(int index) label,
    required ValueChanged<int> onSelected,
  }) {
    return PetListWheel(
      key: key,
      controller: controller,
      itemCount: itemCount,
      selectedIndex: selectedIndex,
      showHighlight: false,
      itemExtent: PetBirthDatePickerVisuals.itemExtent,
      diameterRatio: PetBirthDatePickerVisuals.diameterRatio,
      perspective: PetBirthDatePickerVisuals.perspective,
      onSelectedItemChanged: onSelected,
      itemBuilder: (context, index, isSelected) {
        return Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label(index),
              maxLines: 1,
              softWrap: false,
              textScaler: TextScaler.noScaling,
              style: isSelected
                  ? PetTypography.numberSmall.copyWith(
                      color: PetBirthDatePickerVisuals.selectedInk,
                    )
                  : PetTypography.bodyLarge.copyWith(
                      color: PetBirthDatePickerVisuals.inactiveInk,
                      fontWeight: PetTextWeight.medium,
                    ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final yearWheel = _wheel(
      key: const ValueKey('pet-birth-date-year'),
      controller: _yearController,
      itemCount: _yearCount,
      selectedIndex: _year - _firstYear,
      label: (index) => widget.yearLabel(_firstYear + index),
      onSelected: _selectYear,
    );
    final monthWheel = _wheel(
      key: const ValueKey('pet-birth-date-month'),
      controller: _monthController,
      itemCount: _monthCountFor(_year),
      selectedIndex: _month - 1,
      label: (index) => widget.monthLabel(index + 1),
      onSelected: _selectMonth,
    );
    final dayWheel = _wheel(
      key: ValueKey('pet-birth-date-day-$_year-$_month'),
      controller: _dayController,
      itemCount: _dayCountFor(_year, _month),
      selectedIndex: _day - 1,
      label: (index) => widget.dayLabel(index + 1),
      onSelected: _selectDay,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          widget.title,
          key: const ValueKey('pet-birth-date-title'),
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
                  Row(
                    children: <Widget>[
                      Expanded(
                        flex: PetBirthDatePickerVisuals.yearColumnFlex,
                        child: yearWheel,
                      ),
                      Expanded(
                        flex: PetBirthDatePickerVisuals.monthColumnFlex,
                        child: monthWheel,
                      ),
                      Expanded(
                        flex: PetBirthDatePickerVisuals.dayColumnFlex,
                        child: dayWheel,
                      ),
                    ],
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
