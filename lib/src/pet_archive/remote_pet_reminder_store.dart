import 'pet_archive_api.dart';
import 'pet_reminder_models.dart';
import 'pet_reminder_store.dart';

/// 提醒的服务端持久化实现（契约见 `codex/api/service_gateway_api.md` 8.29）。
///
/// 与 `SharedPreferencesPetReminderStore` 语义一致：同一 `reminderId` 覆盖式排期，
/// 已处理/已取消记录保留用于档案日历留痕。差异只有一处：
/// **服务端没有物理删除接口**，[remove] 按「取消提醒」处理（`status=cancelled`），
/// 记录仍留在服务端；这与产品口径「用户取消走 status」一致。
final class RemotePetReminderStore implements PetReminderStore {
  const RemotePetReminderStore(this._api);

  final PetArchiveApi _api;

  @override
  Future<List<PetReminder>> load(String petId) async {
    final reminders = await _api.listReminders(petId);
    return List<PetReminder>.unmodifiable(
      reminders.map(_toDomain).whereType<PetReminder>(),
    );
  }

  @override
  Future<void> save(PetReminder reminder) async {
    await _api.saveReminder(
      petId: reminder.petId,
      reminderId: reminder.reminderId,
      kind: reminder.kind.name,
      scheduledAt: reminder.scheduledAt,
      subject: reminder.subject,
      storeName: reminder.storeName,
      title: reminder.title,
      pinned: reminder.pinned,
      status: reminder.status.name,
      doneAt: _fromMilliseconds(reminder.doneAtMs),
      pinnedAt: _fromMilliseconds(reminder.pinnedAtMs),
    );
  }

  @override
  Future<void> remove(String petId, String reminderId) async {
    await _api.setReminderStatus(
      petId: petId,
      reminderId: reminderId,
      status: PetReminderStatus.cancelled.name,
    );
  }

  /// 把服务端 DTO 映射为领域模型；缺字段按本地默认值兜底，不因一条脏数据丢掉整张提醒列表。
  PetReminder? _toDomain(PetReminderDto dto) {
    if (dto.reminderId.isEmpty || dto.petId.isEmpty) return null;
    // 提醒时刻是必填事实：缺失（0）说明这条数据不可用，整条跳过而不是画成 1970 年。
    final scheduledAt = _fromMilliseconds(dto.scheduledAtMilliseconds);
    if (scheduledAt == null) return null;
    return PetReminder(
      reminderId: dto.reminderId,
      petId: dto.petId,
      kind:
          PetReminderKind.values.asNameMap()[dto.kind] ??
          PetReminderKind.custom,
      scheduledAt: scheduledAt,
      subject: dto.subject,
      storeName: dto.storeName,
      title: dto.title,
      pinned: dto.pinned,
      status:
          PetReminderStatus.values.asNameMap()[dto.status] ??
          PetReminderStatus.pending,
      createdAtMs: dto.createdAtMilliseconds,
      doneAtMs: dto.doneAtMilliseconds,
      pinnedAtMs: dto.pinnedAtMilliseconds,
    );
  }

  /// 服务端用 0 表示「时间不存在」；这里映射为 null，本地模型用 0 表示同一含义。
  DateTime? _fromMilliseconds(int milliseconds) => milliseconds <= 0
      ? null
      : DateTime.fromMillisecondsSinceEpoch(
          milliseconds,
          isUtc: true,
        ).toLocal();
}
