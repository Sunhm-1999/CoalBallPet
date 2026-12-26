import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:csp_amap_flutter_map/base/csp_amap_flutter_base.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../data/content_safety.dart';
import '../device/device_map_position.dart';
import '../device/device_messages.dart';
import '../app/providers/infrastructure_providers.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../first_use/first_use_repository.dart' show SecureUuidV7Generator;
import '../native_amap/native_amap_models.dart';
import '../network/api_transport_types.dart';
import '../widgets/pet_location_pin.dart';
import 'devices_collar_common.dart';

enum CollarFenceMode { radius, custom }

/// 围栏 controller 提示的**显式类型**（值，不是展示文案）。
///
/// 编辑页需要「保存/删除成功后自动返回」，早先靠比较提示文案
/// （`notice == '安全围栏已保存'`）判定；文案要按语言展示，因此改成显式类型。
enum CollarFenceNoticeKind { info, saved, deleted }

final class CollarFenceArea {
  const CollarFenceArea({
    required this.geofenceId,
    required this.name,
    required this.mode,
    required this.radius,
    required this.enabled,
    required this.updated,
    required this.points,
  });

  final String geofenceId;
  final String name;
  final CollarFenceMode mode;
  final double radius;
  final bool enabled;
  final String updated;
  final List<GeoPoint> points;

  CollarFenceArea copyWith({
    String? geofenceId,
    String? name,
    CollarFenceMode? mode,
    double? radius,
    bool? enabled,
    String? updated,
    List<GeoPoint>? points,
  }) {
    return CollarFenceArea(
      geofenceId: geofenceId ?? this.geofenceId,
      name: name ?? this.name,
      mode: mode ?? this.mode,
      radius: radius ?? this.radius,
      enabled: enabled ?? this.enabled,
      updated: updated ?? this.updated,
      points: points ?? this.points,
    );
  }
}

sealed class CollarFenceEditorTarget {
  const CollarFenceEditorTarget();
  const factory CollarFenceEditorTarget.create() = CollarFenceEditorCreate;
  const factory CollarFenceEditorTarget.edit(String geofenceId) =
      CollarFenceEditorEdit;
}

final class CollarFenceEditorCreate extends CollarFenceEditorTarget {
  const CollarFenceEditorCreate();
}

final class CollarFenceEditorEdit extends CollarFenceEditorTarget {
  const CollarFenceEditorEdit(this.geofenceId);
  final String geofenceId;
}

/// 只放**值语义且稳定**的字段：`homePets` 每次首页刷新都是新实例，放进
/// family key 会让围栏 provider 反复重建、把已加载的围栏与编辑态清零。
typedef CollarFenceArgs = ({
  String deviceId,
  String petId,
  String license,
  bool canManage,
});

final class CollarFenceState {
  const CollarFenceState({
    this.areas = const <CollarFenceArea>[],
    this.loading = false,
    this.loadError,
    this.togglingGeofenceId,
    this.center = collarAmapFallbackLatLng,
    this.rawGeofences = const <Geofence>[],
    this.fenceNameLabelBytes = const <String, Uint8List>{},
    this.editorTarget,
    this.editorMode = CollarFenceMode.radius,
    this.editorRadius = collarFenceDefaultRadiusMeters,
    this.editorRadiusCenter = collarAmapFallbackLatLng,
    this.editorPoints = const <GeoPoint>[],
    this.editorName = '',
    this.editorLoading = false,
    this.editorLoadError,
    this.nameDialogVisible = false,
    this.nameError,
    this.saving = false,
    this.deleting = false,
    this.petPinIconBytes,
    this.vertexIconBytes,
    this.iconResolved = false,
    this.noticeSequence = 0,
    this.notice,
    this.noticeKind = CollarFenceNoticeKind.info,
  });

  final List<CollarFenceArea> areas;
  final bool loading;
  final String? loadError;
  final String? togglingGeofenceId;

  /// 围栏地图中心：设备（宠物项圈）最后一次 GPS → 手机定位 → 北京天安门
  /// 兜底。新增围栏的初始镜头直接用它。
  final LatLng center;
  final List<Geofence> rawGeofences;

  /// 预览地图每个围栏的名字标签位图（geofenceId -> PNG 字节），
  /// 由围栏加载后按名字与围栏色渲染，供预览页 marker 使用。
  final Map<String, Uint8List> fenceNameLabelBytes;

