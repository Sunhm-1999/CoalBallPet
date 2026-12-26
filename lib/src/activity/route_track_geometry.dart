import 'dart:math' as math;

import '../native_amap/native_amap_models.dart';

/// 轨迹绘制的原始采样点（高德 GCJ-02 + 采集时间）。
///
/// `ActivityGpsPoint` / `HomeGeoPoint` 等各 feature 的轨迹模型统一映射到它，
/// 保证「项圈运动轨迹」「毛球运动健康」「模拟体验」等所有轨迹页面共用同一份
/// 绘制几何，不各页维护一套连线逻辑。
final class RouteTrackFix {
  const RouteTrackFix({
    required this.latitude,
    required this.longitude,
    required this.occurredAt,
  });

  final double latitude;
  final double longitude;
  final DateTime occurredAt;
}

/// 一段连续轨迹的绘制几何（[points] 至少包含该段首点）。
final class RouteTrackSegment {
  RouteTrackSegment({required List<NativeLatLng> points})
    : points = List<NativeLatLng>.unmodifiable(points);

  final List<NativeLatLng> points;
}

/// 绘制样本：地图折线上的一个点 + 它对应的原始点进度。
///
/// 播放/拖动时用它做「沿线滑动」：进度取小数时可以在相邻样本之间插值，
/// 而不是一个原始点一个原始点地跳。
final class RouteTrackDrawPoint {
  const RouteTrackDrawPoint({
    required this.latitude,
    required this.longitude,
    required this.fixIndex,
  });

  final double latitude;
  final double longitude;

  /// 原始点进度（原始点本身为整数，插值点按位置等分）。
  final double fixIndex;

  NativeLatLng toLatLng() => NativeLatLng(latitude, longitude);

  RouteTrackDrawPoint copyWith({double? fixIndex}) => RouteTrackDrawPoint(
    latitude: latitude,
    longitude: longitude,
    fixIndex: fixIndex ?? this.fixIndex,
  );
}

/// 按播放进度截取后的绘制几何：[points] 为扁平点序（用于取景与起终点标记），
/// [segments] 为实际连线用的连续段（长度不足 2 的段不画线）。
final class RouteTrackGeometryView {
  RouteTrackGeometryView({
    required List<NativeLatLng> points,
    required List<List<NativeLatLng>> segments,
  }) : points = List<NativeLatLng>.unmodifiable(points),
       segments = List<List<NativeLatLng>>.unmodifiable(
         segments.map(List<NativeLatLng>.unmodifiable),
       );

  final List<NativeLatLng> points;
  final List<List<NativeLatLng>> segments;

  bool get isEmpty => points.isEmpty;

  /// 至少有一段能连成线。
  bool get hasRoute => segments.any((segment) => segment.length >= 2);

  static final RouteTrackGeometryView empty = RouteTrackGeometryView(
    points: const <NativeLatLng>[],
    segments: const <List<NativeLatLng>>[],
  );
}

