import 'dart:async';
import 'dart:math' as math;

import 'package:csp_amap_flutter_map/base/csp_amap_flutter_base.dart'
    as csp_base;
import 'package:csp_amap_flutter_map/csp_amap_flutter_map.dart' as csp;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/infrastructure_providers.dart';
import '../widgets/map_unavailable_placeholder.dart';
import 'amap_creation_params.dart';
import 'native_amap_controller.dart';
import 'native_amap_models.dart';

const String _nativeAmapAndroidViewType = 'native_amap_view';

typedef NativeMapCreatedCallback =
    void Function(NativeAmapController controller);

class NativeAmapWidget extends ConsumerWidget {
  const NativeAmapWidget({
    required this.initialCameraPosition,
    this.options = const NativeAmapOptions(),
    this.markers = const <NativeMarker>{},
    this.polylines = const <NativePolyline>{},
    this.polygons = const <NativePolygon>{},
    this.circles = const <NativeCircle>{},
    this.onMapCreated,
    this.onLocationChanged,
    this.onMapTap,
    this.onMarkerTap,
    this.onMarkerDragEnd,
    this.gestureRecognizers = const <Factory<OneSequenceGestureRecognizer>>{},
    super.key,
  });

  final NativeCameraPosition initialCameraPosition;
  final NativeAmapOptions options;
  final Set<NativeMarker> markers;
  final Set<NativePolyline> polylines;
  final Set<NativePolygon> polygons;
  final Set<NativeCircle> circles;
  final NativeMapCreatedCallback? onMapCreated;
  final ValueChanged<NativeLocation>? onLocationChanged;

  /// 地图空白区域单击回调（点击标记不会触发）。
  final ValueChanged<NativeLatLng>? onMapTap;

  /// 标记点击回调，参数为自定义标记 id。
  final ValueChanged<String>? onMarkerTap;

  /// 标记拖拽结束回调。
  final ValueChanged<NativeMarkerDragEnd>? onMarkerDragEnd;
  final Set<Factory<OneSequenceGestureRecognizer>> gestureRecognizers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 预览 / widget 测试环境保持原有空实现（不依赖 ProviderScope）。
    if (_isTestEnvironment) {
      return const SizedBox.expand();
    }
    // 地图能力开关（默认关、失败关）：关闭时绝不创建 PlatformView / AMapWidget，
    // 统一显示占位。这是所有地图的**最后一道兜底**：即使某个页面漏了判断，
    // 也不会真的调用地图 SDK。
    if (!ref.watch(amapAvailableProvider)) {
      return const MapUnavailablePlaceholder();
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return _NativeAmapAndroidView(
        viewType: _nativeAmapAndroidViewType,
        creationParams: _androidCreationParams(),
        gestureRecognizers: gestureRecognizers,
        onMapCreated: onMapCreated,
        onLocationChanged: onLocationChanged,
        onMapTap: onMapTap,
        onMarkerTap: onMarkerTap,
        onMarkerDragEnd: onMarkerDragEnd,
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return _NativeAmapIosView(
        initialCameraPosition: initialCameraPosition,
        options: options,
        markers: markers,
        polylines: polylines,
        polygons: polygons,
        circles: circles,
        onMapCreated: onMapCreated,
        onLocationChanged: onLocationChanged,
        onMapTap: onMapTap,
        onMarkerTap: onMarkerTap,
        onMarkerDragEnd: onMarkerDragEnd,
      );
    }
    return const SizedBox.expand();
  }

  bool get _isTestEnvironment {
    return WidgetsBinding.instance.runtimeType.toString().contains(
      'TestWidgetsFlutterBinding',
    );
  }

  Map<String, dynamic> _androidCreationParams() {
    return <String, dynamic>{
      'initialCameraPosition': initialCameraPosition.toMap(),
      'options': options.toMap(),
      'markers': markers
          .map((marker) => marker.toMap())
          .toList(growable: false),
      'polylines': polylines
          .map((polyline) => polyline.toMap())
          .toList(growable: false),
      'polygons': polygons
          .map((polygon) => polygon.toMap())
          .toList(growable: false),
      'circles': circles
          .map((circle) => circle.toMap())
          .toList(growable: false),
    };
  }
}

class _NativeAmapAndroidView extends StatefulWidget {
  const _NativeAmapAndroidView({
    required this.viewType,
    required this.creationParams,
    required this.gestureRecognizers,
    required this.onMapCreated,
    required this.onLocationChanged,
    required this.onMapTap,
    required this.onMarkerTap,
    required this.onMarkerDragEnd,
  });

