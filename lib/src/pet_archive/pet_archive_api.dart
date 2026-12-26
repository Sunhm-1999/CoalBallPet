// 宠物提醒接口（DTO 层）。
//
// 只做 HTTP path、JSON -> DTO 解析，不含业务语义；契约见
// `codex/api/service_gateway_api.md` 第 8.29 节起，服务端实现见后端仓库
// `docs/pet_growth_archive_api.md`。
// 注意：服务端的 `int64` 时间字段经 Gateway 编码成十进制毫秒字符串；
// 客户端一律按字符串解析（[JsonReader.requiredInt64]），写请求也按字符串上送。

import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';

/// 提醒读写接口的请求体/响应体字段名（写请求与响应同构）。
final class PetReminderDto {
  const PetReminderDto({
    required this.reminderId,
    required this.petId,
    required this.kind,
    required this.scheduledAtMilliseconds,
    required this.subject,
    required this.storeName,
    required this.title,
    required this.pinned,
    required this.status,
    required this.createdAtMilliseconds,
    required this.doneAtMilliseconds,
    required this.pinnedAtMilliseconds,
  });

  final String reminderId;
  final String petId;
  final String kind;
  final int scheduledAtMilliseconds;
  final String subject;
  final String storeName;
  final String title;
  final bool pinned;
  final String status;
  final int createdAtMilliseconds;
  final int doneAtMilliseconds;
  final int pinnedAtMilliseconds;
}

/// 宠物提醒接口客户端：提醒的读写与状态流转。
///
/// 门店任务核销回写的护理记录由服务端负责，客户端只读（见 `PetCareServiceApi`）。
final class PetArchiveApi {
  const PetArchiveApi(this._client);

  static const pathPrefix = '/furball_home/users/pets';

  final AuthenticatedApiClient _client;

  /// `GET /furball_home/users/pets/{petId}/reminders`
  Future<List<PetReminderDto>> listReminders(
    String petId, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      _petPath(petId, 'reminders'),
      cancellation: cancellation,
    );
    return _reader(
      response,
    ).objectList('items').map(_parseReminder).toList(growable: false);
  }

  /// `POST /furball_home/users/pets/{petId}/reminders`
  ///
  /// 按 `reminderId` 覆盖式排期：同一业务实体改期只更新原记录，不追加第二条。
  Future<PetReminderDto> saveReminder({
    required String petId,
    required String reminderId,
    required String kind,
    required DateTime scheduledAt,
    String subject = '',
    String storeName = '',
    String title = '',
    bool pinned = true,
    String status = 'pending',
    DateTime? doneAt,
    DateTime? pinnedAt,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      _petPath(petId, 'reminders'),
      <String, Object?>{
        'petId': petId,
        'reminderId': reminderId,
        'kind': kind,
        'scheduledAtMs': '${scheduledAt.toUtc().millisecondsSinceEpoch}',
        'subject': subject,
        'storeName': storeName,
        'title': title,
        'pinned': pinned,
        'status': status,
        // 0 表示「没有打勾 / 没有手动置顶」：服务端按缺失处理，不写成 1970 年。
        'doneAtMs': doneAt == null
            ? '0'
            : '${doneAt.toUtc().millisecondsSinceEpoch}',
        'pinnedAtMs': pinnedAt == null
            ? '0'
            : '${pinnedAt.toUtc().millisecondsSinceEpoch}',
      },
      cancellation: cancellation,
    );
    return _parseReminder(_reader(response).requiredObject('reminder'));
  }

  /// `POST /furball_home/users/pets/{petId}/reminders/{reminderId}/status`
  Future<PetReminderDto> setReminderStatus({
    required String petId,
    required String reminderId,
    required String status,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '${_petPath(petId, 'reminders')}/${Uri.encodeComponent(reminderId)}/status',
      <String, Object?>{
        'petId': petId,
        'reminderId': reminderId,
        'status': status,
      },
      cancellation: cancellation,
    );
    return _parseReminder(_reader(response).requiredObject('reminder'));
  }

  String _petPath(String petId, String suffix) {
    final trimmed = petId.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(petId, 'petId', 'Must not be empty.');
    }
    return '$pathPrefix/${Uri.encodeComponent(trimmed)}/$suffix';
  }

  PetReminderDto _parseReminder(Map<String, Object?> source) {
    final reader = _reader(source);
    return PetReminderDto(
      reminderId: reader.requiredString('reminderId'),
      petId: reader.requiredString('petId'),
      kind: reader.requiredString('kind'),
      scheduledAtMilliseconds: reader.requiredInt64('scheduledAtMs'),
      subject: reader.optionalString('subject') ?? '',
      storeName: reader.optionalString('storeName') ?? '',
      title: reader.optionalString('title') ?? '',
      pinned: reader.optionalBool('pinned') ?? true,
      status: reader.optionalString('status') ?? 'pending',
      createdAtMilliseconds: reader.optionalInt64('createdAtMs') ?? 0,
      doneAtMilliseconds: reader.optionalInt64('doneAtMs') ?? 0,
      pinnedAtMilliseconds: reader.optionalInt64('pinnedAtMs') ?? 0,
    );
  }

  /// 网关可能把 `int64` 序列化成 number，提醒域统一放宽数字字段；空串保持原样。
  JsonReader _reader(Map<String, Object?> source) => JsonReader(
    source,
    lenientNumbers: true,
    optionalStringEmptyToNull: false,
  );
}