/// 所有「运动轨迹」地图共用的轨迹绘制几何。
///
/// 设备上报的 GPS 点稀疏且带漂移，直接按点连线会出现两类不像真实走动的线形：
/// 拐点处是硬折角、以及「甩出去又弹回来」的尖刺点。本类把原始点整理成接近
/// 真实行走的连续曲线，规则如下：
///
/// 1. **不丢有效点**：绘制几何一定经过每个有效原始点，插值只发生在相邻点
///    之间，不把轨迹挪到别处（播放终点大头针、气泡、围栏取景因此仍与原始点
///    一一对齐）；
/// 2. **去尖刺**：短时间内「出去又回来」、往返距离明显大于直线距离的点按 GPS
///    漂移剔除（见 [_isExcursion]）；
/// 3. **断空档**：只有出现物理上不可能的空档（隐含速度超过
///    [_maxPlausibleSpeedMps]）才断开轨迹，不画跨越式直线；
/// 4. **加密 + 圆角**：相邻点之间按切线插值加密，硬折角变成自然弧线；同时把
///    曲线相对原始弦线的横向偏移限制在 [_maxCornerDeviationMeters] /
///    [_maxCornerDeviationRatio] 以内，不凭空画出一条并不存在的弯路。
///
/// 输入点必须按时间升序（与接口返回的 `sequence` 一致）。
final class RouteTrackGeometry {
  RouteTrackGeometry._({
    required this.rawFixCount,
    required List<int> keptFixIndexes,
    required List<List<int>> fixIndexSegments,
    required List<NativeLatLng> points,
    required List<RouteTrackSegment> segments,
    required List<RouteTrackDrawPoint> drawPoints,
    required List<int> pointCountByFixCount,
  }) : keptFixIndexes = List<int>.unmodifiable(keptFixIndexes),
       fixIndexSegments = List<List<int>>.unmodifiable(
         fixIndexSegments.map(List<int>.unmodifiable),
       ),
       _points = List<NativeLatLng>.unmodifiable(points),
       _segments = List<RouteTrackSegment>.unmodifiable(segments),
       _drawPoints = List<RouteTrackDrawPoint>.unmodifiable(drawPoints),
       _pointCountByFixCount = List<int>.unmodifiable(pointCountByFixCount);

  /// 空轨迹。
  static final RouteTrackGeometry empty = RouteTrackGeometry._(
    rawFixCount: 0,
    keptFixIndexes: const <int>[],
    fixIndexSegments: const <List<int>>[],
    points: const <NativeLatLng>[],
    segments: const <RouteTrackSegment>[],
    drawPoints: const <RouteTrackDrawPoint>[],
    pointCountByFixCount: const <int>[0],
  );

  /// 由原始采样点构建绘制几何。
  factory RouteTrackGeometry.fromFixes(List<RouteTrackFix> fixes) {
    if (fixes.isEmpty) return empty;
    final (kept, keptIndexByFix) = _removeSpikes(fixes);
    // 保留下来的原始点下标（升序），用于按段记录契约里的「贴路分区」。
    final keptToFix = <int>[
      for (var index = 0; index < fixes.length; index++)
        if (keptIndexByFix[index] >= 0) index,
    ];
    final projection = _LocalProjection.of(kept);
    final stepMeters = _stepMeters(kept, projection);

    final points = <NativeLatLng>[];
    final drawPoints = <RouteTrackDrawPoint>[];
    final segments = <RouteTrackSegment>[];
    final fixIndexSegments = <List<int>>[];
    // 每个有效点在 [points] 中的下标，用于把播放进度映射到绘制点序。
    final pointIndexByKept = <int>[];
    var start = 0;
    for (var i = 0; i < kept.length; i++) {
      final hasNext = i + 1 < kept.length;
      final breakAfter =
          !hasNext || _isImpossibleGap(kept[i], kept[i + 1], projection);
      if (!breakAfter) continue;
      final segmentFixes = kept.sublist(start, i + 1);
      final smoothed = _smoothSegment(segmentFixes, stepMeters);
      final firstIndex = points.length;
      points.addAll(smoothed.points);
      segments.add(RouteTrackSegment(points: smoothed.points));
      // 绘制样本进度：原始点取整数，同一段内插值点按位置在相邻原始点之间等分。
      for (var s = 0; s < smoothed.fixOffsets.length; s++) {
        final offset = smoothed.fixOffsets[s];
        final next = s + 1 < smoothed.fixOffsets.length
            ? smoothed.fixOffsets[s + 1]
            : smoothed.points.length;
        final fixIndex = keptToFix[start + s].toDouble();
        for (var j = offset; j < next; j++) {
          final point = smoothed.points[j];
          final span = next - offset;
          final progress = span <= 1 ? 0.0 : (j - offset) / span;
          drawPoints.add(
            RouteTrackDrawPoint(
              latitude: point.latitude,
              longitude: point.longitude,
              fixIndex: fixIndex + progress,
            ),
          );
        }
      }
      fixIndexSegments.add(<int>[...keptToFix.sublist(start, i + 1)]);
      // 段内每个原始点在段点序中的下标：插值一定经过原始点，构建时已记录。
      for (final offset in smoothed.fixOffsets) {
        pointIndexByKept.add(firstIndex + offset);
      }
      start = i + 1;
    }

    final pointCountByFixCount = List<int>.filled(fixes.length + 1, 0);
    for (var count = 1; count <= fixes.length; count++) {
      final keptIndex = keptIndexByFix[count - 1];
      pointCountByFixCount[count] = keptIndex < 0
          ? pointCountByFixCount[count - 1]
          : pointIndexByKept[keptIndex] + 1;
    }

    final keptFixIndexes = <int>[
      for (var index = 0; index < fixes.length; index++)
        if (keptIndexByFix[index] >= 0) index,
    ];
    return RouteTrackGeometry._(
      rawFixCount: fixes.length,
      keptFixIndexes: keptFixIndexes,
      fixIndexSegments: fixIndexSegments,
      points: points,
      segments: segments,
      drawPoints: drawPoints,
      pointCountByFixCount: pointCountByFixCount,
    );
  }