  final String viewType;
  final Map<String, dynamic> creationParams;
  final Set<Factory<OneSequenceGestureRecognizer>> gestureRecognizers;
  final NativeMapCreatedCallback? onMapCreated;
  final ValueChanged<NativeLocation>? onLocationChanged;
  final ValueChanged<NativeLatLng>? onMapTap;
  final ValueChanged<String>? onMarkerTap;
  final ValueChanged<NativeMarkerDragEnd>? onMarkerDragEnd;

  @override
  State<_NativeAmapAndroidView> createState() => _NativeAmapAndroidViewState();
}

class _NativeAmapAndroidViewState extends State<_NativeAmapAndroidView> {
  MethodChannel? _locationChannel;
  NativeAmapMethodChannelController? _methodChannelController;
  bool _mapReady = false;

  @override
  Widget build(BuildContext context) {
    return PlatformViewLink(
      viewType: widget.viewType,
      surfaceFactory: _buildSurface,
      onCreatePlatformView: _createPlatformView,
    );
  }

  @override
  void didUpdateWidget(covariant _NativeAmapAndroidView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 注意：不能用 `mapEquals` 做这里的判断。`creationParams` 每次 build 都是
    // 新 Map + 新 List，浅比较必然为 false → 每次重建都把整份地图几何重发一次
    // 平台通道（轨迹播放时地图子树每 50ms 重建，约 20 次/秒）。
    // `amapCreationParamsEqual` 递归比较内容，只有几何真的变化才下发。
    if (amapCreationParamsEqual(
      oldWidget.creationParams,
      widget.creationParams,
    )) {
      return;
    }
    if (!_mapReady) return;
    unawaited(_sendUpdateMap());
  }

  Widget _buildSurface(
    BuildContext context,
    PlatformViewController controller,
  ) {
    return AndroidViewSurface(
      controller: controller as AndroidViewController,
      gestureRecognizers: widget.gestureRecognizers,
      hitTestBehavior: PlatformViewHitTestBehavior.opaque,
    );
  }

  PlatformViewController _createPlatformView(
    PlatformViewCreationParams params,
  ) {
    final mapId = params.id;
    final nativeController = NativeAmapMethodChannelController(mapId: mapId);
    _methodChannelController = nativeController;

    final channel = MethodChannel('native_amap_$mapId');
    _locationChannel = channel;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'cameraMove') {
        nativeController.notifyCameraMoved();
        return;
      }
      if (call.method == 'locationChanged') {
        final raw = call.arguments;
        if (raw is Map) {
          widget.onLocationChanged?.call(
            NativeLocation.fromMap(raw.cast<dynamic, dynamic>()),
          );
        }
        return;
      }
      if (call.method == 'mapTapped' && call.arguments is List) {
        final raw = call.arguments as List;
        if (raw.length >= 2) {
          widget.onMapTap?.call(
            NativeLatLng(
              (raw[0] as num).toDouble(),
              (raw[1] as num).toDouble(),
            ),
          );
        }
        return;
      }
      if (call.method == 'markerTapped' && call.arguments is String) {
        widget.onMarkerTap?.call(call.arguments as String);
        return;
      }
      if (call.method == 'markerDragEnd' && call.arguments is Map) {
        final raw = call.arguments as Map;
        final id = raw['id'];
        final position = raw['position'];
        if (id is String && position is List && position.length >= 2) {
          widget.onMarkerDragEnd?.call(
            NativeMarkerDragEnd(
              id: id,
              latitude: (position[0] as num).toDouble(),
              longitude: (position[1] as num).toDouble(),
            ),
          );
        }
      }
    });

    final controller = PlatformViewsService.initSurfaceAndroidView(
      id: mapId,
      viewType: widget.viewType,
      layoutDirection: TextDirection.ltr,
      creationParams: widget.creationParams,
      creationParamsCodec: const StandardMessageCodec(),
      onFocus: () => params.onFocusChanged(true),
    );

    controller.addOnPlatformViewCreatedListener(params.onPlatformViewCreated);
    controller.addOnPlatformViewCreatedListener((_) {
      _mapReady = true;
      unawaited(_sendUpdateMap());
      widget.onMapCreated?.call(nativeController);
    });
    return controller;
  }

  Future<void> _sendUpdateMap() async {
    try {
      await _locationChannel?.invokeMethod<void>(
        'updateMap',
        widget.creationParams,
      );
    } on Object {
      // The native view may not be registered during a stale hot-restart.
      // The next full build/reload will create and update the map normally.
    }
  }

  @override
  void dispose() {
    unawaited(_methodChannelController?.dispose());
    _methodChannelController = null;
    _locationChannel?.setMethodCallHandler(null);
    _locationChannel = null;
    _mapReady = false;
    super.dispose();
  }
}

