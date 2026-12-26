import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../native_amap/native_amap_controller.dart';
import '../native_amap/native_amap_models.dart';
import '../network/api_transport_types.dart';
import '../widgets/pet_location_pin.dart';
import 'device_models.dart';
import 'device_repository.dart';
import 'geofence_overlays.dart';

/// 围栏名称标签位图渲染器；默认使用 [renderFenceNameTextIcon]（与安全
/// 围栏界面一致的纯文字效果），测试可注入同步实现。
typedef GeofenceBadgeRenderer =
    Future<Uint8List?> Function({
      required String name,
      required double pixelRatio,
    });

/// 加载指定设备全部启用中的安全围栏，并转换成原生地图覆盖物交给 [builder]。
///
/// 四个地图界面（项圈实时定位、项圈详情、运动轨迹、首页运动健康）统一走
/// 这里取围栏，避免各页面复制加载/降级逻辑；加载失败或设备无围栏时给空集合，
/// 不阻塞地图本身渲染。
///
/// [builder] 的第三个参数 [markers] 是每个启用围栏区域中心的名称标签 marker
/// （深色小号文字 + 透明背景，锚定围栏几何中心），调用方按需叠加到地图上。
///
/// 传入 [mapController] 后，名称标签会根据地图当前缩放级别放大/缩小
/// （通过屏幕投影估算缩放，重渲染位图），不再固定一个大小。
class GeofenceOverlayBuilder extends ConsumerStatefulWidget {
  const GeofenceOverlayBuilder({
    required this.deviceId,
    required this.builder,
    this.badgeRenderer = renderFenceNameTextIcon,
    this.mapController,
    this.onEnabledFencesChanged,
    super.key,
  });

  /// 设备业务 ID；为空或拿不到仓库时不加载围栏。
  final String deviceId;

  final Widget Function(
    BuildContext context,
    Set<NativePolygon> polygons,
    Set<NativeCircle> circles,
    Set<NativeMarker> markers,
  )
  builder;

  final GeofenceBadgeRenderer badgeRenderer;

  /// 地图控制器；非空时名称标签随地图缩放。地图创建后由调用方回传。
  final NativeAmapController? mapController;

  /// 启用中围栏加载完成后回调（含空列表）。
  ///
  /// 供「安全围栏」显隐按钮所在页面判断设备是否已有可展示的围栏：
  /// 设备 ID 为空或仓库不支持围栏时也会以空列表回调，避免残留旧状态。
  final ValueChanged<List<Geofence>>? onEnabledFencesChanged;

  @override
  ConsumerState<GeofenceOverlayBuilder> createState() =>
      _GeofenceOverlayBuilderState();
}

