import 'pet_reminder_models.dart';
import 'pet_reminder_store.dart';

/// 与门店演示数据一起装配：示例提醒只参与读取，不写入用户的持久化记录。
///
/// 与 `PreviewPetCareRecordStore` 同一套约定（AGENTS §42：演示能力不删除）。
/// 用户取消或完成示例提醒后，状态会写回内层存储，因此示例**不会被重新塞回来**：
/// 只有内层完全没有该 `reminderId` 任何状态时才补种。
final class PreviewPetReminderStore implements PetReminderStore {
  PreviewPetReminderStore(this._store, {DateTime? referenceDate})
    : _referenceDate = referenceDate ?? DateTime.now();

  final PetReminderStore _store;
  final DateTime _referenceDate;

  /// 演示提醒的种子：距离 [referenceDate] 的天数偏移。
  ///
  /// 只在演示链路生效；换成真实提醒仓库后本类整体停用。
  static const _seeds = <(PetReminderKind, int, String, String)>[
    (PetReminderKind.bath, 6, '极宠家 · 天元西路店', ''),
    (PetReminderKind.vaccine, 21, '珍爱宠物医院', 'rabies'),
  ];

  @override
  Future<List<PetReminder>> load(String petId) async {
    final saved = await _store.load(petId);
    final knownIds = saved.map((item) => item.reminderId).toSet();
    final seeded = <PetReminder>[];
    for (final (kind, daysAhead, storeName, subject) in _seeds) {
      final reminderId = reminderIdFor(
        petId: petId,
        kind: kind,
        subject: subject,
      );
      if (knownIds.contains(reminderId)) continue;
      final day = DateTime(
        _referenceDate.year,
        _referenceDate.month,
        _referenceDate.day + daysAhead,
        10,
      );
      seeded.add(
        PetReminder(
          reminderId: reminderId,
          petId: petId,
          kind: kind,
          scheduledAt: day,
          subject: subject,
          storeName: storeName,
        ),
      );
    }
    return List<PetReminder>.unmodifiable(<PetReminder>[...seeded, ...saved]);
  }

  @override
  Future<void> save(PetReminder reminder) => _store.save(reminder);

  @override
  Future<void> remove(String petId, String reminderId) =>
      _store.remove(petId, reminderId);
}