  /// 原始采样点个数（播放进度 `visiblePointCount` 即以此为单位）。
  final int rawFixCount;

  /// 保留参与绘制的原始点下标（升序）；被判定为漂移剔除的点不在其中。
  final List<int> keptFixIndexes;

  /// 每个连续段里保留下来的原始点下标（升序）。
  ///
  /// 「贴路几何」（`activity/track_path` 契约与客户端兜底）按同一份分段切分：
  /// 段内相邻点之间补路，段与段之间不补（见 `ActivityTrackSnapService`）。
  final List<List<int>> fixIndexSegments;

  final List<NativeLatLng> _points;
  final List<RouteTrackSegment> _segments;
  final List<RouteTrackDrawPoint> _drawPoints;
  final List<int> _pointCountByFixCount;
  RouteTrackGeometryView? _fullView;

  /// 完整绘制几何（不按播放进度截断）。
  RouteTrackGeometryView get full => _fullView ??= RouteTrackGeometryView(
    points: _points,
    segments: _segmentPoints,
  );

  /// 取前 [fixCount] 个原始采样点对应的绘制几何；`null` 表示全部。
  ///
  /// 被判定为漂移剔除的点不推进绘制进度（进度停在它之前的位置）。
  RouteTrackGeometryView visible(int? fixCount) {
    if (rawFixCount == 0) return RouteTrackGeometryView.empty;
    final count = fixCount == null
        ? rawFixCount
        : fixCount.clamp(0, rawFixCount);
    return _slice(0, _pointCountByFixCount[count]);
  }

  /// 取原始点下标区间 `[fromFixIndex, toFixIndex]`（闭区间）对应的绘制几何。
  ///
  /// 贴路几何只覆盖了部分原始点（例如服务端缓存还没跟上当天新增的点）时，
  /// 未覆盖区间用它补线，保证每个原始点都有线可看。
  RouteTrackGeometryView range(int fromFixIndex, int toFixIndex) {
    if (rawFixCount == 0) return RouteTrackGeometryView.empty;
    final from = fromFixIndex.clamp(0, rawFixCount - 1);
    final to = toFixIndex.clamp(from, rawFixCount - 1);
    return _slice(_displayIndexOfFix(from), _pointCountByFixCount[to + 1]);
  }

  /// 原始点 [fixIndex] 对应的绘制点下标。
  ///
  /// 该点被判定为漂移剔除时返回它之前最后一个保留点的下标：区间起点因此从
  /// 原始点本身（而不是上一段的插值尾巴）开始，不会把上一段重复画一遍。
  int _displayIndexOfFix(int fixIndex) {
    return math.max(0, _pointCountByFixCount[fixIndex + 1] - 1);
  }

  /// 整条轨迹的绘制样本（带原始点进度），按段分组。
  List<List<RouteTrackDrawPoint>> get drawSegments =>
      _drawSegmentsInDisplayRange(0, _drawPoints.length);

