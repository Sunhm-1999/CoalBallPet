// ignore_for_file: unused_element, unused_field, unused_element_parameter, prefer_final_fields

import 'dart:async';
import 'dart:math' as math;
import '../native_amap/native_amap_models.dart';
import '../native_amap/native_amap_controller.dart';
import '../native_amap/native_amap_widget.dart';
import '../native_amap/native_amap_zoom.dart';
import 'package:csp_amap_flutter_map/base/csp_amap_flutter_base.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:csp_amap_flutter_map/csp_amap_flutter_map.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../device/geofence_overlays.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../home/home_models.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/comic_icon.dart';
import '../widgets/furball_confirm_dialog.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_switch.dart';
import '../widgets/pet_sticker_icon.dart';
import '../widgets/maoqiu_orb_empty_state.dart';
import 'devices_common.dart';
import 'devices_collar_common.dart';
import 'devices_collar_fence_controller_notifier.dart';
import 'devices_collar_maps.dart';

import '../theme/pet_typography.dart';

typedef _CollarFenceMode = CollarFenceMode;
typedef _CollarFenceArea = CollarFenceArea;
typedef _FenceEditorTarget = CollarFenceEditorTarget;
typedef _FenceEditorCreateTarget = CollarFenceEditorCreate;
typedef _FenceEditorEditTarget = CollarFenceEditorEdit;

/// 围栏失败提示（围栏管理页口径）。
///
/// 映射表是**值 → 文案**：[messages] 缺省为中文目录（与改造前逐字一致），
/// 调用点按当前语言传入 `ref.read(deviceMessagesProvider)`。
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
    'DEVICE_REQUEST_FIELD_INVALID' => messages.collarFenceSaveInvalidRequest,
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

