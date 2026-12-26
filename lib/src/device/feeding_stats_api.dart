// 喂养统计接口（DTO 层）。
//
// 只做 HTTP path 与 JSON -> DTO 解析，不含业务语义。契约：
// `GET /furball_home/devices/items/{license}/feeding_records/stats?range=7d|30d`，
// 见 `codex/api/service_gateway_api.md` 8.25.4 与
// `codex_log/喂食记录统计接口需求提示词.md`。
//
// 口径要点：
// * 窗口含今天，日界与 `/feeding_records/summary` 同一套**服务端业务时区**；
//   `days[].date` 直接是业务时区自然日 `YYYY-MM-DD`，客户端不按本地 / UTC 二次
//   切分，解析成本地零点后只用于「今天 / 昨天 / 周几 / 月日」这些标签；
// * `days` 一定正好是窗口天数（没有数据的那天补 0）；`slots` 固定 4 段、固定顺序；
// * 次数类字段是 JSON number、`grams` 是 number；个别网关会把整数编成字符串或
//   `3.0`，这里统一放宽，不因编码差异把整页打进失败态；
// * `remainingGrams` / `averageRemainingGrams` 缺省 = 设备没有上报，`0` 是有效值
//   （上报了 0 g），不能当成缺数据；
// * 聚合字段由服务端算好后下发，客户端不再按 `days` 二次累加。

import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';
import 'feeding_record_api.dart';
import 'feeding_stats.dart';

/// 一天（业务时区自然日）的统计。
final class FeedingStatsDayDto {
  const FeedingStatsDayDto({
    required this.date,
    required this.grams,
    required this.feeds,
    required this.planned,
    required this.executed,
    required this.skipped,
    required this.manual,
    required this.remainingGrams,
  });

  final String date;
  final double grams;
  final int feeds;
  final int planned;
  final int executed;
  final int skipped;
  final int manual;
  final double? remainingGrams;

  FeedingStatsDay toDomain() => FeedingStatsDay(
    date: _parseBusinessDate(date),
    grams: grams,
    feeds: feeds,
    planned: planned,
    executed: executed,
    skipped: skipped,
    manual: manual,
    remainingGrams: remainingGrams,
  );
}

/// 一个时间段的喂食量（`slots[]`）。
final class FeedingStatsSlotDto {
  const FeedingStatsSlotDto({
    required this.slot,
    required this.feeds,
    required this.grams,
  });

  /// 服务端枚举名（`MORNING` / `NOON` / `EVENING` / `NIGHT`）。
  final String slot;
  final int feeds;
  final double grams;
}

/// 一次统计查询的完整响应。
final class FeedingStatsReportDto {
  const FeedingStatsReportDto({
    required this.range,
    required this.days,
    required this.totalGrams,
    required this.totalFeeds,
    required this.planFeeds,
    required this.manualFeeds,
    required this.skippedFeeds,
    required this.plannedFeeds,
    required this.executedPlannedFeeds,
    required this.averageRemainingGrams,
    required this.leftoverDays,
    required this.slots,
  });

  /// 请求时的窗口档位（响应里的 `range` 只做回显，业务上以请求为准）。
  final FeedingStatsRange range;
  final List<FeedingStatsDayDto> days;
  final double totalGrams;
  final int totalFeeds;
  final int planFeeds;
  final int manualFeeds;
  final int skippedFeeds;
  final int plannedFeeds;

  /// 契约里与 [planFeeds] 同值、为历史命名保留；缺省时按 [planFeeds] 兜底。
  final int? executedPlannedFeeds;

  final double? averageRemainingGrams;
  final int leftoverDays;
  final List<FeedingStatsSlotDto> slots;

  FeedingStatsReport toDomain() {
    // 时段分布按固定四段归一：服务端漏下发某段时补 0，页面不用再判断缺段。
    final buckets = <FeedingStatsTimeSlot, FeedingStatsSlotBucket>{};
    for (final slot in slots) {
      final kind = feedingStatsSlotFromApi(slot.slot);
      if (kind == null) continue;
      buckets[kind] = FeedingStatsSlotBucket(
        slot: kind,
        feeds: slot.feeds,
        grams: slot.grams,
      );
    }
    return FeedingStatsReport(
      range: range,
      days: days.map((day) => day.toDomain()).toList(growable: false),
      totalGrams: totalGrams,
      totalFeeds: totalFeeds,
      planFeeds: planFeeds,
      manualFeeds: manualFeeds,
      skippedFeeds: skippedFeeds,
      plannedFeeds: plannedFeeds,
      executedPlannedFeeds: executedPlannedFeeds ?? planFeeds,
      averageRemainingGrams: averageRemainingGrams,
      leftoverDays: leftoverDays,
      slots: <FeedingStatsSlotBucket>[
        for (final kind in FeedingStatsTimeSlot.values)
          buckets[kind] ??
              FeedingStatsSlotBucket(slot: kind, feeds: 0, grams: 0),
      ],
    );
  }
}

