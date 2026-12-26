// 毛球摄像机「全能 AI」自定义关注控制器。
//
// 负责自定义关注配置的拉取、增删改、单项/总开关与长按排序；
// 页面只消费状态，不直接调用 API。

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/camera_ai_models.dart';
import '../device/camera_ai_repository.dart';
import '../device/camera_preview_sources.dart';
import '../device/device_repository.dart';
import '../network/api_transport_types.dart';

final class CameraAiFocusState {
  const CameraAiFocusState({
    this.config,
    this.orderedIds,
    this.loading = false,
    this.saving = false,
    this.failure,
  });

  final AiCustomFocusConfig? config;

  /// 长按排序过程中的本地顺序（未持久化）；null 表示使用 [config.items]。
  final List<String>? orderedIds;
  final bool loading;
  final bool saving;
  final DeviceFailure? failure;

  List<AiCustomFocusItem> get items {
    final source = config?.items ?? const <AiCustomFocusItem>[];
    final ids = orderedIds;
    if (ids == null) return source;
    final byId = <String, AiCustomFocusItem>{
      for (final item in source) item.id: item,
    };
    final reordered = <AiCustomFocusItem>[];
    for (final id in ids) {
      final item = byId[id];
      if (item != null) reordered.add(item);
    }
    for (final item in source) {
      if (!reordered.contains(item)) reordered.add(item);
    }
    return List<AiCustomFocusItem>.unmodifiable(reordered);
  }

  CameraAiFocusState copyWith({
    Object? config = _unset,
    Object? orderedIds = _unset,
    bool? loading,
    bool? saving,
    Object? failure = _unset,
  }) {
    return CameraAiFocusState(
      config: identical(config, _unset)
          ? this.config
          : config as AiCustomFocusConfig?,
      orderedIds: identical(orderedIds, _unset)
          ? this.orderedIds
          : orderedIds as List<String>?,
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as DeviceFailure?,
    );
  }

  static const Object _unset = Object();
}

final class CameraAiFocusControllerNotifier
    extends Notifier<CameraAiFocusState> {
  CameraAiFocusControllerNotifier(this.args);

  final CameraAiFocusArgs args;

  String get license => args.license;

  RequestCancellation? _cancellation;
  bool _disposed = false;
  int _generation = 0;

  // 关注配置优先使用独立的数据源（生产已装配真实后端）；未注入时回退整体 AI 数据源
  // （Mock 演示态 / 测试 override），保证预览与既有测试行为不变。
  CameraAiRepository get _repository =>
      args.preview?.ai ??
      ref.read(cameraAiFocusRepositoryProvider) ??
      ref.read(cameraAiRepositoryProvider) ??
      MockCameraAiRepository(language: ref.read(appLanguageProvider));

  @override
  CameraAiFocusState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
      _cancellation?.cancel();
    });
    return const CameraAiFocusState();
  }

  Future<void> load() async {
    final generation = ++_generation;
    state = state.copyWith(loading: true, failure: null, orderedIds: null);
    final result = await _repository.queryFocus(
      license: license,
      cancellation: _cancellation,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case DeviceSucceeded<AiCustomFocusConfig>(:final value):
        state = CameraAiFocusState(config: value);
      case DeviceFailed<AiCustomFocusConfig>(:final failure):
        if (failure.kind == DeviceFailureKind.cancelled) return;
        state = state.copyWith(loading: false, failure: failure);
    }
  }

  Future<DeviceFailure?> add({
    required String title,
    required String content,
  }) => _mutate(
    () => _repository.addFocus(
      license: license,
      title: title,
      content: content,
      cancellation: _cancellation,
    ),
    reloadAfter: true,
  );

  Future<DeviceFailure?> edit({
    required String id,
    required String title,
    required String content,
  }) => _mutate(
    () => _repository.editFocus(
      id: id,
      title: title,
      content: content,
      cancellation: _cancellation,
    ),
    reloadAfter: true,
  );

  Future<DeviceFailure?> delete({required String id}) => _mutate(
    () => _repository.deleteFocus(
      id: id,
      license: license,
      cancellation: _cancellation,
    ),
    reloadAfter: true,
  );

  Future<DeviceFailure?> toggle({required String id, required bool enabled}) =>
      _mutate(
        () => _repository.setFocusEnabled(
          id: id,
          enabled: enabled,
          cancellation: _cancellation,
        ),
        reloadAfter: true,
      );

  /// 长按排序：先本地更新顺序，落库成功后提交配置。
  Future<DeviceFailure?> reorder(int fromIndex, int toIndex) async {
    final current = state;
    final source = current.config?.items ?? const <AiCustomFocusItem>[];
    if (fromIndex < 0 ||
        fromIndex >= source.length ||
        toIndex < 0 ||
        toIndex >= source.length ||
        fromIndex == toIndex) {
      return null;
    }
    final reordered = List<AiCustomFocusItem>.of(source);
    final moved = reordered.removeAt(fromIndex);
    reordered.insert(toIndex, moved);
    state = state.copyWith(
      orderedIds: List<String>.unmodifiable(reordered.map((item) => item.id)),
    );
    final failure = await _mutate(
      () => _repository.reorderFocus(
        license: license,
        ids: reordered.map((item) => item.id).toList(growable: false),
        cancellation: _cancellation,
      ),
      reloadAfter: true,
    );
    return failure;
  }

  Future<DeviceFailure?> _mutate<T>(
    Future<DeviceResult<T>> Function() action, {
    required bool reloadAfter,
  }) async {
    final generation = _generation;
    if (state.saving) return null;
    state = state.copyWith(saving: true, failure: null);
    final result = await action();
    if (_disposed || generation != _generation) {
      return null;
    }
    switch (result) {
      case DeviceSucceeded<T>():
        state = state.copyWith(saving: false);
        if (reloadAfter) await load();
        return null;
      case DeviceFailed<T>(:final failure):
        if (failure.kind == DeviceFailureKind.cancelled) {
          state = state.copyWith(saving: false);
          return null;
        }
        state = state.copyWith(saving: false, failure: failure);
        return failure;
    }
  }
}

/// 「自定义关注」状态 provider 参数。
///
/// [preview] 非空表示「虚拟体验」预览态（未接入摄像机时的模拟消息链路）：
/// 关注配置的读取与保存走注入的 Mock 数据源，不请求真实接口。
typedef CameraAiFocusArgs = ({String license, CameraPreviewSources? preview});

/// 按 license 区分的自定义关注状态。
final cameraAiFocusStateProvider = NotifierProvider.autoDispose
    .family<
      CameraAiFocusControllerNotifier,
      CameraAiFocusState,
      CameraAiFocusArgs
    >(CameraAiFocusControllerNotifier.new);
