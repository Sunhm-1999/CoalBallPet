import 'package:lunar/lunar.dart' as lunar;

/// 煤球小日子日期格第二行展示的农历信息。
///
/// 节气、节日优先于普通农历日；[emphasized] 为 true 时用正文墨色突出展示。
final class CareCalendarDayMeta {
  const CareCalendarDayMeta({required this.label, required this.emphasized});

  final String label;
  final bool emphasized;
}

CareCalendarDayMeta careCalendarDayMeta(DateTime date) {
  final solar = lunar.Solar.fromYmd(date.year, date.month, date.day);
  final lunarDay = solar.getLunar();
  final solarTerm = lunarDay.getJieQi();
  if (solarTerm.isNotEmpty) {
    return CareCalendarDayMeta(label: solarTerm, emphasized: true);
  }
  final solarFestivals = solar.getFestivals();
  if (solarFestivals.isNotEmpty) {
    return CareCalendarDayMeta(
      label: _festivalLabel(solarFestivals.first),
      emphasized: true,
    );
  }
  final lunarFestivals = lunarDay.getFestivals();
  if (lunarFestivals.isNotEmpty) {
    return CareCalendarDayMeta(label: lunarFestivals.first, emphasized: true);
  }
  return CareCalendarDayMeta(
    label: lunarDay.getDayInChinese(),
    emphasized: false,
  );
}

String _festivalLabel(String name) => name == '元旦节' ? '元旦' : name;