class _GeofenceOverlayBuilderState
    extends ConsumerState<GeofenceOverlayBuilder> {
  RequestCancellation? _cancellation;
  Set<NativePolygon> _polygons = const <NativePolygon>{};
  Set<NativeCircle> _circles = const <NativeCircle>{};
  Set<NativeMarker> _markers = const <NativeMarker>{};
  bool _started = false;
  StreamSubscription<void>? _cameraSubscription;
  bool _scaleRefreshScheduled = false;
  bool _scaleReady = false;
  double _lastBadgeScale = 1;
  int _badgeGeneration = 0;
  int _fenceLoadGeneration = 0;
  List<Geofence> _enabledFences = const <Geofence>[];
  NativeLatLng? _scaleReference;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _syncController();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant GeofenceOverlayBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deviceId != widget.deviceId) {
      unawaited(_load());
    }
    if (oldWidget.mapController != widget.mapController) {
      _syncController();
    }
  }

  @override
  void dispose() {
    _cancellation?.cancel();
    unawaited(_cameraSubscription?.cancel());
    _cameraSubscription = null;
    _badgeGeneration++;
    super.dispose();
  }

  void _syncController() {
    unawaited(_cameraSubscription?.cancel());
    _cameraSubscription = null;
    final controller = widget.mapController;
    if (controller == null) return;
    _cameraSubscription = controller.onCameraMoved.listen(
      (_) => _scheduleScaleRefresh(),
    );
    _scheduleScaleRefresh();
  }

  Future<void> _load() async {
    _cancellation?.cancel();
    _badgeGeneration++;
    final fenceGeneration = ++_fenceLoadGeneration;
    _scaleReady = false;
    _lastBadgeScale = 1;
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    final deviceId = widget.deviceId.trim();
    if (deviceId.isEmpty) {
      if (mounted) {
        setState(() {
          _polygons = const <NativePolygon>{};
          _circles = const <NativeCircle>{};
          _markers = const <NativeMarker>{};
        });
      }
      _reportEnabledFences(const <Geofence>[], fenceGeneration);
      return;
    }
    final Object repository =
        ref.read(deviceRepositoryProvider) ?? const PreviewDeviceRepository();
    if (repository is! GeofenceRepository) {
      if (mounted) {
        setState(() {
          _polygons = const <NativePolygon>{};
          _circles = const <NativeCircle>{};
          _markers = const <NativeMarker>{};
        });
      }
      _reportEnabledFences(const <Geofence>[], fenceGeneration);
      return;
    }
    final geofenceRepository = repository;
    final result = await geofenceRepository.getGeofences(
      deviceId: deviceId,
      cancellation: cancellation,
    );
    if (!mounted || cancellation.isCancelled) return;
    final enabled = switch (result) {
      DeviceSucceeded<List<Geofence>>(:final value) => enabledGeofences(value),
      _ => const <Geofence>[],
    };
    _enabledFences = enabled;
    _scaleReference = enabled.isEmpty
        ? null
        : NativeLatLng(
            enabled.first.geometry.center.latitude,
            enabled.first.geometry.center.longitude,
          );
    // 围栏区域覆盖物立即下发，不等待名称标签位图，避免区域渲染被阻塞。
    setState(() {
      _polygons = geofencePolygons(enabled);
      _circles = geofenceCircles(enabled);
    });
    final generation = _badgeGeneration;
    final markers = await _buildNameMarkers(enabled);
    if (!mounted || cancellation.isCancelled) return;
    if (generation != _badgeGeneration) return;
    setState(() => _markers = markers);
    _reportEnabledFences(enabled, fenceGeneration);
    if (widget.mapController != null) {
      _scheduleScaleRefresh();
    }
  }

  /// 在帧结束后上报当前启用围栏，避免加载路径在 build 期间同步回调。
  void _reportEnabledFences(List<Geofence> fences, int generation) {
    final callback = widget.onEnabledFencesChanged;
    if (callback == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _fenceLoadGeneration) return;
      callback(List<Geofence>.unmodifiable(fences));
    });
  }

  /// 为每个启用围栏渲染「区域名称」标签 marker，锚定在围栏几何中心。
  /// 名称缺失或位图渲染失败时跳过该围栏，不阻塞区域覆盖物。
  Future<Set<NativeMarker>> _buildNameMarkers(
    List<Geofence> fences, {
    double scale = 1,
  }) async {
    final basePixelRatio = MediaQuery.devicePixelRatioOf(context);
    // 缩放通过放大渲染像素密度实现：位图尺寸随 scale 放大，
    // marker 在地图上显示为 scale 倍大小，锚点仍保持在围栏中心。
    final pixelRatio = basePixelRatio * scale;
    final markers = <NativeMarker>{};
    for (final fence in fences) {
      final name = fence.name.trim();
      if (name.isEmpty) continue;
      Uint8List? badge;
      try {
        badge = await widget.badgeRenderer(name: name, pixelRatio: pixelRatio);
      } on Object {
        badge = null;
      }
      if (badge == null) continue;
      markers.add(
        NativeMarker(
          id: 'geofence-name-${fence.geofenceId}',
          position: NativeLatLng(
            fence.geometry.center.latitude,
            fence.geometry.center.longitude,
          ),
          iconBytes: badge,
          anchor: const Offset(0.5, 0.5),
          zIndex: 4,
          clickable: false,
        ),
      );
    }
    return markers;
  }

  /// 相机移动后合并重投影并按阈值重渲染名称标签，避免高频事件反复重绘。
  void _scheduleScaleRefresh() {
    if (_scaleRefreshScheduled) return;
    _scaleRefreshScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scaleRefreshScheduled = false;
      if (!mounted) return;
      unawaited(_refreshBadgeScale());
    });
  }

  Future<void> _refreshBadgeScale() async {
    final controller = widget.mapController;
    final reference = _scaleReference;
    if (controller == null || reference == null) return;
    if (_enabledFences.isEmpty) return;
    final scale = await _estimateScale(controller, reference);
    if (!mounted) return;
    if (scale <= 0) return;
    final changed =
        !_scaleReady ||
        (scale - _lastBadgeScale).abs() / _lastBadgeScale >= 0.08;
    if (!changed) return;
    _lastBadgeScale = scale;
    _scaleReady = true;
    final generation = ++_badgeGeneration;
    final markers = await _buildNameMarkers(_enabledFences, scale: scale);
    if (!mounted || generation != _badgeGeneration) return;
    setState(() => _markers = markers);
  }

  /// 通过屏幕投影估算当前缩放级别，返回相对基准缩放（zoom 14）的倍率。
  ///
  /// 用围栏中心与其正北 0.002°（约 222 米）两个点的屏幕像素距离推算
  /// 每像素米数，再按 Web Mercator 分辨率公式反推 zoom，最后换算为
  /// 2^(zoom - 14) 的倍率并做上下限保护。
  Future<double> _estimateScale(
    NativeAmapController controller,
    NativeLatLng reference,
  ) async {
    const latitudeDelta = 0.002;
    const metersPerDegreeLatitude = 111320.0;
    final a = await controller.toScreenLocation(reference);
    final b = await controller.toScreenLocation(
      NativeLatLng(reference.latitude + latitudeDelta, reference.longitude),
    );
    final distancePx = (b - a).distance;
    if (distancePx <= 0) return _lastBadgeScale;
    final metersPerPixel =
        (latitudeDelta * metersPerDegreeLatitude) / distancePx;
    final cosLatitude = math.cos(reference.latitude * math.pi / 180);
    final zoom =
        math.log(156543.03392 * cosLatitude / metersPerPixel) / math.ln2;
    const baseZoom = 14.0;
    return math.pow(2, zoom - baseZoom).clamp(0.5, 1.8).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _polygons, _circles, _markers);
  }
}
