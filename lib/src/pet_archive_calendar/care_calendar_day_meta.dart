import 'package:lunar/lunar.dart' as lunar;

/// 煤球小日子日期格第二行展示的农历信息。
///
/// 节气、节日优先于普通农历日；[emphasized] 为 true 时用节日强调色展示。
/// [isRestDay] 为 true 表示法定节假日休息日（含与节假日连休的周末，不含普通
/// 周末），用于在日期数字右上角展示「休」。
final class CareCalendarDayMeta {
  const CareCalendarDayMeta({
    required this.label,
    required this.emphasized,
    required this.isRestDay,
  });

  final String label;
  final bool emphasized;
  final bool isRestDay;
}

CareCalendarDayMeta careCalendarDayMeta(DateTime date) {
  final solar = lunar.Solar.fromYmd(date.year, date.month, date.day);
  final lunarDay = solar.getLunar();
  final holiday = lunar.HolidayUtil.getHolidayByYmd(
    date.year,
    date.month,
    date.day,
  );
  final isRestDay = holiday != null && !holiday.isWork();
  final solarTerm = lunarDay.getJieQi();
  if (solarTerm.isNotEmpty) {
    return CareCalendarDayMeta(
      label: solarTerm,
      emphasized: true,
      isRestDay: isRestDay,
    );
  }
  final solarFestivals = solar.getFestivals();
  if (solarFestivals.isNotEmpty) {
    return CareCalendarDayMeta(
      label: _festivalLabel(solarFestivals.first),
      emphasized: true,
      isRestDay: isRestDay,
    );
  }
  final lunarFestivals = lunarDay.getFestivals();
  if (lunarFestivals.isNotEmpty) {
    return CareCalendarDayMeta(
      label: lunarFestivals.first,
      emphasized: true,
      isRestDay: isRestDay,
    );
  }
  return CareCalendarDayMeta(
    label: lunarDay.getDayInChinese(),
    emphasized: false,
    isRestDay: isRestDay,
  );
}

String _festivalLabel(String name) => name == '元旦节' ? '元旦' : name;
