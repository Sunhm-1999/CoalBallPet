// 喂食记录仓库：分页查询 + 手动喂食入库上报。
//
// 契约见 `docs/喂食记录后端接口需求提示词.md` 与
// `codex/api/service_gateway_api.md` 8.24 节。页面只消费本仓库结果，
// 不直接拼 HTTP。

import '../network/api_transport_types.dart';
import 'device_failure_mapper.dart';
import 'device_repository.dart';
import 'feeding_record_api.dart';
import 'feeding_record_models.dart';

abstract interface class FeedingRecordRepository {
  /// 按 license 分页查询喂食记录；[kind] 为空表示全部。
  Future<DeviceResult<FeedingRecordPage>> getRecords({
    required String license,
    FeedingRecordKind? kind,
    int page,
    int pageSize,
    RequestCancellation? cancellation,
  });

  /// 上报一次手动喂食（只落库，不下发设备）。
  ///
  /// 只在设备回执 `Code=0` 之后调用；[idempotencyKey] 复用本次下行的
  /// `SeqId`，同一次点击的重试必须复用同一个值。
  Future<DeviceResult<FeedingRecord>> reportManualFeed({
    required String license,
    required int portion,
    double? weightGrams,
    required DateTime occurredAt,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  });
}

/// 当日喂食汇总读取能力（详情摘要「今日喂食」）。
///
/// 与 [FeedingRecordRepository] 分开声明：记录分页与「当天汇总」是两个独立
/// 读接口，测试替身只需要实现自己用到的那一个（摘要页也不会因为没人实现
/// 记录分页而拿不到汇总）。
abstract interface class FeedingSummaryRepository {
  /// 读取服务端统一自然日口径的当日喂食次数与出粮克数。
  Future<DeviceResult<FeedingRecordSummary>> getSummary({
    required String license,
    RequestCancellation? cancellation,
  });
}

