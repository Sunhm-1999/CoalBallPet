import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../home/home_messages.dart';
import '../home/home_models.dart';
import '../home/home_repository.dart';
import '../network/api_transport_types.dart';

typedef HomeDailyDetailArgs = ({
  HomeMetricKind kind,
  String? petId,
  HomeRepository? repository,
  HomeMessageCatalog? messages,
});

final class HomeDailyDetailState {
  const HomeDailyDetailState({
    required this.kind,
    this.range = 'today',
    this.detail,
    this.trendDetail,
    this.noticeSequence = 0,
    this.notice,
  });

  final HomeMetricKind kind;

  /// 当前选中的档位（tab 标识）：点 tab 立即更新，不等接口返回。
  final String range;

  /// 最近一次成功返回的明细，**可能属于别的档位**（切档请求在飞时）；
  /// 渲染一律走 [currentDetail]，本字段只作为原始缓存。
  final HomeMetricDetail? detail;

  /// 最近一次成功返回的 7 天趋势，**可能属于别的档位**；图表一律走
  /// [sevenDayTrend]，本字段只作为原始缓存。
  final HomeMetricDetail? trendDetail;

  final int noticeSequence;
  final String? notice;

  bool get isWater => kind == HomeMetricKind.water;

  /// 确实属于当前档位 [range] 的明细；切档请求尚未返回时为 null。
  ///
  /// 切档时 [range] 立即更新（tab 高亮与标题立刻跟随），而 [detail] 要等接口
  /// 返回才替换；这段窗口期内 [detail] 还是上一档的数据。页面一律通过本取值
  /// 渲染，就不会把上一档的事件列表 / 汇总画到新档位下
  /// （否则表现为「记录闪一下又消失」）。
  ///
  /// 服务端回显的档位与请求不一致时同样按「无数据」处理：宁可不显示，
  /// 也不把别的档位的数据当成本档位的值展示。
  HomeMetricDetail? get currentDetail {
    final current = detail;
    if (current == null) return null;
    return current.range.wireValue == range ? current : null;
  }

  /// 确实属于 7 天档位的趋势数据；不是 7 天数据时为 null（图表只画 7 天）。
  HomeMetricDetail? get sevenDayTrend {
    final trend = trendDetail;
    if (trend == null) return null;
    return trend.range == HomeMetricRange.sevenDays ? trend : null;
  }

  /// 指标名（饮水 / 进食）与量词都不在这里拼：展示文案一律走
  /// `HomeMessageCatalog`（`waterLabel` / `foodLabel` / `totalVolumeCaption`），
  /// 状态层只暴露 [isWater] 这个判定。
  String get unit => isWater ? 'ml' : 'g';
  int? get amount => currentDetail?.summary.amount;
  int? get count => currentDetail?.summary.count;
  String get device {
    final deviceName = currentDetail?.summary.deviceName;
    if (deviceName == null || deviceName.trim().isEmpty) return '—';
    return deviceName.trim();
  }

  /// 当前档位明细里「最近一次」的时刻文案（`HH:mm`）；无数据时为 `—`。
  ///
  /// 与 [currentDetail] 同源：上一档的最近时刻不会泄漏到新档位。
  String get latestOccurred =>
      _timeOfDay(currentDetail?.summary.lastOccurredAt);

  HomeDailyDetailState copyWith({
    String? range,
    HomeMetricDetail? detail,
    HomeMetricDetail? trendDetail,
    int? noticeSequence,
    String? notice,
  }) {
    return HomeDailyDetailState(
      kind: kind,
      range: range ?? this.range,
      detail: detail ?? this.detail,
      trendDetail: trendDetail ?? this.trendDetail,
      noticeSequence: noticeSequence ?? this.noticeSequence,
      notice: notice ?? this.notice,
    );
  }
}

String _timeOfDay(DateTime? value) {
  if (value == null) return '—';
  final local = value.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

final class HomeDailyDetailControllerNotifier
    extends Notifier<HomeDailyDetailState> {
  HomeDailyDetailControllerNotifier(this.args);

  final HomeDailyDetailArgs args;

  HomeRepository? _repository;
  HomeMessageCatalog? _messages;
  String? _petId;
  RequestCancellation? _cancellation;
  RequestCancellation? _trendCancellation;
  int _generation = 0;
  int _trendGeneration = 0;
  bool _disposed = false;

  @override
  HomeDailyDetailState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
      _trendGeneration += 1;
      _cancellation?.cancel();
      _trendCancellation?.cancel();
    });
    return HomeDailyDetailState(kind: args.kind);
  }

  Future<void> initialize() async {
    final providerRepository = ref.read(homeRepositoryProvider);
    // 只走真实仓库：没有仓库就不发请求，由页面显示空态；不再回退演示数据。
    _repository = args.repository ?? providerRepository;
    _messages =
        args.messages ??
        ref.read(homeMessagesProvider) ??
        const HomeMessageCatalog.chinese();
    _petId = args.petId;
    if (_repository == null || _petId == null) return;
    unawaited(_load(HomeMetricRange.today));
    unawaited(_loadTrend());
  }

  Future<void> selectRange(String value) async {
    final range = switch (value) {
      'yesterday' => HomeMetricRange.yesterday,
      '7d' => HomeMetricRange.sevenDays,
      _ => HomeMetricRange.today,
    };
    await _load(range);
  }

  Future<void> _load(HomeMetricRange range) async {
    final repository = _repository;
    final petId = _petId;
    if (repository == null || petId == null) return;
    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    final generation = ++_generation;
    state = state.copyWith(range: range.wireValue);
    final result = await repository.getMetricDetail(
      petId: petId,
      kind: args.kind,
      localDate: DateTime.now(),
      range: range,
      cancellation: cancellation,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case HomeSucceeded<HomeMetricDetail>(:final value):
        state = state.copyWith(
          detail: value,
          // 7 天趋势缓存只收 7 天档位的响应：别的档位的数据不写进这份缓存，
          // 图表才不会在切档窗口期画出别的档位的趋势。
          trendDetail: range == HomeMetricRange.sevenDays
              ? value
              : state.trendDetail,
        );
      case HomeFailed<HomeMetricDetail>(:final failure):
        if (failure.kind != HomeFailureKind.cancelled) {
          _notify(_messages!.presentFailure(failure));
        }
    }
  }

  Future<void> _loadTrend() async {
    final repository = _repository;
    final petId = _petId;
    if (repository == null || petId == null) return;
    _trendCancellation?.cancel();
    final cancellation = RequestCancellation();
    _trendCancellation = cancellation;
    final generation = ++_trendGeneration;
    final result = await repository.getMetricDetail(
      petId: petId,
      kind: args.kind,
      localDate: DateTime.now(),
      range: HomeMetricRange.sevenDays,
      cancellation: cancellation,
    );
    if (_disposed || generation != _trendGeneration) return;
    switch (result) {
      case HomeSucceeded<HomeMetricDetail>(:final value):
        state = state.copyWith(trendDetail: value);
      case HomeFailed<HomeMetricDetail>(:final failure):
        if (failure.kind != HomeFailureKind.cancelled) {
          _notify(_messages!.presentFailure(failure));
        }
    }
  }

  void _notify(String message) {
    state = state.copyWith(
      noticeSequence: state.noticeSequence + 1,
      notice: message,
    );
  }
}

final homeDailyDetailStateProvider = NotifierProvider.autoDispose
    .family<
      HomeDailyDetailControllerNotifier,
      HomeDailyDetailState,
      (Object, HomeDailyDetailArgs)
    >((key) => HomeDailyDetailControllerNotifier(key.$2));
