// 喂食记录接口（DTO 层）。
//
// 只做 HTTP path、JSON -> DTO 解析，不含业务语义；
// 契约见 `docs/喂食记录后端接口需求提示词.md` 与
// `codex/api/service_gateway_api.md` 8.24 节。
// 注意：`occurredAt`/`createdAt` 是 protobuf int64 编码成的十进制毫秒字符串，
// 必须按字符串解析；`weightGrams` 是 JSON number（克），设备未上报时不返回。

import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';
import 'feeding_record_models.dart';

final class FeedingRecordDto {
  const FeedingRecordDto({
    required this.recordId,
    required this.kind,
    required this.source,
    required this.title,
    required this.portion,
    required this.weightGrams,
    required this.binLabel,
    required this.occurredAtMilliseconds,
    required this.operator,
    required this.status,
    required this.skipReason,
    required this.planId,
    required this.planName,
    required this.scheduledAtMilliseconds,
    required this.executionId,
  });

  final String recordId;

  /// 服务端枚举名（如 `FEEDING_RECORD_KIND_MANUAL`）。
  final String kind;
  final String source;
  final String title;
  final int portion;
  final double? weightGrams;
  final String binLabel;
  final int occurredAtMilliseconds;
  final FeedingRecordOperator? operator;

  /// 执行结论枚举名（`FEEDING_RECORD_STATUS_*`，可缺省）。
  final String status;

  /// 跳过 / 失败原因机器码（可缺省）。
  final String skipReason;
  final String planId;
  final String planName;

  /// 计划执行时刻（毫秒）；缺省 / `"0"` 时为 null。
  final int? scheduledAtMilliseconds;
  final String executionId;

  FeedingRecord toDomain() => FeedingRecord(
    recordId: recordId,
    kind: feedingRecordKindFromApi(kind),
    source: feedingRecordSourceFromApi(source),
    title: title,
    portion: portion,
    weightGrams: weightGrams,
    binLabel: binLabel,
    occurredAt: DateTime.fromMillisecondsSinceEpoch(
      occurredAtMilliseconds,
      isUtc: true,
    ),
    operator: operator,
    status: feedingRecordStatusFromApi(status),
    skipReason: skipReason,
    planId: planId,
    planName: planName,
    scheduledAt: scheduledAtMilliseconds == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            scheduledAtMilliseconds!,
            isUtc: true,
          ),
    executionId: executionId,
  );
}

final class FeedingRecordPageDto {
  FeedingRecordPageDto({
    required this.license,
    required List<FeedingRecordDto> records,
    required this.total,
    required this.page,
    required this.pageSize,
  }) : records = List<FeedingRecordDto>.unmodifiable(records);

  final String license;
  final List<FeedingRecordDto> records;
  final int total;
  final int page;
  final int pageSize;

  FeedingRecordPage toDomain() => FeedingRecordPage(
    records: records.map((record) => record.toDomain()).toList(growable: false),
    total: total,
    page: page,
    pageSize: pageSize,
  );
}

/// 写入接口返回的落库结果。
final class FeedingRecordWriteDto {
  const FeedingRecordWriteDto({
    required this.recordId,
    required this.license,
    required this.kind,
    required this.portion,
    required this.weightGrams,
    required this.occurredAtMilliseconds,
    required this.createdAtMilliseconds,
  });

  final String recordId;
  final String license;
  final String kind;
  final int portion;
  final double? weightGrams;
  final int occurredAtMilliseconds;
  final int createdAtMilliseconds;
}

/// 当日喂食汇总响应。
///
/// `todayCount` 是 protobuf int32（JSON number），`todayWeightGrams` 是 number，
/// `lastOccurredAt` 是 protobuf int64 的十进制毫秒字符串；当日没有记录时
/// 服务端返回 0（`lastOccurredAt` 为 `"0"`），不能当成缺数据。
final class FeedingRecordSummaryDto {
  const FeedingRecordSummaryDto({
    required this.license,
    required this.todayCount,
    required this.todayWeightGrams,
    required this.lastOccurredAtMilliseconds,
    required this.skippedCount,
    required this.failedCount,
  });

  final String license;
  final int todayCount;
  final double todayWeightGrams;
  final int lastOccurredAtMilliseconds;

  /// 当日跳过次数（int32 number；老服务端不下发时为 0）。
  final int skippedCount;

  /// 当日失败次数（int32 number；老服务端不下发时为 0）。
  final int failedCount;

  FeedingRecordSummary toDomain() => FeedingRecordSummary(
    license: license,
    todayCount: todayCount,
    todayWeightGrams: todayWeightGrams,
    lastOccurredAt: lastOccurredAtMilliseconds > 0
        ? DateTime.fromMillisecondsSinceEpoch(
            lastOccurredAtMilliseconds,
            isUtc: true,
          )
        : null,
    skippedCount: skippedCount,
    failedCount: failedCount,
  );
}