class _FenceEditorMap extends ConsumerStatefulWidget {
  const _FenceEditorMap({
    super.key,
    required this.polygons,
    required this.circles,
    required this.markers,
    required this.iconResolved,
    required this.center,
    this.onMapTap,
    this.onMarkerTap,
    this.onMarkerDragEnd,
    this.initialFitBounds,
    this.refitBounds,
    this.fitZoom,
    this.fitBoundsPadding = 90,
    this.freezeFrame,
    this.restoreCamera,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final Set<NativePolygon> polygons;
  final Set<NativeCircle> circles;
  final Set<NativeMarker> markers;
  final bool iconResolved;
  final LatLng center;
  final ValueChanged<NativeLatLng>? onMapTap;
  final ValueChanged<String>? onMarkerTap;
  final ValueChanged<NativeMarkerDragEnd>? onMarkerDragEnd;

  /// 地图**创建**时的取景范围（可含「编辑草稿的中心」，只在创建时读一次）：
  /// 无已保存围栏时以编辑中心为中心的默认视野。
  final (NativeLatLng, NativeLatLng)? initialFitBounds;

  /// **补取景**范围：只由「已保存围栏列表」与「设备位置」决定。
  ///
  /// 草稿编辑（点地图改圆心 / 加自定义顶点 / 拖安全半径滑块）**不得**改变它，
  /// 因此不会在编辑过程中移动相机——用户口径 2026-10-13：点地图时地图不动、
  /// 比例尺不变，除非用户自己拖拽或缩放。只有列表异步加载完成、设备位置解析
  /// 完成这类「本次编辑的初始依据发生变化」时才补一次取景。
  final (NativeLatLng, NativeLatLng)? refitBounds;

  /// 已算好的目标缩放级别（预览页 / 新建页专用）：非空时取景走
  /// `moveTo(中心, zoom: fitZoom)`，不再让原生 `moveToBounds` 二次决定缩放。
  ///
  /// 为什么需要它：预览页要给「全部围栏装不下一个城市级视野」加下限，
  /// 新建页要固定在一个适合放围栏的 16.5 档；而 `moveToBounds` 只会取
  /// 「最大可能缩放」，没有下限 / 固定档参数。编辑页仍传 null，保持原来的
  /// 动态 fit 口径。
  final double? fitZoom;

  /// moveToBounds 的屏幕边距（原生像素），越大围栏显示越小。
  final double fitBoundsPadding;

  /// 名称输入框聚焦期间的地图冻结帧：非空时用该静态帧替代活动平台视图，
  /// 键盘弹出与输入期间不再有原生地图参与每帧合成。
  final ImageProvider? freezeFrame;

  /// 冻结前记录的相机位置；解冻重建地图后先复位到该位置再交还交互。
  final NativeCameraPosition? restoreCamera;

  /// 展示文案目录（地图加载占位 / 标注名）。
  final DeviceMessageCatalog messages;

  @override
  ConsumerState<_FenceEditorMap> createState() => _FenceEditorMapState();
}

class _FenceEditorMapState extends ConsumerState<_FenceEditorMap> {
  NativeAmapController? _controller;
  ImageProvider? _restoringFrame;

  /// 值比较两个取景范围，避免围栏数据加载/点位编辑触发无意义的重复取景。
  bool _sameFenceBounds(
    (NativeLatLng, NativeLatLng)? first,
    (NativeLatLng, NativeLatLng)? second,
  ) {
    if (first == null || second == null) return first == second;
    return first.$1.latitude == second.$1.latitude &&
        first.$1.longitude == second.$1.longitude &&
        first.$2.latitude == second.$2.latitude &&
        first.$2.longitude == second.$2.longitude;
  }

  Future<void> _fitToBounds((NativeLatLng, NativeLatLng) bounds) async {
    final controller = _controller;
    if (controller == null) return;
    try {
      await WidgetsBinding.instance.endOfFrame;
      final zoom = widget.fitZoom;
      if (zoom != null) {
        // 预览页的目标 zoom 由 Dart 侧算好（含城市级下限），直接落位；
        // `moveToBounds` 没有下限参数，会一路缩到装下全部围栏。
        await controller.moveTo(_fenceBoundsCenter(bounds), zoom: zoom);
      } else {
        await controller.moveToBounds(
          bounds.$1,
          bounds.$2,
          padding: widget.fitBoundsPadding,
        );
      }
    } on Object {
      // 地图已随冻结帧卸载时忽略补取景，解冻后 onMapCreated 会重新取景。
    }
  }

  @override
  void didUpdateWidget(covariant _FenceEditorMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final enteredFreeze =
        oldWidget.freezeFrame == null && widget.freezeFrame != null;
    final exitedFreeze =
        oldWidget.freezeFrame != null && widget.freezeFrame == null;
    if (enteredFreeze) {
      _restoringFrame = null;
    } else if (exitedFreeze) {
      // 解冻后平台视图重建期间继续用冻结帧盖住地图区域，避免闪白；
      // 地图创建并恢复相机后再移除。
      _restoringFrame = oldWidget.freezeFrame;
    }
    // 围栏列表异步加载完成、设备位置解析完成时补一次取景，保证新建/编辑
    // 围栏的默认视野覆盖全部已保存围栏。
    //
    // 只比较 [refitBounds]（草稿无关）而**不**比较 [initialFitBounds]：点地图
    // 改圆心 / 加顶点 / 拖半径都会改变后者，若拿来判断就会出现「点一下地图
    // 画面自己跳一下」。
    final boundsChanged = !_sameFenceBounds(
      oldWidget.refitBounds,
      widget.refitBounds,
    );
    // [fitZoom] 由预览页按视口重算，视口变化时要一起补取景；用 0.01 档的
    // 容差避免浮点尾数触发无意义的镜头动画。
    final zoomChanged =
        (oldWidget.fitZoom == null) != (widget.fitZoom == null) ||
        (oldWidget.fitZoom != null &&
            widget.fitZoom != null &&
            (oldWidget.fitZoom! - widget.fitZoom!).abs() > 0.01);
    if (boundsChanged || zoomChanged) {
      final bounds = widget.refitBounds;
      if (bounds != null) unawaited(_fitToBounds(bounds));
    }
  }

  /// 截取当前实时地图作为冻结帧，并记录相机位置。
  /// 平台视图尚未就绪或原生不支持截屏时返回 null（调用方按不冻结处理）。
  Future<({Uint8List? frame, NativeCameraPosition? camera})?>
  captureFreezeState() async {
    final controller = _controller;
    if (controller == null) return null;
    try {
      final frame = await controller.captureScreenShot().timeout(
        const Duration(seconds: 2),
      );
      final camera = await controller.currentCameraPosition().timeout(
        const Duration(seconds: 2),
      );
      if (frame == null || camera == null) return null;
      return (frame: frame, camera: camera);
    } on Object {
      return null;
    }
  }

  Widget _buildFreezeFrame(ImageProvider provider) {
    return ColoredBox(
      color: collarCareMapColor,
      child: Image(image: provider, fit: BoxFit.cover),
    );
  }

  @override
  Widget build(BuildContext context) {
    final freezeFrame = widget.freezeFrame;
    if (freezeFrame != null) {
      return _buildFreezeFrame(freezeFrame);
    }
    final liveMap = _buildLiveMap(context);
    final restoringFrame = _restoringFrame;
    if (restoringFrame != null) {
      return Stack(
        fit: StackFit.expand,
        children: [liveMap, _buildFreezeFrame(restoringFrame)],
      );
    }
    return liveMap;
  }

  Widget _buildLiveMap(BuildContext context) {
    // 测试环境 / 非移动端不建地图；地图能力关闭时同样走静态预览，
    // 不初始化高德 SDK、不挂 PlatformView。
    if (!collarShouldUseAmap || !ref.watch(mapEnabledProvider)) {
      return const ColoredBox(
        color: collarCareMapColor,
        child: RepaintBoundary(
          child: CustomPaint(painter: CollarMapPainter(tall: true)),
        ),
      );
    }
    if (!widget.iconResolved) {
      // 整页围栏地图的占位与地图 / 轨迹两页同口径：插画 + 模糊的页面底。
      return CollarCardMapLoading(messages: widget.messages, backdrop: true);
    }
    AMapInitializer.init(context, apiKey: collarAmapApiKey);
    AMapInitializer.updatePrivacyAgree(collarAmapPrivacyStatement);
    return NativeAmapWidget(
      initialCameraPosition: NativeCameraPosition(
        target: NativeLatLng(widget.center.latitude, widget.center.longitude),
        // 预览页传已算好的目标 zoom（含城市级下限）；新建 / 编辑页沿用
        // 原来的 12，随后由 moveToBounds 动态取景。
        zoom: widget.fitZoom ?? 12,
      ),
      options: const NativeAmapOptions(
        buildingsEnabled: true,
        compassEnabled: false,
        labelsEnabled: true,
        scaleEnabled: true,
        rotateGesturesEnabled: true,
        scrollGesturesEnabled: true,
        tiltGesturesEnabled: false,
        touchPoiEnabled: true,
        trafficEnabled: true,
        zoomGesturesEnabled: true,
        myLocationEnabled: false,
        // 围栏页要拖围栏、拖地图：同样不限帧（原值 4 会把地图锁在 4fps）。
        // 口径见 `devices_collar_location.dart` 同名字段处的说明。
        renderFps: 0,
      ),
      polygons: widget.polygons,
      circles: widget.circles,
      markers: widget.markers,
      onMapTap: widget.onMapTap,
      onMarkerTap: widget.onMarkerTap,
      onMarkerDragEnd: widget.onMarkerDragEnd,
      onMapCreated: (controller) async {
        _controller = controller;
        try {
          final restoreCamera = widget.restoreCamera;
          if (restoreCamera != null) {
            await controller.moveTo(
              restoreCamera.target,
              zoom: restoreCamera.zoom,
              animated: false,
            );
          } else if (widget.fitZoom != null) {
            // 预览页：初始相机已经按同一个 zoom / 中心建好，不再二次取景
            // （否则会从首帧位置再动画一次）。
          } else if (widget.initialFitBounds case final bounds?) {
            // 只在创建时取景一次；此后草稿编辑不再移动相机。
            await _fitToBounds(bounds);
          }
        } on Object {
          // 恢复相机失败时保留地图默认视野，不影响后续交互。
        }
        if (mounted && _restoringFrame != null) {
          setState(() => _restoringFrame = null);
        }
      },
    );
  }
}

Set<NativePolygon> _buildFencePolygons({
  required List<Geofence> rawGeofences,
  String? excludeGeofenceId,
  required _CollarFenceMode mode,
  required List<GeoPoint> draftPoints,
  required Color draftColor,
}) {
  final result = <NativePolygon>{};
  for (final geofence in rawGeofences) {
    if (geofence.geofenceId == excludeGeofenceId) continue;
    if (geofence.geometry.type != GeofenceGeometryType.polygon ||
        geofence.geometry.points.length < 3) {
      continue;
    }
    final color = geofenceColorForId(geofence.geofenceId);
    result.add(
      NativePolygon(
        id: geofence.geofenceId,
        points: geofence.geometry.points
            .map((point) => NativeLatLng(point.latitude, point.longitude))
            .toList(growable: false),
        strokeWidth: 3,
        strokeColor: color,
        fillColor: color.withValues(alpha: 0.18),
      ),
    );
  }
  if (mode == _CollarFenceMode.custom && draftPoints.length >= 3) {
    result.add(
      NativePolygon(
        id: 'fence-draft',
        points: draftPoints
            .map((point) => NativeLatLng(point.latitude, point.longitude))
            .toList(growable: false),
        strokeWidth: 3,
        strokeColor: draftColor,
        fillColor: draftColor.withValues(alpha: 0.18),
      ),
    );
  }
  return result;
}

Set<NativeCircle> _buildFenceCircles({
  required List<Geofence> rawGeofences,
  String? excludeGeofenceId,
  required _CollarFenceMode mode,
  required LatLng draftCenter,
  required double draftRadius,
  required Color draftColor,
}) {
  final result = <NativeCircle>{};
  for (final geofence in rawGeofences) {
    if (geofence.geofenceId == excludeGeofenceId) continue;
    if (geofence.geometry.type != GeofenceGeometryType.circle) continue;
    final color = geofenceColorForId(geofence.geofenceId);
    result.add(
      NativeCircle(
        id: geofence.geofenceId,
        center: NativeLatLng(
          geofence.geometry.center.latitude,
          geofence.geometry.center.longitude,
        ),
        radiusMeters: geofence.geometry.radiusMeters.toDouble(),
        strokeWidth: 3,
        strokeColor: color,
        fillColor: color.withValues(alpha: 0.18),
      ),
    );
  }
  if (mode == _CollarFenceMode.radius) {
    result.add(
      NativeCircle(
        id: 'fence-draft',
        center: NativeLatLng(draftCenter.latitude, draftCenter.longitude),
        radiusMeters: draftRadius,
        strokeWidth: 3,
        strokeColor: draftColor,
        fillColor: draftColor.withValues(alpha: 0.18),
      ),
    );
  }
  return result;
}

Set<NativeMarker> _buildFenceMarkers({
  required _CollarFenceMode mode,
  required List<GeoPoint> points,
  required LatLng deviceCenter,
  required Uint8List? petPinIconBytes,
  required Uint8List? vertexIconBytes,
  required bool draggable,
  Uint8List? nameLabelBytes,
  LatLng? nameLabelCenter,
  DeviceMessageCatalog messages = const DeviceMessageCatalog.chinese(),
}) {
  final markers = <NativeMarker>{
    NativeMarker(
      id: 'fence-home',
      position: NativeLatLng(
        collarAmapHomePosition.latitude,
        collarAmapHomePosition.longitude,
      ),
      hue: 60,
      title: messages.collarFenceHomeMarker,
      clickable: false,
      zIndex: 1,
    ),
    NativeMarker(
      id: 'fence-pet-pin',
      position: NativeLatLng(deviceCenter.latitude, deviceCenter.longitude),
      iconBytes: petPinIconBytes,
      clickable: false,
      zIndex: 5,
    ),
  };
  // 编辑页围栏名字：黑色小字居中显示在围栏区域中心，不拦截地图手势。
  if (nameLabelBytes != null && nameLabelCenter != null) {
    markers.add(
      NativeMarker(
        id: 'fence-name-label',
        position: NativeLatLng(
          nameLabelCenter.latitude,
          nameLabelCenter.longitude,
        ),
        iconBytes: nameLabelBytes,
        anchor: const Offset(0.5, 0.5),
        clickable: false,
        zIndex: 2,
      ),
    );
  }
  if (mode == _CollarFenceMode.custom) {
    for (var index = 0; index < points.length; index++) {
      markers.add(
        NativeMarker(
          id: 'fence-point-$index',
          position: NativeLatLng(
            points[index].latitude,
            points[index].longitude,
          ),
          iconBytes: vertexIconBytes,
          // 顶点图标位图自带透明留白热区，锚点固定为底部中心，
          // 保证可见圆点位置与经纬度关系不变。
          anchor: const Offset(0.5, 1.0),
          draggable: draggable,
          clickable: true,
          zIndex: 3,
        ),
      );
    }
  }
  return markers;
}

/// 自定义围栏多边形顶点的平均点，作为名字文字标签的放置中心。
LatLng? _fencePointsCenter(List<GeoPoint> points) {
  if (points.isEmpty) return null;
  var lat = 0.0;
  var lng = 0.0;
  for (final point in points) {
    lat += point.latitude;
    lng += point.longitude;
  }
  return LatLng(lat / points.length, lng / points.length);
}

/// 自定义围栏底部弹层的剩余点位提示文案。
String _fencePointRemainingLabel(
  int pointCount, {
  DeviceMessageCatalog messages = const DeviceMessageCatalog.chinese(),
}) {
  final remaining = (collarFenceMaxPolygonPoints - pointCount).clamp(
    0,
    collarFenceMaxPolygonPoints,
  );
  return remaining == 0
      ? messages.collarFencePointsFull(collarFenceMaxPolygonPoints)
      : messages.collarFencePointsRemaining(remaining);
}

/// 自定义围栏底部弹层的点位计数（如 5/8）。
String _fencePointCountLabel(int pointCount) {
  final shown = pointCount.clamp(0, collarFenceMaxPolygonPoints);
  return '$shown/$collarFenceMaxPolygonPoints';
}

/// 围栏编辑器默认视野：以编辑中心为中心、单边 250 米（共约 500 米跨度）
/// 的方形范围。新建/编辑围栏时地图默认保持「500 米」缩放，不按围栏几何
/// 自动取景，避免小围栏被拉得过近、大围栏默认范围过大。
(NativeLatLng, NativeLatLng) _fenceEditorDefaultFitBounds(LatLng center) {
  const halfSpanMeters = 250.0;
  const latOffset = halfSpanMeters / 111320.0;
  final lngOffset =
      halfSpanMeters /
      (111320.0 *
          math.cos(center.latitude * math.pi / 180).abs().clamp(0.01, 1.0));
  return (
    NativeLatLng(center.latitude - latOffset, center.longitude - lngOffset),
    NativeLatLng(center.latitude + latOffset, center.longitude + lngOffset),
  );
}

/// 围栏编辑器取景范围：
/// - 已保存围栏非空时，取「全部已保存围栏」的合并范围，缩放随安全区域
///   设置的大小动态适配，保证所有围栏一屏可见；
/// - 一个安全围栏都没有设置时，回退为以 [fallbackCenter] 为中心的 500 米
///   默认视野。
///
/// 调用方用它算两件事：地图创建时的视野（[fallbackCenter] 传编辑草稿中心）
/// 与补取景范围（[fallbackCenter] 传设备位置，与草稿无关）。
(NativeLatLng, NativeLatLng) _fenceEditorFitBounds({
  required List<Geofence> rawGeofences,
  required LatLng fallbackCenter,
}) {
  final bounds = _fencePreviewFitBounds(rawGeofences);
  if (bounds != null) return bounds;
  return _fenceEditorDefaultFitBounds(fallbackCenter);
}

/// 围栏编辑器相机**补取景**范围：只吃「已保存围栏列表 + 设备位置」，
/// 与编辑草稿（半径圆心 / 自定义顶点 / 安全半径）无关。
///
/// 这是「点地图改圆心 / 加顶点 / 拖半径时地图与比例尺都不动」的机械契约：
/// 几何不变 → [_FenceEditorMap] 收到的 `refitBounds` 不变 → 不会触发
/// moveToBounds。草稿编辑带来的视野变化只走地图**创建**时的 initialFitBounds
/// （点地图之前的地图位置由用户手势决定）。回归锁在
/// `test/pages/devices_collar_fence_editor_test.dart`。
(NativeLatLng, NativeLatLng) fenceEditorRefitBounds(CollarFenceState state) =>
    _fenceEditorFitBounds(
      rawGeofences: state.rawGeofences,
      fallbackCenter: state.center,
    );

/// 把给定围栏（半径 + 自定义）的几何范围合并成一个 bounds。
///
/// 预览页的「城市级动态取景」与新建 / 编辑页的默认视野共用它；没有有效
/// 几何时返回 null。预览页拿到 bounds 后自行算 zoom（见
/// [_fencePreviewCamera]），以便给城市级视野加缩放下限。
(NativeLatLng, NativeLatLng)? _fencePreviewFitBounds(List<Geofence> geofences) {
  var minLat = double.infinity;
  var maxLat = double.negativeInfinity;
  var minLng = double.infinity;
  var maxLng = double.negativeInfinity;

  void include(double latitude, double longitude) {
    if (latitude < minLat) minLat = latitude;
    if (latitude > maxLat) maxLat = latitude;
    if (longitude < minLng) minLng = longitude;
    if (longitude > maxLng) maxLng = longitude;
  }

  for (final geofence in geofences) {
    final geometry = geofence.geometry;
    if (geometry.type == GeofenceGeometryType.circle) {
      final center = geometry.center;
      final radius = math.max(50.0, geometry.radiusMeters.toDouble());
      final latOffset = radius / 111320.0;
      final lngOffset =
          radius /
          (111320.0 *
              math.cos(center.latitude * math.pi / 180).abs().clamp(0.01, 1.0));
      include(center.latitude - latOffset, center.longitude - lngOffset);
      include(center.latitude + latOffset, center.longitude + lngOffset);
    } else {
      for (final point in geometry.points) {
        include(point.latitude, point.longitude);
      }
    }
  }

  if (!minLat.isFinite || !minLng.isFinite) return null;

  // 极小面积围栏补一个最小跨度（约 110m），避免缩放被拉满到最大级别。
  const minimumSpanDegrees = 0.001;
  if (maxLat - minLat < minimumSpanDegrees &&
      maxLng - minLng < minimumSpanDegrees) {
    final midLat = (minLat + maxLat) / 2;
    final midLng = (minLng + maxLng) / 2;
    minLat = midLat - minimumSpanDegrees / 2;
    maxLat = midLat + minimumSpanDegrees / 2;
    minLng = midLng - minimumSpanDegrees / 2;
    maxLng = midLng + minimumSpanDegrees / 2;
  }

  return (NativeLatLng(minLat, minLng), NativeLatLng(maxLat, maxLng));
}

/// 预览页取景边距（原生像素，与 `moveToBounds` 的 padding 同单位）。
const _collarFencePreviewFitPadding = 60.0;

/// 新建围栏的默认视野缩放：约 1.7km 宽（390dp 手机）。
///
/// 默认半径 200m 的圈子直径 400m，在这一档约占 1/4 屏宽，完整露在底部
/// 「名称 / 半径 / 保存」面板上方，同时保留足够街道参照来选位置。
const _collarFenceCreateZoom = 16.5;

/// 预览页取景目标：中心 + 取景范围 + 初始缩放。
typedef _CollarFencePreviewCamera = ({
  LatLng center,
  (NativeLatLng, NativeLatLng)? bounds,
  double zoom,
});

/// 取景范围（非空）的中心点（原生坐标，供 moveTo 用）。
NativeLatLng _fenceBoundsCenter((NativeLatLng, NativeLatLng) bounds) =>
    NativeLatLng(
      (bounds.$1.latitude + bounds.$2.latitude) / 2,
      (bounds.$1.longitude + bounds.$2.longitude) / 2,
    );

/// 取景范围的中心点（Flutter 侧 LatLng，供地图 widget 的初始中心用）。
LatLng _fenceBoundsCenterLatLng((NativeLatLng, NativeLatLng) bounds) {
  final center = _fenceBoundsCenter(bounds);
  return LatLng(center.latitude, center.longitude);
}

/// 极端跨城时展示哪个围栏：取**最近更新**的那一个（同时间取列表第一个）。
///
/// 用户口径 2026-12-10：围栏一般都在一个城市里；如果真的一南一北设置，
/// 只展示其中一个就好，这种极端情况没法全部满足。选最近更新的是为了让
/// 用户刚编辑过的那一个一定在视野里。
Geofence _mostRecentlyUpdatedFence(List<Geofence> geofences) {
  var selected = geofences.first;
  for (final fence in geofences.skip(1)) {
    if (fence.updatedAt.isAfter(selected.updatedAt)) selected = fence;
  }
  return selected;
}

/// 围栏预览页的相机目标：动态 fit 全部围栏，但给「城市级」一个缩放下限。
///
/// 规则（用户口径 2026-12-10）：
/// 1. 全部围栏（含停用）的合并范围能装进城市级视野（[cityFloorZoom] =
///    `collarAmapFallbackZoom` = 12，390dp 手机上约 35~40km）时，展示全部；
/// 2. 装不进时（比如一南一北两个城市），**不**继续缩到省 / 全国地图，只落到
///    最近更新的那一个围栏上，另一个这次不展示；
/// 3. 没有围栏时落到全 App 通用的城市级兜底视野，zoom 仍取 [cityFloorZoom]。
///
/// [viewport] 是地图的**逻辑像素**尺寸；[pixelRatio] 用于换算成原生像素，
/// 保证算出的 zoom 与原生 `moveToBounds` 的 60px padding 同口径。
_CollarFencePreviewCamera _fencePreviewCamera({
  required List<Geofence> geofences,
  required Size viewport,
  required double pixelRatio,
  required double cityFloorZoom,
}) {
  if (geofences.isEmpty) {
    return (
      center: LatLng(
        collarAmapFallbackTarget.latitude,
        collarAmapFallbackTarget.longitude,
      ),
      bounds: null,
      zoom: cityFloorZoom,
    );
  }

  final merged = _fencePreviewFitBounds(geofences);
  if (merged != null) {
    final mergedZoom = zoomForLatLngBounds(
      southwest: merged.$1,
      northeast: merged.$2,
      viewportWidth: viewport.width * pixelRatio,
      viewportHeight: viewport.height * pixelRatio,
      padding: _collarFencePreviewFitPadding,
    );
    if (mergedZoom >= cityFloorZoom) {
      return (
        center: _fenceBoundsCenterLatLng(merged),
        bounds: merged,
        zoom: mergedZoom,
      );
    }
  }

  final selected = _mostRecentlyUpdatedFence(geofences);
  final selectedBounds = _fencePreviewFitBounds(<Geofence>[selected]);
  if (selectedBounds == null) {
    return (
      center: LatLng(
        collarAmapFallbackTarget.latitude,
        collarAmapFallbackTarget.longitude,
      ),
      bounds: null,
      zoom: cityFloorZoom,
    );
  }
  // 单个围栏自身也可能大到超过城市级视野（极端自定义多边形）：仍不缩到
  // 省 / 全国，宁可少露一点，也不违反「不超过一个市级别」的口径。
  final selectedZoom = math.max(
    cityFloorZoom,
    zoomForLatLngBounds(
      southwest: selectedBounds.$1,
      northeast: selectedBounds.$2,
      viewportWidth: viewport.width * pixelRatio,
      viewportHeight: viewport.height * pixelRatio,
      padding: _collarFencePreviewFitPadding,
    ),
  );
  return (
    center: _fenceBoundsCenterLatLng(selectedBounds),
    bounds: selectedBounds,
    zoom: selectedZoom,
  );
}

class CollarFencePage extends ConsumerStatefulWidget {
  const CollarFencePage({
    super.key,
    required this.deviceId,
    required this.petId,
    required this.license,
    required this.canManage,
    required this.onBack,
    required this.onNotice,
    this.homePets,
    this.showHeader = true,
    this.bottomBarInset = 0,
  });

  final String deviceId;
  final String petId;
  final String license;
  final bool canManage;
  final VoidCallback onBack;
  final ValueChanged<String> onNotice;
  final List<HomePet>? homePets;

  /// 是否由页面自己渲染顶栏；项圈详情 tab 容器统一渲染共享顶栏时为 false。
  final bool showHeader;

  /// 屏幕底部被**浮动导航栏**（项圈详情那条 4 项底栏）占据的高度，默认 0。
  ///
  /// 容器里本页铺满整屏（地图画到屏幕底边，让导航栏顶部圆角外侧露出地图），
  /// 于是页面底部的按钮区由本参数躲开那条栏（见 [CollarFencePageState._buildManager]
  /// 的 `bottomInset`）；独立使用（无底栏）时页面自己按系统安全区避让。
  final double bottomBarInset;

  @override
  ConsumerState<CollarFencePage> createState() => CollarFencePageState();
}

class CollarFencePageState extends ConsumerState<CollarFencePage> {
  late final Object _scopeKey;
  int _handledNoticeSequence = 0;
  bool _listening = false;

  List<HomePet> get _homePets => widget.homePets ?? ref.read(homePetsProvider);

  CollarFenceArgs get _args => (
    deviceId: widget.deviceId,
    petId: widget.petId,
    license: widget.license,
    canManage: widget.canManage,
  );

  (Object, CollarFenceArgs) get _providerKey => (_scopeKey, _args);

  @override
  void initState() {
    super.initState();
    _scopeKey = Object();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listening) return;
    _listening = true;
    ref.listenManual<CollarFenceState>(
      collarFenceStateProvider(_providerKey),
      _handleStateChanged,
      fireImmediately: true,
    );
    ref
        .read(collarFenceStateProvider(_providerKey).notifier)
        .initialize(pixelRatio: MediaQuery.devicePixelRatioOf(context));
  }

  void _handleStateChanged(CollarFenceState? previous, CollarFenceState next) {
    if (!mounted) return;
    final notice = next.notice;
    if (next.noticeSequence > _handledNoticeSequence && notice != null) {
      _handledNoticeSequence = next.noticeSequence;
      widget.onNotice(notice);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(collarFenceStateProvider(_providerKey));
    // 与 `CollarFencePreviewPage` 同一个坑：本页会经 `petSlideRoute`（毛球小屋 →
    // 项圈设备 → 安全围栏）打开，那条路由是裸 `PageRouteBuilder`、**不带 `Scaffold`**，
    // 于是整页凡是没有显式写 `decoration` 的文案（列表标题 / 空态 / 加载 / 失败提示）
    // 都会继承框架兜底的 `_errorTextStyle`，真机上就是文案下面那两条黄色下划线。
    //
    // 这里补一层透明 `Material` 把整页一次兜住，几何与命中区一行不动。
    // 另一个入口（设备页弹层 `DeviceDetailLayer`）本就在 `Scaffold` 内，不受影响。
    return Material(color: Colors.transparent, child: _buildManager(state));
  }

  Future<void> _openEditor({required String? geofenceId}) async {
    await Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => CollarFenceEditorPage(
          deviceId: widget.deviceId,
          petId: widget.petId,
          license: widget.license,
          canManage: widget.canManage,
          onNotice: widget.onNotice,
          geofenceId: geofenceId,
          homePets: _homePets,
        ),
      ),
    );
    if (!mounted) return;
    await ref
        .read(collarFenceStateProvider(_providerKey).notifier)
        .loadGeofences();
  }

