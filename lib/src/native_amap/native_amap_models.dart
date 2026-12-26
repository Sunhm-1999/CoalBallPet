import 'dart:typed_data';
import 'dart:ui' show Color, Offset;

class NativeLatLng {
  const NativeLatLng(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  List<double> toJson() => <double>[latitude, longitude];
}

class NativeLocation {
  const NativeLocation({
    required this.latLng,
    this.provider = '',
    this.accuracy = 0,
    this.altitude = 0,
    this.bearing = 0,
    this.speed = 0,
    this.time = 0,
  });

  final NativeLatLng latLng;
  final String provider;
  final double accuracy;
  final double altitude;
  final double bearing;
  final double speed;
  final num time;

  factory NativeLocation.fromMap(Map<dynamic, dynamic> map) {
    final rawLatLng = map['latLng'];
    final latLng = rawLatLng is List
        ? NativeLatLng(
            (rawLatLng[0] as num).toDouble(),
            (rawLatLng[1] as num).toDouble(),
          )
        : const NativeLatLng(0, 0);
    return NativeLocation(
      latLng: latLng,
      provider: map['provider'] as String? ?? '',
      accuracy: (map['accuracy'] as num?)?.toDouble() ?? 0,
      altitude: (map['altitude'] as num?)?.toDouble() ?? 0,
      bearing: (map['bearing'] as num?)?.toDouble() ?? 0,
      speed: (map['speed'] as num?)?.toDouble() ?? 0,
      time: map['time'] as num? ?? 0,
    );
  }
}

class NativeCameraPosition {
  const NativeCameraPosition({
    required this.target,
    this.zoom = 10,
    this.bearing = 0,
    this.tilt = 0,
  });

  final NativeLatLng target;
  final double zoom;
  final double bearing;
  final double tilt;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'target': target.toJson(),
    'zoom': zoom,
    'bearing': bearing,
    'tilt': tilt,
  };
}

class NativeMarker {
  const NativeMarker({
    required this.position,
    this.id,
    this.hue = 0,
    this.title,
    this.snippet,
    this.zIndex = 0,
    this.iconBytes,
    this.anchor = const Offset(0.5, 1.0),
    this.clickable = true,
    this.draggable = false,
    this.fitToBounds = true,
  });

  final String? id;
  final NativeLatLng position;
  final double hue;
  final String? title;
  final String? snippet;
  final double zIndex;

  /// 自定义 marker 图标的 PNG 字节；为空时使用 [hue] 默认图标。
  final Uint8List? iconBytes;

  /// 图标上对应 marker 经纬度的锚点（相对图标左上角，0~1）。
  final Offset anchor;

  /// 是否可点击；关闭后点击该标记会落到地图点击事件上。
  final bool clickable;

  /// 是否可拖拽（拖拽结束通过 onMarkerDragEnd 回调）。
  final bool draggable;

  /// 是否参与地图自动取景范围；仅地图组件内部取景逻辑使用，不传给原生层。
  /// 我的定位等不重要的坐标点设为 false，避免把镜头拉远。
  final bool fitToBounds;

  Map<String, dynamic> toMap() => <String, dynamic>{
    if (id != null) 'id': id,
    'position': position.toJson(),
    'hue': hue,
    if (title != null) 'title': title,
    if (snippet != null) 'snippet': snippet,
    'zIndex': zIndex,
    if (iconBytes != null) 'iconBytes': iconBytes,
    'anchor': <double>[anchor.dx, anchor.dy],
    'clickable': clickable,
    'draggable': draggable,
  };
}

/// 标记拖拽结束事件（自定义标记 id + 结束经纬度）。
final class NativeMarkerDragEnd {
  const NativeMarkerDragEnd({
    required this.id,
    required this.latitude,
    required this.longitude,
  });

  final String id;
  final double latitude;
  final double longitude;
}

class NativePolyline {
  const NativePolyline({
    required this.points,
    this.id,
    this.width = 10,
    this.color = const Color(0xFF4397F7),
    this.capType = NativePolylineCapType.round,
    this.joinType = NativePolylineJoinType.round,
  });

