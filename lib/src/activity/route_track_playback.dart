import 'dart:math' as math;

/// 轨迹回放：50ms 节拍与「播放进度 ↔ 真实时间」换算。
///
/// 口径：不替用户压缩 / 重新分配时间。1× 按轨迹的真实时间播放（相邻点的
/// 时间戳间隔是多少就播多久），用户觉得慢可以自己切 x2 / x4 快进。
///
/// 原始点的时间间隔很不均匀：可能几秒一个点，也可能隔几十分钟才上报一次
/// （宠物一直待在家里）。所以进度与时间必须**按每个点的时间戳分段线性
/// 换算**，不能拿「全天时长 × 进度比例」硬算：
///
/// * 进度 → 时间：拖动 / 点按时间轴、暂停后继续时，用当前进度反查它对应的
///   采集时刻；
/// * 时间 → 进度：真实时间往前走时，大头针落在这个时刻对应的位置上。
///
/// 进度沿用各轨迹页 `playbackPosition` 的口径：`1` 表示停在第一个原始点，
/// `pointCount` 表示最后一个原始点，中间取小数沿折线滑动。

/// 播放推进的刷新间隔：50ms 一拍；每拍把「已播时长」加 50ms × 倍速，再由
/// 时间戳换算反查进度。
const routePlaybackTick = Duration(milliseconds: 50);

/// 时间戳完全相同等退化数据没有可播的真实时长时的兜底时长（把点位走完）。
const routePlaybackEmptyDuration = Duration(seconds: 8);

/// 播放进度 [position]（1 .. 点数）对应的时刻。
///
/// 在相邻两个原始点的 `occurredAt` 之间按位置等分插值。重复上报的点
/// （同一时刻同一位置）时间相同，插值结果仍是该时刻。
DateTime? routePlaybackTimeAtPosition(List<DateTime> times, double position) {
  if (times.isEmpty) return null;
  if (times.length == 1) return times.first;
  final maxFixIndex = (times.length - 1).toDouble();
  final fixIndex = (position - 1).clamp(0.0, maxFixIndex);
  final lower = fixIndex.floor();
  final upper = math.min(lower + 1, times.length - 1);
  final from = times[lower];
  final to = times[upper];
  if (upper == lower || !to.isAfter(from)) return to;
  final ratio = (fixIndex - lower).clamp(0.0, 1.0);
  final span = to.difference(from).inMicroseconds;
  return from.add(Duration(microseconds: (span * ratio).round()));
}

/// 时刻 [time] 对应的播放进度（1 .. 点数）。
///
/// [routePlaybackTimeAtPosition] 的逆运算：时间落在哪个相邻点区间，就按
/// 该区间的时间比例换算成小数进度。轨迹外的时间夹到首 / 末点。
double routePlaybackPositionAtTime(List<DateTime> times, DateTime time) {
  if (times.isEmpty) return 0;
  if (times.length == 1) return 1;
  if (!time.isAfter(times.first)) return 1;
  if (!time.isBefore(times.last)) return times.length.toDouble();
  // 找最后一个不晚于 time 的点（重复时刻取靠后的那个）。
  var low = 0;
  var high = times.length - 1;
  while (low < high) {
    final middle = (low + high + 1) >> 1;
    if (times[middle].isAfter(time)) {
      high = middle - 1;
    } else {
      low = middle;
    }
  }
  final upperIndex = math.min(low + 1, times.length - 1);
  final from = times[low];
  final to = times[upperIndex];
  final span = to.difference(from).inMicroseconds;
  final ratio = span <= 0 ? 1.0 : time.difference(from).inMicroseconds / span;
  return (low + ratio.clamp(0.0, 1.0)) + 1;
}