  void _openCreate() {
    unawaited(_openEditor(geofenceId: null));
  }

  void _openEdit(String geofenceId) {
    unawaited(_openEditor(geofenceId: geofenceId));
  }

  Widget _buildManager(CollarFenceState state) {
    final safeTop = MediaQuery.paddingOf(context).top;
    final messages = ref.watch(deviceMessagesProvider);
    final bottomInset = widget.showHeader
        ? MediaQuery.paddingOf(context).bottom
        : widget.bottomBarInset;
    final notifier = ref.read(collarFenceStateProvider(_providerKey).notifier);
    return Stack(
      key: const ValueKey('collar-fence-manager'),
      children: [
        // 页面底：与设备页 / 毛球小屋 / 「我的」同一张草坪插画模糊底（[PetAppBackground]，
        // 用户口径 2026-10-15：「把 app 的所有页面背景都换为跟毛球小屋、设备页一样的
        // 图片➕模糊效果的背景」）。这一层是项圈详情「安全围栏」Tab 的整屏底，由
        // `devices_collar_tabs.dart` 用 `Positioned.fill` 铺满；原先的平坦暖粉
        // `0xFFFFF5F2` 会把设备页外层的草坪底整块盖住。
        const Positioned.fill(
          child: PetAppBackground(paintBaseWhileLoading: false),
        ),
        Positioned.fill(
          child: Column(
            children: [
              // 预览入口已并入顶栏（与标题同一行、贴右上角），这里不再占一行，
              // 只保留顶栏到正文的间距：顶栏总高 [PetSizes.pageHeaderHeight] + 12。
              SizedBox(height: safeTop + PetSizes.pageHeaderHeight + 12),
              Expanded(
                // 空态单独走一条分支：用整块可用高度把「毛小球 + 文案」真正上下居中
                // （放进 ListView 只会贴顶，用户 2026-09-22 反馈）。
                child:
                    state.areas.isEmpty &&
                        !state.loading &&
                        state.loadError == null
                    ? MaoqiuOrbEmptyState(
                        message: messages.collarFenceEmptyLabel,
                        keyPrefix: 'collar-fence',
                        // 「还没有已保存的安全围栏」这句结论在围栏空态里加粗一档
                        // （用户口径 2026-10-14）；同一句话在预览页同口径。
                        messageWeight: PetTextWeight.bold,
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        children: [
                          if (state.loading && state.areas.isEmpty)
                            _FenceListStatus(
                              icon: const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: collarCarePrimary,
                                ),
                              ),
                              text: messages.collarFenceLoadingLabel,
                            )
                          else if (state.loadError != null &&
                              state.areas.isEmpty)
                            _FenceListStatus(
                              text: state.loadError!,
                              action: TextButton(
                                onPressed: notifier.loadGeofences,
                                child: Text(messages.collarFenceReloadLabel),
                              ),
                            )
                          else
                            for (var i = 0; i < state.areas.length; i++) ...[
                              if (i > 0) const SizedBox(height: 16),
                              _FenceManagerCard(
                                area: state.areas[i],
                                toggling:
                                    state.togglingGeofenceId ==
                                    state.areas[i].geofenceId,
                                messages: messages,
                                onEdit: widget.canManage
                                    ? () => _openEdit(state.areas[i].geofenceId)
                                    : null,
                                onToggle: widget.canManage
                                    ? () => notifier.toggleGeofence(
                                        state.areas[i],
                                      )
                                    : null,
                              ),
                            ],
                        ],
                      ),
              ),
              if (widget.canManage)
                _FenceBottomCreateBar(
                  onTap: _openCreate,
                  bottomInset: bottomInset,
                  messages: messages,
                ),
            ],
          ),
        ),
        if (widget.showHeader)
          Positioned(
            top: 0,
            right: 0,
            left: 0,
            child: CollarCareHeader(
              title: messages.collarFenceTitle,
              onBack: widget.onBack,
              topInset: safeTop,
              // 用户口径：预览入口放在右上角，与「安全围栏」标题同一行
              // （原来在标题下方单独占一行）。同一个按钮也由项圈详情 tab 容器
              // 放进共享顶栏，见 `CollarFencePreviewButton`。
              trailing: CollarFencePreviewButton(
                onTap: openPreview,
                messages: messages,
              ),
            ),
          ),
      ],
    );
  }

  /// 顶栏右上角「预览」入口的动作。项圈详情 tab 容器渲染共享顶栏时由它回调到本页
  /// （见 `CollarFencePreviewButton`），这样「预览返回后按本页 provider 作用域重拉
  /// 围栏列表」只有一份实现。
  void openPreview() {
    unawaited(_openPreview());
  }

  Future<void> _openPreview() async {
    await Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => CollarFencePreviewPage(
          deviceId: widget.deviceId,
          petId: widget.petId,
          license: widget.license,
          canManage: widget.canManage,
          onNotice: widget.onNotice,
          homePets: _homePets,
        ),
      ),
    );
    if (!mounted) return;
    await ref
        .read(collarFenceStateProvider(_providerKey).notifier)
        .loadGeofences();
  }
}

