import 'dart:math' as math;

import 'native_amap_models.dart';

/// 按 Web Mercator 估算把 [southwest] / [northeast] 框出的范围完整放进
/// 视口所需的缩放级别。
///
/// 这里是全工程**唯一**一份「按范围算 zoom」的公式：地图页的自动取景
/// （`ActivityMapView._zoomForBounds`）与安全围栏预览页的取景共用它，不要再
/// 各自复制一份。公式与高德的 `getScalePerPixel` 同源：
/// `zoom = log2(156543.03392 × cos(lat) / 每像素米数)`。
///
/// [viewportWidth] / [viewportHeight] 与 [padding] 必须使用**同一单位**：
/// * 要与原生 `moveToBounds` 的取景结果对齐时，传**物理像素**与原生 padding
///   的像素值；
/// * 只做布局层的相对估算时，传逻辑像素与逻辑 padding 即可。
///
/// 视口或范围异常时返回一个保守值，避免算出 0 / 负数缩放。
double zoomForLatLngBounds({
  required NativeLatLng southwest,
  required NativeLatLng northeast,
  required double viewportWidth,
  required double viewportHeight,
  double padding = 0,
}) {
  final minLat = math.min(southwest.latitude, northeast.latitude);
  final maxLat = math.max(southwest.latitude, northeast.latitude);
  final minLng = math.min(southwest.longitude, northeast.longitude);
  final maxLng = math.max(southwest.longitude, northeast.longitude);
  final latitude = (minLat + maxLat) / 2;
  final cosLat = math.cos(latitude * math.pi / 180).abs().clamp(0.01, 1.0);
  final spanMetersLat = (maxLat - minLat) * 111320.0;
  final spanMetersLng = (maxLng - minLng) * 111320.0 * cosLat;
  final availableWidth = math.max(1.0, viewportWidth - padding * 2);
  final availableHeight = math.max(1.0, viewportHeight - padding * 2);
  final resolution = math.max(
    spanMetersLng / availableWidth,
    spanMetersLat / availableHeight,
  );
  if (!resolution.isFinite || resolution <= 0) return 18;
  return math.log(156543.03392 * cosLat / resolution) / math.ln2;
}