  /// 原始点区间 `[fromFixIndex, toFixIndex]`（闭区间）的绘制样本，按段分组。
  ///
  /// 播放/拖动时用它补「贴路几何没覆盖到」的区间，并把宠物大头针放在折线上。
  List<List<RouteTrackDrawPoint>> drawSegmentsInFixRange(
    int fromFixIndex,
    int toFixIndex,
  ) {
    if (rawFixCount == 0) return const <List<RouteTrackDrawPoint>>[];
    final from = fromFixIndex.clamp(0, rawFixCount - 1);
    final to = toFixIndex.clamp(from, rawFixCount - 1);
    return _drawSegmentsInDisplayRange(
      _displayIndexOfFix(from),
      _pointCountByFixCount[to + 1],
    );
  }

  List<List<RouteTrackDrawPoint>> _drawSegmentsInDisplayRange(
    int start,
    int end,
  ) {
    if (end <= start) return const <List<RouteTrackDrawPoint>>[];
    final result = <List<RouteTrackDrawPoint>>[];
    var cursor = 0;
    for (final segment in _segments) {
      final segmentEnd = cursor + segment.points.length;
      if (segmentEnd > start && cursor < end) {
        result.add(
          _drawPoints.sublist(
            math.max(cursor, start),
            math.min(segmentEnd, end),
          ),
        );
      }
      cursor = segmentEnd;
      if (cursor >= end) break;
    }
    return result;
  }

  /// 按绘制点下标区间 `[start, end)` 截取几何。
  RouteTrackGeometryView _slice(int start, int end) {
    if (end <= start) return RouteTrackGeometryView.empty;
    if (start <= 0 && end >= _points.length) return full;
    final segmentPoints = _segmentPoints;
    final truncated = <List<NativeLatLng>>[];
    var cursor = 0;
    for (final segment in segmentPoints) {
      if (cursor >= end) break;
      final segmentEnd = cursor + segment.length;
      if (segmentEnd > start) {
        truncated.add(
          segment.sublist(
            math.max(0, start - cursor),
            math.min(segment.length, end - cursor),
          ),
        );
      }
      cursor = segmentEnd;
    }
    return RouteTrackGeometryView(
      points: _points.sublist(start, end),
      segments: truncated,
    );
  }

  List<List<NativeLatLng>> get _segmentPoints => <List<NativeLatLng>>[
    for (final segment in _segments) segment.points,
  ];

  /// 前 [fixCount] 个原始采样点对应的绘制点数（用于播放进度映射）。
  int pointCountAt(int fixCount) {
    if (rawFixCount == 0) return 0;
    return _pointCountByFixCount[fixCount.clamp(0, rawFixCount)];
  }

  /// 去尖刺：短时间「出去又回来」的漂移点。
  ///
  /// 返回剔除后的点序与「原始下标 → 保留下标」映射（被剔除为 `-1`）。
  static (List<RouteTrackFix>, List<int>) _removeSpikes(
    List<RouteTrackFix> fixes,
  ) {
    if (fixes.length < 3) {
      return (
        fixes,
        List<int>.generate(fixes.length, (index) => index, growable: false),
      );
    }
    var kept = List<RouteTrackFix>.of(fixes);
    var keptIndices = List<int>.generate(
      fixes.length,
      (index) => index,
      growable: false,
    );
    for (var pass = 0; pass < _spikePasses; pass++) {
      final nextKept = <RouteTrackFix>[];
      final nextIndices = <int>[];
      var changed = false;
      var i = 0;
      while (i < kept.length) {
        var runStart = -1;
        var runLength = 0;
        if (i > 0 && i < kept.length - 1) {
          for (var run = 1; run <= _spikeMaxRunLength; run++) {
            if (i + run - 1 >= kept.length - 1) break;
            if (!_isExcursion(kept, i, run)) continue;
            runStart = i;
            runLength = run;
            break;
          }
        }
        if (runLength > 0) {
          // 收缩到最小成立窗口：只剔除真正「甩出去」的点，折返前后本来就
          // 合理的采样点保留在轨迹里。
          while (runLength > 1 &&
              _isExcursion(kept, runStart + 1, runLength - 1)) {
            runStart += 1;
            runLength -= 1;
          }
          while (runLength > 1 && _isExcursion(kept, runStart, runLength - 1)) {
            runLength -= 1;
          }
          // 收缩后留在剔除窗口之前的点必须原样保留。
          for (var k = i; k < runStart; k++) {
            nextKept.add(kept[k]);
            nextIndices.add(keptIndices[k]);
          }
          i = runStart + runLength;
          changed = true;
          continue;
        }
        nextKept.add(kept[i]);
        nextIndices.add(keptIndices[i]);
        i++;
      }
      kept = nextKept;
      keptIndices = nextIndices;
      if (!changed) break;
    }
    final keptIndexByFix = List<int>.filled(fixes.length, -1);
    for (var i = 0; i < keptIndices.length; i++) {
      keptIndexByFix[keptIndices[i]] = i;
    }
    return (kept, keptIndexByFix);
  }