final class RemoteFeedingRecordRepository
    implements FeedingRecordRepository, FeedingSummaryRepository {
  const RemoteFeedingRecordRepository(this._api);

  final FeedingRecordApi _api;

  @override
  Future<DeviceResult<FeedingRecordPage>> getRecords({
    required String license,
    FeedingRecordKind? kind,
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) => runDeviceRequest(() async {
    return (await _api.listRecords(
      license: license,
      kind: kind,
      page: page,
      pageSize: pageSize,
      cancellation: cancellation,
    )).toDomain();
  });

  @override
  Future<DeviceResult<FeedingRecord>> reportManualFeed({
    required String license,
    required int portion,
    double? weightGrams,
    required DateTime occurredAt,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) => runDeviceRequest(() async {
    if (idempotencyKey.trim().isEmpty) {
      throw ArgumentError.value(
        idempotencyKey,
        'idempotencyKey',
        'Must not be empty.',
      );
    }
    final dto = await _api.writeManualFeed(
      license: license,
      portion: portion,
      weightGrams: weightGrams,
      occurredAt: occurredAt,
      idempotencyKey: idempotencyKey.trim(),
      cancellation: cancellation,
    );
    return FeedingRecord(
      recordId: dto.recordId,
      kind: feedingRecordKindFromApi(dto.kind),
      source: FeedingRecordSource.appManual,
      title: '',
      portion: dto.portion,
      weightGrams: dto.weightGrams,
      binLabel: '',
      occurredAt: DateTime.fromMillisecondsSinceEpoch(
        dto.occurredAtMilliseconds,
        isUtc: true,
      ),
    );
  });

  @override
  Future<DeviceResult<FeedingRecordSummary>> getSummary({
    required String license,
    RequestCancellation? cancellation,
  }) => runDeviceRequest(() async {
    return (await _api.getSummary(
      license: license,
      cancellation: cancellation,
    )).toDomain();
  });
}

/// 演示/预览态：返回本地 Mock 记录，不请求真实环境。
final class PreviewFeedingRecordRepository
    implements FeedingRecordRepository, FeedingSummaryRepository {
  PreviewFeedingRecordRepository();

  /// 已上报的手动喂食（追加顺序），供测试断言。
  final List<FeedingRecordReportCall> reportCalls = <FeedingRecordReportCall>[];

  final Map<String, FeedingRecord> _reportedByKey = <String, FeedingRecord>{};

  static final List<FeedingRecord> _defaultRecords = [
    FeedingRecord(
      recordId: 'preview-plan-breakfast',
      kind: FeedingRecordKind.plan,
      source: FeedingRecordSource.schedule,
      title: '早餐计划',
      portion: 9,
      weightGrams: 45,
      binLabel: '01 仓',
      occurredAt: DateTime.utc(2026, 9, 10, 7, 52),
    ),
    FeedingRecord(
      recordId: 'preview-manual-1',
      kind: FeedingRecordKind.manual,
      source: FeedingRecordSource.appManual,
      title: '',
      portion: 4,
      weightGrams: 20,
      binLabel: '01 仓',
      occurredAt: DateTime.utc(2026, 9, 9, 20, 16),
      operator: const FeedingRecordOperator(
        userId: 'preview-user',
        displayName: '我',
      ),
    ),
    FeedingRecord(
      recordId: 'preview-plan-dinner',
      kind: FeedingRecordKind.plan,
      source: FeedingRecordSource.schedule,
      title: '晚餐计划',
      portion: 11,
      weightGrams: 55,
      binLabel: '01 仓',
      occurredAt: DateTime.utc(2026, 9, 9, 18, 30),
    ),
  ];

  @override
  Future<DeviceResult<FeedingRecordPage>> getRecords({
    required String license,
    FeedingRecordKind? kind,
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<FeedingRecordPage>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final reported = _reportedByKey.values.toList(growable: false)
      ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    final all = <FeedingRecord>[...reported, ..._defaultRecords];
    final filtered = kind == null
        ? all
        : all.where((record) => record.kind == kind).toList(growable: false);
    final start = ((page - 1) * pageSize).clamp(0, filtered.length);
    final end = (start + pageSize).clamp(start, filtered.length);
    return DeviceSucceeded<FeedingRecordPage>(
      FeedingRecordPage(
        records: filtered.sublist(start, end),
        total: filtered.length,
        page: page,
        pageSize: pageSize,
      ),
    );
  }

  @override
  Future<DeviceResult<FeedingRecord>> reportManualFeed({
    required String license,
    required int portion,
    double? weightGrams,
    required DateTime occurredAt,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    reportCalls.add((
      license: license,
      portion: portion,
      weightGrams: weightGrams,
      occurredAt: occurredAt,
      idempotencyKey: idempotencyKey,
    ));
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<FeedingRecord>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    // 幂等：同键重复上报回读首次结果。
    final existing = _reportedByKey[idempotencyKey];
    if (existing != null) return DeviceSucceeded<FeedingRecord>(existing);
    final record = FeedingRecord(
      recordId: 'preview-manual-${_reportedByKey.length + 1}',
      kind: FeedingRecordKind.manual,
      source: FeedingRecordSource.appManual,
      title: '',
      portion: portion,
      weightGrams: weightGrams,
      binLabel: '01 仓',
      occurredAt: occurredAt.toUtc(),
      operator: const FeedingRecordOperator(
        userId: 'preview-user',
        displayName: '我',
      ),
    );
    _reportedByKey[idempotencyKey] = record;
    return DeviceSucceeded<FeedingRecord>(record);
  }

  /// 演示态汇总：以同一份 Mock 记录折算，保证摘要与记录页数字对得上；
  /// 不计入「今天」的时区边界（演示数据日期固定，只作观感）。
  @override
  Future<DeviceResult<FeedingRecordSummary>> getSummary({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<FeedingRecordSummary>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final records = <FeedingRecord>[
      ..._reportedByKey.values,
      ..._defaultRecords,
    ];
    final weight = records.fold<double>(0, (sum, record) {
      return sum +
          (record.weightGrams ??
              record.portion * FeedingRecord.gramsPerPortion);
    });
    return DeviceSucceeded<FeedingRecordSummary>(
      FeedingRecordSummary(
        license: license,
        todayCount: records.length,
        todayWeightGrams: weight,
        lastOccurredAt: null,
      ),
    );
  }
}

/// 演示仓库记录的上报调用（测试断言用）。
typedef FeedingRecordReportCall = ({
  String license,
  int portion,
  double? weightGrams,
  DateTime occurredAt,
  String idempotencyKey,
});