class _NativeAmapIosView extends StatefulWidget {
  const _NativeAmapIosView({
    required this.initialCameraPosition,
    required this.options,
    required this.markers,
    required this.polylines,
    required this.polygons,
    required this.circles,
    required this.onMapCreated,
    required this.onLocationChanged,
    required this.onMapTap,
    required this.onMarkerTap,
    required this.onMarkerDragEnd,
  });

  final NativeCameraPosition initialCameraPosition;
  final NativeAmapOptions options;
  final Set<NativeMarker> markers;
  final Set<NativePolyline> polylines;
  final Set<NativePolygon> polygons;
  final Set<NativeCircle> circles;
  final NativeMapCreatedCallback? onMapCreated;
  final ValueChanged<NativeLocation>? onLocationChanged;
  final ValueChanged<NativeLatLng>? onMapTap;
  final ValueChanged<String>? onMarkerTap;
  final ValueChanged<NativeMarkerDragEnd>? onMarkerDragEnd;

  @override
  State<_NativeAmapIosView> createState() => _NativeAmapIosViewState();
}

class _NativeAmapIosViewState extends State<_NativeAmapIosView> {
  _NativeAmapIosController? _controller;

  @override
  Widget build(BuildContext context) {
    return csp.AMapWidget(
      initialCameraPosition: _cameraPosition(),
      trafficEnabled: widget.options.trafficEnabled,
      buildingsEnabled: widget.options.buildingsEnabled,
      labelsEnabled: widget.options.labelsEnabled,
      compassEnabled: widget.options.compassEnabled,
      scaleEnabled: widget.options.scaleEnabled,
      zoomGesturesEnabled: widget.options.zoomGesturesEnabled,
      scrollGesturesEnabled: widget.options.scrollGesturesEnabled,
      rotateGesturesEnabled: widget.options.rotateGesturesEnabled,
      tiltGesturesEnabled: widget.options.tiltGesturesEnabled,
      touchPoiEnabled: widget.options.touchPoiEnabled,
      myLocationEnabled: widget.options.myLocationEnabled,
      markers: widget.markers.map(_marker).toSet(),
      polylines: widget.polylines.map(_polyline).toSet(),
      polygons: <csp.Polygon>{
        ...widget.polygons.map(_polygon),
        ...widget.circles.map(_circleAsPolygon),
      },
      onMapCreated: (controller) {
        final wrapper = _NativeAmapIosController(controller);
        _controller = wrapper;
        widget.onMapCreated?.call(wrapper);
      },
      onCameraMove: (_) => _controller?.notifyCameraMoved(),
      onLocationChanged: widget.onLocationChanged == null
          ? null
          : (location) {
              widget.onLocationChanged?.call(_location(location));
            },
      onTap: widget.onMapTap == null
          ? null
          : (latLng) {
              widget.onMapTap?.call(
                NativeLatLng(latLng.latitude, latLng.longitude),
              );
            },
    );
  }

  csp.CameraPosition _cameraPosition() {
    return csp.CameraPosition(
      target: csp_base.LatLng(
        widget.initialCameraPosition.target.latitude,
        widget.initialCameraPosition.target.longitude,
      ),
      zoom: widget.initialCameraPosition.zoom,
      bearing: widget.initialCameraPosition.bearing,
      tilt: widget.initialCameraPosition.tilt,
    );
  }

  csp.Marker _marker(NativeMarker marker) {
    return csp.Marker(
      position: csp_base.LatLng(
        marker.position.latitude,
        marker.position.longitude,
      ),
      icon: marker.iconBytes == null
          ? csp.BitmapDescriptor.defaultMarkerWithHue(marker.hue)
          : csp.BitmapDescriptor.fromBytes(marker.iconBytes!),
      anchor: Offset(marker.anchor.dx, marker.anchor.dy),
      infoWindow: csp.InfoWindow(title: marker.title, snippet: marker.snippet),
      zIndex: marker.zIndex,
      clickable: marker.clickable,
      draggable: marker.draggable,
      onTap: marker.id == null
          ? null
          : (_) {
              widget.onMarkerTap?.call(marker.id!);
            },
      onDragEnd: marker.id == null
          ? null
          : (id, position) {
              widget.onMarkerDragEnd?.call(
                NativeMarkerDragEnd(
                  id: marker.id!,
                  latitude: position.latitude,
                  longitude: position.longitude,
                ),
              );
            },
    );
  }

