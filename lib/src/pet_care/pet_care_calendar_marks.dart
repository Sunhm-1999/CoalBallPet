import 'pet_care_models.dart';

/// 护理记录落到的**本地日历日**键（`年 * 10000 + 月 * 100 + 日`）。
///
/// 与宠物档案日历（`pet_archive_reminder_sheet.dart`）同一套日键口径，
/// 用整数比较避免 `DateTime` 的时区/时分秒差异把同一天算成两天。
int petCareDayKey(DateTime date) =>
    date.year * 10000 + date.month * 100 + date.day;

/// 把护理记录按**本地日历日**分组：每天记过哪几项护理（同一天多项并列）。
///
/// - 时间是 UTC 存、本地日历日算（与「上次护理」同一口径）；
/// - 同一天同一个护理项记了多次只算一项；
/// - 每天的项目按 [PetCareKind.values] 顺序排列，日历圆点顺序稳定不跳动。
///
/// 手动记录日历只按这份分组给日期格挂圆点；原先由此派生的「当月项目集合」
/// （喂日历图例）已随图例一起按用户口径 2026-10-12（附截图红框）删除。
Map<int, List<PetCareKind>> petCareKindsByDay(Iterable<PetCareRecord> records) {
  final grouped = <int, Set<PetCareKind>>{};
  for (final record in records) {
    final local = record.occurredAtUtc.toLocal();
    grouped
        .putIfAbsent(petCareDayKey(local), () => <PetCareKind>{})
        .add(record.kind);
  }
  return Map<int, List<PetCareKind>>.unmodifiable(<int, List<PetCareKind>>{
    for (final entry in grouped.entries)
      entry.key: List<PetCareKind>.unmodifiable(
        PetCareKind.values.where(entry.value.contains),
      ),
  });
}