/// 围栏预览页：全屏地图展示全部已保存围栏（含停用），点击围栏标记可进入编辑。
///
/// 2026-12 用户口径：预览页不再叠加宠物最后位置——围栏就只是围栏。跨城 /
/// 南北极远时也不缩到省 / 全国地图，只展示最近更新的那一个围栏（见
/// [_fencePreviewCamera]）。
class CollarFencePreviewPage extends ConsumerStatefulWidget {
  const CollarFencePreviewPage({
    super.key,
    required this.deviceId,
    required this.petId,
    required this.license,
    required this.canManage,
    required this.onNotice,
    this.homePets,
  });

  final String deviceId;
  final String petId;
  final String license;
  final bool canManage;
  final ValueChanged<String> onNotice;
  final List<HomePet>? homePets;

  @override
  ConsumerState<CollarFencePreviewPage> createState() =>
      _CollarFencePreviewPageState();
}

class _CollarFencePreviewPageState
    extends ConsumerState<CollarFencePreviewPage> {
  late final Object _scopeKey;
  bool _listening = false;

  List<HomePet> get _homePets => widget.homePets ?? ref.read(homePetsProvider);

  CollarFenceArgs get _args => (
    deviceId: widget.deviceId,
    petId: widget.petId,
    license: widget.license,
    canManage: widget.canManage,
  );

  (Object, CollarFenceArgs) get _providerKey => (_scopeKey, _args);

  @override
  void initState() {
    super.initState();
    _scopeKey = Object();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listening) return;
    _listening = true;
    ref
        .read(collarFenceStateProvider(_providerKey).notifier)
        .initialize(pixelRatio: MediaQuery.devicePixelRatioOf(context));
  }

  Future<void> _openEditor(String geofenceId) async {
    await Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => CollarFenceEditorPage(
          deviceId: widget.deviceId,
          petId: widget.petId,
          license: widget.license,
          canManage: widget.canManage,
          onNotice: widget.onNotice,
          geofenceId: geofenceId,
          homePets: _homePets,
        ),
      ),
    );
    if (!mounted) return;
    await ref
        .read(collarFenceStateProvider(_providerKey).notifier)
        .loadGeofences();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(collarFenceStateProvider(_providerKey));
    final messages = ref.watch(deviceMessagesProvider);
    final safeTop = MediaQuery.paddingOf(context).top;
    // 预览页由 `petSlideRoute` 推入、**自身不带 `Scaffold`**：没有 `Material` 祖先时
    // `MaterialApp` 会下发框架兜底的 `DefaultTextStyle`（`_errorTextStyle`：纯黄
    // `#FFFF00` + `TextDecorationStyle.double`），页面里没显式写 `decoration` 的文案
    // 就会漏出**两条黄色下划线**（用户 2026-10-13 截图：没有围栏时，中间的提示文案
    // 下面有两条黄色的横线）。
    //
    // 修法与同文件的 `CollarFenceEditorPage`、以及 `device_share_join_page` 一致：
    // 根部补一层透明 `Material`，只补「DefaultTextStyle + ink 面」，
    // 底色（`collarCareMapColor`）、几何与命中区一行不动。
    return Material(
      color: Colors.transparent,
      child: _buildPreviewBody(
        state: state,
        messages: messages,
        safeTop: safeTop,
      ),
    );
  }

  /// 预览页正文：地图 + 空态 / 加载 / 失败提示 + 顶栏。
  ///
  /// 正文单独成方法，是为了让 build 里那层「根部透明 `Material`」只占几行，
  /// 正文自身的缩进与几何一行不动（改动半径最小）。
  Widget _buildPreviewBody({
    required CollarFenceState state,
    required DeviceMessageCatalog messages,
    required double safeTop,
  }) {
    return ColoredBox(
      color: collarCareMapColor,
      child: Stack(
        key: const ValueKey('collar-fence-preview-page'),
        children: [
          Positioned(
            top: safeTop + PetSizes.pageHeaderHeight,
            right: 0,
            bottom: 0,
            left: 0,
            child: _buildMap(state),
          ),
          if (state.loading && state.rawGeofences.isEmpty)
            Positioned(
              top: safeTop + PetSizes.pageHeaderHeight + 60,
              left: 0,
              right: 0,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: collarCarePrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _FenceTip(messages.collarFenceLoadingLabel),
                  ],
                ),
              ),
            )
          else if (state.loadError != null && state.rawGeofences.isEmpty)
            Positioned(
              top: safeTop + PetSizes.pageHeaderHeight + 60,
              left: 0,
              right: 0,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _FenceTip(state.loadError!),
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: () => ref
                          .read(collarFenceStateProvider(_providerKey).notifier)
                          .loadGeofences(),
                      child: Text(messages.collarFenceReloadLabel),
                    ),
                  ],
                ),
              ),
            ),
          // 预览页**没有空态**（用户口径 2026-11-19：「围栏预览功能，如果没有围栏，
          // 加载地图时去掉还没有已保存的安全围栏提示文案与毛球形象」）：围栏为空时
          // 只展示地图本身（默认视野），不再压「还没有已保存的安全围栏」
          // 文案与毛小球。这句话只留在围栏管理页的空态里（同一句结论，那里是列表页）。
          // 2026-12 用户口径：预览页也不叠加宠物最后位置，围栏就只是围栏。
          // 加载中 / 加载失败的提示仍保留（见上面两条分支）：它们是状态提示，不是空态。
          Positioned(
            top: 0,
            right: 0,
            left: 0,
            child: CollarCareHeader(
              title: messages.collarFencePreviewTitle,
              onBack: () => Navigator.of(context).pop(),
              topInset: safeTop,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMap(CollarFenceState state) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final polygons = <NativePolygon>{};
        final circles = <NativeCircle>{};
        // 预览页只画围栏：不再放宠物最后位置的大头针。
        final markers = <NativeMarker>{};
        // 预览页没有草稿编辑：创建时取景与列表加载完成后的补取景同口径。
        // 全部围栏能装进一个城市级视野就展示全部；装不下（跨城/极远）时
        // 只落到最近更新的那一个围栏上，不缩到省 / 全国地图。
        final camera = _fencePreviewCamera(
          geofences: state.rawGeofences,
          viewport: Size(constraints.maxWidth, constraints.maxHeight),
          pixelRatio: MediaQuery.devicePixelRatioOf(context),
          cityFloorZoom: collarAmapFallbackZoom,
        );
        for (final geofence in state.rawGeofences) {
          final color = geofenceColorForId(geofence.geofenceId);
          final labelBytes = state.fenceNameLabelBytes[geofence.geofenceId];
          markers.add(
            NativeMarker(
              id: 'fence-select-${geofence.geofenceId}',
              position: NativeLatLng(
                geofence.geometry.center.latitude,
                geofence.geometry.center.longitude,
              ),
              iconBytes: labelBytes ?? state.vertexIconBytes,
              // 名字文字标签让文字中心对齐围栏中心；顶点圆点兜底时
              // 圆点位于坐标点上方，避免覆盖中心。
              anchor: labelBytes != null
                  ? const Offset(0.5, 0.5)
                  : const Offset(0.5, 1.0),
              zIndex: 4,
            ),
          );
          if (geofence.geometry.type == GeofenceGeometryType.polygon &&
              geofence.geometry.points.length >= 3) {
            polygons.add(
              NativePolygon(
                id: geofence.geofenceId,
                points: geofence.geometry.points
                    .map(
                      (point) => NativeLatLng(point.latitude, point.longitude),
                    )
                    .toList(growable: false),
                strokeWidth: 3,
                strokeColor: color,
                fillColor: color.withValues(alpha: 0.18),
              ),
            );
          } else if (geofence.geometry.type == GeofenceGeometryType.circle) {
            circles.add(
              NativeCircle(
                id: geofence.geofenceId,
                center: NativeLatLng(
                  geofence.geometry.center.latitude,
                  geofence.geometry.center.longitude,
                ),
                radiusMeters: geofence.geometry.radiusMeters.toDouble(),
                strokeWidth: 3,
                strokeColor: color,
                fillColor: color.withValues(alpha: 0.18),
              ),
            );
          }
        }
        return _FenceEditorMap(
          polygons: polygons,
          circles: circles,
          markers: markers,
          iconResolved: state.iconResolved,
          center: camera.center,
          messages: ref.watch(deviceMessagesProvider),
          initialFitBounds: camera.bounds,
          refitBounds: camera.bounds,
          fitZoom: camera.zoom,
          fitBoundsPadding: _collarFencePreviewFitPadding,
          onMarkerTap: (markerId) {
            const prefix = 'fence-select-';
            if (!markerId.startsWith(prefix)) return;
            final geofenceId = markerId.substring(prefix.length);
            if (geofenceId.isNotEmpty) {
              unawaited(_openEditor(geofenceId));
            }
          },
        );
      },
    );
  }
}