  csp.Polyline _polyline(NativePolyline polyline) {
    return csp.Polyline(
      points: polyline.points
          .map((point) => csp_base.LatLng(point.latitude, point.longitude))
          .toList(growable: false),
      width: polyline.width,
      color: polyline.color,
      capType: switch (polyline.capType) {
        NativePolylineCapType.butt => csp.CapType.butt,
        NativePolylineCapType.square => csp.CapType.square,
        NativePolylineCapType.round => csp.CapType.round,
      },
      joinType: switch (polyline.joinType) {
        NativePolylineJoinType.bevel => csp.JoinType.bevel,
        NativePolylineJoinType.miter => csp.JoinType.miter,
        NativePolylineJoinType.round => csp.JoinType.round,
      },
    );
  }

  csp.Polygon _polygon(NativePolygon polygon) {
    return csp.Polygon(
      points: polygon.points
          .map((point) => csp_base.LatLng(point.latitude, point.longitude))
          .toList(growable: false),
      strokeWidth: polygon.strokeWidth,
      strokeColor: polygon.strokeColor,
      fillColor: polygon.fillColor,
    );
  }

  /// iOS 侧 csp 层未提供 Circle 覆盖物，用 64 边多边形近似圆形，
  /// 渲染效果与 Android 原生圆形一致。
  csp.Polygon _circleAsPolygon(NativeCircle circle) {
    const segments = 64;
    final points = List<csp_base.LatLng>.generate(segments, (index) {
      final angle = index * 2 * math.pi / segments;
      final latOffset = circle.radiusMeters * math.cos(angle) / 111320.0;
      final lngOffset =
          circle.radiusMeters *
          math.sin(angle) /
          (111320.0 *
              math
                  .cos(circle.center.latitude * math.pi / 180)
                  .abs()
                  .clamp(0.01, 1.0));
      return csp_base.LatLng(
        circle.center.latitude + latOffset,
        circle.center.longitude + lngOffset,
      );
    });
    return csp.Polygon(
      points: points,
      strokeWidth: circle.strokeWidth,
      strokeColor: circle.strokeColor,
      fillColor: circle.fillColor,
    );
  }

  NativeLocation _location(csp_base.AMapLocation location) {
    return NativeLocation(
      latLng: NativeLatLng(location.latLng.latitude, location.latLng.longitude),
      provider: location.provider,
      accuracy: location.accuracy,
      altitude: location.altitude,
      bearing: location.bearing,
      speed: location.speed,
      time: location.time,
    );
  }
}

class _NativeAmapIosController extends NativeAmapController {
  _NativeAmapIosController(this._delegate);

  final csp.AMapController _delegate;
  final StreamController<void> _cameraMovedController =
      StreamController<void>.broadcast();

  @override
  Stream<void> get onCameraMoved => _cameraMovedController.stream;

  void notifyCameraMoved() {
    if (!_cameraMovedController.isClosed) {
      _cameraMovedController.add(null);
    }
  }

  /// iOS 侧 csp 控制器未暴露截屏能力，返回 null 表示不支持冻结。
  @override
  Future<Uint8List?> captureScreenShot() async => null;

  /// iOS 侧 csp 控制器未暴露相机位置查询，返回 null 表示不支持冻结。
  @override
  Future<NativeCameraPosition?> currentCameraPosition() async => null;

  @override
  Future<Offset> toScreenLocation(NativeLatLng point) async {
    final screen = await _delegate.toScreenCoordinate(
      csp_base.LatLng(point.latitude, point.longitude),
    );
    return Offset(screen.x.toDouble(), screen.y.toDouble());
  }

  @override
  Future<void> moveTo(
    NativeLatLng target, {
    double? zoom,
    bool animated = true,
    int duration = 250,
  }) {
    return _delegate.moveCamera(
      csp.CameraUpdate.newLatLngZoom(
        csp_base.LatLng(target.latitude, target.longitude),
        zoom ?? _delegateInitialZoom,
      ),
      animated: animated,
      duration: duration,
    );
  }

  double get _delegateInitialZoom => 15;

  @override
  Future<void> moveToBounds(
    NativeLatLng southwest,
    NativeLatLng northeast, {
    double padding = 72,
    bool animated = true,
    int duration = 250,
  }) {
    return _delegate.moveCamera(
      csp.CameraUpdate.newLatLngBounds(
        csp_base.LatLngBounds(
          southwest: csp_base.LatLng(southwest.latitude, southwest.longitude),
          northeast: csp_base.LatLng(northeast.latitude, northeast.longitude),
        ),
        padding,
      ),
      animated: animated,
      duration: duration,
    );
  }

  @override
  Future<void> dispose() async {
    await _cameraMovedController.close();
  }
}
