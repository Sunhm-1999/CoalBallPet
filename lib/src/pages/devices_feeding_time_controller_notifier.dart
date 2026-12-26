// 喂食记录页「每日喂食时间」散点的数据源。
//
// 设备每上报一次喂食，服务端就落一条喂食记录（`feeding_records`）；散点不需要
// 新接口，直接读记录、按 `occurredAt` 的本地时刻打点即可。
//
// * 取**本周一到周日**（自然周、含今天）的记录：周视图按周一–周日 7 列，
//   今日视图取其中今天那一列；两档共用同一份数据，切档不再发请求。
// * 一页取 100 条（接口上限），正常每天 2–4 顿，一页足够覆盖一周；真的超过
//   100 条时只画这一页里落在本周的部分。
// * 只画真实出粮：跳过 / 失败 / 无回执没有出粮证据，不进散点。
// * 自然日按**本地时区**切分，与记录卡上的「今天 / 昨天 + 时刻」同一套口径；
//   统计卡的日期来自服务端业务时区，两者在国内环境是同一个自然日。
// * 覆盖加载中 / 有数据 / 失败三态；空 license 或没有数据源时不发请求。

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_repository.dart';
import '../device/feeding_record_models.dart';
import '../network/api_transport_types.dart';

/// 一周 7 天：本周散点固定周一–周日 7 列。
const feedingTimeWeekDays = 7;

/// 一次取满接口上限：一周窗口用不满一页。
const _pageSize = 100;

/// 散点上的一个点：某一天的一次出粮。
final class FeedingTimePoint {
  const FeedingTimePoint({
    required this.occurredAt,
    required this.kind,
    required this.grams,
    required this.approximate,
  });

  /// 出粮时刻（已转成本地时间）。
  final DateTime occurredAt;

  /// 计划 / 手动 / 未知，决定点的颜色。
  final FeedingRecordKind kind;

  /// 这次出粮的克数（今日视图的纵轴）；设备没回传时按「份数 × 5 g」近似。
  final double grams;

  /// [grams] 是否为估算值（设备没回传克数）：读屏 / 文案要带「约」。
  final bool approximate;
}

final class FeedingTimeState {
  const FeedingTimeState({
    this.points = const <FeedingTimePoint>[],
    this.loading = false,
    this.failure,
    this.loaded = false,
  });

  /// 最近一次成功返回的散点（按时间正序）；失败时保留旧值，不清空。
  final List<FeedingTimePoint> points;

  /// 是否正在请求。
  final bool loading;

  /// 最近一次失败；成功返回后清空。
  final DeviceFailure? failure;

  /// 是否完成过一次请求（含「没有数据源」这种空跑）。
  final bool loaded;

  static const initial = FeedingTimeState();

  FeedingTimeState copyWith({
    List<FeedingTimePoint>? points,
    bool? loading,
    Object? failure = _unset,
    bool? loaded,
  }) {
    return FeedingTimeState(
      points: points == null
          ? this.points
          : List<FeedingTimePoint>.unmodifiable(points),
      loading: loading ?? this.loading,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as DeviceFailure?,
      loaded: loaded ?? this.loaded,
    );
  }

  static const Object _unset = Object();
}

final class FeedingTimeControllerNotifier extends Notifier<FeedingTimeState> {
  FeedingTimeControllerNotifier(this.license);

  /// 设备物理标识（不是 deviceId）；预览 / 演示态可能为空字符串。
  final String license;

  RequestCancellation? _cancellation;
  int _generation = 0;
  bool _disposed = false;
  bool _requested = false;

  @override
  FeedingTimeState build() {
    // build() 只登记释放逻辑，不发业务请求。
    ref.onDispose(() {
      _disposed = true;
      _cancellation?.cancel();
    });
    return FeedingTimeState.initial;
  }

  /// 进入记录页加载一次；重复调用忽略（重试走 [refresh]）。
  Future<void> load() async {
    if (_requested) return;
    _requested = true;
    await _fetch();
  }

  /// 强制重新拉取（失败重试）。
  Future<void> refresh() async {
    _requested = true;
    await _fetch();
  }

  Future<void> _fetch() async {
    final repository = ref.read(feedingRecordRepositoryProvider);
    final targetLicense = license.trim();
    // 没有装配数据源 / 空 license：不发请求，散点卡据此不出现。
    if (repository == null || targetLicense.isEmpty) {
      state = const FeedingTimeState(loaded: true);
      return;
    }
    final generation = ++_generation;
    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    state = state.copyWith(loading: true, failure: null);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // 本周一 00:00 到下周一的 00:00（左闭右开）；用「年月日」偏移，不拿 Duration
    // 做减法，避免夏令时地区漂移一小时。
    final weekStart = DateTime(
      today.year,
      today.month,
      today.day - (today.weekday - 1),
    );
    final nextWeekStart = DateTime(
      weekStart.year,
      weekStart.month,
      weekStart.day + feedingTimeWeekDays,
    );

    final result = await repository.getRecords(
      license: targetLicense,
      page: 1,
      pageSize: _pageSize,
      cancellation: cancellation,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case DeviceSucceeded<FeedingRecordPage>(:final value):
        final points = <FeedingTimePoint>[];
        for (final record in value.records) {
          // 只画真实出粮：跳过 / 失败没有出粮；UNKNOWN（允许但无回执）也没有
          // 出粮证据，与统计接口「只统计 SUCCEEDED」同一口径。
          if (!_dispensed(record)) continue;
          final local = record.occurredAt.toLocal();
          if (local.isBefore(weekStart) || !local.isBefore(nextWeekStart)) {
            continue;
          }
          final weight = record.weightGrams;
          final grams =
              weight ??
              (record.portion * FeedingRecord.gramsPerPortion).toDouble();
          points.add(
            FeedingTimePoint(
              occurredAt: local,
              kind: record.kind,
              grams: grams,
              approximate: weight == null,
            ),
          );
        }
        points.sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
        state = FeedingTimeState(
          points: List<FeedingTimePoint>.unmodifiable(points),
          loaded: true,
        );
      case DeviceFailed<FeedingRecordPage>(failure: final failed):
        if (failed.kind == DeviceFailureKind.cancelled) {
          state = state.copyWith(loading: false);
          return;
        }
        state = state.copyWith(loading: false, failure: failed, loaded: true);
    }
  }

  /// 这条记录是否代表一次真实出粮。
  ///
  /// * `unspecified`：老记录 / 手动喂食，服务端没有下发结论，按出粮计（与记录卡
  ///   一致，不加状态徽标）；
  /// * `succeeded`：明确出粮；
  /// * `skipped` / `failed` / `unknown`：没有出粮证据，散点不画。
  bool _dispensed(FeedingRecord record) =>
      record.status == FeedingRecordStatus.unspecified ||
      record.status == FeedingRecordStatus.succeeded;
}

/// 按 license 区分的「每日喂食时间」散点状态。
final feedingTimeStateProvider = NotifierProvider.autoDispose
    .family<FeedingTimeControllerNotifier, FeedingTimeState, String>(
      FeedingTimeControllerNotifier.new,
    );
