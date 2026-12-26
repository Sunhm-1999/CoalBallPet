import 'package:flutter/material.dart';

import '../widgets/pet_calendar_sheet.dart';
import 'activity_messages.dart';

/// 运动轨迹页面日期选择弹窗中的单日数据模型。
///
/// 日期格视觉由统一组件 [PetCalendarSheet] / [PetCalendarDayCell] 提供；
/// 本模型只负责状态判断：普通 #65564F、选中 #EA7256 底 + 白字 +
/// 1px #D46445 描边、今天未选中**只有红字 #EA7256**（2026-11-23 起不再铺底色 / 描边）、
/// 已锁定历史日期 #8D7D75 文字 + 右上角小锁、不可用日期 #D4CAC5 且不可点击。
/// （两枚珊瑚值随 2026-10 全 App 品牌色锚点变换一起平移，见 `docs/ui调整日志.md`。）
@immutable
class RouteCalendarCell {
  const RouteCalendarCell({
    required this.date,
    required this.day,
    required this.isCurrentMonth,
    required this.isSelected,
    required this.isToday,
    required this.isLocked,
    required this.isDisabled,
    this.hasTrack = false,
  });

  /// 单元格日期；日期网格前导空白格为 `null`。
  final DateTime? date;

  /// 日号；前导空白格为 `null`。
  final int? day;
  final bool isCurrentMonth;
  final bool isSelected;
  final bool isToday;
  final bool isLocked;
  final bool isDisabled;

  /// 该日期是否有 GPS 轨迹/运动数据（日历日期格打点）。
  final bool hasTrack;
}

/// 运动轨迹日期日历的不可变状态控制器。
///
/// 持有可见月份、选中日期与锁定规则，负责生成月份网格单元格。
/// 切换月份返回新的控制器实例，便于与 `StatefulBuilder` 配合使用。
@immutable
class RouteCalendarController {
  const RouteCalendarController({
    required this.visibleMonth,
    required this.selectedDate,
    this.today,
    this.isLocked,
    this.trackDaysUtc = const <DateTime>{},
  });

  final DateTime visibleMonth;

  /// 当前选中（生效）日期：弹层打开即作为选中日填充描边，
  /// 与快乐时光日历首次打开默认选中“今天”一致。
  final DateTime selectedDate;

  /// 今天（用于「今天」态与未来日期禁用）；传 `null` 时不做今天/禁用判断。
  final DateTime? today;

  /// 锁定规则：返回 `true` 表示该历史日期需开通后才能查看。
  final bool Function(DateTime date)? isLocked;

  /// 有 GPS 轨迹/运动数据的 UTC 自然日（日历打点）。
  final Set<DateTime> trackDaysUtc;

  RouteCalendarController previousMonth() =>
      _withMonth(DateTime(visibleMonth.year, visibleMonth.month - 1));

  RouteCalendarController nextMonth() =>
      _withMonth(DateTime(visibleMonth.year, visibleMonth.month + 1));

  List<RouteCalendarCell> buildCells() {
    return buildRouteCalendarCells(
      visibleMonth: visibleMonth,
      selectedDate: selectedDate,
      today: today,
      isLocked: isLocked,
      trackDaysUtc: trackDaysUtc,
    );
  }

  RouteCalendarController _withMonth(DateTime month) {
    return RouteCalendarController(
      visibleMonth: month,
      selectedDate: selectedDate,
      today: today,
      isLocked: isLocked,
      trackDaysUtc: trackDaysUtc,
    );
  }
}

/// 生成某个可见月从周日开始的日期网格：前导空白格 + 当月自然日。
List<RouteCalendarCell> buildRouteCalendarCells({
  required DateTime visibleMonth,
  required DateTime selectedDate,
  DateTime? today,
  bool Function(DateTime date)? isLocked,
  Set<DateTime> trackDaysUtc = const <DateTime>{},
}) {
  final month = DateTime(visibleMonth.year, visibleMonth.month);
  final firstWeekday = DateTime(month.year, month.month, 1).weekday % 7;
  final dayCount = DateTime(month.year, month.month + 1, 0).day;
  final todayDate = today == null
      ? null
      : DateTime(today.year, today.month, today.day);

  final cells = <RouteCalendarCell>[
    for (var i = 0; i < firstWeekday; i++)
      const RouteCalendarCell(
        date: null,
        day: null,
        isCurrentMonth: false,
        isSelected: false,
        isToday: false,
        isLocked: false,
        isDisabled: true,
      ),
  ];

  for (var day = 1; day <= dayCount; day++) {
    final date = DateTime(month.year, month.month, day);
    final isSelected = _isSameDay(date, selectedDate);
    final isToday = todayDate != null && _isSameDay(date, todayDate);
    final isDisabled = todayDate != null && date.isAfter(todayDate);
    cells.add(
      RouteCalendarCell(
        date: date,
        day: day,
        isCurrentMonth: true,
        isSelected: isSelected,
        isToday: isToday,
        isLocked: !isDisabled && isLocked?.call(date) == true,
        isDisabled: isDisabled,
        hasTrack: trackDaysUtc.contains(
          DateTime.utc(date.year, date.month, date.day),
        ),
      ),
    );
  }
  return cells;
}

/// 运动轨迹页面日期选择底部弹窗。
///
/// 复用全项目统一日历弹层 [PetCalendarSheet]（快乐时光/宠物日记同款）：
/// 只渲染面板本体（`overlay: false`），遮罩（第一帧就到位）与点击外部关闭
/// 由调用方 `showInstantScrimBottomSheet` 提供。日期格状态（选中/今天/锁定/禁用）
/// 由 [cells] 驱动，锁定日期仍可点击，由调用方弹出「历史轨迹开通提示」。
class RouteCalendarSheet extends StatelessWidget {
  const RouteCalendarSheet({
    required this.visibleMonth,
    required this.selectedDate,
    required this.cells,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onSelectDate,
    this.messages = const ActivityMessageCatalog.chinese(),
    super.key,
  });

  final DateTime visibleMonth;
  final DateTime selectedDate;
  final List<RouteCalendarCell> cells;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<RouteCalendarCell> onSelectDate;

  /// 文案目录；默认中文，调用方按 App 语言传入（国际化补齐 2026-10-08）。
  final ActivityMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final cellsByDay = <int, RouteCalendarCell>{
      for (final cell in cells)
        if (cell.day != null) cell.day!: cell,
    };
    return PetCalendarSheet(
      keyPrefix: 'route',
      overlay: false,
      year: visibleMonth.year,
      month: visibleMonth.month,
      title: messages.selectDate,
      monthTitle: messages.monthTitle(visibleMonth.year, visibleMonth.month),
      weekdays: messages.weekdays,
      canGoPrevious: true,
      canGoNext: true,
      onClose: () => Navigator.of(context).pop(),
      onPreviousMonth: onPreviousMonth,
      onNextMonth: onNextMonth,
      dayCellBuilder: (context, date) {
        final cell = cellsByDay[date.day];
        if (cell == null) {
          return const SizedBox.shrink();
        }
        return PetCalendarDayCell(
          date: date,
          selected: cell.isSelected,
          today: cell.isToday,
          locked: cell.isLocked,
          disabled: cell.isDisabled,
          hasPosts: cell.hasTrack,
          label: cell.isLocked
              ? messages.dayLockedLabel(date.day)
              : messages.dayTrackLabel(date.day),
          onTap: cell.isDisabled ? null : () => onSelectDate(cell),
        );
      },
    );
  }
}

bool _isSameDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}
