import 'dart:math' as math;

import '../native_amap/native_amap_models.dart';
import 'route_track_geometry.dart';

/// 贴路几何的来源。
///
/// - [routePlanning] / [traceMatching]：服务端 `activity/track_path` 生成；
/// - [clientFallback]：服务端不可用时客户端用高德 Web 服务现算；
/// - [none]：未生成（`paths` 为空）。
enum ActivityTrackPathSource {
  routePlanning,
  traceMatching,
  clientFallback,
  none,
}

/// 贴路折线点。
final class ActivityTrackPathPoint {
  const ActivityTrackPathPoint({
    required this.latitude,
    required this.longitude,
    required this.fixIndex,
  });

  ActivityTrackPathPoint.fromFix(RouteTrackFix fix, {required this.fixIndex})
    : latitude = fix.latitude,
      longitude = fix.longitude;

  final double latitude;
  final double longitude;

  /// 原始点进度（`activity/track_path` 契约）：整数部分是区间起始原始点下标，
  /// 小数部分是沿该区间折线按距离推进的比例；沿同一条折线单调不减。
  final double fixIndex;
}

/// 一条贴路折线（段与段之间是「无法补路」的区间，不连线）。
final class ActivityTrackPath {
  ActivityTrackPath({
    required this.petId,
    required this.license,
    required this.date,
    required this.algorithmVersion,
    required this.source,
    required this.distanceM,
    required this.rawPointCount,
    required List<List<ActivityTrackPathPoint>> segments,
  }) : segments = List<List<ActivityTrackPathPoint>>.unmodifiable(
         segments.map(List<ActivityTrackPathPoint>.unmodifiable),
       );

  /// 客户端兜底生成时使用的算法版本（服务端版本从 1 开始）。
  static const int clientAlgorithmVersion = 0;

  final String petId;
  final String license;
  final DateTime date;
  final int algorithmVersion;
  final ActivityTrackPathSource source;
  final int distanceM;
  final int rawPointCount;
  final List<List<ActivityTrackPathPoint>> segments;

  /// 至少有一段能连成线。
  bool get isUsable => segments.any((segment) => segment.length >= 2);

  /// 播放/拖动截断：只保留 `fixIndex <= visibleFixCount - 1` 的点。
  ///
  /// [visibleFixCount] 为 null 时返回完整几何；语义与
  /// `visiblePointCount`（原始点个数）一致。
  List<List<ActivityTrackPathPoint>> visibleSegments(int? visibleFixCount) {
    if (visibleFixCount == null) return segments;
    final limit = visibleFixCount - 1;
    if (limit < 0) return const <List<ActivityTrackPathPoint>>[];
    final result = <List<ActivityTrackPathPoint>>[];
    for (final segment in segments) {
      final visible = <ActivityTrackPathPoint>[];
      for (final point in segment) {
        if (point.fixIndex > limit) break;
        visible.add(point);
      }
      if (visible.isNotEmpty) result.add(visible);
    }
    return result;
  }

  /// 贴路几何覆盖到的原始点下标区间（闭区间，按 `fixIndex` 取整，升序不重叠）。
  ///
  /// 用它与当天原始点数对比：服务端缓存可能早于当天新增的点（例如当天只上报到
  /// 10:35 时生成、之后又新增到 13:45），未覆盖区间必须由客户端自己的几何补线，
  /// 否则那一段会「能播放但没有线」。
  List<({int from, int to})> visibleFixSpans(int? visibleFixCount) {
    final spans = <({int from, int to})>[];
    for (final segment in visibleSegments(visibleFixCount)) {
      if (segment.isEmpty) continue;
      final from = segment.first.fixIndex.floor();
      final to = segment.last.fixIndex.floor();
      if (spans.isNotEmpty && from <= spans.last.to) {
        if (to > spans.last.to) {
          spans[spans.length - 1] = (from: spans.last.from, to: to);
        }
        continue;
      }
      spans.add((from: from, to: to));
    }
    return spans;
  }
}

