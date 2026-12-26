import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../network/api_transport_types.dart';
import 'activity_amap_config.dart';
import 'activity_track_path.dart';
import 'route_track_geometry.dart';

/// 客户端「贴路」兜底：把稀疏轨迹的相邻采样点之间补成沿道路走的折线。
///
/// 服务端 `activity/track_path`（契约见 `codex/api/service_gateway_api.md`）
/// 未实现或当天未生成时，App 用同一把高德 Web 服务 key 现算；阈值与服务端
/// 建议策略一致：只补「相邻点直线距离 > [minLegMeters]」的区间，绕路比超过
/// [maxDetourRatio] 就放弃该区间改直连，单次生成不超过 [maxLegs] 次请求。
///
/// 失败策略：单个区间失败只影响该区间（回退直连）；所有区间都没补上时返回
/// `null`，调用方继续用本地平滑几何，轨迹页不因贴路失败而报错或空白。
class ActivityTrackSnapService {
  ActivityTrackSnapService({
    this.client,
    this.key = activityAmapWebServiceKey,
    this.timeout = const Duration(seconds: 6),
    this.minLegMeters = 200,
    this.maxDetourRatio = 2.5,
    this.maxLegs = 50,
  });

  /// 注入的 HTTP client；生产装配注入共享 client，测试注入 `MockClient`。
  final http.Client? client;

  /// 高德 Web 服务 key（与逆地理编码共用，见 `activity_amap_config.dart`）。
  final String key;

  /// 单次路径规划请求超时。
  final Duration timeout;

  /// 只对直线距离超过该值的相邻点补路（近距区间直连，省配额）。
  final double minLegMeters;

  /// 绕路比上限：路线长度 / 直线距离超过该值就放弃该区间。
  final double maxDetourRatio;

  /// 单次生成最多发起的高德请求数（超出部分直连）。
  final int maxLegs;

  /// 区间缓存：同一对圆整坐标只请求一次（跨日期、跨页面复用）。
  final Map<String, List<ActivityTrackPathPoint>?> legCache =
      <String, List<ActivityTrackPathPoint>?>{};

  /// 是否允许发起真实高德请求。
  ///
  /// `flutter test` 会设置 `FLUTTER_TEST=true`：测试环境既没有真实网络也没有
  /// 配额，默认不发请求（需要覆盖贴路链路的用例直接注入 `MockClient`，或
  /// override `activityTrackPathResolverProvider` 注入 fake）。
  static bool get shouldAttemptNetwork =>
      !kIsWeb && Platform.environment['FLUTTER_TEST'] != 'true';

  /// 用 [fixes]（升序原始点）与 [fixIndexSegments]（各连续段内保留的原始点下标）
  /// 生成贴路几何；给不出贴路结果时返回 `null`。
  Future<ActivityTrackPath?> snap({
    required List<RouteTrackFix> fixes,
    required List<List<int>> fixIndexSegments,
    required String petId,
    required String license,
    required DateTime date,
    RequestCancellation? cancellation,
  }) async {
    if (kIsWeb || fixes.length < 2 || key.trim().isEmpty) return null;
    final segments = <List<ActivityTrackPathPoint>>[];
    var snappedLegs = 0;
    var requestBudget = maxLegs;
    for (final indexes in fixIndexSegments) {
      if (indexes.isEmpty) continue;
      final segment = <ActivityTrackPathPoint>[
        ActivityTrackPathPoint.fromFix(
          fixes[indexes.first],
          fixIndex: indexes.first.toDouble(),
        ),
      ];
      var previousIndex = indexes.first;
      for (final index in indexes.skip(1)) {
        if (cancellation?.isCancelled ?? false) return null;
        final from = fixes[previousIndex];
        final to = fixes[index];
        final straight = activityTrackDistanceMeters(
          from.latitude,
          from.longitude,
          to.latitude,
          to.longitude,
        );
        List<ActivityTrackPathPoint>? leg;
        if (straight > minLegMeters && requestBudget > 0) {
          requestBudget--;
          leg = await _snapLeg(
            from: from,
            to: to,
            fromIndex: previousIndex,
            toIndex: index,
            straightMeters: straight,
            cancellation: cancellation,
          );
          if (leg != null) snappedLegs++;
        }
        if (leg == null) {
          segment.add(
            ActivityTrackPathPoint.fromFix(to, fixIndex: index.toDouble()),
          );
        } else {
          segment.addAll(leg.skip(1));
        }
        previousIndex = index;
      }
      if (segment.length >= 2) segments.add(segment);
    }
    if (snappedLegs == 0 || cancellation?.isCancelled == true) return null;
    return ActivityTrackPath(
      petId: petId,
      license: license,
      date: date,
      algorithmVersion: ActivityTrackPath.clientAlgorithmVersion,
      source: ActivityTrackPathSource.clientFallback,
      distanceM: _segmentsLengthMeters(segments).round(),
      rawPointCount: fixes.length,
      segments: segments,
    );
  }

  /// 补一段路：先步行、再驾车；绕路比超限即放弃（返回 null 表示直连）。
  Future<List<ActivityTrackPathPoint>?> _snapLeg({
    required RouteTrackFix from,
    required RouteTrackFix to,
    required int fromIndex,
    required int toIndex,
    required double straightMeters,
    RequestCancellation? cancellation,
  }) async {
    final cacheKey = _legCacheKey(from, to);
    if (legCache.containsKey(cacheKey)) return legCache[cacheKey];
    List<ActivityTrackPathPoint>? best;
    for (final mode in const <String>['walking', 'driving']) {
      best = await _requestRoute(
        mode: mode,
        from: from,
        to: to,
        fromIndex: fromIndex,
        toIndex: toIndex,
        straightMeters: straightMeters,
        cancellation: cancellation,
      );
      if (best != null) break;
    }
    legCache[cacheKey] = best;
    return best;
  }