  /// `kept[start .. start+runLength-1]` 是否为「出去又回来」的漂移点。
  ///
  /// 判据：绕行距离（进+出）明显大于首尾直线距离、额外多走的距离足够大，
  /// 且这段往返发生在 [_spikeMaxWindow] 之内——用时更长的折返是真实位置
  /// 变化，不会被误删。
  static bool _isExcursion(List<RouteTrackFix> kept, int start, int runLength) {
    final last = start + runLength - 1;
    final previous = kept[start - 1];
    final next = kept[last + 1];
    var pathLength = _distanceMeters(previous, kept[start]);
    for (var i = start; i < last; i++) {
      pathLength += _distanceMeters(kept[i], kept[i + 1]);
    }
    pathLength += _distanceMeters(kept[last], next);
    final directLength = _distanceMeters(previous, next);
    if (pathLength - directLength < _spikeMinDetourMeters) return false;
    if (pathLength < _spikeDetourRatio * directLength) return false;
    // 整段往返（含首尾连线的时间）都发生在漂移时间窗内才算 GPS 漂移；
    // 用时更长的「出去一趟再回来」是真实位置变化，必须保留。
    final span = next.occurredAt.difference(previous.occurredAt).abs();
    return span <= _spikeMaxWindow;
  }

  /// 相邻两点之间是否需要断开：隐含速度在物理上不可能时视为数据异常。
  static bool _isImpossibleGap(
    RouteTrackFix from,
    RouteTrackFix to,
    _LocalProjection projection,
  ) {
    final distance = projection.distance(from, to);
    final seconds =
        to.occurredAt.difference(from.occurredAt).inMilliseconds /
        Duration.millisecondsPerSecond;
    if (seconds <= 0) return distance > _zeroTimeJumpMeters;
    return distance / seconds > _maxPlausibleSpeedMps;
  }

  /// 相邻点之间的加密步长：按整条轨迹长度摊到绘制点预算上，短轨迹用最小步长
  /// 保证曲线顺滑，长轨迹自动放粗以免把上千个点送进原生地图。
  static double _stepMeters(
    List<RouteTrackFix> kept,
    _LocalProjection projection,
  ) {
    var total = 0.0;
    for (var i = 0; i + 1 < kept.length; i++) {
      total += projection.distance(kept[i], kept[i + 1]);
    }
    return (total / _displayPointBudget).clamp(_minStepMeters, _maxStepMeters);
  }

