import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';
import 'activity_models.dart';
import 'activity_track_path.dart';

final class ActivityApi {
  const ActivityApi(this._client);

  static const gpsTrackPath =
      '/furball_home/devices/pets/{petId}/activity/gps_track';
  static const statsPath = '/furball_home/devices/pets/{petId}/activity/stats';
  static const daysPath = '/furball_home/devices/pets/{petId}/activity/days';

  /// 贴路几何（契约见 `codex/api/service_gateway_api.md`）：把稀疏原始点补成
  /// 「沿道路走」的折线；`paths` 为空表示当天暂时给不出，客户端回退本地几何。
  static const trackPathPath =
      '/furball_home/devices/pets/{petId}/activity/track_path';

  final AuthenticatedApiClient _client;

  Future<ActivityGpsTrackPage> getGpsTrackPage({
    required String petId,
    required String license,
    required String date,
    int page = 1,
    int pageSize = 5000,
    RequestCancellation? cancellation,
  }) async {
    final normalizedLicense = license.trim();
    final response = await _client.getJson(
      _petPath(gpsTrackPath, petId),
      query: <String, String>{
        'date': date,
        'page': '$page',
        'pageSize': '$pageSize',
        if (normalizedLicense.isNotEmpty) 'license': normalizedLicense,
      },
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return ActivityGpsTrackPage(
      petId: reader.requiredString('petId'),
      points: reader
          .objectList('points')
          .map(_parseGpsPoint)
          .toList(growable: false),
      total: reader.requiredInt64('total'),
      page: reader.requiredInt('page'),
      pageSize: reader.requiredInt('pageSize'),
      date: reader.requiredUnixMillisecondsUtc('date'),
    );
  }

  Future<ActivityStats> getStats({
    required String petId,
    required String license,
    required String date,
    RequestCancellation? cancellation,
  }) async {
    final normalizedLicense = license.trim();
    final response = await _client.getJson(
      _petPath(statsPath, petId),
      query: <String, String>{
        'date': date,
        if (normalizedLicense.isNotEmpty) 'license': normalizedLicense,
      },
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return ActivityStats(
      petId: reader.requiredString('petId'),
      date: reader.requiredUnixMillisecondsUtc('date'),
      durationMin: reader.requiredInt('durationMin'),
      durationChangeMin: reader.requiredInt('durationChangeMin'),
      distanceKm: reader.requiredDouble('distanceKm'),
    );
  }

  Future<ActivityTrackPath> getTrackPath({
    required String petId,
    required String license,
    required String date,
    int algorithmVersion = 0,
    bool refresh = false,
    RequestCancellation? cancellation,
  }) async {
    final normalizedLicense = license.trim();
    final response = await _client.getJson(
      _petPath(trackPathPath, petId),
      query: <String, String>{
        'date': date,
        if (algorithmVersion > 0) 'algorithmVersion': '$algorithmVersion',
        if (normalizedLicense.isNotEmpty) 'license': normalizedLicense,
        if (refresh) 'refresh': 'true',
      },
      cancellation: cancellation,
    );
    return _parseTrackPath(response);
  }

  /// 查询有 GPS 轨迹/运动数据的 UTC 自然日（日历标记）。
  ///
  /// 契约：`GET /furball_home/devices/pets/{petId}/activity/days`（后端待实现，
  /// 结构对齐事件/总结日历标记接口）；`days` 为有数据自然日标签的 UTC 零点
  /// Unix 毫秒（int64 十进制字符串，升序去重）。
  Future<ActivityDays> getActivityDays({
    required String petId,
    required String license,
    required String startDate,
    required String endDate,
    RequestCancellation? cancellation,
  }) async {
    final normalizedLicense = license.trim();
    final response = await _client.getJson(
      _petPath(daysPath, petId),
      query: <String, String>{
        'startDate': startDate,
        'endDate': endDate,
        if (normalizedLicense.isNotEmpty) 'license': normalizedLicense,
      },
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    final rawDays = reader.source['days'];
    if (rawDays is! List) throw const FormatException('days must be an array.');
    final days = <DateTime>[];
    for (final raw in rawDays) {
      if (raw is! String) {
        throw const FormatException('days must contain int64 strings.');
      }
      final milliseconds = int.tryParse(raw);
      if (milliseconds == null || milliseconds < 0) {
        throw const FormatException('days must contain int64 strings.');
      }
      days.add(DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true));
    }
    return ActivityDays(
      petId: reader.requiredString('petId'),
      // license 可选：请求未传时服务端原样回显空串，不能按缺失/非法处理。
      license: reader.optionalString('license') ?? '',
      days: days,
    );
  }

  static String _petPath(String pattern, String petId) =>
      pattern.replaceFirst('{petId}', Uri.encodeComponent(petId));

  static ActivityGpsPoint _parseGpsPoint(Map<String, Object?> json) {
    final reader = _jsonReader(json);
    return ActivityGpsPoint(
      sequence: reader.requiredInt('sequence'),
      pointId: reader.requiredString('pointId'),
      deviceId: reader.requiredString('deviceId'),
      latitude: reader.requiredDouble('latitude'),
      longitude: reader.requiredDouble('longitude'),
      accuracyM: reader.optionalDouble('accuracyM') ?? 0,
      speedMps: reader.optionalDouble('speedMps') ?? 0,
      headingDegrees: reader.optionalDouble('headingDegrees') ?? 0,
      occurredAt: reader.requiredUnixMillisecondsUtc('occurredAt'),
    );
  }

  static ActivityTrackPath _parseTrackPath(Map<String, Object?> json) {
    final reader = _jsonReader(json);
    final rawPaths = reader.source['paths'];
    if (rawPaths is! List) {
      throw const FormatException('paths must be an array.');
    }
    final segments = <List<ActivityTrackPathPoint>>[];
    for (final rawPath in rawPaths) {
      if (rawPath is! Map<String, Object?>) {
        throw const FormatException('paths must contain objects.');
      }
      final segment = _jsonReader(rawPath);
      segments.add(
        segment
            .objectList('points')
            .map(_parseTrackPathPoint)
            .toList(growable: false),
      );
    }
    return ActivityTrackPath(
      petId: reader.requiredString('petId'),
      // license 可选：请求未传时服务端原样回显空串。
      license: reader.optionalString('license') ?? '',
      date: reader.requiredUnixMillisecondsUtc('date'),
      algorithmVersion: reader.optionalInt('algorithmVersion') ?? 0,
      source: _trackPathSource(reader.optionalString('source')),
      distanceM: reader.optionalInt('distanceM') ?? 0,
      rawPointCount: reader.optionalInt('rawPointCount') ?? 0,
      segments: segments,
    );
  }

  static ActivityTrackPathPoint _parseTrackPathPoint(
    Map<String, Object?> json,
  ) {
    final reader = _jsonReader(json);
    return ActivityTrackPathPoint(
      latitude: reader.requiredDouble('latitude'),
      longitude: reader.requiredDouble('longitude'),
      fixIndex: reader.optionalDouble('fixIndex') ?? 0,
    );
  }

  /// 未知取值按 `none` 处理（客户端只依赖「有没有可用折线」，不依赖枚举全集）。
  static ActivityTrackPathSource _trackPathSource(String? value) {
    return switch (value) {
      'route_planning' => ActivityTrackPathSource.routePlanning,
      'trace_matching' => ActivityTrackPathSource.traceMatching,
      _ => ActivityTrackPathSource.none,
    };
  }
}

/// 本 feature 的 JSON 解析配置：数字字段允许数字字符串；对象数组缺失时抛错。
JsonReader _jsonReader(Map<String, Object?> source) => JsonReader(
  source,
  lenientNumbers: true,
  requiredStringTrims: false,
  missingObjectListIsEmpty: false,
);
