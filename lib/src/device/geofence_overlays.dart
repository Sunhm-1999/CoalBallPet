import 'package:flutter/material.dart';

import '../native_amap/native_amap_models.dart';
import 'device_models.dart';

/// 围栏地图覆盖物配色，与项圈围栏编辑页/首页运动健康地图保持一致。
const geofencePalette = <Color>[
  Color(0xFFF2A55C),
  Color(0xFF5B9BD5),
  Color(0xFF6FAF6F),
  Color(0xFF9678D6),
  Color(0xFFD86C9B),
  Color(0xFF5EA8B8),
  Color(0xFFC7A24A),
  Color(0xFFE5685C),
];

/// 围栏默认色（与项圈围栏编辑页的默认强调色一致）。
const geofenceDefaultColor = Color(0xFF4397F7);

/// 根据围栏 ID 返回稳定的展示颜色；同一围栏在地图上颜色固定。
Color geofenceColorForId(String? geofenceId) {
  if (geofenceId == null || geofenceId.isEmpty) {
    return geofenceDefaultColor;
  }
  final hash = geofenceId.codeUnits.fold<int>(
    0,
    (value, code) => (value * 31 + code) & 0x7fffffff,
  );
  return geofencePalette[hash % geofencePalette.length];
}

/// 仅保留启用中的围栏（地图展示已生效的围栏区域）。
List<Geofence> enabledGeofences(Iterable<Geofence> fences) {
  return fences.where((fence) => fence.enabled).toList(growable: false);
}

/// 把启用中的多边形围栏转换成原生高德 Polygon 覆盖物。
Set<NativePolygon> geofencePolygons(Iterable<Geofence> fences) {
  return fences
      .where(
        (fence) =>
            fence.geometry.type == GeofenceGeometryType.polygon &&
            fence.geometry.points.length >= 3,
      )
      .map((fence) {
        final color = geofenceColorForId(fence.geofenceId);
        return NativePolygon(
          id: fence.geofenceId,
          points: fence.geometry.points
              .map((point) => NativeLatLng(point.latitude, point.longitude))
              .toList(growable: false),
          strokeWidth: 3,
          strokeColor: color,
          fillColor: color.withValues(alpha: 0.18),
        );
      })
      .toSet();
}

/// 把启用中的圆形围栏转换成原生高德 Circle 覆盖物。
Set<NativeCircle> geofenceCircles(Iterable<Geofence> fences) {
  return fences
      .where((fence) => fence.geometry.type == GeofenceGeometryType.circle)
      .map((fence) {
        final color = geofenceColorForId(fence.geofenceId);
        return NativeCircle(
          id: fence.geofenceId,
          center: NativeLatLng(
            fence.geometry.center.latitude,
            fence.geometry.center.longitude,
          ),
          radiusMeters: fence.geometry.radiusMeters.toDouble(),
          strokeWidth: 3,
          strokeColor: color,
          fillColor: color.withValues(alpha: 0.18),
        );
      })
      .toSet();
}
