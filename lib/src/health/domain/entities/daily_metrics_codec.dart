/// 逐日记录的 JSON 编解码。
///
/// 单独成文件，让 `daily_metrics.dart` 只放字段与取值；编解码只在这一处，
/// 换存储格式时不用碰实体。
library;

import 'daily_metrics.dart';

/// 记录 → JSON（缺失字段写 null，读回时与「0」区分开）。
Map<String, dynamic> dailyMetricsToJson(DailyMetrics record) =>
    <String, dynamic>{
      'date': record.date.toIso8601String().substring(0, 10),
      'steps': record.steps,
      'distanceKm': record.distanceKm,
      'activeMinutes': record.activeMinutes,
      'activityCalories': record.activityCalories,
      'foodGrams': record.foodGrams,
      'waterMl': record.waterMl,
      'meals': record.meals,
      'feedingSpeed': record.feedingSpeed,
      'waterCount': record.waterCount,
      'sleepMinutes': record.sleepMinutes,
      'nightAwakeCount': record.nightAwakeCount,
      'gaitSymmetry': record.gaitSymmetry,
      'litterCount': record.litterCount,
      'litterDurationMinutes': record.litterDurationMinutes,
      'urineClumps': record.urineClumps,
      'stoolCount': record.stoolCount,
      'bodyTempC': record.bodyTempC,
      'weightKg': record.weightKg,
      'vomitCount': record.vomitCount,
      'looseStoolCount': record.looseStoolCount,
      'vocalizationCount': record.vocalizationCount,
      'scratchMinutes': record.scratchMinutes,
      'estimated': record.estimated,
    };

/// JSON → 记录；没有合法日期返回 null。
DailyMetrics? dailyMetricsFromJson(Map<String, dynamic> json) {
  final String? raw = json['date'] as String?;
  final DateTime? date = raw == null ? null : DateTime.tryParse(raw);
  if (date == null) return null;
  int? intOf(String key) => (json[key] as num?)?.toInt();
  double? doubleOf(String key) => (json[key] as num?)?.toDouble();
  return DailyMetrics(
    date: DateTime(date.year, date.month, date.day),
    steps: intOf('steps'),
    distanceKm: doubleOf('distanceKm'),
    activeMinutes: intOf('activeMinutes'),
    activityCalories: intOf('activityCalories'),
    foodGrams: intOf('foodGrams'),
    waterMl: intOf('waterMl'),
    meals: intOf('meals'),
    feedingSpeed: doubleOf('feedingSpeed'),
    waterCount: intOf('waterCount'),
    sleepMinutes: intOf('sleepMinutes'),
    nightAwakeCount: intOf('nightAwakeCount'),
    gaitSymmetry: doubleOf('gaitSymmetry'),
    litterCount: intOf('litterCount'),
    litterDurationMinutes: intOf('litterDurationMinutes'),
    urineClumps: intOf('urineClumps'),
    stoolCount: intOf('stoolCount'),
    bodyTempC: doubleOf('bodyTempC'),
    weightKg: doubleOf('weightKg'),
    vomitCount: intOf('vomitCount'),
    looseStoolCount: intOf('looseStoolCount'),
    vocalizationCount: intOf('vocalizationCount'),
    scratchMinutes: intOf('scratchMinutes'),
    estimated: json['estimated'] == true,
  );
}