  final String? id;
  final List<NativeLatLng> points;
  final double width;
  final Color color;
  final NativePolylineCapType capType;
  final NativePolylineJoinType joinType;

  Map<String, dynamic> toMap() => <String, dynamic>{
    if (id != null) 'id': id,
    'points': points.map((point) => point.toJson()).toList(growable: false),
    'width': width,
    'color': color.toARGB32(),
    'capType': capType.name,
    'joinType': joinType.name,
  };
}

enum NativePolylineCapType { butt, round, square }

enum NativePolylineJoinType { bevel, miter, round }

/// 多边形覆盖物（如自定义形状的安全围栏）。
///
/// Android 由原生高德地图直接绘制；iOS 侧通过 csp_amap_flutter_map 的
/// Polygon 渲染。
class NativePolygon {
  const NativePolygon({
    required this.points,
    this.id,
    this.strokeWidth = 3,
    this.strokeColor = const Color(0xFF4E7B5B),
    this.fillColor = const Color(0x294E7B5B),
  });

  final String? id;
  final List<NativeLatLng> points;
  final double strokeWidth;
  final Color strokeColor;
  final Color fillColor;

  Map<String, dynamic> toMap() => <String, dynamic>{
    if (id != null) 'id': id,
    'points': points.map((point) => point.toJson()).toList(growable: false),
    'strokeWidth': strokeWidth,
    'strokeColor': strokeColor.toARGB32(),
    'fillColor': fillColor.toARGB32(),
  };
}

/// 圆形覆盖物（如半径模式的电子围栏）。
///
/// Android 使用原生高德 Circle；iOS 由调用方把圆形近似为多边形绘制。
class NativeCircle {
  const NativeCircle({
    required this.center,
    required this.radiusMeters,
    this.id,
    this.strokeWidth = 3,
    this.strokeColor = const Color(0xFF4E7B5B),
    this.fillColor = const Color(0x294E7B5B),
  });

  final String? id;
  final NativeLatLng center;
  final double radiusMeters;
  final double strokeWidth;
  final Color strokeColor;
  final Color fillColor;

  Map<String, dynamic> toMap() => <String, dynamic>{
    if (id != null) 'id': id,
    'center': center.toJson(),
    'radiusMeters': radiusMeters,
    'strokeWidth': strokeWidth,
    'strokeColor': strokeColor.toARGB32(),
    'fillColor': fillColor.toARGB32(),
  };
}

class NativeAmapOptions {
  const NativeAmapOptions({
    this.trafficEnabled = false,
    this.buildingsEnabled = true,
    this.labelsEnabled = true,
    this.compassEnabled = false,
    this.scaleEnabled = true,
    this.zoomGesturesEnabled = true,
    this.scrollGesturesEnabled = true,
    this.rotateGesturesEnabled = true,
    this.tiltGesturesEnabled = true,
    this.touchPoiEnabled = true,
    this.myLocationEnabled = false,
    this.renderFps = 0,
  });

  final bool trafficEnabled;
  final bool buildingsEnabled;
  final bool labelsEnabled;
  final bool compassEnabled;
  final bool scaleEnabled;
  final bool zoomGesturesEnabled;
  final bool scrollGesturesEnabled;
  final bool rotateGesturesEnabled;
  final bool tiltGesturesEnabled;
  final bool touchPoiEnabled;
  final bool myLocationEnabled;
  final int renderFps;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'trafficEnabled': trafficEnabled,
    'buildingsEnabled': buildingsEnabled,
    'labelsEnabled': labelsEnabled,
    'compassEnabled': compassEnabled,
    'scaleEnabled': scaleEnabled,
    'zoomGesturesEnabled': zoomGesturesEnabled,
    'scrollGesturesEnabled': scrollGesturesEnabled,
    'rotateGesturesEnabled': rotateGesturesEnabled,
    'tiltGesturesEnabled': tiltGesturesEnabled,
    'touchPoiEnabled': touchPoiEnabled,
    'myLocationEnabled': myLocationEnabled,
    'renderFps': renderFps,
  };
}
