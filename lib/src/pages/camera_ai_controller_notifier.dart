// 毛球摄像机「全能 AI」消息列表控制器。
//
// 负责设备 AI 权益状态、AI 事件列表（分页/服务/关注筛选）、事件日历标记与
// 自定义关注配置的拉取与竞态防护；页面只消费状态，不直接调用 API。

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/camera_ai_models.dart';
import '../device/camera_ai_repository.dart';
import '../device/camera_preview_sources.dart';
import '../device/device_repository.dart';
import '../network/api_transport_types.dart';
import '../orders/device_service_package_models.dart';
import '../orders/orders_repository.dart';

final class CameraAiState {
  const CameraAiState({
    this.deviceState,
    this.deviceStateLoading = false,
    this.events = const <AiMessageEvent>[],
    this.eventsLoading = false,
    this.eventsFailure,
    this.loadedDay,
    this.loadedServiceId = 0,
    this.loadedFocusId,
    this.eventDays = const <DateTime>[],
    this.focusConfig,
    this.page = 1,
    this.hasMore = false,
  });

  /// 设备 AI 权益状态（已开通/守护天数）。
  final AiDeviceState? deviceState;
  final bool deviceStateLoading;

  /// 选中日 AI 事件（时间倒序）。
  final List<AiMessageEvent> events;
  final bool eventsLoading;
  final DeviceFailure? eventsFailure;

  /// 当前事件列表对应的本地日期与服务/关注筛选；不一致时 UI 应忽略。
  final DateTime? loadedDay;
  final int loadedServiceId;
  final String? loadedFocusId;

  /// 有 AI 事件的 UTC 自然日（日历标记）。
  final List<DateTime> eventDays;

  /// 自定义关注配置（筛选条与「自定义关注」入口用）。
  final AiCustomFocusConfig? focusConfig;

  final int page;
  final bool hasMore;

  bool get hasAi => deviceState?.hasAi ?? false;

  CameraAiState copyWith({
    Object? deviceState = _unset,
    bool? deviceStateLoading,
    List<AiMessageEvent>? events,
    bool? eventsLoading,
    Object? eventsFailure = _unset,
    Object? loadedDay = _unset,
    int? loadedServiceId,
    Object? loadedFocusId = _unset,
    List<DateTime>? eventDays,
    Object? focusConfig = _unset,
    int? page,
    bool? hasMore,
  }) {
    return CameraAiState(
      deviceState: identical(deviceState, _unset)
          ? this.deviceState
          : deviceState as AiDeviceState?,
      deviceStateLoading: deviceStateLoading ?? this.deviceStateLoading,
      events: events == null
          ? this.events
          : List<AiMessageEvent>.unmodifiable(events),
      eventsLoading: eventsLoading ?? this.eventsLoading,
      eventsFailure: identical(eventsFailure, _unset)
          ? this.eventsFailure
          : eventsFailure as DeviceFailure?,
      loadedDay: identical(loadedDay, _unset)
          ? this.loadedDay
          : loadedDay as DateTime?,
      loadedServiceId: loadedServiceId ?? this.loadedServiceId,
      loadedFocusId: identical(loadedFocusId, _unset)
          ? this.loadedFocusId
          : loadedFocusId as String?,
      eventDays: eventDays == null
          ? this.eventDays
          : List<DateTime>.unmodifiable(eventDays),
      focusConfig: identical(focusConfig, _unset)
          ? this.focusConfig
          : focusConfig as AiCustomFocusConfig?,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
    );
  }

  static const Object _unset = Object();
}

final class CameraAiControllerNotifier extends Notifier<CameraAiState> {
  CameraAiControllerNotifier(this.args);

  final CameraAiArgs args;

  /// 设备 license；预览模式可能为空。
  String get license => args.license;

  static const _pageSize = 10;

  RequestCancellation? _cancellation;
  bool _disposed = false;
  int _generation = 0;
  int _deviceStateSerial = 0;
  bool _deviceStateRequested = false;

  CameraAiRepository get _repository =>
      args.preview?.ai ??
      ref.read(cameraAiRepositoryProvider) ??
      MockCameraAiRepository(language: ref.read(appLanguageProvider));

  // 关注配置（筛选条数据源）优先使用独立数据源（生产已装配真实后端），
  // 未注入时回退整体 AI 数据源，保证预览与既有测试行为不变。
  CameraAiRepository get _focusRepository =>
      args.preview?.ai ??
      ref.read(cameraAiFocusRepositoryProvider) ??
      ref.read(cameraAiRepositoryProvider) ??
      MockCameraAiRepository(language: ref.read(appLanguageProvider));