  /// 单段加密 + 圆角：逐段用 Hermite 曲线插值，再夹紧到原始弦线附近。
  static ({List<NativeLatLng> points, List<int> fixOffsets}) _smoothSegment(
    List<RouteTrackFix> segment,
    double stepMeters,
  ) {
    final first = segment.first;
    final firstPoint = NativeLatLng(first.latitude, first.longitude);
    if (segment.length == 1) {
      return (points: <NativeLatLng>[firstPoint], fixOffsets: const <int>[0]);
    }
    final projection = _LocalProjection.of(segment);
    final raw = <_Vec2>[
      for (final fix in segment)
        projection.toVector(fix.latitude, fix.longitude),
    ];
    final tangents = <_Vec2>[
      for (var i = 0; i < raw.length; i++) _tangentAt(raw, i),
    ];

    final points = <NativeLatLng>[];
    final fixOffsets = <int>[];
    for (var i = 0; i + 1 < raw.length; i++) {
      final from = raw[i];
      final to = raw[i + 1];
      // 原始点按原坐标写入（不经投影往返），保证绘制几何与播放进度、
      // marker、气泡引用的原始点坐标完全一致。
      final fix = segment[i];
      fixOffsets.add(points.length);
      points.add(NativeLatLng(fix.latitude, fix.longitude));
      final dx = to.x - from.x;
      final dy = to.y - from.y;
      final length = math.sqrt(dx * dx + dy * dy);
      if (length <= _minSegmentMeters) continue;
      final steps = (length / stepMeters).ceil().clamp(1, _maxSubdivisions);
      if (steps <= 1) continue;
      final ux = dx / length;
      final uy = dy / length;
      final maxDeviation = math.min(
        _maxCornerDeviationRatio * length,
        _maxCornerDeviationMeters,
      );
      final fromTangent = tangents[i];
      final toTangent = tangents[i + 1];
      for (var step = 1; step < steps; step++) {
        final t = step / steps;
        final t2 = t * t;
        final t3 = t2 * t;
        final h00 = 2 * t3 - 3 * t2 + 1;
        final h10 = t3 - 2 * t2 + t;
        final h01 = -2 * t3 + 3 * t2;
        final h11 = t3 - t2;
        final x =
            h00 * from.x + h10 * fromTangent.x + h01 * to.x + h11 * toTangent.x;
        final y =
            h00 * from.y + h10 * fromTangent.y + h01 * to.y + h11 * toTangent.y;
        // 投影到原始弦线：沿弦只前进不倒退，横向偏移夹到上限，
        // 保证曲线既圆滑又不会冲出原始轨迹范围。
        final vx = x - from.x;
        final vy = y - from.y;
        final along = (vx * ux + vy * uy).clamp(0.0, length);
        final lateral = (-vx * uy + vy * ux).clamp(-maxDeviation, maxDeviation);
        points.add(
          projection.toLatLng(
            _Vec2(
              from.x + ux * along - uy * lateral,
              from.y + uy * along + ux * lateral,
            ),
          ),
        );
      }
    }
    fixOffsets.add(points.length);
    points.add(NativeLatLng(segment.last.latitude, segment.last.longitude));
    return (points: points, fixOffsets: fixOffsets);
  }

  /// 第 [index] 个点的切线：首尾用单侧方向，中间用前后点方向并按相邻两段中
  /// 较短的一段钳制长度（避免相邻段长短悬殊时曲线冲出原始折线范围）。
  static _Vec2 _tangentAt(List<_Vec2> points, int index) {
    final last = points.length - 1;
    if (last <= 0) return const _Vec2(0, 0);
    if (index <= 0) return _Vec2.subtract(points[1], points[0]);
    if (index >= last) return _Vec2.subtract(points[last], points[last - 1]);
    final previous = points[index - 1];
    final current = points[index];
    final next = points[index + 1];
    final dx = next.x - previous.x;
    final dy = next.y - previous.y;
    final span = math.sqrt(dx * dx + dy * dy);
    if (span <= _minSegmentMeters) return const _Vec2(0, 0);
    final scale = math.min(
      _Vec2.distance(previous, current),
      _Vec2.distance(current, next),
    );
    return _Vec2(dx * scale / span, dy * scale / span);
  }
}

/// 两点直线距离（米，小范围等距圆柱近似）。
double _distanceMeters(RouteTrackFix a, RouteTrackFix b) {
  final latitude = (a.latitude + b.latitude) / 2;
  final cosLat = math.cos(latitude * math.pi / 180).abs().clamp(0.01, 1.0);
  final dy = (b.latitude - a.latitude) * _metersPerDegreeLatitude;
  final dx = (b.longitude - a.longitude) * _metersPerDegreeLatitude * cosLat;
  return math.sqrt(dx * dx + dy * dy);
}