/// 围栏新建/编辑页：以独立路由压入，持有自己的草稿状态与命名输入框。
class CollarFenceEditorPage extends ConsumerStatefulWidget {
  const CollarFenceEditorPage({
    super.key,
    required this.deviceId,
    required this.petId,
    required this.license,
    required this.canManage,
    required this.onNotice,
    this.geofenceId,
    this.homePets,
  });

  final String deviceId;
  final String petId;
  final String license;
  final bool canManage;
  final ValueChanged<String> onNotice;
  final String? geofenceId;
  final List<HomePet>? homePets;

  @override
  ConsumerState<CollarFenceEditorPage> createState() =>
      CollarFenceEditorPageState();
}

class CollarFenceEditorPageState extends ConsumerState<CollarFenceEditorPage> {
  late final Object _scopeKey;
  late final TextEditingController _nameController;
  final GlobalKey<_FenceEditorMapState> _fenceMapKey =
      GlobalKey<_FenceEditorMapState>();
  ImageProvider? _mapFreezeProvider;
  NativeCameraPosition? _mapRestoreCamera;
  bool _nameEditing = false;
  int _handledNoticeSequence = 0;
  bool _listening = false;
  bool _editorStarted = false;

  List<HomePet> get _homePets => widget.homePets ?? ref.read(homePetsProvider);

  CollarFenceArgs get _args => (
    deviceId: widget.deviceId,
    petId: widget.petId,
    license: widget.license,
    canManage: widget.canManage,
  );

  (Object, CollarFenceArgs) get _providerKey => (_scopeKey, _args);

  @override
  void initState() {
    super.initState();
    _scopeKey = Object();
    _nameController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listening) return;
    _listening = true;
    ref.listenManual<CollarFenceState>(
      collarFenceStateProvider(_providerKey),
      _handleStateChanged,
      fireImmediately: true,
    );
    final notifier = ref.read(collarFenceStateProvider(_providerKey).notifier);
    notifier.initialize(pixelRatio: MediaQuery.devicePixelRatioOf(context));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _editorStarted) return;
      _editorStarted = true;
      final editorNotifier = ref.read(
        collarFenceStateProvider(_providerKey).notifier,
      );
      final geofenceId = widget.geofenceId;
      if (geofenceId == null) {
        editorNotifier.openCreate();
      } else {
        editorNotifier.openEdit(geofenceId);
      }
    });
  }

  void _handleStateChanged(CollarFenceState? previous, CollarFenceState next) {
    if (!mounted) return;
    // 名称输入框聚焦期间由 controller 作为唯一输入源，异步状态回写会打断
    // 输入；失焦时已把输入同步回 provider，因此只在未编辑时按 state 回写。
    if (!_nameEditing && next.editorName != _nameController.text) {
      _nameController.text = next.editorName;
    }
    final notice = next.notice;
    if (next.noticeSequence > _handledNoticeSequence && notice != null) {
      _handledNoticeSequence = next.noticeSequence;
      // 保存 / 删除成功后自动返回：按**显式提示类型**判定（值），
      // 不比较展示文案（文案要按语言展示）。
      final kind = next.noticeKind;
      final autoReturn =
          kind == CollarFenceNoticeKind.saved ||
          kind == CollarFenceNoticeKind.deleted;
      // 保存/删除成功直接 pop，围栏列表/地图已更新即确认；不再先弹 toast 再
      // 自动返回，否则 toast 会盖在上一页（2026-12-03 同批口径）。失败/普通
      // 提示仍留在当前页。
      if (!autoReturn) {
        widget.onNotice(notice);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.of(context).pop();
        });
      }
    }
  }

  /// 名称输入框获得焦点时异步截取实时地图；截取完成且仍在输入中才把活动
  /// 平台视图替换为静态帧，键盘动画期间不再有原生地图参与每帧合成。
  /// 原生不支持截屏时保持原样（仅修输入法组合区问题）。
  Future<void> _captureAndFreezeMap() async {
    if (_mapFreezeProvider != null || !mounted) return;
    final captured = await _fenceMapKey.currentState?.captureFreezeState();
    if (!mounted || !_nameEditing) return;
    if (captured case (:final frame?, :final camera?)) {
      ImageProvider? provider = MemoryImage(frame);
      try {
        await precacheImage(provider, context);
      } on Object {
        // 解码失败时退回不冻结，不阻塞名称输入。
        provider = null;
      }
      if (!mounted || !_nameEditing || provider == null) return;
      setState(() {
        _mapFreezeProvider = provider;
        _mapRestoreCamera = camera;
      });
    }
  }

  void _clearMapFreeze() {
    if (!mounted || _mapFreezeProvider == null) return;
    setState(() => _mapFreezeProvider = null);
  }

  void _handleNameFocusChanged(bool focused) {
    if (!mounted) return;
    _nameEditing = focused;
    if (focused) {
      unawaited(_captureAndFreezeMap());
    } else {
      // 失焦瞬间把当前输入同步回 provider，避免后续异步状态覆盖输入。
      ref
          .read(collarFenceStateProvider(_providerKey).notifier)
          .updateEditorName(_nameController.text);
      _clearMapFreeze();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(collarFenceStateProvider(_providerKey));
    if (widget.geofenceId case final geofenceId?) {
      return Material(
        color: Colors.transparent,
        child: _FenceEditPage(
          providerKey: _providerKey,
          nameController: _nameController,
          fenceMapKey: _fenceMapKey,
          mapFreezeFrame: _mapFreezeProvider,
          mapRestoreCamera: _mapRestoreCamera,
          deviceId: widget.deviceId,
          geofenceId: geofenceId,
          canManage: widget.canManage,
          onBack: () => Navigator.of(context).pop(),
          onNameFocusChanged: _handleNameFocusChanged,
          onPointLimitReached: () => showFurballToast(
            context,
            message: ref
                .read(deviceMessagesProvider)
                .collarFencePointsLimitToast(collarFenceMaxPolygonPoints),
          ),
        ),
      );
    }
    return Material(
      color: Colors.transparent,
      child: _FenceCreatePage(
        providerKey: _providerKey,
        nameController: _nameController,
        fenceMapKey: _fenceMapKey,
        mapFreezeFrame: _mapFreezeProvider,
        mapRestoreCamera: _mapRestoreCamera,
        deviceId: widget.deviceId,
        rawGeofences: state.rawGeofences,
        canManage: widget.canManage,
        onBack: () => Navigator.of(context).pop(),
        onNameFocusChanged: _handleNameFocusChanged,
        onPointLimitReached: () => showFurballToast(
          context,
          message: ref
              .read(deviceMessagesProvider)
              .collarFencePointsLimitToast(collarFenceMaxPolygonPoints),
        ),
      ),
    );
  }
}

/// 围栏管理页顶栏右上角的「预览」入口（眼睛图标 + 「预览」）。
///
/// 两个入口共用同一个控件：本页自带顶栏时（`showHeader = true`）由本页塞进
/// [CollarCareHeader] 的 `trailing`；项圈详情 tab 容器渲染共享顶栏时由容器塞进
/// 同一插槽 —— 两条路径都点回 `CollarFencePageState.openPreview`。
class CollarFencePreviewButton extends StatelessWidget {
  const CollarFencePreviewButton({
    super.key,
    required this.onTap,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final VoidCallback onTap;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    // 1:1 的触控盒（原来 44×48，是竖长的）+ 不再描边（用户口径 2026-10-14：
    // 「预览的按钮怎么不是一比一的，且不需要描边」）。44 沿用本页既有的水平宽度
    // 与工程小控件的触控口径；材质只留柔性玻璃底与按压色，容器不再加边框。
    //
    // 放进顶栏 `trailing` 时外层是 42×42 的方槽（[CollarCareHeader] 的既有口径，
    // 与「运动轨迹」的日期按钮同槽），`SizedBox` 会被父约束收到 42，不溢出。
    return SizedBox.square(
      dimension: 44,
      child: DeviceTapTarget(
        onTap: onTap,
        semanticLabel: messages.collarFencePreviewTitle,
        borderRadius: 12,
        // 2026-12 图标口径：水洗面 + 细眼睛下线，改成与一级底栏 / 「我的」页菜单
        // 同一套扁平图标（28dp 渐变底板 + 暖白负形 + 9 号字标签）。44dp 触控方框、
        // 12 圆角与原槽位（顶栏 42×42）不变。
        //
        // 2026-10-27 用户口径（附 `icon-map-search.png`）：「更换项圈设备安全围栏页面
        // 右上角的预览按钮」——底板 + 负形那枚「眼睛」换成成品贴纸（地图 + 爪印定位针
        // + 放大镜），尺寸仍 28dp，下方「预览」小字与触控区不动。
        color: Colors.transparent,
        pressedColor: PetColors.peach,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox.square(
              dimension: 28,
              child: PetStickerIcon(PetAssets.collarFencePreviewIcon, size: 36),
            ),
            const SizedBox(height: 1),
            Text(
              messages.collarFencePreviewLabel,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                // 9 号小字压在暖白顶栏上：底板是绿的那一支，文字仍用深暖墨
                // 保证对比（绿色本身在白底上只有约 2.6:1，读不清）。
                color: PetFlatButtons.secondaryInk,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.fixed,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FenceListStatus extends StatelessWidget {
  const _FenceListStatus({this.icon, required this.text, this.action});

  final Widget? icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon case final icon?) ...[icon, const SizedBox(height: 12)],
          Text(
            text,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF4B5563),
              fontSize: PetTextSize.caption,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 8), action!],
        ],
      ),
    );
  }
}