  final CollarFenceEditorTarget? editorTarget;
  final CollarFenceMode editorMode;
  final double editorRadius;
  final LatLng editorRadiusCenter;
  final List<GeoPoint> editorPoints;
  final String editorName;
  final bool editorLoading;
  final String? editorLoadError;
  final bool nameDialogVisible;
  final String? nameError;
  final bool saving;
  final bool deleting;
  final Uint8List? petPinIconBytes;
  final Uint8List? vertexIconBytes;
  final bool iconResolved;
  final int noticeSequence;
  final String? notice;

  /// [notice] 的类型（值）：编辑页据此决定是否自动返回，避免比较展示文案。
  final CollarFenceNoticeKind noticeKind;

  static const Object _unset = Object();

  CollarFenceState copyWith({
    List<CollarFenceArea>? areas,
    bool? loading,
    Object? loadError = _unset,
    Object? togglingGeofenceId = _unset,
    LatLng? center,
    List<Geofence>? rawGeofences,
    Map<String, Uint8List>? fenceNameLabelBytes,
    Object? editorTarget = _unset,
    CollarFenceMode? editorMode,
    double? editorRadius,
    LatLng? editorRadiusCenter,
    List<GeoPoint>? editorPoints,
    String? editorName,
    bool? editorLoading,
    Object? editorLoadError = _unset,
    bool? nameDialogVisible,
    Object? nameError = _unset,
    bool? saving,
    bool? deleting,
    Object? petPinIconBytes = _unset,
    Object? vertexIconBytes = _unset,
    bool? iconResolved,
    int? noticeSequence,
    String? notice,
    CollarFenceNoticeKind? noticeKind,
  }) {
    return CollarFenceState(
      areas: areas ?? this.areas,
      loading: loading ?? this.loading,
      loadError: identical(loadError, _unset)
          ? this.loadError
          : loadError as String?,
      togglingGeofenceId: identical(togglingGeofenceId, _unset)
          ? this.togglingGeofenceId
          : togglingGeofenceId as String?,
      center: center ?? this.center,
      rawGeofences: rawGeofences ?? this.rawGeofences,
      fenceNameLabelBytes: fenceNameLabelBytes ?? this.fenceNameLabelBytes,
      editorTarget: identical(editorTarget, _unset)
          ? this.editorTarget
          : editorTarget as CollarFenceEditorTarget?,
      editorMode: editorMode ?? this.editorMode,
      editorRadius: editorRadius ?? this.editorRadius,
      editorRadiusCenter: editorRadiusCenter ?? this.editorRadiusCenter,
      editorPoints: editorPoints ?? this.editorPoints,
      editorName: editorName ?? this.editorName,
      editorLoading: editorLoading ?? this.editorLoading,
      editorLoadError: identical(editorLoadError, _unset)
          ? this.editorLoadError
          : editorLoadError as String?,
      nameDialogVisible: nameDialogVisible ?? this.nameDialogVisible,
      nameError: identical(nameError, _unset)
          ? this.nameError
          : nameError as String?,
      saving: saving ?? this.saving,
      deleting: deleting ?? this.deleting,
      petPinIconBytes: identical(petPinIconBytes, _unset)
          ? this.petPinIconBytes
          : petPinIconBytes as Uint8List?,
      vertexIconBytes: identical(vertexIconBytes, _unset)
          ? this.vertexIconBytes
          : vertexIconBytes as Uint8List?,
      iconResolved: iconResolved ?? this.iconResolved,
      noticeSequence: noticeSequence ?? this.noticeSequence,
      notice: notice ?? this.notice,
      noticeKind: noticeKind ?? this.noticeKind,
    );
  }
}

Future<({Uint8List? petPin, Uint8List? vertex})> loadFenceEditorIcons({
  required double pixelRatio,
  required Uint8List? avatarBytes,
}) async {
  final petPin = await renderPetLocationPinIcon(
    pixelRatio: pixelRatio,
    avatarBytes: avatarBytes,
  );
  final vertex = await renderFenceVertexIcon(pixelRatio: pixelRatio);
  return (petPin: petPin, vertex: vertex);
}

