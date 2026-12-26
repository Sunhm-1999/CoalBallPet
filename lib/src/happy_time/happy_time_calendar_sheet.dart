import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import '../widgets/pet_calendar_sheet.dart';
import 'happy_time_messages.dart';
import 'happy_time_models.dart';

/// 快乐时光底部日期选择器。
///
/// 复用统一日历弹层 [PetCalendarSheet]，保持同一套视觉：
/// 底部面板、「选择日期」标题、月份切换、星期栏、40px 高日期格；
/// 今天显示描边，选中日期填充主色并带深红描边，未来日期禁用。
class HappyTimeCalendarSheet extends StatelessWidget {
  const HappyTimeCalendarSheet({
    required this.year,
    required this.month,
    required this.highlightDate,
    required this.today,
    required this.messages,
    required this.canGoPrevious,
    required this.canGoNext,
    required this.onClose,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onSelectDate,
    super.key,
  });

  final int year;
  final int month;

  /// 日历中需要高亮选中的日期：有过滤日期时为该日期，否则默认今天，
  /// 保证首次打开日历当天也有选中填充（与消息页等弹层一致）。
  final DateTime highlightDate;
  final DateTime today;
  final HappyTimeMessageCatalog messages;
  final bool canGoPrevious;
  final bool canGoNext;
  final VoidCallback onClose;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<DateTime> onSelectDate;

  @override
  Widget build(BuildContext context) {
    return PetCalendarSheet(
      keyPrefix: 'happy-time',
      // 新快乐时光页用 showModalBottomSheet 承载，遮罩交给路由本身；
      // 面板不能再叠一层全屏遮罩。
      overlay: false,
      year: year,
      month: month,
      title: messages.calendarTitle,
      // 2026-11-12 用户口径（逐字）：「快乐时光的选择日期弹窗的标题应该是黑色的」。
      titleColor: PetColors.text,
      monthTitle: messages.calendarMonthTitle(year, month),
      weekdays: messages.weekdays,
      canGoPrevious: canGoPrevious,
      canGoNext: canGoNext,
      onClose: onClose,
      closeSemanticLabel: messages.calendarCloseLabel,
      onPreviousMonth: onPreviousMonth,
      onNextMonth: onNextMonth,
      dayCellBuilder: (context, date) {
        final isFuture = date.isAfter(today);
        return PetCalendarDayCell(
          date: date,
          selected: happyTimeSameDay(highlightDate, date),
          today: happyTimeSameDay(today, date),
          disabled: isFuture,
          textScaler: PetType.fixedTextScaler,
          label: messages.dateCellLabel(date.month, date.day),
          onTap: isFuture ? null : () => onSelectDate(date),
        );
      },
    );
  }
}