/// 服务端类型枚举名 -> 领域枚举。
///
/// 契约枚举名为 `FEEDING_RECORD_KIND_MANUAL` / `..._PLAN`；这里按「包含关键字」
/// 归一化，避免网关大小写或前缀差异把已知类型降级成 unknown，
/// 同时不把未知值猜成手动喂食。
FeedingRecordKind feedingRecordKindFromApi(String raw) {
  final value = raw.toUpperCase();
  if (value.contains('MANUAL')) return FeedingRecordKind.manual;
  if (value.contains('PLAN')) return FeedingRecordKind.plan;
  return FeedingRecordKind.unknown;
}

/// 服务端来源枚举名 -> 领域枚举。
FeedingRecordSource feedingRecordSourceFromApi(String raw) {
  final value = raw.toUpperCase();
  if (value.contains('APP')) return FeedingRecordSource.appManual;
  if (value.contains('DEVICE')) return FeedingRecordSource.deviceReport;
  if (value.contains('SCHEDULE')) return FeedingRecordSource.schedule;
  return FeedingRecordSource.unknown;
}

/// 服务端执行结论枚举名 -> 领域枚举。
///
/// 契约：`FEEDING_RECORD_STATUS_{UNSPECIFIED,SUCCEEDED,SKIPPED,FAILED,UNKNOWN}`；
/// 字段缺省（老服务端 / 手动喂食）按 `unspecified` 处理，页面因此与改造前一致。
/// 未识别的取值落 [FeedingRecordStatus.unknown]，不猜成成功。
FeedingRecordStatus feedingRecordStatusFromApi(String raw) {
  final value = raw.toUpperCase();
  if (value.isEmpty) return FeedingRecordStatus.unspecified;
  if (value.contains('UNSPECIFIED')) return FeedingRecordStatus.unspecified;
  if (value.contains('SUCCEEDED')) return FeedingRecordStatus.succeeded;
  if (value.contains('SKIPPED')) return FeedingRecordStatus.skipped;
  if (value.contains('FAILED')) return FeedingRecordStatus.failed;
  return FeedingRecordStatus.unknown;
}

final class FeedingRecordApi {
  const FeedingRecordApi(this._client);

  static const deviceItemsPathPrefix = '/furball_home/devices/items';

  /// 写入接口只接受手动喂食（计划记录由服务端按设备上报回填）。
  static const manualKindApiName = 'FEEDING_RECORD_KIND_MANUAL';

  final AuthenticatedApiClient _client;