/// 围栏失败提示（围栏 controller 口径）。
///
/// 映射表本身是**值 → 文案**：调用点按 `serverCode` / `failure.kind` 取目录成员，
/// [messages] 缺省为中文目录（与改造前逐字一致）。
String _presentFenceFailure(
  DeviceFailure failure, {
  DeviceMessageCatalog messages = const DeviceMessageCatalog.chinese(),
}) {
  return switch (failure.serverCode) {
    'DEVICE_TYPE_MISMATCH' => messages.collarFenceTypeMismatch,
    'DEVICE_ACCESS_DENIED' => messages.collarFencePermissionDenied,
    'DEVICE_NOT_FOUND' => messages.collarFenceDeviceMissing,
    'DEVICE_RESOURCE_NOT_FOUND' => messages.collarFenceMissing,
    'DEVICE_STATE_CONFLICT' => messages.collarFenceLimitReached,
    'DEVICE_IDEMPOTENCY_CONFLICT' => messages.collarFenceConflict,
    'DEVICE_DEPENDENCY_FAILED' => messages.collarFenceUnavailable,
    // 围栏名称命中内容安全词表（2026-11-17）：与本地预检同一句；
    // 客户端已经拦住时这条只是旧包 / 词库未覆盖时的兜底。
    'DEVICE_GEOFENCE_NAME_SENSITIVE' => messages.collarFenceNameSensitive,
    _ => switch (failure.kind) {
      DeviceFailureKind.unauthenticated => messages.collarFenceAuthExpired,
      DeviceFailureKind.permissionDenied =>
        messages.collarFencePermissionDenied,
      DeviceFailureKind.notFound => messages.collarFenceMissing,
      DeviceFailureKind.validation => messages.collarFenceInvalidParams,
      DeviceFailureKind.conflict => messages.collarFenceStateChanged,
      DeviceFailureKind.timeout ||
      DeviceFailureKind.connection => messages.collarFenceNetworkError,
      DeviceFailureKind.serviceUnavailable => messages.collarFenceUnavailable,
      DeviceFailureKind.contract => messages.collarFenceDataUnavailable,
      _ => messages.collarFenceActionFailed,
    },
  };
}

/// 围栏「最近更新」时间：同日走「今天 HH:mm」，否则走纯数字日期（无需翻译）。
String _formatFenceUpdated(
  DateTime time, {
  DeviceMessageCatalog messages = const DeviceMessageCatalog.chinese(),
}) {
  final local = time.toLocal();
  final now = DateTime.now();
  final sameDay =
      local.year == now.year &&
      local.month == now.month &&
      local.day == now.day;
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  if (sameDay) return messages.collarFenceUpdatedToday('$hour:$minute');
  return '${local.year}/${local.month.toString().padLeft(2, '0')}/'
      '${local.day.toString().padLeft(2, '0')} $hour:$minute';
}

final class CollarFenceControllerNotifier extends Notifier<CollarFenceState> {
  CollarFenceControllerNotifier(this.args);

  final CollarFenceArgs args;

  /// 当前语言目录（提示 / 失败文案 / 时间格式统一从这里取）。
  DeviceMessageCatalog get _messages => ref.read(deviceMessagesProvider);

  GeofenceRepository? _repository;
  final Map<String, String> _toggleIdempotencyKeys = <String, String>{};
  String? _saveIdempotencyKey;
  String? _deleteIdempotencyKey;
  String? _editingGeofenceId;
  RequestCancellation? _cancellation;
  double? _pixelRatio;
  bool _loadedOnce = false;
  bool _iconStarted = false;
  bool _disposed = false;

  GeofenceRepository get _geofenceRepository {
    final cached = _repository;
    if (cached != null) return cached;
    final repository =
        ref.read(deviceRepositoryProvider) ?? const PreviewDeviceRepository();
    return _repository = collarGeofenceRepository(repository);
  }

  @override
  CollarFenceState build() {
    ref.onDispose(() {
      _disposed = true;
      _cancellation?.cancel();
    });
    return const CollarFenceState();
  }

  void initialize({required double pixelRatio}) {
    if (_loadedOnce) return;
    _loadedOnce = true;
    _pixelRatio = pixelRatio;
    scheduleMicrotask(() {
      unawaited(_loadGeofences());
      unawaited(_loadDeviceCenter());
      unawaited(_loadIcons(pixelRatio: pixelRatio));
    });
  }

