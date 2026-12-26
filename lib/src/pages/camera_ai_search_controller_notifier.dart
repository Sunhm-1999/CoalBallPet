// 毛球摄像机「全能 AI」搜索控制器。
//
// 关键词搜索（仅已开通设备可用），页面在输入/点猜你想搜后调用 [search]；
// AI 事件日历打点数据由 [loadEventDays] 拉取（失败静默不打点）。
// 数据源走独立装配的 AI 搜索链路：真实后端接口（`/devices/ai/search`、
// `/devices/ai/events/days`）契约已冻结，但部署环境暂不具备时序/向量库，
// production 装配当前指向 Mock；未注入时回退整体 AI 数据源/Mock。

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/camera_ai_models.dart';
import '../device/camera_ai_repository.dart';
import '../device/camera_preview_sources.dart';
import '../device/device_repository.dart';
import '../network/api_transport_types.dart';

final class CameraAiSearchState {
  const CameraAiSearchState({
    this.results = const <AiMessageEvent>[],
    this.loading = false,
    this.searched = false,
    this.failure,
    this.date,
    this.keyword = '',
    this.eventDaysUtc = const <DateTime>[],
  });

  final List<AiMessageEvent> results;
  final bool loading;

  /// 是否执行过至少一次搜索（区分「未搜索引导」与「无结果」）。
  final bool searched;
  final DeviceFailure? failure;
  final DateTime? date;
  final String keyword;

  /// 有 AI 事件的 UTC 自然日（日历打点；加载失败或未加载时为空列表，不阻止选日期）。
  final List<DateTime> eventDaysUtc;

  CameraAiSearchState copyWith({
    List<AiMessageEvent>? results,
    bool? loading,
    bool? searched,
    Object? failure = _unset,
    Object? date = _unset,
    String? keyword,
    List<DateTime>? eventDaysUtc,
  }) {
    return CameraAiSearchState(
      results: results == null
          ? this.results
          : List<AiMessageEvent>.unmodifiable(results),
      loading: loading ?? this.loading,
      searched: searched ?? this.searched,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as DeviceFailure?,
      date: identical(date, _unset) ? this.date : date as DateTime?,
      keyword: keyword ?? this.keyword,
      eventDaysUtc: eventDaysUtc == null
          ? this.eventDaysUtc
          : List<DateTime>.unmodifiable(eventDaysUtc),
    );
  }

  static const Object _unset = Object();
}

final class CameraAiSearchControllerNotifier
    extends Notifier<CameraAiSearchState> {
  CameraAiSearchControllerNotifier(this.args);

  final CameraAiSearchArgs args;

  String get license => args.license;

  RequestCancellation? _cancellation;
  bool _disposed = false;
  int _generation = 0;

  CameraAiRepository get _repository =>
      args.preview?.ai ??
      ref.read(cameraAiSearchRepositoryProvider) ??
      MockCameraAiRepository(language: ref.read(appLanguageProvider));

  @override
  CameraAiSearchState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
      _cancellation?.cancel();
    });
    return const CameraAiSearchState();
  }

  Future<void> search({required DateTime date, required String keyword}) async {
    final content = keyword.trim();
    if (content.isEmpty) return;
    final generation = ++_generation;
    state = state.copyWith(
      loading: true,
      searched: true,
      failure: null,
      date: date,
      keyword: content,
    );
    final result = await _repository.searchMessages(
      license: license,
      date: date,
      content: content,
      cancellation: _cancellation,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case DeviceSucceeded<List<AiMessageEvent>>(:final value):
        state = state.copyWith(loading: false, results: value);
      case DeviceFailed<List<AiMessageEvent>>(:final failure):
        if (failure.kind == DeviceFailureKind.cancelled) return;
        state = state.copyWith(
          loading: false,
          results: const <AiMessageEvent>[],
          failure: failure,
        );
    }
  }

  /// 拉取近一年有 AI 事件的 UTC 自然日（日历打点）。
  ///
  /// 与消息页日历同一窗口口径；接口失败或未授权时静默保持空列表（打点只是增强，
  /// 不阻止用户选择任意日期），避免搜索链路故障影响页面可用性。
  Future<void> loadEventDays() async {
    final now = DateTime.now().toUtc();
    final end = DateTime.utc(now.year, now.month, now.day);
    final start = end.subtract(const Duration(days: 365));
    final result = await _repository.getEventDays(
      license: license,
      startDateUtc: start,
      endDateUtc: end,
      cancellation: _cancellation,
    );
    if (_disposed) return;
    switch (result) {
      case DeviceSucceeded<AiMessageEventDays>(:final value):
        state = state.copyWith(eventDaysUtc: value.days);
      case DeviceFailed<AiMessageEventDays>():
        break;
    }
  }

  /// 清除结果（换日期后由页面决定是否重新搜索）。
  void reset({DateTime? date}) {
    _generation += 1;
    state = CameraAiSearchState(date: date, eventDaysUtc: state.eventDaysUtc);
  }
}

/// 「AI 搜索」状态 provider 参数。
///
/// [preview] 非空表示「虚拟体验」预览态（未接入摄像机时的模拟消息链路）：
/// 搜索与事件日历打点走注入的 Mock 数据源，不请求真实接口。
typedef CameraAiSearchArgs = ({String license, CameraPreviewSources? preview});

/// 按 license 区分的 AI 搜索状态。
final cameraAiSearchStateProvider = NotifierProvider.autoDispose
    .family<
      CameraAiSearchControllerNotifier,
      CameraAiSearchState,
      CameraAiSearchArgs
    >(CameraAiSearchControllerNotifier.new);
