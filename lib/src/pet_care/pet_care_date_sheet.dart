import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/infrastructure_providers.dart';
import '../app/providers/pet_care_providers.dart';
import '../widgets/pet_calendar_sheet.dart';
import '../widgets/pet_care_calendar_dots.dart';
import 'pet_care_calendar_marks.dart';
import 'pet_care_messages.dart';
import 'pet_care_models.dart';

/// 护理记录**唯一的日期日历弹层**：只负责选日期，不写记录。
///
/// 两处共用：
/// - 护理笔记的「记录」二级页（`CareRecordPage`）——先选记录日期、再按底部「记录」；
/// - 护理详情 / 日常护理卡的手动记录弹层——选完日期由调用方自己写入。
///
/// 口径与 2026-10-12 那版日历一致：默认停在 [initialDate]（不传时停在上一笔记录
/// 那天，没有记录就停今天），点日期只改选中态，按底部确认按钮才回传；日期格按这只
/// 宠物**六类护理的全部记录**挂圆点（同一天做过两项就并列两枚，颜色区分项目）。
/// [confirmLabel] 由调用方给：记录页是「确认记录」，首屏日期条只切查看日期，用「确定」。
///
/// 返回 null 表示用户取消。允许选的范围是「15 年前 ~ 今天」。
Future<DateTime?> pickPetCareRecordDate({
  required BuildContext context,
  required WidgetRef ref,
  required String petId,
  required PetCareMessageCatalog messages,
  required String title,
  PetCareKind? kind,
  DateTime? initialDate,
  String? confirmLabel,
}) async {
  final now = ref.read(appClockProvider)();
  final firstDate = DateTime(now.year - 15);
  final today = DateUtils.dateOnly(now);
  final lastRecord = kind == null
      ? null
      : ref.read(petCareRecordsProvider).recordFor(petId, kind);
  final requestedDate = DateUtils.dateOnly(
    initialDate ?? lastRecord?.occurredAtUtc.toLocal() ?? now,
  );
  // 弹层打开期间不会再写入（写入只发生在确认之后），因此这里取一次快照。
  final kindsByDay = petCareKindsByDay(
    ref.read(petCareRecordsProvider).allHistoryFor(petId),
  );
  var selectedDate = requestedDate.isBefore(firstDate)
      ? firstDate
      : requestedDate.isAfter(today)
      ? today
      : requestedDate;
  var month = DateTime(selectedDate.year, selectedDate.month);
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setSheetState) => PetCalendarSheet(
        keyPrefix: 'pet-care',
        overlay: false,
        year: month.year,
        month: month.month,
        title: title,
        monthTitle: messages.calendarMonthTitle(month.year, month.month),
        weekdays: messages.weekdays,
        canGoPrevious: month.isAfter(firstDate),
        canGoNext: month.isBefore(DateTime(now.year, now.month)),
        confirmLabel: confirmLabel ?? messages.recordDateConfirm,
        onConfirm: () => Navigator.of(sheetContext).pop(selectedDate),
        onClose: () => Navigator.of(sheetContext).pop(),
        onPreviousMonth: () =>
            setSheetState(() => month = DateTime(month.year, month.month - 1)),
        onNextMonth: () =>
            setSheetState(() => month = DateTime(month.year, month.month + 1)),
        dayCellBuilder: (context, date) {
          final disabled = date.isBefore(firstDate) || date.isAfter(today);
          final recordedKinds =
              kindsByDay[petCareDayKey(date)] ?? const <PetCareKind>[];
          return PetCalendarDayCell(
            date: date,
            selected: isSameCalendarDay(date, selectedDate),
            today: isSameCalendarDay(date, today),
            disabled: disabled,
            // 记过护理的日子在日期格底部挂圆点（全 App 统一的记录标记），
            // 一天记过几项就并排几枚，颜色按项目区分（见 petCareDotColor）。
            dotColors: <Color>[
              for (final recordedKind in recordedKinds)
                petCareDotColor(recordedKind),
            ],
            label: messages.careCalendarDayLabel(date, recordedKinds),
            onTap: disabled
                ? null
                : () => setSheetState(() => selectedDate = date),
          );
        },
      ),
    ),
  );
}