  /// `GET /furball_home/devices/items/{license}/feeding_records`
  ///
  /// [kind] 为空表示「全部」（服务端不跨设备聚合）。
  Future<FeedingRecordPageDto> listRecords({
    required String license,
    FeedingRecordKind? kind,
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) async {
    final query = <String, String>{
      'page': '$page',
      'pageSize': '$pageSize',
      if (kind != null) 'kind': _kindApiName(kind),
    };
    final response = await _client.getJson(
      _recordsPath(license),
      query: query,
      cancellation: cancellation,
    );
    final reader = _reader(response);
    return FeedingRecordPageDto(
      license: reader.optionalString('license') ?? license.trim(),
      records: reader
          .objectList('records')
          .map(_parseRecord)
          .toList(growable: false),
      total: reader.requiredInt('total'),
      page: reader.requiredInt('page'),
      pageSize: reader.requiredInt('pageSize'),
    );
  }

  /// `POST /furball_home/devices/items/{license}/feeding_records`
  ///
  /// 只在设备回执 `Code=0`（[accepted]）之后调用；只落库，不下发设备。
  /// [idempotencyKey] 复用本次下行的 `SeqId`，同一次点击的重试必须带同一个值。
  Future<FeedingRecordWriteDto> writeManualFeed({
    required String license,
    required int portion,
    double? weightGrams,
    required DateTime occurredAt,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client
        .postJson(_recordsPath(license), <String, Object?>{
          'kind': manualKindApiName,
          'portion': portion,
          'weightGrams': ?weightGrams,
          'occurredAt': '${occurredAt.toUtc().millisecondsSinceEpoch}',
          'idempotencyKey': idempotencyKey,
        }, cancellation: cancellation);
    final reader = _reader(response);
    return FeedingRecordWriteDto(
      recordId: reader.requiredString('recordId'),
      license: reader.optionalString('license') ?? license.trim(),
      kind: reader.optionalString('kind') ?? manualKindApiName,
      portion: reader.optionalInt('portion') ?? portion,
      weightGrams: reader.optionalDouble('weightGrams'),
      occurredAtMilliseconds:
          reader.optionalInt64('occurredAt') ??
          occurredAt.toUtc().millisecondsSinceEpoch,
      createdAtMilliseconds: reader.optionalInt64('createdAt') ?? 0,
    );
  }

  /// `GET /furball_home/devices/items/{license}/feeding_records/summary`
  ///
  /// 只读、无副作用；自然日口径由服务端统一业务时区计算，客户端直接展示，
  /// 不再按本地时间二次过滤。
  Future<FeedingRecordSummaryDto> getSummary({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      _summaryPath(license),
      cancellation: cancellation,
    );
    final reader = _reader(response);
    return FeedingRecordSummaryDto(
      license: reader.optionalString('license') ?? license.trim(),
      todayCount: reader.optionalInt('todayCount') ?? 0,
      todayWeightGrams: reader.optionalDouble('todayWeightGrams') ?? 0,
      lastOccurredAtMilliseconds:
          _optionalUnixMillis(response['lastOccurredAt'], 'lastOccurredAt') ??
          0,
      // 新增的两个 int32 计数：老服务端不下发时按 0，摘要分段因此整段省略，
      // 展示与改造前逐字一致。
      skippedCount: reader.optionalInt('skippedCount') ?? 0,
      failedCount: reader.optionalInt('failedCount') ?? 0,
    );
  }

  String _recordsPath(String license) {
    final trimmed = license.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(license, 'license', 'Must not be empty.');
    }
    return '$deviceItemsPathPrefix/${Uri.encodeComponent(trimmed)}'
        '/feeding_records';
  }

  /// summary 是 `feeding_records` 的静态子路径，服务端路由已把 summary
  /// 注册在列表路径之前，客户端按同一顺序拼路径即可。
  String _summaryPath(String license) => '${_recordsPath(license)}/summary';

  String _kindApiName(FeedingRecordKind kind) => switch (kind) {
    FeedingRecordKind.manual => manualKindApiName,
    FeedingRecordKind.plan => 'FEEDING_RECORD_KIND_PLAN',
    // 「全部」由调用方传 null；unknown 不参与筛选。
    FeedingRecordKind.unknown => throw ArgumentError.value(
      kind,
      'kind',
      'Unknown kind cannot be used as a filter.',
    ),
  };

  FeedingRecordDto _parseRecord(Map<String, Object?> source) {
    final reader = _reader(source);
    final rawOperator = reader.optionalObject('operator');
    return FeedingRecordDto(
      recordId: reader.requiredString('recordId'),
      kind: reader.requiredString('kind'),
      source: reader.optionalString('source') ?? '',
      title: reader.optionalString('title') ?? '',
      portion: reader.requiredInt('portion'),
      weightGrams: reader.optionalDouble('weightGrams'),
      binLabel: reader.optionalString('binLabel') ?? '',
      occurredAtMilliseconds: reader.requiredInt64('occurredAt'),
      operator: rawOperator == null
          ? null
          : FeedingRecordOperator(
              userId: _reader(rawOperator).optionalString('userId') ?? '',
              displayName:
                  _reader(rawOperator).optionalString('displayName') ?? '',
            ),
      // 新增字段全部可缺省：缺失时按「没有执行结论 / 没有原因」处理，
      // 老记录卡片的渲染与改造前一致。
      status: reader.optionalString('status') ?? '',
      skipReason: reader.optionalString('skipReason') ?? '',
      planId: reader.optionalString('planId') ?? '',
      planName: reader.optionalString('planName') ?? '',
      scheduledAtMilliseconds: _optionalUnixMillis(
        source['scheduledAt'],
        'scheduledAt',
      ),
      executionId: reader.optionalString('executionId') ?? '',
    );
  }

  /// 设备域接口允许网关把 int64 序列化成 number，这里统一放宽数字字段。
  JsonReader _reader(Map<String, Object?> source) =>
      JsonReader(source, lenientNumbers: true, missingObjectListIsEmpty: false);
}

/// 可选 int64 毫秒时间戳：字段缺失 / 空串 / `"0"` 一律按「没有记录」处理。
///
/// 契约里 int64 是十进制字符串，但网关也可能直接序列化成 number；这里两种都
/// 接受，避免把「当日无记录」误判成契约错误。
int? _optionalUnixMillis(Object? raw, String key) {
  final parsed = switch (raw) {
    null => null,
    '' => null,
    String value => int.tryParse(value),
    int value => value,
    _ => null,
  };
  if (parsed == null || parsed == 0) return null;
  if (parsed < 0) {
    throw FormatException('$key must be a Unix milliseconds value.');
  }
  return parsed;
}