/// 从 `[0, fixCount - 1]` 中扣掉 [spans] 已覆盖的区间，返回需要本地补线的区间。
///
/// 未覆盖区间从**上一段最后一个已覆盖原始点**开始（而不是它的下一个），这样
/// 本地补线能与贴路折线的端点接上：贴路折线终于原始点 `b`，本地几何要画
/// `b → b+1` 那一段才能在视线上连成一条。
List<({int from, int to})> activityTrackUncoveredSpans(
  List<({int from, int to})> spans,
  int fixCount,
) {
  if (fixCount <= 0) return const <({int from, int to})>[];
  final uncovered = <({int from, int to})>[];
  var cursor = 0;
  for (final span in spans) {
    if (span.from > cursor) {
      uncovered.add((from: cursor, to: math.min(span.from - 1, fixCount - 1)));
    }
    if (span.to > cursor) cursor = span.to;
    if (cursor >= fixCount) break;
  }
  // 只剩最后一个原始点没覆盖时不需要补线：贴路折线已经画到它前一个点，
  // 单独一个点连不成线。
  if (cursor < fixCount - 1) {
    uncovered.add((from: cursor, to: fixCount - 1));
  }
  return uncovered
      .where((span) => span.from <= span.to)
      .toList(growable: false);
}

/// 服务端贴路几何是否在「本地几何已判定为漂移的原始点」上留下了未补路的长弦。
///
/// 服务端对某个区间补路失败、或主动放弃时，会把相邻原始点**直连**留在同一条
/// `paths` 里：`fixIndex` 前后都是整数、中间没有任何插值点。这种弦可以长到
/// 1km 以上，画出来就是一条横穿湖面/街区的直线（2026-09-21 真机日志：
/// `fixIndex` 18→19 = 1115m、20→21 = 1145m，正好是一去一回的「甩出去又弹回来」）。
///
/// 本地几何对同一批原始点有自己的漂移判定（[RouteTrackGeometry.keptFixIndexes]
/// 会把「短时间出去又回来」的点剔除）。当一个**未补路的长弦**的端点落在本地已
/// 剔除的漂移点上时，两者的结论冲突：此时以本地几何为准——该贴路结果不可信，
/// 调用方应改用「去尖刺 + 客户端补路」的兜底链，而不是照画这条弦。
///
/// 只判定**未补路**（中间没有插值点）的弦：服务端补好的长腿即使端点是漂移点
/// 也照常采用，沿路折线不会因此被丢掉。
bool activityTrackPathCrossesDriftFix({
  required ActivityTrackPath path,
  required RouteTrackGeometry geometry,
  double minLegMeters = 200,
}) {
  if (geometry.rawFixCount < 2) return false;
  // 本地几何没有剔除任何点：没有「本地漂移判定」可供对照，不做判定。
  if (geometry.keptFixIndexes.length == geometry.rawFixCount) return false;
  final keptFixes = geometry.keptFixIndexes.toSet();
  for (final segment in path.segments) {
    for (var index = 1; index < segment.length; index++) {
      final from = segment[index - 1];
      final to = segment[index];
      // 有插值点 ⇒ 这一腿是服务端补出来的路网折线，不是原始点直连弦。
      if (from.fixIndex != from.fixIndex.floorToDouble() ||
          to.fixIndex != to.fixIndex.floorToDouble()) {
        continue;
      }
      final start = from.fixIndex.toInt();
      if (to.fixIndex.toInt() != start + 1) continue;
      if (start < 0 || start + 1 >= geometry.rawFixCount) continue;
      final length = activityTrackDistanceMeters(
        from.latitude,
        from.longitude,
        to.latitude,
        to.longitude,
      );
      if (length <= minLegMeters) continue;
      if (!keptFixes.contains(start) || !keptFixes.contains(start + 1)) {
        return true;
      }
    }
  }
  return false;
}

