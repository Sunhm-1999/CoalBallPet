import '../device/device_idempotency_key_pool.dart';
import 'pet_care_models.dart';
import 'pet_care_record_store.dart';
import 'pet_care_service_api.dart';

/// 线下服务护理记录的服务端持久化实现（契约见 `codex/api/service_gateway_api.md` 8.29）。
///
/// 与 `SharedPreferencesPetCareRecordStore` 语义一致：同一护理项按发生时刻去重，
/// 「上次护理时间」、洗澡记录页与档案「线下服务档案」读到的都是同一份事实。
/// 两点实现差异（都由服务端契约决定）：
/// - 新增记录按 `idempotencyKey` 幂等（同一次记录的重试复用同一个键，不会写出两条）；
/// - 修改已有记录只支持**评分**（`.../{recordId}/rating`），备注与门店在写入后不可改。
final class RemotePetCareRecordStore implements PetCareRecordStore {
  RemotePetCareRecordStore(
    this._api, {
    String Function()? idempotencyKeyFactory,
  }) : _keys = DeviceIdempotencyKeyPool(keyFactory: idempotencyKeyFactory);

  final PetCareServiceApi _api;

  /// 幂等键池：按「宠物 + 护理项 + 发生时刻」签名复用同一个键，重试不会写出第二条记录。
  final DeviceIdempotencyKeyPool _keys;

  /// 服务端记录 ID 索引（由 [load] 与写入结果维护），评价时需要它定位记录。
  final Map<String, String> _recordIds = <String, String>{};

  /// 服务端护理项枚举值：1 洗澡 / 2 梳毛 / 3 洗耳 / 4 洗牙 / 5 剪指甲 / 6 驱虫。
  static const Map<PetCareKind, int> _kindApiValues = <PetCareKind, int>{
    PetCareKind.bath: 1,
    PetCareKind.brushing: 2,
    PetCareKind.ears: 3,
    PetCareKind.dental: 4,
    PetCareKind.nails: 5,
    PetCareKind.deworming: 6,
  };

  @override
  Future<List<PetCareRecord>> load(String petId) async {
    final records = await _api.listRecords(petId: petId);
    final result = <PetCareRecord>[];
    for (final dto in records) {
      final kind = _kindFromApi(dto.kind);
      if (kind == null || dto.occurredAtMilliseconds <= 0) continue;
      _recordIds[_signature(petId, kind, dto.occurredAtMilliseconds)] =
          dto.recordId;
      result.add(
        PetCareRecord(
          petId: dto.petId.isEmpty ? petId : dto.petId,
          kind: kind,
          occurredAtUtc: DateTime.fromMillisecondsSinceEpoch(
            dto.occurredAtMilliseconds,
            isUtc: true,
          ),
          source: dto.source == 2
              ? PetCareRecordSource.storeCheckIn
              : PetCareRecordSource.manual,
          storeName: dto.storeName,
          rating: dto.rating >= 1 && dto.rating <= 5 ? dto.rating : null,
          note: dto.note,
        ),
      );
    }
    result.sort((a, b) => b.occurredAtUtc.compareTo(a.occurredAtUtc));
    return List<PetCareRecord>.unmodifiable(result);
  }

  @override
  Future<void> save(PetCareRecord record) async {
    final kind = _kindApiValues[record.kind];
    if (kind == null) {
      throw ArgumentError.value(record.kind, 'kind', 'Unsupported care kind.');
    }
    final milliseconds = record.occurredAtUtc.millisecondsSinceEpoch;
    final signature = _signature(record.petId, record.kind, milliseconds);
    final existingRecordId = _recordIds[signature];
    if (existingRecordId != null) {
      // 已有记录只允许补/改评分：备注与门店是写入时的快照，服务端不提供修改接口。
      final rating = record.validRating;
      if (rating != null) {
        final updated = await _api.rateRecord(
          petId: record.petId,
          recordId: existingRecordId,
          rating: rating,
        );
        _recordIds[signature] = updated.recordId;
      }
      return;
    }
    final created = await _api.createRecord(
      petId: record.petId,
      kind: kind,
      occurredAt: record.occurredAtUtc,
      storeName: record.storeName,
      note: record.note,
      idempotencyKey: _keys.keyFor(signature),
    );
    _recordIds[signature] = created.recordId;
  }

  /// 记录去重签名：同一宠物同一护理项同一发生时刻视为同一次服务。
  String _signature(String petId, PetCareKind kind, int milliseconds) =>
      'care_service:v1:$petId:${kind.name}:$milliseconds';

  PetCareKind? _kindFromApi(int kind) => switch (kind) {
    1 => PetCareKind.bath,
    2 => PetCareKind.brushing,
    3 => PetCareKind.ears,
    4 => PetCareKind.dental,
    5 => PetCareKind.nails,
    6 => PetCareKind.deworming,
    _ => null,
  };
}