/// 轨迹局部平面投影：等距圆柱近似，几公里内与真实距离的误差可忽略。
final class _LocalProjection {
  const _LocalProjection({
    required this.latitude0,
    required this.longitude0,
    required this.cosLatitude,
  });

  factory _LocalProjection.of(List<RouteTrackFix> fixes) {
    var sum = 0.0;
    for (final fix in fixes) {
      sum += fix.latitude;
    }
    final latitude0 = sum / fixes.length;
    return _LocalProjection(
      latitude0: latitude0,
      longitude0: fixes.first.longitude,
      cosLatitude: math.cos(latitude0 * math.pi / 180).abs().clamp(0.01, 1.0),
    );
  }

  final double latitude0;
  final double longitude0;
  final double cosLatitude;

  _Vec2 toVector(double latitude, double longitude) => _Vec2(
    (longitude - longitude0) * _metersPerDegreeLatitude * cosLatitude,
    (latitude - latitude0) * _metersPerDegreeLatitude,
  );

  NativeLatLng toLatLng(_Vec2 point) => NativeLatLng(
    latitude0 + point.y / _metersPerDegreeLatitude,
    longitude0 + point.x / (_metersPerDegreeLatitude * cosLatitude),
  );

  double distance(RouteTrackFix a, RouteTrackFix b) {
    final dx =
        (b.longitude - a.longitude) * _metersPerDegreeLatitude * cosLatitude;
    final dy = (b.latitude - a.latitude) * _metersPerDegreeLatitude;
    return math.sqrt(dx * dx + dy * dy);
  }
}

/// 平面上的二维点（米）。
final class _Vec2 {
  const _Vec2(this.x, this.y);

  final double x;
  final double y;

  static _Vec2 subtract(_Vec2 a, _Vec2 b) => _Vec2(a.x - b.x, a.y - b.y);

  static double distance(_Vec2 a, _Vec2 b) {
    final dx = a.x - b.x;
    final dy = a.y - b.y;
    return math.sqrt(dx * dx + dy * dy);
  }
}

const _metersPerDegreeLatitude = 111320.0;

/// 尖刺过滤：连续异常点最多 3 个。
const _spikeMaxRunLength = 3;

/// 尖刺过滤：往返比直线至少多走这么多米才算漂移（阈值取大，避免把真实的
/// 「走过去再折返」小范围活动误判成漂移）。
const _spikeMinDetourMeters = 100.0;

/// 尖刺过滤：往返距离至少是首尾直线距离的这么多倍。
const _spikeDetourRatio = 1.8;

/// 尖刺过滤：整段往返必须在该时间窗内完成（用时更长的折返视为真实位移）。
const _spikeMaxWindow = Duration(minutes: 8);

/// 尖刺过滤最多迭代的轮数（每轮可剔除一批尖刺）。
const _spikePasses = 3;

/// 超过该隐含速度（≈ 200 km/h）视为数据异常，轨迹在此断开。
const _maxPlausibleSpeedMps = 55.0;

/// 时间戳相同却瞬移超过该距离（米）时同样视为数据异常。
const _zeroTimeJumpMeters = 30.0;

/// 绘制点预算：整条轨迹的插值点数按该预算摊分。
const _displayPointBudget = 4000.0;

/// 相邻点之间的最小 / 最大加密步长（米）。
const _minStepMeters = 8.0;
const _maxStepMeters = 40.0;

/// 单个相邻点对最多插入的曲线点数。
const _maxSubdivisions = 40;

/// 曲线相对原始弦线允许的横向偏移比例与上限（米）。
const _maxCornerDeviationRatio = 0.25;
const _maxCornerDeviationMeters = 30.0;

/// 小于该距离（米）的相邻点视为重复点，不插值。
const _minSegmentMeters = 0.1;