/// 组装绘制折线（带原始点进度）：贴路折线（沿道路）优先，**贴路未覆盖的原始点
/// 区间**用本地圆角几何补线，保证「能播放的点一定有线」。
///
/// 为什么必须补：服务端贴路几何可能只覆盖到当天某个时刻（缓存早于之后新增的
/// 原始点，例如只算到 10:35，而当天轨迹到 13:45），如果直接「有贴路就只画贴路」，
/// 后面的原始点会出现在播放进度里但没有红线。
///
/// 衔接处理：本地补线的起点会接上上一段末端（贴路点是路网坐标、原始点是 GPS
/// 坐标，两者可能差几十米），缺口超过 [maxJoinGapMeters] 才断开，避免把实测
/// 位置差画成一条假的直连。
List<List<RouteTrackDrawPoint>> activityTrackDrawSegments({
  required RouteTrackGeometry geometry,
  required ActivityTrackPath? path,
  double maxJoinGapMeters = 80,
}) {
  if (geometry.rawFixCount < 2) return const <List<RouteTrackDrawPoint>>[];
  final snapped = path?.segments ?? const <List<ActivityTrackPathPoint>>[];
  final spans = path?.visibleFixSpans(null) ?? const <({int from, int to})>[];
  final result = <List<RouteTrackDrawPoint>>[];
  var cursor = 0;
  for (var index = 0; index < spans.length; index++) {
    final span = spans[index];
    if (span.from > cursor) {
      _appendLocalRange(
        result,
        geometry,
        from: cursor,
        to: math.min(span.from - 1, geometry.rawFixCount - 1),
        maxJoinGapMeters: maxJoinGapMeters,
      );
    }
    if (index < snapped.length) {
      final segment = snapped[index];
      if (segment.length >= 2) {
        _appendWithConnector(result, <RouteTrackDrawPoint>[
          for (final point in segment)
            RouteTrackDrawPoint(
              latitude: point.latitude,
              longitude: point.longitude,
              fixIndex: point.fixIndex,
            ),
        ], maxJoinGapMeters);
      }
    }
    cursor = math.max(cursor, span.to);
    if (cursor >= geometry.rawFixCount - 1) break;
  }
  if (cursor < geometry.rawFixCount - 1) {
    _appendLocalRange(
      result,
      geometry,
      from: cursor,
      to: geometry.rawFixCount - 1,
      maxJoinGapMeters: maxJoinGapMeters,
    );
  }
  return result;
}

/// 按 [fixIndexLimit]（原始点进度上限，允许小数）截断绘制折线：折线因此会随着
/// 播放「长出来」，而不是一个原始点一个原始点地跳。
///
/// 例：可见 3 个原始点 → `fixIndexLimit = 2`；播放到第 3、4 点之间 25% →
/// `fixIndexLimit = 2.25`。
List<List<NativeLatLng>> activityTrackVisiblePolylines(
  List<List<RouteTrackDrawPoint>> segments,
  double fixIndexLimit,
) {
  final result = <List<NativeLatLng>>[];
  for (final segment in segments) {
    if (segment.length < 2) continue;
    final visible = <NativeLatLng>[];
    for (var index = 0; index < segment.length; index++) {
      final point = segment[index];
      if (point.fixIndex <= fixIndexLimit) {
        visible.add(point.toLatLng());
        continue;
      }
      if (visible.isNotEmpty && fixIndexLimit > segment[index - 1].fixIndex) {
        // 只在进度真的落在两个样本之间时插入插值点，避免重复点。
        final previous = segment[index - 1];
        visible.add(_lerp(previous, point, fixIndexLimit).toLatLng());
      }
      break;
    }
    if (visible.length >= 2) result.add(visible);
  }
  return result;
}

/// [fixIndexLimit] 处的绘制位置（在折线上线性插值）；用于宠物大头针沿线滑动。
RouteTrackDrawPoint? activityTrackDrawPositionAt(
  List<List<RouteTrackDrawPoint>> segments,
  double fixIndexLimit,
) {
  RouteTrackDrawPoint? last;
  for (final segment in segments) {
    for (var index = 0; index < segment.length; index++) {
      final point = segment[index];
      if (point.fixIndex <= fixIndexLimit) {
        last = point;
        continue;
      }
      if (index > 0) {
        return _lerp(segment[index - 1], point, fixIndexLimit);
      }
      break;
    }
  }
  return last;
}

/// 兼容入口：只要折线（不要进度）时用这个。
List<List<NativeLatLng>> activityTrackRoutePolylines({
  required RouteTrackGeometry geometry,
  required ActivityTrackPath? path,
  required double? visibleFixPosition,
}) {
  if (geometry.rawFixCount < 2) return const <List<NativeLatLng>>[];
  final segments = activityTrackDrawSegments(geometry: geometry, path: path);
  // `visibleFixPosition` 用「可见原始点个数」口径（与地图入参一致），换算成进度上限。
  final limit = visibleFixPosition == null
      ? (geometry.rawFixCount - 1).toDouble()
      : (visibleFixPosition - 1).clamp(0.0, geometry.rawFixCount - 1);
  return activityTrackVisiblePolylines(segments, limit.toDouble());
}

RouteTrackDrawPoint _lerp(
  RouteTrackDrawPoint from,
  RouteTrackDrawPoint to,
  double position,
) {
  final span = to.fixIndex - from.fixIndex;
  final progress = span <= 0
      ? 0.0
      : ((position - from.fixIndex) / span).clamp(0.0, 1.0);
  return RouteTrackDrawPoint(
    latitude: from.latitude + (to.latitude - from.latitude) * progress,
    longitude: from.longitude + (to.longitude - from.longitude) * progress,
    fixIndex: position,
  );
}