  Future<void> _loadIcons({required double pixelRatio}) async {
    if (_iconStarted) return;
    _iconStarted = true;
    // 只凭 petId 取缩略图：失败返回 null，围栏编辑器回退默认大头针。
    final avatarBytes = await ref
        .read(petAvatarThumbRepositoryProvider)
        .bytesFor(args.petId);
    if (_disposed) return;
    final icons = await loadFenceEditorIcons(
      pixelRatio: pixelRatio,
      avatarBytes: avatarBytes,
    );
    if (_disposed) return;
    state = state.copyWith(
      petPinIconBytes: icons.petPin,
      vertexIconBytes: icons.vertex,
      iconResolved: true,
    );
  }

  Future<void> loadGeofences() => _loadGeofences();

  Future<void> _loadGeofences() async {
    state = state.copyWith(loading: true, loadError: null);
    final result = await _geofenceRepository.getGeofences(
      deviceId: args.deviceId,
    );
    if (_disposed) return;
    state = state.copyWith(loading: false);
    switch (result) {
      case DeviceSucceeded<List<Geofence>>(:final value):
        state = state.copyWith(
          rawGeofences: List<Geofence>.of(value),
          areas: value.map(_areaFromGeofence).toList(growable: false),
        );
        final labels = await _renderFenceNameLabels(value);
        if (_disposed) return;
        state = state.copyWith(fenceNameLabelBytes: labels);
      case DeviceFailed<List<Geofence>>(:final failure):
        state = state.copyWith(
          loadError: _presentFenceFailure(failure, messages: _messages),
        );
    }
  }

  /// 预览地图围栏名字标签：纯黑色小号文字居中显示；未初始化像素密度
  /// 或渲染失败时返回空表，预览页回退到顶点圆点兜底。
  Future<Map<String, Uint8List>> _renderFenceNameLabels(
    List<Geofence> fences,
  ) async {
    final labels = <String, Uint8List>{};
    for (final fence in fences) {
      if (fence.geofenceId.isEmpty) continue;
      final bytes = await _renderFenceNameLabel(fence);
      if (bytes != null) {
        labels[fence.geofenceId] = bytes;
      }
    }
    return labels.isEmpty
        ? const <String, Uint8List>{}
        : Map.unmodifiable(labels);
  }

  /// 渲染单个围栏的黑色名字文字位图；未初始化像素密度或渲染失败返回 null。
  Future<Uint8List?> _renderFenceNameLabel(Geofence fence) async {
    if (_pixelRatio case final ratio?) {
      try {
        return await renderFenceNameTextIcon(
          name: fence.name,
          pixelRatio: ratio,
        );
      } on Object {
        return null;
      }
    }
    return null;
  }

  Future<void> _loadDeviceCenter() async {
    final repository = ref.read(deviceRepositoryProvider);
    if (repository == null) return;
    final position = await DeviceMapPositionResolver(
      deviceRepository: repository,
    ).resolve(args.license);
    // 设备上报 / 手机定位都拿不到时，center 保持默认的北京天安门兜底
    // （`collarAmapFallbackLatLng`）；新增围栏的初始镜头因此落到那里。
    if (_disposed || position == null || !position.isValid) return;
    final resolved = LatLng(position.latitude, position.longitude);
    // 编辑已有围栏时圆心由 _loadGeofence 从服务端几何恢复，
    // 设备定位只服务围栏编辑页（地图初始视野 / 宠物大头针）；
    // 预览页已改为只按围栏范围取景，不再读取这里的设备位置。
    final isEditing = state.editorTarget is CollarFenceEditorEdit;
    state = state.copyWith(
      center: resolved,
      editorRadiusCenter: isEditing ? null : resolved,
    );
  }

  CollarFenceArea _areaFromGeofence(Geofence geofence) {
    return CollarFenceArea(
      geofenceId: geofence.geofenceId,
      name: geofence.name,
      mode: geofence.geometry.type == GeofenceGeometryType.circle
          ? CollarFenceMode.radius
          : CollarFenceMode.custom,
      radius: geofence.geometry.radiusMeters.toDouble(),
      enabled: geofence.enabled,
      updated: _formatFenceUpdated(geofence.updatedAt, messages: _messages),
      points: List<GeoPoint>.of(geofence.geometry.points),
    );
  }