/// 服务端时段枚举名 -> 领域枚举；未识别返回 null（该段按 0 计）。
FeedingStatsTimeSlot? feedingStatsSlotFromApi(String raw) {
  final value = raw.toUpperCase();
  if (value.contains('MORNING')) return FeedingStatsTimeSlot.morning;
  if (value.contains('NOON')) return FeedingStatsTimeSlot.noon;
  if (value.contains('EVENING')) return FeedingStatsTimeSlot.evening;
  if (value.contains('NIGHT')) return FeedingStatsTimeSlot.night;
  return null;
}

final class FeedingStatsApi {
  const FeedingStatsApi(this._client);

  final AuthenticatedApiClient _client;

  /// `GET /furball_home/devices/items/{license}/feeding_records/stats`
  ///
  /// 只读、无副作用；[range] 只接受 7d / 30d（其他值服务端 400）。
  Future<FeedingStatsReportDto> getReport({
    required String license,
    required FeedingStatsRange range,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      _statsPath(license),
      query: <String, String>{'range': range.apiValue},
      cancellation: cancellation,
    );
    final reader = _reader(response);
    return FeedingStatsReportDto(
      range: range,
      days: reader.objectList('days').map(_parseDay).toList(growable: false),
      totalGrams: reader.requiredDouble('totalGrams'),
      totalFeeds: _requiredInt(response, 'totalFeeds'),
      planFeeds: _requiredInt(response, 'planFeeds'),
      manualFeeds: _requiredInt(response, 'manualFeeds'),
      skippedFeeds: _requiredInt(response, 'skippedFeeds'),
      plannedFeeds: _requiredInt(response, 'plannedFeeds'),
      // 与 planFeeds 同值的冗余字段：老服务端漏下发时按 planFeeds 兜底。
      executedPlannedFeeds: _intOrNull(response['executedPlannedFeeds']),
      averageRemainingGrams: reader.optionalDouble('averageRemainingGrams'),
      leftoverDays: _requiredInt(response, 'leftoverDays'),
      slots: reader.objectList('slots').map(_parseSlot).toList(growable: false),
    );
  }

  String _statsPath(String license) {
    final trimmed = license.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(license, 'license', 'Must not be empty.');
    }
    return '${FeedingRecordApi.deviceItemsPathPrefix}/'
        '${Uri.encodeComponent(trimmed)}/feeding_records/stats';
  }

  FeedingStatsDayDto _parseDay(Map<String, Object?> source) {
    final reader = _reader(source);
    return FeedingStatsDayDto(
      date: reader.requiredString('date'),
      grams: reader.requiredDouble('grams'),
      feeds: _requiredInt(source, 'feeds'),
      planned: _requiredInt(source, 'planned'),
      executed: _requiredInt(source, 'executed'),
      skipped: _requiredInt(source, 'skipped'),
      manual: _requiredInt(source, 'manual'),
      // 当天没有余粮上报时整个字段缺省；上报 0 g 会返回 0，二者语义不同。
      remainingGrams: reader.optionalDouble('remainingGrams'),
    );
  }

  FeedingStatsSlotDto _parseSlot(Map<String, Object?> source) {
    final reader = _reader(source);
    return FeedingStatsSlotDto(
      slot: reader.requiredString('slot'),
      feeds: _requiredInt(source, 'feeds'),
      grams: reader.requiredDouble('grams'),
    );
  }

  /// 设备域接口允许网关把 int64 / int32 序列化成 number 或十进制字符串，
  /// 这里统一放宽（含 `3.0` 这种浮点形态）。
  JsonReader _reader(Map<String, Object?> source) =>
      JsonReader(source, lenientNumbers: true, missingObjectListIsEmpty: false);
}

/// 必返计数字段：缺失 / 非整数一律按契约错误处理（触发失败态，不伪造 0）。
int _requiredInt(Map<String, Object?> source, String key) {
  final value = _intOrNull(source[key]);
  if (value == null) throw FormatException('$key must be an integer.');
  return value;
}

int? _intOrNull(Object? raw) {
  if (raw is int) return raw;
  if (raw is num) {
    final value = raw.toDouble();
    if (!value.isFinite || value != value.roundToDouble()) return null;
    return value.toInt();
  }
  if (raw is String) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final intValue = int.tryParse(trimmed);
    if (intValue != null) return intValue;
    final doubleValue = double.tryParse(trimmed);
    if (doubleValue == null || !doubleValue.isFinite) return null;
    return doubleValue == doubleValue.roundToDouble()
        ? doubleValue.toInt()
        : null;
  }
  return null;
}

/// `YYYY-MM-DD`（服务端业务时区自然日）-> 本地零点。
///
/// 只取年月日、不做时区换算：标签要的是「日历上的那一天」，换成年月日零点后
/// 周几 / 月日都稳定。非法日期（含 `2026-02-30` 这种会被 `DateTime` 归一化的
/// 值）按契约错误处理。
DateTime _parseBusinessDate(String raw) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(raw.trim());
  if (match == null) {
    throw const FormatException('date must be a YYYY-MM-DD business date.');
  }
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final parsed = DateTime(year, month, day);
  if (parsed.year != year || parsed.month != month || parsed.day != day) {
    throw const FormatException('date is not a real calendar date.');
  }
  return parsed;
}