class _FenceBottomCreateBar extends StatelessWidget {
  const _FenceBottomCreateBar({
    required this.onTap,
    required this.bottomInset,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final VoidCallback onTap;
  final double bottomInset;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，用户口径
    // 2026-10-15「app 内所有类似这样的按钮，都重新修改为新的按钮规范」；本轮用户
    // 口径「和新的按钮规范不一致」）。几何沿用原值——铺满宽度、可见高 48dp、
    // 15 号白字 w800、文案左侧 20dp「+」、间距 6dp（共享按钮默认 `leadingGap`）；
    // 圆角并入规范的 [PetRadius.control]（原自写 24），自写的「对角两段渐变 +
    // 单层落影」随材质下线（`devices_collar_common.dart` 里只服务这颗按钮的
    // 三个 CTA 渐变 / 落影常量一并删除）。
    // 原实现走 `PetPressable` 默认按压反馈，这里不覆盖 `feedback`。
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + bottomInset),
      child: PetPrimaryActionButton(
        label: messages.collarFenceCreateTitle,
        onTap: onTap,
        height: 48,
        fontSize: PetTextSize.cardTitle,
        leading: const ComicIcon(
          LucideIcons.plus,
          size: 20,
          color: PetColors.onCoral,
        ),
        semanticLabel: messages.collarFenceCreateTitle,
      ),
    );
  }
}

class _FenceTip extends StatelessWidget {
  const _FenceTip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 230),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xF2FFFCF9),
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Color(0x150F172A),
            offset: Offset(0, 8),
            blurRadius: 20,
          ),
        ],
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        textScaler: deviceTextScaler,
        style: const TextStyle(
          color: Color(0xFF6D5C54),
          fontSize: PetTextSize.caption,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}

class _FenceCreatePage extends ConsumerWidget {
  const _FenceCreatePage({
    required this.providerKey,
    required this.nameController,
    required this.fenceMapKey,
    required this.mapFreezeFrame,
    required this.mapRestoreCamera,
    required this.deviceId,
    required this.rawGeofences,
    required this.canManage,
    required this.onBack,
    required this.onNameFocusChanged,
    required this.onPointLimitReached,
  });

  final (Object, CollarFenceArgs) providerKey;
  final TextEditingController nameController;
  final GlobalKey<_FenceEditorMapState> fenceMapKey;
  final ImageProvider? mapFreezeFrame;
  final NativeCameraPosition? mapRestoreCamera;
  final String deviceId;
  final List<Geofence> rawGeofences;
  final bool canManage;
  final VoidCallback onBack;
  final ValueChanged<bool> onNameFocusChanged;
  final VoidCallback onPointLimitReached;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(collarFenceStateProvider(providerKey));
    final notifier = ref.read(collarFenceStateProvider(providerKey).notifier);
    final safeTop = MediaQuery.paddingOf(context).top;
    final mode = state.editorMode;
    final points = state.editorPoints;
    final radius = state.editorRadius;
    final center = state.center;
    final customValid = points.length >= 3;
    const selectedColor = Color(0xFF6FA8DC);
    return ColoredBox(
      color: collarCareMapColor,
      child: Stack(
        key: const ValueKey('collar-fence-editor'),
        children: [
          Positioned(
            top: safeTop + PetSizes.pageHeaderHeight,
            right: 0,
            bottom: 0,
            left: 0,
            child: _FenceEditorMap(
              key: fenceMapKey,
              freezeFrame: mapFreezeFrame,
              restoreCamera: mapRestoreCamera,
              messages: ref.watch(deviceMessagesProvider),
              polygons: _buildFencePolygons(
                rawGeofences: rawGeofences,
                mode: mode,
                draftPoints: points,
                draftColor: selectedColor,
              ),
              circles: _buildFenceCircles(
                rawGeofences: rawGeofences,
                mode: mode,
                draftCenter: state.editorRadiusCenter,
                draftRadius: radius,
                draftColor: selectedColor,
              ),
              markers: _buildFenceMarkers(
                mode: mode,
                points: points,
                deviceCenter: center,
                petPinIconBytes: state.petPinIconBytes,
                vertexIconBytes: state.vertexIconBytes,
                draggable: canManage,
                messages: ref.watch(deviceMessagesProvider),
              ),
              iconResolved: state.iconResolved,
              center: center,
              // 新建围栏的初始镜头：中心取「宠物最后 GPS → 手机定位 →
              // 北京天安门」解析出来的 state.center，缩放固定 16.5。
              // 不按已保存围栏的合并范围取景——正在新建的这个围栏才是主体；
              // 附近已有围栏在 16.5 视野里会自然出现，远的不会把镜头拉走。
              initialFitBounds: _fenceEditorDefaultFitBounds(center),
              refitBounds: _fenceEditorDefaultFitBounds(center),
              fitZoom: _collarFenceCreateZoom,
              fitBoundsPadding: 60,
              onMapTap: canManage
                  ? (position) {
                      if (!notifier.tapMap(position)) {
                        onPointLimitReached();
                      }
                    }
                  : null,
              onMarkerTap: canManage && mode == CollarFenceMode.custom
                  ? notifier.handleMarkerTap
                  : null,
              onMarkerDragEnd: canManage ? notifier.handleMarkerDragEnd : null,
            ),
          ),
          Positioned(
            right: 14,
            // 2026-11-17 吸底适配复核：卡片下缘除了 14dp 呼吸，还要让出底部
            // 安全区（本页是满屏地图 `Stack`，没有 `SafeArea`）；改前「保存围栏」
            // 下沿落在 Home Indicator 手势区里。键盘弹起时 `padding.bottom` 归零，
            // 由 `_FenceEditorSheet` 自己的 `viewInsets` 内距顶上去，不会两份叠加。
            bottom: 14 + MediaQuery.paddingOf(context).bottom,
            left: 14,
            child: _FenceEditorSheet(
              mode: mode,
              radius: radius,
              customPointCount: points.length,
              nameController: nameController,
              nameError: state.nameError,
              isCreating: true,
              enabled: canManage,
              radiusEnabled: canManage,
              messages: ref.watch(deviceMessagesProvider),
              saveEnabled:
                  canManage && (mode == CollarFenceMode.radius || customValid),
              onRadiusChanged: notifier.setRadius,
              onNameFocusChanged: canManage ? onNameFocusChanged : null,
              onNameSubmitted: () => notifier.save(nameController.text),
              onModeChanged: notifier.changeMode,
              onReset: notifier.resetEditor,
              onSave: () => notifier.save(nameController.text),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            left: 0,
            child: CollarCareHeader(
              title: ref.watch(deviceMessagesProvider).collarFenceCreateTitle,
              topInset: safeTop,
              onBack: onBack,
            ),
          ),
        ],
      ),
    );
  }
}

class _FenceEditPage extends ConsumerWidget {
  const _FenceEditPage({
    required this.providerKey,
    required this.nameController,
    required this.fenceMapKey,
    required this.mapFreezeFrame,
    required this.mapRestoreCamera,
    required this.deviceId,
    required this.geofenceId,
    required this.canManage,
    required this.onBack,
    required this.onNameFocusChanged,
    required this.onPointLimitReached,
  });

  final (Object, CollarFenceArgs) providerKey;
  final TextEditingController nameController;
  final GlobalKey<_FenceEditorMapState> fenceMapKey;
  final ImageProvider? mapFreezeFrame;
  final NativeCameraPosition? mapRestoreCamera;
  final String deviceId;
  final String geofenceId;
  final bool canManage;
  final VoidCallback onBack;
  final ValueChanged<bool> onNameFocusChanged;
  final VoidCallback onPointLimitReached;