  void openCreate() {
    _editingGeofenceId = null;
    _saveIdempotencyKey = null;
    _deleteIdempotencyKey = null;
    state = state.copyWith(
      editorTarget: const CollarFenceEditorTarget.create(),
      editorMode: CollarFenceMode.radius,
      editorRadius: collarFenceDefaultRadiusMeters,
      // 新建半径围栏默认以宠物/设备位置为圆心，之后可点地图任意位置调整。
      editorRadiusCenter: state.center,
      editorPoints: const <GeoPoint>[],
      // 新围栏的默认草稿名按当前语言取（中文仍是「安全围栏」，逐字不变）。
      editorName: _messages.collarFenceTitle,
      editorLoading: false,
      editorLoadError: null,
      nameDialogVisible: false,
      nameError: null,
      saving: false,
      deleting: false,
    );
  }

  void openEdit(String geofenceId) {
    _editingGeofenceId = geofenceId;
    _saveIdempotencyKey = null;
    _deleteIdempotencyKey = null;
    state = state.copyWith(
      editorTarget: CollarFenceEditorTarget.edit(geofenceId),
      editorMode: CollarFenceMode.radius,
      editorRadius: collarFenceDefaultRadiusMeters,
      editorRadiusCenter: state.center,
      editorPoints: const <GeoPoint>[],
      editorName: '',
      editorLoading: true,
      editorLoadError: null,
      nameDialogVisible: false,
      nameError: null,
      saving: false,
      deleting: false,
    );
    unawaited(_loadGeofence(geofenceId));
  }

  Future<void> _loadGeofence(String geofenceId) async {
    final result = await _geofenceRepository.getGeofence(
      deviceId: args.deviceId,
      geofenceId: geofenceId,
    );
    if (_disposed) return;
    state = state.copyWith(editorLoading: false);
    switch (result) {
      case DeviceSucceeded<Geofence>(:final value):
        final geometry = value.geometry;
        final center = geometry.center;
        state = state.copyWith(
          editorMode: geometry.type == GeofenceGeometryType.circle
              ? CollarFenceMode.radius
              : CollarFenceMode.custom,
          editorRadius: clampCollarFenceRadius(
            geometry.radiusMeters.toDouble(),
          ),
          editorPoints: List<GeoPoint>.of(geometry.points),
          editorName: value.name,
          editorRadiusCenter:
              geometry.type == GeofenceGeometryType.circle &&
                  center.latitude.abs() <= 90 &&
                  center.longitude.abs() <= 180
              ? LatLng(center.latitude, center.longitude)
              : state.editorRadiusCenter,
        );
        final labelBytes = await _renderFenceNameLabel(value);
        if (_disposed) return;
        if (value.geofenceId.isNotEmpty && labelBytes != null) {
          final labels = Map<String, Uint8List>.of(state.fenceNameLabelBytes);
          labels[value.geofenceId] = labelBytes;
          state = state.copyWith(fenceNameLabelBytes: Map.unmodifiable(labels));
        }
      case DeviceFailed<Geofence>(:final failure):
        state = state.copyWith(
          editorLoadError: _presentFenceFailure(failure, messages: _messages),
        );
    }
  }

  void closeEditor() {
    _editingGeofenceId = null;
    _saveIdempotencyKey = null;
    _deleteIdempotencyKey = null;
    state = state.copyWith(
      editorTarget: null,
      editorName: '',
      nameDialogVisible: false,
      nameError: null,
      saving: false,
      deleting: false,
    );
    unawaited(_loadGeofences());
  }

  Future<void> toggleGeofence(CollarFenceArea area) async {
    if (state.togglingGeofenceId != null || !args.canManage) {
      return;
    }
    final nextEnabled = !area.enabled;
    final idempotencyKey = _toggleIdempotencyKeys.putIfAbsent(
      area.geofenceId,
      () => SecureUuidV7Generator().generate(),
    );
    state = state.copyWith(togglingGeofenceId: area.geofenceId);
    final result = await _geofenceRepository.setGeofenceEnabled(
      deviceId: args.deviceId,
      geofenceId: area.geofenceId,
      enabled: nextEnabled,
      idempotencyKey: idempotencyKey,
    );
    if (_disposed) return;
    state = state.copyWith(togglingGeofenceId: null);
    switch (result) {
      case DeviceSucceeded<GeofenceToggleResult>(:final value):
        state = state.copyWith(
          areas: state.areas
              .map(
                (item) => item.geofenceId == value.geofenceId
                    ? item.copyWith(
                        enabled: value.enabled,
                        updated: _formatFenceUpdated(
                          value.updatedAt,
                          messages: _messages,
                        ),
                      )
                    : item,
              )
              .toList(growable: false),
        );
        _toggleIdempotencyKeys.remove(value.geofenceId);
        _notify(
          value.enabled
              ? _messages.collarFenceEnabledNotice
              : _messages.collarFenceDisabledNotice,
        );
      case DeviceFailed<GeofenceToggleResult>(:final failure):
        _notify(_presentFenceFailure(failure, messages: _messages));
    }
  }