  Future<List<ActivityTrackPathPoint>?> _requestRoute({
    required String mode,
    required RouteTrackFix from,
    required RouteTrackFix to,
    required int fromIndex,
    required int toIndex,
    required double straightMeters,
    RequestCancellation? cancellation,
  }) async {
    final uri = Uri.https('restapi.amap.com', '/v3/direction/$mode', {
      'key': key,
      'origin': _location(from),
      'destination': _location(to),
      'extensions': 'base',
    });
    final requestClient = client ?? http.Client();
    final ownsClient = client == null;
    try {
      final response = await requestClient.get(uri).timeout(timeout);
      if (cancellation?.isCancelled ?? false) return null;
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body) as Map<String, dynamic>?;
      if (body == null || body['status'] != '1') return null;
      final coordinates = _readRouteCoordinates(body);
      if (coordinates.length < 2) return null;
      final routeMeters = _coordinatesLengthMeters(coordinates);
      if (straightMeters > 0 && routeMeters > straightMeters * maxDetourRatio) {
        return null;
      }
      return _toPathPoints(coordinates, fromIndex: fromIndex, toIndex: toIndex);
    } on Object {
      return null;
    } finally {
      if (ownsClient) requestClient.close();
    }
  }

  List<({double latitude, double longitude})> _readRouteCoordinates(
    Map<String, dynamic> body,
  ) {
    final route = body['route'] as Map<String, dynamic>?;
    final paths = route?['paths'] as List<dynamic>?;
    if (paths == null || paths.isEmpty) {
      return const <({double latitude, double longitude})>[];
    }
    final first = paths.first as Map<String, dynamic>?;
    final steps = first?['steps'] as List<dynamic>? ?? const <dynamic>[];
    final coordinates = <({double latitude, double longitude})>[];
    for (final step in steps) {
      final polyline = (step as Map<String, dynamic>?)?['polyline'];
      if (polyline is! String || polyline.isEmpty) continue;
      for (final pair in polyline.split(';')) {
        final parts = pair.split(',');
        if (parts.length != 2) continue;
        final longitude = double.tryParse(parts[0]);
        final latitude = double.tryParse(parts[1]);
        if (latitude == null || longitude == null) continue;
        if (coordinates.isNotEmpty &&
            coordinates.last.latitude == latitude &&
            coordinates.last.longitude == longitude) {
          continue;
        }
        coordinates.add((latitude: latitude, longitude: longitude));
      }
    }
    return coordinates;
  }

  /// 把路径规划折线换算成带原始点进度的贴路点：区间起点 `x.0`、终点 `x+1.0`，
  /// 中间点按累计距离线性映射（契约里的 `fixIndex` 语义）。
  List<ActivityTrackPathPoint> _toPathPoints(
    List<({double latitude, double longitude})> coordinates, {
    required int fromIndex,
    required int toIndex,
  }) {
    final cumulative = <double>[0];
    for (var i = 0; i + 1 < coordinates.length; i++) {
      cumulative.add(
        cumulative.last +
            activityTrackDistanceMeters(
              coordinates[i].latitude,
              coordinates[i].longitude,
              coordinates[i + 1].latitude,
              coordinates[i + 1].longitude,
            ),
      );
    }
    final total = cumulative.last;
    final span = (toIndex - fromIndex).toDouble();
    return <ActivityTrackPathPoint>[
      for (var i = 0; i < coordinates.length; i++)
        ActivityTrackPathPoint(
          latitude: coordinates[i].latitude,
          longitude: coordinates[i].longitude,
          fixIndex: fromIndex + span * (total <= 0 ? 0 : cumulative[i] / total),
        ),
    ];
  }

  String _location(RouteTrackFix fix) =>
      '${fix.longitude.toStringAsFixed(7)},${fix.latitude.toStringAsFixed(7)}';

  /// 圆整到 1e-5 度（约 1m）后作为缓存 key，避免坐标抖动导致重复请求。
  String _legCacheKey(RouteTrackFix from, RouteTrackFix to) =>
      '${from.latitude.toStringAsFixed(5)},${from.longitude.toStringAsFixed(5)}'
      '->${to.latitude.toStringAsFixed(5)},${to.longitude.toStringAsFixed(5)}';

  double _segmentsLengthMeters(List<List<ActivityTrackPathPoint>> segments) {
    var total = 0.0;
    for (final segment in segments) {
      for (var i = 0; i + 1 < segment.length; i++) {
        total += activityTrackDistanceMeters(
          segment[i].latitude,
          segment[i].longitude,
          segment[i + 1].latitude,
          segment[i + 1].longitude,
        );
      }
    }
    return total;
  }

  double _coordinatesLengthMeters(
    List<({double latitude, double longitude})> coordinates,
  ) {
    var total = 0.0;
    for (var i = 0; i + 1 < coordinates.length; i++) {
      total += activityTrackDistanceMeters(
        coordinates[i].latitude,
        coordinates[i].longitude,
        coordinates[i + 1].latitude,
        coordinates[i + 1].longitude,
      );
    }
    return total;
  }
}
