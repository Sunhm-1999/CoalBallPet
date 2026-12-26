/// 活动 GPS 轨迹点；对外契约统一为高德 GCJ-02（服务端在返回前转换）。
final class ActivityGpsPoint {
  const ActivityGpsPoint({
    required this.sequence,
    required this.pointId,
    required this.deviceId,
    required this.latitude,
    required this.longitude,
    required this.accuracyM,
    required this.speedMps,
    required this.headingDegrees,
    required this.occurredAt,
  });

  final int sequence;
  final String pointId;
  final String deviceId;
  final double latitude;
  final double longitude;
  final double accuracyM;
  final double speedMps;
  final double headingDegrees;
  final DateTime occurredAt;
}

final class ActivityGpsTrackPage {
  ActivityGpsTrackPage({
    required this.petId,
    required List<ActivityGpsPoint> points,
    required this.total,
    required this.page,
    required this.pageSize,
    required this.date,
  }) : points = List<ActivityGpsPoint>.unmodifiable(points);

  final String petId;
  final List<ActivityGpsPoint> points;
  final int total;
  final int page;
  final int pageSize;
  final DateTime date;
}

final class ActivityGpsTrack {
  ActivityGpsTrack({
    required this.petId,
    required List<ActivityGpsPoint> points,
    required this.total,
    required this.date,
  }) : points = List<ActivityGpsPoint>.unmodifiable(points);

  final String petId;
  final List<ActivityGpsPoint> points;
  final int total;
  final DateTime date;
}

final class ActivityStats {
  const ActivityStats({
    required this.petId,
    required this.date,
    required this.durationMin,
    required this.durationChangeMin,
    required this.distanceKm,
  });

  final String petId;
  final DateTime date;
  final int durationMin;
  final int durationChangeMin;
  final double distanceKm;
}

/// 有 GPS 轨迹/运动数据的 UTC 自然日集合（日历标记）。
///
/// 契约：`GET /furball_home/devices/pets/{petId}/activity/days`（后端待实现，
/// 结构对齐事件/总结日历标记接口）；某天有点 ⇔ 用该天调用 `gps_track`/`stats`
/// 能查到轨迹点或运动数据。
final class ActivityDays {
  ActivityDays({
    required this.petId,
    required this.license,
    required List<DateTime> days,
  }) : days = List<DateTime>.unmodifiable(days);

  final String petId;
  final String license;

  /// 有轨迹/运动数据的 UTC 自然日（UTC 零点，升序去重）。
  final List<DateTime> days;
}

String activityDateKey(DateTime localDate) {
  final year = localDate.year.toString().padLeft(4, '0');
  final month = localDate.month.toString().padLeft(2, '0');
  final day = localDate.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}
