// 线下服务护理记录接口（DTO 层）。
//
// 只做 HTTP path、JSON -> DTO 解析，不含业务语义；契约见
// `codex/api/service_gateway_api.md` 第 8.29 节，服务端实现见后端仓库
// `docs/pet_growth_archive_api.md`。
//
// 一个宠物一个护理项的记录量很小（洗澡 / 梳毛 / …），因此这里按护理项直接拉一页
// 足够大的数据（每页上限 100），避免客户端做无谓分页。

import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';

/// 一条线下服务护理记录。
final class PetCareServiceRecordDto {
  const PetCareServiceRecordDto({
    required this.recordId,
    required this.petId,
    required this.kind,
    required this.source,
    required this.storeName,
    required this.occurredAtMilliseconds,
    required this.rating,
    required this.note,
  });

  final String recordId;
  final String petId;

  /// 护理项类型：1 洗澡 / 2 梳毛 / 3 洗耳 / 4 洗牙 / 5 剪指甲 / 6 驱虫。
  final int kind;

  /// 记录来源：1 用户手动补录 / 2 门店任务核销后服务端回写。
  final int source;

  final String storeName;
  final int occurredAtMilliseconds;

  /// 服务体验评分 1..5；未评价为 0。
  final int rating;

  final String note;
}

/// 护理记录接口客户端。
final class PetCareServiceApi {
  const PetCareServiceApi(this._client);

  /// 服务端每页条数上限（见后端 `docs/pet_growth_archive_api.md`）。
  static const maxPageSize = 100;

  static const pathPrefix = '/furball_home/users/pets';

  final AuthenticatedApiClient _client;

  /// `GET /furball_home/users/pets/{petId}/care_service_records`
  ///
  /// [kind] 为 null 表示全部护理项；[page] 从 1 开始。
  Future<List<PetCareServiceRecordDto>> listRecords({
    required String petId,
    int? kind,
    int page = 1,
    int pageSize = maxPageSize,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      _recordsPath(petId),
      query: <String, String>{
        if (kind != null) 'kind': '$kind',
        'page': '$page',
        'pageSize': '$pageSize',
      },
      cancellation: cancellation,
    );
    return _reader(
      response,
    ).objectList('items').map(_parseRecord).toList(growable: false);
  }

  /// `POST /furball_home/users/pets/{petId}/care_service_records`
  Future<PetCareServiceRecordDto> createRecord({
    required String petId,
    required int kind,
    required DateTime occurredAt,
    String storeName = '',
    String note = '',
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client
        .postJson(_recordsPath(petId), <String, Object?>{
          'petId': petId,
          'kind': kind,
          'occurredAtMs': '${occurredAt.toUtc().millisecondsSinceEpoch}',
          'storeName': storeName,
          'note': note,
          'idempotencyKey': idempotencyKey,
        }, cancellation: cancellation);
    return _parseRecord(_reader(response).requiredObject('record'));
  }

  /// `POST /furball_home/users/pets/{petId}/care_service_records/{recordId}/rating`
  Future<PetCareServiceRecordDto> rateRecord({
    required String petId,
    required String recordId,
    required int rating,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '${_recordsPath(petId)}/${Uri.encodeComponent(recordId)}/rating',
      <String, Object?>{'petId': petId, 'recordId': recordId, 'rating': rating},
      cancellation: cancellation,
    );
    return _parseRecord(_reader(response).requiredObject('record'));
  }

  String _recordsPath(String petId) {
    final trimmed = petId.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(petId, 'petId', 'Must not be empty.');
    }
    return '$pathPrefix/${Uri.encodeComponent(trimmed)}/care_service_records';
  }

  PetCareServiceRecordDto _parseRecord(Map<String, Object?> source) {
    final reader = _reader(source);
    return PetCareServiceRecordDto(
      recordId: reader.requiredString('recordId'),
      petId: reader.requiredString('petId'),
      kind: reader.requiredInt('kind'),
      source: reader.requiredInt('source'),
      storeName: reader.optionalString('storeName') ?? '',
      occurredAtMilliseconds: reader.requiredInt64('occurredAtMs'),
      rating: reader.optionalInt('rating') ?? 0,
      note: reader.optionalString('note') ?? '',
    );
  }

  /// 网关可能把 `int64` 序列化成 number，护理记录统一放宽数字字段；空串保持原样。
  JsonReader _reader(Map<String, Object?> source) => JsonReader(
    source,
    lenientNumbers: true,
    optionalStringEmptyToNull: false,
  );
}