  @override
  CameraAiState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
      _deviceStateSerial += 1;
      _cancellation?.cancel();
    });
    return const CameraAiState();
  }

  /// 拉取设备 AI 权益状态（幂等；页面打开时调用一次）。
  Future<void> loadDeviceState() async {
    if (_deviceStateRequested) return;
    _deviceStateRequested = true;
    await _fetchDeviceState();
  }

  /// 强制重新拉取设备 AI 权益状态（下拉刷新 / 开通成功回调后调用）。
  Future<void> refreshDeviceState() async {
    _deviceStateRequested = false;
    await _fetchDeviceState();
  }

  Future<void> _fetchDeviceState() async {
    final serial = ++_deviceStateSerial;
    state = state.copyWith(deviceStateLoading: true);
    // 「虚拟体验」预览态没有真实设备权益：不查生产套餐台账，直接按注入的
    // Mock 数据源取演示态（与改造前预览链路的空台账语义一致）。
    final ledgerRepository = args.preview != null
        ? null
        : ref.read(deviceServicePackageRepositoryProvider);
    if (ledgerRepository != null) {
      // 生产链路：设备套餐台账是权益状态的唯一真实来源。
      final result = await ledgerRepository.getServicePackages(
        license: license,
        cancellation: _cancellation,
      );
      if (_disposed || serial != _deviceStateSerial) return;
      switch (result) {
        case OrdersSucceeded<DeviceServicePackageLedger>(:final value):
          state = state.copyWith(
            deviceState: _aiDeviceStateFromLedger(value),
            deviceStateLoading: false,
          );
        case OrdersFailed<DeviceServicePackageLedger>():
          state = state.copyWith(deviceStateLoading: false);
      }
      return;
    }
    // 预览/测试兜底：沿用旧 AI 演示态判断。
    final result = await _repository.queryDeviceState(
      license: license,
      cancellation: _cancellation,
    );
    if (_disposed || serial != _deviceStateSerial) return;
    switch (result) {
      case DeviceSucceeded<AiDeviceState>(:final value):
        state = state.copyWith(deviceState: value, deviceStateLoading: false);
      case DeviceFailed<AiDeviceState>():
        state = state.copyWith(deviceStateLoading: false);
    }
  }

  AiDeviceState _aiDeviceStateFromLedger(DeviceServicePackageLedger ledger) {
    return AiDeviceState(
      hasAllRoundAi: ledger.hasAllRoundAi,
      hasAiAndCloud: ledger.hasAiAndCloud,
      openDay: ledger.openDayFor(DateTime.now()),
    );
  }

  /// 拉取有 AI 事件的 UTC 自然日（日历标记）。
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
        state = state.copyWith(eventDays: value.days);
      case DeviceFailed<AiMessageEventDays>():
        break;
    }
  }

  /// 加载指定本地日期的 AI 事件（可服务/关注筛选）。
  Future<void> loadDay({
    required DateTime localDay,
    int serviceId = 0,
    String? focusId,
  }) async {
    final generation = ++_generation;
    final day = DateTime(localDay.year, localDay.month, localDay.day);
    state = state.copyWith(
      eventsLoading: true,
      eventsFailure: null,
      loadedDay: day,
      loadedServiceId: serviceId,
      loadedFocusId: focusId,
      page: 1,
      hasMore: false,
    );
    final result = await _repository.getEvents(
      license: license,
      date: day,
      page: 1,
      pageSize: _pageSize,
      serviceId: serviceId,
      focusId: focusId,
      cancellation: _cancellation,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case DeviceSucceeded<AiMessageEventPage>(:final value):
        state = state.copyWith(
          eventsLoading: false,
          events: value.events,
          page: value.page,
          hasMore: value.hasMore,
        );
      case DeviceFailed<AiMessageEventPage>(:final failure):
        if (failure.kind == DeviceFailureKind.cancelled) return;
        state = state.copyWith(
          eventsLoading: false,
          events: const <AiMessageEvent>[],
          eventsFailure: failure,
        );
    }
  }

  /// 加载下一页。
  Future<void> loadMore() async {
    final current = state;
    if (current.eventsLoading || !current.hasMore) return;
    final day = current.loadedDay;
    if (day == null) return;
    final generation = _generation;
    state = state.copyWith(eventsLoading: true);
    final result = await _repository.getEvents(
      license: license,
      date: day,
      page: current.page + 1,
      pageSize: _pageSize,
      serviceId: current.loadedServiceId,
      focusId: current.loadedFocusId,
      cancellation: _cancellation,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case DeviceSucceeded<AiMessageEventPage>(:final value):
        state = state.copyWith(
          eventsLoading: false,
          events: <AiMessageEvent>[...current.events, ...value.events],
          page: value.page,
          hasMore: value.hasMore,
        );
      case DeviceFailed<AiMessageEventPage>():
        state = state.copyWith(eventsLoading: false);
    }
  }

  /// 拉取自定关注配置（筛选条数据）。
  Future<void> loadFocus() async {
    final result = await _focusRepository.queryFocus(
      license: license,
      cancellation: _cancellation,
    );
    if (_disposed) return;
    switch (result) {
      case DeviceSucceeded<AiCustomFocusConfig>(:final value):
        state = state.copyWith(focusConfig: value);
      case DeviceFailed<AiCustomFocusConfig>():
        break;
    }
  }
}

/// 「全能 AI」消息列表状态 provider 参数。
///
/// [preview] 非空表示「虚拟体验」预览态（未接入摄像机时的模拟消息页）：
/// AI 权益状态、AI 事件与关注配置走注入的 Mock 数据源，不请求真实接口。
typedef CameraAiArgs = ({String license, CameraPreviewSources? preview});

/// 按 license 区分的「全能 AI」消息列表状态。
final cameraAiStateProvider = NotifierProvider.autoDispose
    .family<CameraAiControllerNotifier, CameraAiState, CameraAiArgs>(
      CameraAiControllerNotifier.new,
    );
