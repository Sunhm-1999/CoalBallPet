import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/device_ui_providers.dart';
import '../../data/datasources/health_demo_records.dart';
import '../../data/datasources/health_history_local_data_source.dart';
import '../../domain/entities/daily_metrics.dart';

/// 逐日健康记录（今天由真实录入产生）。
///
/// 空态就是空态：首次进入不灌任何数据，报告从「数据积累中」开始解锁。
/// 设计阶段的 730 天演示数据只保留在 [HealthDemoRecords]，由 dev / 预览入口
/// 显式调用 [importDemoWindow] 注入，**永不写入用户 prefs**。
final healthHistoryProvider =
    NotifierProvider<HealthHistoryNotifier, List<DailyMetrics>>(
      HealthHistoryNotifier.new,
    );

class HealthHistoryNotifier extends Notifier<List<DailyMetrics>> {
  late HealthHistoryLocalDataSource _store;
  bool _disposed = false;

  @override
  List<DailyMetrics> build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    _store = HealthHistoryLocalDataSource(ref.read(sharedPreferencesProvider));
    // prefs 后置：首帧先给空态，本地记录到达后原位写回（与「记数据」同一口径）。
    unawaited(_restore());
    return const <DailyMetrics>[];
  }

  Future<void> _restore() async {
    try {
      final List<DailyMetrics> loaded = await _store.read();
      if (_disposed) return;
      // 恢复期间用户可能已经记了一笔：同一天以内存里的较新记录为准，不能让
      // 异步恢复把刚记的那一笔覆盖掉。
      final Map<String, DailyMetrics> merged = <String, DailyMetrics>{
        for (final DailyMetrics record in loaded) _dayKey(record.date): record,
        for (final DailyMetrics record in state) _dayKey(record.date): record,
      };
      final List<DailyMetrics> records = merged.values.toList()
        ..sort((DailyMetrics a, DailyMetrics b) => a.date.compareTo(b.date));
      state = List<DailyMetrics>.unmodifiable(records);
    } catch (_) {
      // 本地缓存损坏不阻断健康页：当作尚无记录，页面进入空态。
    }
  }

  /// 是否在启动时自动灌入演示数据。
  ///
  /// **必须保持 `false`**（评审 P0-1）：demo 写进 prefs 会覆盖真实记录，
  /// 用户看到的每一条曲线都不再可信。预览需要时走 [importDemoWindow]。
  static const bool seedDemoData = false;

  /// 显式注入两年演示数据（dev / 预览专用，正常启动不会调用）。
  ///
  /// 会整段覆盖本地记录，因此只允许人工触发，不挂在 `build()` 上，也不写
  /// 任何版本号到 prefs。
  Future<void> importDemoWindow({DateTime? today}) async {
    final List<DailyMetrics> demo = HealthDemoRecords.window(today ?? _today());
    await _store.write(demo);
    state = demo;
  }

  /// 覆盖今天的某个值（体重这类「当天以最后一次为准」的指标用）。
  Future<void> setTodayValue(HealthMetric metric, num value) async {
    final DateTime today = _today();
    final List<DailyMetrics> records = <DailyMetrics>[...state];
    final int index = records.indexWhere(
      (DailyMetrics r) => _sameDay(r.date, today),
    );
    final DailyMetrics base = index == -1
        ? DailyMetrics(date: today)
        : records[index];
    final DailyMetrics updated = metric == HealthMetric.weightKg
        ? base.copyWith(weightKg: value.toDouble())
        : base;
    if (index == -1) {
      records.add(updated);
    } else {
      records[index] = updated;
    }
    records.sort((DailyMetrics a, DailyMetrics b) => a.date.compareTo(b.date));
    await _store.write(records);
    state = records;
  }

  /// 累加今天的记录（步数、饮水这类一天内多次录入的指标）。
  Future<void> recordToday(HealthMetric metric, num value) async {
    final DateTime today = _today();
    final List<DailyMetrics> records = <DailyMetrics>[...state];
    final int index = records.indexWhere(
      (DailyMetrics r) => _sameDay(r.date, today),
    );
    final DailyMetrics base = index == -1
        ? DailyMetrics(date: today)
        : records[index];
    final DailyMetrics updated = switch (metric) {
      HealthMetric.steps => base.copyWith(
        steps: (base.steps ?? 0) + value.toInt(),
      ),
      HealthMetric.distanceKm => base.copyWith(
        distanceKm: (base.distanceKm ?? 0) + value.toDouble(),
      ),
      HealthMetric.activeMinutes => base.copyWith(
        activeMinutes: (base.activeMinutes ?? 0) + value.toInt(),
      ),
      HealthMetric.foodGrams => base.copyWith(
        foodGrams: (base.foodGrams ?? 0) + value.toInt(),
      ),
      HealthMetric.waterMl => base.copyWith(
        waterMl: (base.waterMl ?? 0) + value.toInt(),
      ),
      HealthMetric.meals => base.copyWith(
        meals: (base.meals ?? 0) + value.toInt(),
      ),
      HealthMetric.sleepMinutes => base.copyWith(
        sleepMinutes: (base.sleepMinutes ?? 0) + value.toInt(),
      ),
      HealthMetric.nightAwakeCount => base.copyWith(
        nightAwakeCount: (base.nightAwakeCount ?? 0) + value.toInt(),
      ),
      HealthMetric.feedingSpeed => base.copyWith(
        feedingSpeed: (base.feedingSpeed ?? 0) + value.toDouble(),
      ),
      HealthMetric.waterCount => base.copyWith(
        waterCount: (base.waterCount ?? 0) + value.toInt(),
      ),
      HealthMetric.gaitSymmetry => base.copyWith(
        gaitSymmetry: (base.gaitSymmetry ?? 0) + value.toDouble(),
      ),
      HealthMetric.litterCount => base.copyWith(
        litterCount: (base.litterCount ?? 0) + value.toInt(),
      ),
      HealthMetric.litterDurationMinutes => base.copyWith(
        litterDurationMinutes:
            (base.litterDurationMinutes ?? 0) + value.toInt(),
      ),
      HealthMetric.urineClumps => base.copyWith(
        urineClumps: (base.urineClumps ?? 0) + value.toInt(),
      ),
      HealthMetric.stoolCount => base.copyWith(
        stoolCount: (base.stoolCount ?? 0) + value.toInt(),
      ),
      HealthMetric.activityCalories => base.copyWith(
        activityCalories: (base.activityCalories ?? 0) + value.toInt(),
      ),
      HealthMetric.bodyTemp => base.copyWith(
        bodyTempC: (base.bodyTempC ?? 0) + value.toDouble(),
      ),
      HealthMetric.weightKg => base.copyWith(
        weightKg: (base.weightKg ?? 0) + value.toDouble(),
      ),
      HealthMetric.vomitCount => base.copyWith(
        vomitCount: (base.vomitCount ?? 0) + value.toInt(),
      ),
      HealthMetric.looseStoolCount => base.copyWith(
        looseStoolCount: (base.looseStoolCount ?? 0) + value.toInt(),
      ),
      HealthMetric.vocalizationCount => base.copyWith(
        vocalizationCount: (base.vocalizationCount ?? 0) + value.toInt(),
      ),
      HealthMetric.scratchMinutes => base.copyWith(
        scratchMinutes: (base.scratchMinutes ?? 0) + value.toInt(),
      ),
    };
    if (index == -1) {
      records.add(updated);
    } else {
      records[index] = updated;
    }
    records.sort((DailyMetrics a, DailyMetrics b) => a.date.compareTo(b.date));
    await _store.write(records);
    state = records;
  }

  static String _dayKey(DateTime date) =>
      '${date.year}-${date.month}-${date.day}';

  static DateTime _today() {
    final DateTime now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