/// 贴路折线的原生点序（用于取景等；不含本地补线）。
List<NativeLatLng> activityTrackPathPoints(ActivityTrackPath? path) {
  return <NativeLatLng>[
    for (final segment
        in path?.segments ?? const <List<ActivityTrackPathPoint>>[])
      for (final point in segment)
        NativeLatLng(point.latitude, point.longitude),
  ];
}

void _appendLocalRange(
  List<List<RouteTrackDrawPoint>> out,
  RouteTrackGeometry geometry, {
  required int from,
  required int to,
  required double maxJoinGapMeters,
}) {
  if (to <= from) return;
  for (final segment in geometry.drawSegmentsInFixRange(from, to)) {
    if (segment.length < 2) continue;
    _appendWithConnector(out, segment, maxJoinGapMeters);
  }
}

void _appendWithConnector(
  List<List<RouteTrackDrawPoint>> out,
  List<RouteTrackDrawPoint> segment,
  double maxJoinGapMeters,
) {
  if (segment.length < 2) return;
  final previous = out.isEmpty ? null : out.last;
  if (previous != null && previous.isNotEmpty) {
    final gap = activityTrackDistanceMeters(
      previous.last.latitude,
      previous.last.longitude,
      segment.first.latitude,
      segment.first.longitude,
    );
    if (gap > 0 && gap <= maxJoinGapMeters) {
      out.add(<RouteTrackDrawPoint>[previous.last, ...segment]);
      return;
    }
  }
  out.add(segment);
}

/// 轨迹绘制缓存：几何（去尖刺/加密/圆角）与「贴路 + 本地补线」绘制段都按内容
/// 缓存。播放/拖动时每 20ms 一次 tick，页面与地图都要取这两份数据，缓存避免
/// 每个 tick 重算整条轨迹。
final class ActivityTrackDrawCache {
  RouteTrackGeometry? _geometry;
  int _fixCount = -1;
  DateTime? _firstAt;
  DateTime? _lastAt;

  RouteTrackGeometry? _segmentsGeometry;
  ActivityTrackPath? _segmentsPath;
  List<List<RouteTrackDrawPoint>>? _segments;

  /// 取（并按内容缓存）绘制几何。
  RouteTrackGeometry geometryFor(List<RouteTrackFix> fixes) {
    final cached = _geometry;
    if (cached != null && _sameFixes(fixes)) return cached;
    final geometry = RouteTrackGeometry.fromFixes(fixes);
    _geometry = geometry;
    _fixCount = fixes.length;
    _firstAt = fixes.isEmpty ? null : fixes.first.occurredAt;
    _lastAt = fixes.isEmpty ? null : fixes.last.occurredAt;
    return geometry;
  }

  /// 取（并按内容缓存）绘制段：贴路折线 + 贴路未覆盖区间的本地补线。
  List<List<RouteTrackDrawPoint>> drawSegmentsFor(
    RouteTrackGeometry geometry,
    ActivityTrackPath? path,
  ) {
    final cached = _segments;
    if (cached != null &&
        identical(_segmentsGeometry, geometry) &&
        identical(_segmentsPath, path)) {
      return cached;
    }
    final segments = activityTrackDrawSegments(geometry: geometry, path: path);
    _segments = segments;
    _segmentsGeometry = geometry;
    _segmentsPath = path;
    return segments;
  }

  bool _sameFixes(List<RouteTrackFix> fixes) {
    if (fixes.length != _fixCount) return false;
    if (fixes.isEmpty) return true;
    return fixes.first.occurredAt == _firstAt &&
        fixes.last.occurredAt == _lastAt;
  }
}

/// 两点直线距离（米，小范围等距圆柱近似）。
double activityTrackDistanceMeters(
  double latitude1,
  double longitude1,
  double latitude2,
  double longitude2,
) {
  const metersPerDegreeLatitude = 111320.0;
  final latitude = (latitude1 + latitude2) / 2;
  final cosLatitude = math.cos(latitude * math.pi / 180).abs().clamp(0.01, 1.0);
  final dy = (latitude2 - latitude1) * metersPerDegreeLatitude;
  final dx = (longitude2 - longitude1) * metersPerDegreeLatitude * cosLatitude;
  return math.sqrt(dx * dx + dy * dy);
}