  /// 点地图添加自定义顶点 / 移动半径圆心，返回本次点按是否真正生效。
  /// 自定义模式顶点达到 [collarFenceMaxPolygonPoints] 上限时忽略并返回 false。
  bool tapMap(NativeLatLng position) {
    if (!args.canManage) return false;
    if (state.editorMode == CollarFenceMode.radius) {
      state = state.copyWith(
        editorRadiusCenter: LatLng(position.latitude, position.longitude),
      );
      return true;
    }
    if (state.editorMode != CollarFenceMode.custom) return false;
    if (state.editorPoints.length >= collarFenceMaxPolygonPoints) {
      return false;
    }
    state = state.copyWith(
      editorPoints: [
        ...state.editorPoints,
        GeoPoint(latitude: position.latitude, longitude: position.longitude),
      ],
    );
    return true;
  }

  void handleMarkerDragEnd(NativeMarkerDragEnd end) {
    if (!args.canManage) return;
    if (state.editorMode == CollarFenceMode.radius &&
        end.id == 'fence-radius-center') {
      state = state.copyWith(
        editorRadiusCenter: LatLng(end.latitude, end.longitude),
      );
      return;
    }
    if (state.editorMode != CollarFenceMode.custom) {
      return;
    }
    const prefix = 'fence-point-';
    if (!end.id.startsWith(prefix)) {
      return;
    }
    final index = int.tryParse(end.id.substring(prefix.length));
    if (index == null || index < 0 || index >= state.editorPoints.length) {
      return;
    }
    final next = List<GeoPoint>.of(state.editorPoints);
    next[index] = GeoPoint(latitude: end.latitude, longitude: end.longitude);
    state = state.copyWith(editorPoints: next);
  }

  void handleMarkerTap(String markerId) {
    if (!args.canManage || state.editorMode != CollarFenceMode.custom) return;
    const prefix = 'fence-point-';
    if (!markerId.startsWith(prefix)) {
      return;
    }
    final index = int.tryParse(markerId.substring(prefix.length));
    if (index == null || index < 0 || index >= state.editorPoints.length) {
      return;
    }
    final next = List<GeoPoint>.of(state.editorPoints)..removeAt(index);
    state = state.copyWith(editorPoints: next);
  }

  void changeMode(CollarFenceMode next) {
    if (next == state.editorMode) return;
    state = state.copyWith(
      editorMode: next,
      editorPoints: next == CollarFenceMode.custom
          ? const <GeoPoint>[]
          : state.editorPoints,
      editorRadius: next == CollarFenceMode.radius
          ? collarFenceDefaultRadiusMeters
          : state.editorRadius,
    );
  }

  void setRadius(double value) {
    // 安全半径上限（目前 2 公里）在这里收敛：滑块区间与 state 同口径，
    // 任何调用方（拖滑块 / 后续新增入口）都无法写出越界半径。
    state = state.copyWith(editorRadius: clampCollarFenceRadius(value));
  }

  void resetEditor() {
    state = state.copyWith(
      editorRadius: state.editorMode == CollarFenceMode.radius
          ? collarFenceDefaultRadiusMeters
          : state.editorRadius,
      editorPoints: state.editorMode == CollarFenceMode.custom
          ? const <GeoPoint>[]
          : state.editorPoints,
    );
  }

  /// 命名弹层确认后同步编辑名称，避免后续异步状态回写覆盖用户输入。
  void updateEditorName(String name) {
    state = state.copyWith(editorName: name, nameError: null);
  }

