import 'package:flutter/material.dart';

import '../../theme/pet_archive_calendar_tokens.dart';

/// 法定节假日休息日角标：淡绿色圆底 + 「休」，贴在日期数字右上角。
class CareRestDayBadge extends StatelessWidget {
  const CareRestDayBadge({required this.mark, super.key});

  final String mark;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: PetArchiveCalendarStyle.calendarRestBadgeSize,
        height: PetArchiveCalendarStyle.calendarRestBadgeSize,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: PetArchiveCalendarStyle.calendarRestDaySoft,
          shape: BoxShape.circle,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            mark,
            maxLines: 1,
            style: PetArchiveCalendarStyle.calendarRestBadgeStyle,
          ),
        ),
      ),
    );
  }
}
