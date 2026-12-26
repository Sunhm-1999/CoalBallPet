import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/daily_metrics_codec.dart';

/// 逐日健康记录的本地存储。
///
/// 键名沿用 V1 的 `maoqiu.health.history.v2`，迁移期间两个入口共用同一份
/// 数据，不产生第二份真相。
class HealthHistoryLocalDataSource {
  const HealthHistoryLocalDataSource(this._prefs);

  /// 当前 App 的 prefs provider 是 async 的（首帧不等 prefs），所以这里也保留
  /// Future 形态，由 provider 在后台恢复。

  static const String storageKey = 'maoqiu.health.history.v2';

  final Future<SharedPreferences> _prefs;

  Future<List<DailyMetrics>> read() async {
    final SharedPreferences prefs = await _prefs;
    final String? raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return <DailyMetrics>[];
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is List<dynamic>) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(dailyMetricsFromJson)
            .whereType<DailyMetrics>()
            .toList()
          ..sort((DailyMetrics a, DailyMetrics b) => a.date.compareTo(b.date));
      }
    } on FormatException {
      return <DailyMetrics>[];
    }
    return <DailyMetrics>[];
  }

  Future<void> write(List<DailyMetrics> records) async {
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(
      storageKey,
      jsonEncode(records.map(dailyMetricsToJson).toList()),
    );
  }
}