  GeofenceGeometry _draftGeometry() {
    if (state.editorMode == CollarFenceMode.radius) {
      final radiusCenter = state.editorRadiusCenter;
      return GeofenceGeometry(
        type: GeofenceGeometryType.circle,
        center: GeoPoint(
          latitude: radiusCenter.latitude,
          longitude: radiusCenter.longitude,
        ),
        radiusMeters: state.editorRadius.round(),
      );
    }
    final points = state.editorPoints;
    final center = points.isEmpty
        ? const GeoPoint(latitude: 31.2320, longitude: 121.4750)
        : GeoPoint(
            latitude:
                points.map((point) => point.latitude).reduce((a, b) => a + b) /
                points.length,
            longitude:
                points.map((point) => point.longitude).reduce((a, b) => a + b) /
                points.length,
          );
    return GeofenceGeometry(
      type: GeofenceGeometryType.polygon,
      center: center,
      points: List<GeoPoint>.of(points),
    );
  }

  Future<void> save(String rawName) async {
    if (state.saving || !args.canManage) return;
    final name = rawName.trim();
    if (name.isEmpty) {
      state = state.copyWith(
        nameError: _messages.collarFenceNameRequiredNotice,
      );
      return;
    }
    // 围栏名称是公开展示的 UGC：命中内容安全词库时就地提示、留在编辑态，**不发请求**。
    // 词库与宠物昵称 / 专属形象名字同一份（`data/content_safety.dart`）；
    // 服务端 `device_rpc` 会用同一套词表独立判定。
    if (shortNameContainsSensitive(name)) {
      state = state.copyWith(nameError: _messages.collarFenceNameSensitive);
      return;
    }
    final geometry = _draftGeometry();
    if (geometry.type == GeofenceGeometryType.polygon &&
        collarPolygonAreaSquareMeters(geometry.points) <
            collarFenceMinPolygonAreaMeters) {
      final radius = math.sqrt(
        collarPolygonAreaSquareMeters(geometry.points) / math.pi,
      );
      state = state.copyWith(
        nameError: _messages.collarFenceTooSmallNotice(radius.round()),
      );
      return;
    }
    final idempotencyKey = _saveIdempotencyKey ??= SecureUuidV7Generator()
        .generate();
    state = state.copyWith(saving: true, nameError: null);
    final result = await _geofenceRepository.saveGeofence(
      input: GeofenceSaveInput(
        geofenceId: _editingGeofenceId,
        deviceId: args.deviceId,
        name: name,
        enabled: true,
        geometry: geometry,
      ),
      idempotencyKey: idempotencyKey,
    );
    if (_disposed) return;
    state = state.copyWith(saving: false);
    switch (result) {
      case DeviceSucceeded<Geofence>():
        _notify(
          _messages.collarFenceSavedNotice,
          kind: CollarFenceNoticeKind.saved,
        );
        closeEditor();
      case DeviceFailed<Geofence>(:final failure):
        state = state.copyWith(
          nameError: _presentFenceFailure(failure, messages: _messages),
        );
    }
  }

  Future<void> delete() async {
    if (state.deleting || !args.canManage) return;
    final idempotencyKey = _deleteIdempotencyKey ??= SecureUuidV7Generator()
        .generate();
    state = state.copyWith(deleting: true);
    final geofenceId = _editingGeofenceId;
    if (geofenceId == null) return;
    final result = await _geofenceRepository.deleteGeofence(
      deviceId: args.deviceId,
      geofenceId: geofenceId,
      idempotencyKey: idempotencyKey,
    );
    if (_disposed) return;
    state = state.copyWith(deleting: false);
    switch (result) {
      case DeviceSucceeded<GeofenceDeleteResult>():
        _notify(
          _messages.collarFenceDeletedNotice,
          kind: CollarFenceNoticeKind.deleted,
        );
        closeEditor();
      case DeviceFailed<GeofenceDeleteResult>(:final failure):
        _notify(_presentFenceFailure(failure, messages: _messages));
    }
  }

  void _notify(
    String message, {
    CollarFenceNoticeKind kind = CollarFenceNoticeKind.info,
  }) {
    state = state.copyWith(
      noticeSequence: state.noticeSequence + 1,
      notice: message,
      noticeKind: kind,
    );
  }
}

final collarFenceStateProvider = NotifierProvider.autoDispose
    .family<
      CollarFenceControllerNotifier,
      CollarFenceState,
      (Object, CollarFenceArgs)
    >((key) => CollarFenceControllerNotifier(key.$2));