  Future<void> _confirmDeleteFence(BuildContext context, WidgetRef ref) async {
    final messages = ref.read(deviceMessagesProvider);
    final confirmed = await showFurballConfirmDialog(
      context,
      title: messages.collarFenceDeleteConfirmTitle,
      message: messages.collarFenceDeleteConfirmMessage,
      confirmLabel: messages.confirmDeleteLabel,
      cancelLabel: messages.cancelLabel,
      danger: true,
      dialogKey: const ValueKey('collar-fence-delete-confirm-dialog'),
      cancelKey: const ValueKey('collar-fence-delete-cancel'),
      confirmKey: const ValueKey('collar-fence-delete-confirm'),
    );
    if (!confirmed || !context.mounted) return;
    ref.read(collarFenceStateProvider(providerKey).notifier).delete();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(collarFenceStateProvider(providerKey));
    final notifier = ref.read(collarFenceStateProvider(providerKey).notifier);
    final messages = ref.watch(deviceMessagesProvider);
    final safeTop = MediaQuery.paddingOf(context).top;
    if (state.editorLoading) {
      return ColoredBox(
        color: collarCareMapColor,
        child: SafeArea(
          child: Center(
            child: Text(
              messages.collarFenceLoadingLabel,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: PetTextSize.caption,
              ),
            ),
          ),
        ),
      );
    }
    if (state.editorLoadError != null) {
      return ColoredBox(
        color: collarCareMapColor,
        child: SafeArea(
          child: Center(
            child: Text(
              state.editorLoadError!,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: PetTextSize.caption,
              ),
            ),
          ),
        ),
      );
    }
    final mode = state.editorMode;
    final points = state.editorPoints;
    final radius = state.editorRadius;
    final center = state.center;
    final customValid = points.length >= 3;
    final selectedColor = geofenceColorForId(geofenceId);
    final nameLabelCenter = mode == _CollarFenceMode.radius
        ? state.editorRadiusCenter
        : _fencePointsCenter(points);
    return ColoredBox(
      color: collarCareMapColor,
      child: Stack(
        key: const ValueKey('collar-fence-editor'),
        children: [
          Positioned(
            top: safeTop + PetSizes.pageHeaderHeight,
            right: 0,
            bottom: 0,
            left: 0,
            child: _FenceEditorMap(
              key: fenceMapKey,
              freezeFrame: mapFreezeFrame,
              restoreCamera: mapRestoreCamera,
              messages: ref.watch(deviceMessagesProvider),
              polygons: _buildFencePolygons(
                rawGeofences: const <Geofence>[],
                mode: mode,
                draftPoints: points,
                draftColor: selectedColor,
              ),
              circles: _buildFenceCircles(
                rawGeofences: const <Geofence>[],
                mode: mode,
                draftCenter: state.editorRadiusCenter,
                draftRadius: radius,
                draftColor: selectedColor,
              ),
              markers: _buildFenceMarkers(
                mode: mode,
                points: points,
                deviceCenter: center,
                petPinIconBytes: state.petPinIconBytes,
                vertexIconBytes: state.vertexIconBytes,
                draggable: canManage,
                nameLabelBytes: state.fenceNameLabelBytes[geofenceId],
                nameLabelCenter: nameLabelCenter,
                messages: ref.watch(deviceMessagesProvider),
              ),
              iconResolved: state.iconResolved,
              center: center,
              // 创建时的视野：无已保存围栏时围绕当前编辑中心（半径圆心 /
              // 自定义顶点中心）给 500 米默认视野。
              initialFitBounds: _fenceEditorFitBounds(
                rawGeofences: state.rawGeofences,
                fallbackCenter: mode == _CollarFenceMode.radius
                    ? state.editorRadiusCenter
                    : (_fencePointsCenter(points) ?? state.center),
              ),
              // 补取景范围只跟「已保存围栏 + 设备位置」有关：点地图改圆心 /
              // 加顶点时不重新取景，地图与比例尺保持不动。
              refitBounds: fenceEditorRefitBounds(state),
              fitBoundsPadding: 60,
              onMapTap: canManage
                  ? (position) {
                      if (!notifier.tapMap(position)) {
                        onPointLimitReached();
                      }
                    }
                  : null,
              onMarkerTap: canManage && mode == CollarFenceMode.custom
                  ? notifier.handleMarkerTap
                  : null,
              onMarkerDragEnd: canManage ? notifier.handleMarkerDragEnd : null,
            ),
          ),
          Positioned(
            right: 14,
            // 2026-11-17 吸底适配复核：卡片下缘除了 14dp 呼吸，还要让出底部
            // 安全区（本页是满屏地图 `Stack`，没有 `SafeArea`）；改前「保存围栏」
            // 下沿落在 Home Indicator 手势区里。键盘弹起时 `padding.bottom` 归零，
            // 由 `_FenceEditorSheet` 自己的 `viewInsets` 内距顶上去，不会两份叠加。
            bottom: 14 + MediaQuery.paddingOf(context).bottom,
            left: 14,
            child: _FenceEditorSheet(
              mode: mode,
              radius: radius,
              customPointCount: points.length,
              nameController: nameController,
              nameError: state.nameError,
              isCreating: false,
              enabled: canManage,
              radiusEnabled: canManage,
              messages: ref.watch(deviceMessagesProvider),
              saveEnabled:
                  canManage && (mode == CollarFenceMode.radius || customValid),
              onRadiusChanged: notifier.setRadius,
              onNameFocusChanged: canManage ? onNameFocusChanged : null,
              onNameSubmitted: () => notifier.save(nameController.text),
              onModeChanged: null,
              onReset: notifier.resetEditor,
              onSave: () => notifier.save(nameController.text),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            left: 0,
            child: CollarCareHeader(
              title: mode == CollarFenceMode.radius
                  ? messages.collarFenceRadiusModeTitle
                  : messages.collarFenceCustomModeTitle,
              topInset: safeTop,
              onBack: onBack,
              trailing: canManage
                  ? DeviceTapTarget(
                      onTap: () => _confirmDeleteFence(context, ref),
                      semanticLabel: messages.collarFenceDeleteSemantics,
                      borderRadius: 12,
                      color: Colors.transparent,
                      pressedColor: PetColors.peach,
                      child: const Center(
                        // 2026-12 用户口径（半径详情界面）：「删除icon，不要用
                        // 圆角方块背景，就一个icon，然后不要出现红色」——删除
                        // 不再走珊瑚渐变底板，只留一枚深暖墨单色图标（与顶栏
                        // 标题同色，不带任何红色）；42dp 槽位与点击语义不变。
                        child: ComicIcon(
                          LucideIcons.trash2,
                          size: 24,
                          color: collarCareText,
                          plate: false,
                        ),
                      ),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _FenceEditorSheet extends StatefulWidget {
  const _FenceEditorSheet({
    required this.mode,
    required this.radius,
    required this.customPointCount,
    required this.nameController,
    required this.nameError,
    required this.isCreating,
    required this.enabled,
    required this.radiusEnabled,
    required this.saveEnabled,
    required this.onRadiusChanged,
    required this.onNameFocusChanged,
    required this.onNameSubmitted,
    required this.onModeChanged,
    required this.onReset,
    required this.onSave,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final _CollarFenceMode mode;
  final double radius;
  final int customPointCount;
  final TextEditingController nameController;
  final String? nameError;
  final bool isCreating;
  final bool enabled;
  final bool radiusEnabled;
  final bool saveEnabled;
  final ValueChanged<double> onRadiusChanged;
  final ValueChanged<bool>? onNameFocusChanged;
  final VoidCallback onNameSubmitted;
  final ValueChanged<_CollarFenceMode>? onModeChanged;
  final VoidCallback onReset;
  final VoidCallback onSave;
  final DeviceMessageCatalog messages;

  @override
  State<_FenceEditorSheet> createState() => _FenceEditorSheetState();
}

class _FenceEditorSheetState extends State<_FenceEditorSheet> {
  final FocusNode _nameFocusNode = FocusNode();
  bool _expanded = true;

  @override
  void initState() {
    super.initState();
    _nameFocusNode.addListener(_handleNameFocusChanged);
  }

  @override
  void dispose() {
    _nameFocusNode
      ..removeListener(_handleNameFocusChanged)
      ..dispose();
    super.dispose();
  }

  void _handleNameFocusChanged() {
    widget.onNameFocusChanged?.call(_nameFocusNode.hasFocus);
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
  }

  void _handleDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 250) return;
    final target = velocity < 0;
    if (target == _expanded) return;
    setState(() => _expanded = target);
  }

  @override
  Widget build(BuildContext context) {
    final sheet = widget;
    // 半径文案与滑块同口径取收敛后的值，避免越界历史数据显示与滑块不一致。
    final radius = clampCollarFenceRadius(sheet.radius);
    // 50m 步进下，公里只有一位小数（100m 精度）：1050m 这类值若继续用
    // 公里会显示成 1.1 公里，和滑块位置对不上。这里只对整百米的半径用
    // 公里，其余回落到米；右侧数值格仍按「2000 米」的宽度留量，不会撑破。
    final roundedRadius = radius.round();
    final radiusLabel = roundedRadius >= 1000 && roundedRadius % 100 == 0
        ? roundedRadius % 1000 == 0
              ? sheet.messages.collarFenceKilometers('${roundedRadius ~/ 1000}')
              : sheet.messages.collarFenceKilometers(
                  (roundedRadius / 1000).toStringAsFixed(1),
                )
        : sheet.messages.collarFenceMeters(roundedRadius);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return Container(
      key: const ValueKey('collar-fence-sheet'),
      padding: EdgeInsets.fromLTRB(
        14,
        14,
        14,
        14 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: const Color(0xF7FFFCF9),
        border: Border.all(color: const Color(0xE0FFFFFF)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F0F172A),
            offset: Offset(0, 14),
            blurRadius: 34,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(context),
          AnimatedSize(
            duration: duration,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _expanded
                ? _buildBody(context, radiusLabel)
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    // 用户口径 2026-10-13：顶部不再显示围栏名称（下方输入框里已经有了），
    // 只留折叠箭头 —— 点它 / 上下拖这一条仍能收起、展开整个面板。
    return GestureDetector(
      key: const ValueKey('collar-fence-sheet-header'),
      behavior: HitTestBehavior.opaque,
      onTap: _toggle,
      onVerticalDragEnd: _handleDragEnd,
      child: Center(
        child: ComicIcon(
          _expanded ? LucideIcons.chevronDown : LucideIcons.chevronUp,
          size: 20,
          color: const Color(0xFF6B7280),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, String radiusLabel) {
    final sheet = widget;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        _buildNameRow(),
        if (sheet.nameError != null && sheet.nameError!.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            sheet.nameError!,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFFD35238),
              fontSize: PetTextSize.micro,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ],
        if (sheet.isCreating) ...[
          const SizedBox(height: 10),
          _buildModeTabs(context),
        ],
        if (sheet.mode == _CollarFenceMode.radius) ...[
          const SizedBox(height: 11),
          Container(
            // 用户口径 2026-11-05：「整个安全半径的上下高度应该跟那个半径、
            // 自定义切换高度一致」——切换条是 40dp（见 [_buildModeTabs]），
            // 这里原来上下各 8dp 内边距 + 22dp 滑块 = 38dp，改成固定 40dp
            // 并把内边距收到只剩左右，滑块在行内垂直居中（视觉与 38dp 时
            // 上下各 9dp 一致）。
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F1ED),
              borderRadius: BorderRadius.circular(13),
            ),
            // 用户口径 2026-10-14：整行三段——最左「安全半径」文案（与上面
            // 「名称」行同款字号/字重/颜色）、中间拖动条、最右档位数值。
            child: Row(
              children: [
                Text(
                  sheet.messages.collarFenceRadiusLabel,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF77665E),
                    fontSize: PetTextSize.label,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  // 2026-12-25：滑块迁到 MiuixSlider（HyperOS 的 28dp 滑块）。
                  // 50m 步进保留：Material 的 divisions = 分段数，Miuix 的 steps
                  // 是内点数量，因此传 divisions − 1。
                  child: MiuixSlider(
                    height: 28,
                    value: clampCollarFenceRadius(sheet.radius),
                    min: collarFenceMinRadiusMeters,
                    max: collarFenceMaxRadiusMeters,
                    steps:
                        ((collarFenceMaxRadiusMeters -
                                    collarFenceMinRadiusMeters) /
                                collarFenceRadiusStepMeters)
                            .round() -
                        1,
                    enabled: sheet.radiusEnabled,
                    onValueChanged: sheet.radiusEnabled
                        ? sheet.onRadiusChanged
                        : null,
                  ),
                ),
                const SizedBox(width: 10),
                // 数值固定宽度 + 右对齐：滑块可用宽度不随「米 / 公里」文案
                // 长短变化而抖动。宽度按最长档位留量——「2000 米」实渲约 39dp。
                SizedBox(
                  width: 42,
                  child: Text(
                    radiusLabel,
                    textAlign: TextAlign.right,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: Color(0xFF1978E4),
                      fontSize: PetTextSize.micro,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (sheet.mode == _CollarFenceMode.custom) ...[
          const SizedBox(height: 11),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F1ED),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                const ComicIcon(
                  LucideIcons.pawPrint,
                  size: 15,
                  color: collarCarePrimary,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    _fencePointRemainingLabel(
                      sheet.customPointCount,
                      messages: sheet.messages,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: Color(0xFF6B7280),
                      fontSize: PetTextSize.micro,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.medium,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _fencePointCountLabel(sheet.customPointCount),
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: collarCarePrimary,
                    fontSize: PetTextSize.micro,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 11),
        // 动作行一律走全 App 唯一的双列行动按钮 [PetDialogActionButton]（主行动 =
        // 珊瑚玻璃胶囊，次行动 = 米白平底，见 AGENTS §56/§58；用户口径
        // 2026-10-15「app 内所有类似这样的按钮，都重新修改为新的按钮规范」）。
        // 几何沿用原值——可见高 46dp、12 号字 w800 与 8dp 间距；两列**等宽**
        // （用户口径 2026-10-13「重新设置按钮和保存围栏按钮一样宽」，覆盖这里
        // 原本的 100 : 135 双列配比）；
        // 圆角并入规范的 [PetRadius.control]（原自写 14），自写的「实色平按钮」
        // （珊瑚实底 / 米白实底）随材质下线。原实现是 `DeviceTapTarget`（只有按下
        // 换色、没有按压缩放，且换色口径随玻璃面片下线），故 `feedback: none`；
        // 不可点态改走共享按钮自带的两档禁用口径（主行动米白底 + 次要字色、
        // 次行动米白底 + 更浅的字色），仍然不响应点击。
        Row(
          children: [
            Expanded(
              child: PetDialogActionButton(
                label: sheet.messages.collarFenceResetLabel,
                onTap: sheet.enabled ? sheet.onReset : null,
                height: 46,
                fontSize: PetTextSize.caption,
                semanticLabel: sheet.messages.collarFenceResetLabel,
                feedback: PetPressFeedback.none,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PetDialogActionButton(
                label: sheet.messages.collarFenceSaveLabel,
                onTap: sheet.saveEnabled ? sheet.onSave : null,
                primary: true,
                height: 46,
                fontSize: PetTextSize.caption,
                semanticLabel: sheet.messages.collarFenceSaveLabel,
                feedback: PetPressFeedback.none,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildNameRow() {
    final sheet = widget;
    final hasError =
        sheet.nameError != null && sheet.nameError!.trim().isNotEmpty;
    final borderColor = hasError
        ? const Color(0xFFD35238)
        : const Color(0xFFE5E7EB);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(11),
      borderSide: BorderSide(color: borderColor),
    );
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          // 用户口径 2026-10-13：标签字号从 11 放大到 13（与输入框正文同号），
          // 并去掉原来固定 64dp 的标签槽 —— 那槽位让「名称」后面空出一大截，
          // 输入框看着离标签很远；现在标签按内容自适应，间距收到 10dp。
          Text(
            sheet.messages.collarFenceNameLabel,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF77665E),
              fontSize: PetTextSize.label,
              fontWeight: PetTextWeight.medium,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              key: const ValueKey('fence-setup-name-input'),
              controller: sheet.nameController,
              focusNode: _nameFocusNode,
              readOnly: !sheet.enabled,
              maxLength: 12,
              maxLines: 1,
              textInputAction: TextInputAction.done,
              onSubmitted: sheet.enabled
                  ? (_) => sheet.onNameSubmitted()
                  : null,
              style: const TextStyle(
                color: Color(0xFF544943),
                fontSize: PetTextSize.label,
                fontWeight: PetTextWeight.medium,
              ),
              decoration: InputDecoration(
                isDense: true,
                counterText: '',
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 9,
                ),
                hintText: sheet.messages.collarFenceNameHint,
                hintStyle: const TextStyle(
                  color: Color(0xFFB1A29A),
                  fontSize: PetTextSize.label,
                ),
                border: border,
                enabledBorder: border,
                focusedBorder: border,
                disabledBorder: border,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeTabs(BuildContext context) {
    final sheet = widget;
    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFEBE6E3),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          for (final (value, label) in [
            (
              _CollarFenceMode.radius,
              sheet.messages.collarFenceRadiusModeTitle,
            ),
            (
              _CollarFenceMode.custom,
              sheet.messages.collarFenceCustomModeTitle,
            ),
          ]) ...[
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: sheet.enabled && sheet.onModeChanged != null
                    ? () => sheet.onModeChanged!(value)
                    : null,
                child: RepaintBoundary(
                  child: AnimatedContainer(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 160),
                    decoration: BoxDecoration(
                      // 选中片底色是「白 ↔ 透明」的隐式动画（`AnimatedContainer`）：
                      // 未选中态必须取**同色相 alpha = 0**（`0x00FFFFFF`），不能用
                      // `Colors.transparent`（`0x00000000`）—— `Color.lerp` 按通道
                      // 分别插值、不做预乘，中间帧会被算成半透明灰黑，于是切换时
                      // **整条**分段控件（选中片与未选中片同时）短暂变黑一下。
                      // 口径与 `PetColors.actionGlossLightFade` /
                      // `taskSkinGlassTrackShadeFade` 一致。
                      // 用户口径 2026-10-15：「新建安全围栏里『半径 / 自定义』切换时
                      // 整个模块短暂变黑」。
                      // 选中 = 浅珊瑚水洗档（面 + 发丝描边 + 珊瑚字），未选中 =
                      // 同色相 alpha 0；原来选中态的白面 + 落影下线（扁平口径）。
                      color: sheet.mode == value
                          ? PetFlatButtons.washFace
                          : PetFlatButtons.washFace.withValues(alpha: 0),
                      borderRadius: BorderRadius.circular(8),
                      border: sheet.mode == value
                          ? Border.all(
                              color: PetFlatButtons.washBorder,
                              width: PetFlatButtons.borderWidth,
                            )
                          : null,
                    ),
                    child: Center(
                      child: Text(
                        label,
                        textScaler: deviceTextScaler,
                        style: TextStyle(
                          color: sheet.mode == value
                              ? PetFlatButtons.washInk
                              : PetFlatButtons.softInk,
                          fontSize: PetTextSize.caption,
                          fontWeight: sheet.mode == value
                              ? PetTextWeight.medium
                              : PetTextWeight.regular,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FenceManagerCard extends StatelessWidget {
  const _FenceManagerCard({
    required this.area,
    required this.toggling,
    required this.onEdit,
    required this.onToggle,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final _CollarFenceArea area;
  final bool toggling;
  final VoidCallback? onEdit;
  final VoidCallback? onToggle;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final typeLabel = area.mode == _CollarFenceMode.radius
        ? messages.collarFenceRadiusModeTitle
        : messages.collarFenceCustomModeTitle;
    final statusLabel = area.enabled
        ? messages.collarFenceEnabledLabel
        : messages.collarFenceDisabledLabel;
    final accentColor = area.enabled ? collarCarePrimary : collarDisabledMuted;
    final icon = area.mode == _CollarFenceMode.radius
        ? LucideIcons.radar
        : LucideIcons.pentagon;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: toggling ? null : onEdit,
      child: Container(
        height: 104,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [collarCardGradientStart, collarCardGradientEnd],
          ),
          border: Border.all(color: collarCardBorder),
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
              color: collarCardShadow,
              offset: Offset(0, 8),
              blurRadius: 20,
            ),
          ],
        ),
        child: Row(
          children: [
            // 2026-12 图标口径：浅桃瓦片 + 24dp 细字形下线，改成一枚 44dp 的
            // 实色渐变扁平图标（暖白负形）——底板本身就是原来那块底色，不再
            // 「方块套方块」；启用 / 停用仍由底板色相（绿 / 暖灰）区分。
            ComicIcon(
              icon,
              size: 44,
              color: area.enabled
                  ? PetColors.iconFaceGreen
                  : PetColors.iconFaceStone,
              plate: true,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    area.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: collarCareText,
                      fontSize: PetTextSize.cardTitle,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: accentColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          '$typeLabel · $statusLabel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: collarCareMuted,
                            fontSize: PetTextSize.caption,
                            height: PetTextHeight.single,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // 2026-10-30 用户口径：全 App 开关统一成 [PetSwitch]（珊瑚渐变 +
            // 3D 底座 + 红色投影）；原 M3 `Switch` 只有纯色轨道。
            PetSwitch(
              value: area.enabled,
              onChanged: toggling ? null : (_) => onToggle?.call(),
            ),
            const SizedBox(width: 6),
            const ComicIcon(
              LucideIcons.chevronRight,
              size: 22,
              color: Color(0xFFCCCCCC),
            ),
          ],
        ),
      ),
    );
  }
}

class _FenceNameEditChip extends StatelessWidget {
  const _FenceNameEditChip({
    required this.name,
    required this.onTap,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final String name;
  final VoidCallback? onTap;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        // 次行动档（扁平口径）：白底 + 一条发丝描边，落影下线。
        // 36 高、18 圆角、横 14 内距与 15dp 铅笔未动。
        decoration: BoxDecoration(
          color: PetFlatButtons.secondaryFace,
          border: Border.all(
            color: PetFlatButtons.secondaryBorder,
            width: PetFlatButtons.borderWidth,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ComicIcon(
              LucideIcons.pencil,
              size: 15,
              color: PetFlatButtons.washInk,
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 200),
              child: Text(
                name.trim().isEmpty
                    ? messages.collarFenceNameHudPlaceholder
                    : name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: deviceTextScaler,
                style: TextStyle(
                  color: name.trim().isEmpty
                      ? PetFlatButtons.softInk
                      : PetFlatButtons.secondaryInk,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FenceNameDialog extends StatelessWidget {
  const _FenceNameDialog({
    required this.controller,
    required this.error,
    required this.onCancel,
    required this.onSave,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final TextEditingController controller;
  final String? error;
  final VoidCallback onCancel;
  final VoidCallback onSave;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: const ValueKey('collar-fence-name-dialog'),
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onCancel,
            child: const ColoredBox(color: Color(0x420F172A)),
          ),
        ),
        Padding(
          // 键盘弹出时把弹窗整体抬到输入法上方，跟随 viewInsets 平滑移动。
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Center(
            child: Container(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F8FC),
                border: Border.all(color: const Color(0xE6FFFFFF)),
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x290F172A),
                    offset: Offset(0, 18),
                    blurRadius: 42,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Text(
                      messages.collarFenceNameDialogTitle,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: collarCareText,
                        fontSize: PetTextSize.pageTitle,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Text(
                      messages.collarFenceNameDialogDetail,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: Color(0xFF8C7B73),
                        fontSize: PetTextSize.micro,
                      ),
                    ),
                  ),
                  const SizedBox(height: 17),
                  Text(
                    messages.collarFenceNameFieldLabel,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: Color(0xFF6D5C54),
                      fontSize: PetTextSize.caption,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: 7),
                  SizedBox(
                    width: double.infinity,
                    child: PetType.withFixedTextScaling(
                      context: context,
                      child: TextField(
                        key: const ValueKey('collar-fence-name-input'),
                        controller: controller,
                        maxLength: 12,
                        maxLines: 1,
                        style: const TextStyle(
                          color: Color(0xFF544943),
                          fontSize: PetTextSize.body,
                        ),
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: messages.collarFenceNameFieldHint,
                          hintStyle: const TextStyle(
                            color: Color(0xFFB7ABA5),
                            fontSize: PetTextSize.body,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFFE7D9D1),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFFEA886C),
                            ),
                          ),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 24,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6, left: 2),
                      child: Text(
                        error ?? '',
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: Color(0xFF135DB3),
                          fontSize: PetTextSize.micro,
                        ),
                      ),
                    ),
                  ),
                  // 动作行同样并入全 App 唯一的双列按钮 [PetDialogActionButton]
                  // （本轮用户口径「和新的按钮规范不一致」）；几何沿用原值——
                  // 48dp 可见高、12 号字 w800、10 : 12 的双列配比与 9dp 间距，
                  // 圆角并入 [PetRadius.control]（原自写 14），原来的「实色平按钮」
                  // 随材质下线；原实现是 `DeviceTapTarget`（无按压缩放）故
                  // `feedback: none`。
                  Row(
                    children: [
                      Expanded(
                        flex: 10,
                        child: PetDialogActionButton(
                          label: messages.cancelLabel,
                          onTap: onCancel,
                          height: 48,
                          fontSize: PetTextSize.caption,
                          semanticLabel: messages.cancelLabel,
                          feedback: PetPressFeedback.none,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        flex: 12,
                        child: PetDialogActionButton(
                          label: messages.saveLabel,
                          onTap: onSave,
                          primary: true,
                          height: 48,
                          fontSize: PetTextSize.caption,
                          semanticLabel: messages.saveLabel,
                          feedback: PetPressFeedback.none,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
