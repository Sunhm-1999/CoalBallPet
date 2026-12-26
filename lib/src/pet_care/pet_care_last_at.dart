import '../home/home_models.dart';
import '../store_task/store_task_models.dart';
import 'pet_care_messages.dart';
import 'pet_care_models.dart';
import 'pet_care_records_notifier.dart';

/// 「日常护理」相关的**到期判据**：护理记录 + 门店洗澡核销 + 建议周期。
///
/// 用户口径 2026-10-25：按 `产出文件/日常护理-演示.html` 重做护理分签后，护理列表的
/// 「建议先做」排序、状态胶囊、以及分签红点必须读**同一份**判据（§16）。原先这两条
/// 函数长在 `task_center_page.dart` 里，护理列表也要用，因此整段挪到这里——实现一行
/// 未改，两个调用点共用一份。
/// 某一项护理的「上次护理」时间：护理记录与**门店洗澡核销**两处取较晚的一次。
///
/// 抽成顶层函数只为一件事：「日常护理」分签上那枚红点必须与首页照护提醒读**同一份**
/// 判据——两处各算一次，红点与宠物卡上的到期提醒就会对不上（§16）。
/// 门店任务里只有洗澡会回写护理时间（其余护理项到店也要在 App 里记一次），所以
/// 只有 [PetCareKind.bath] 才去扫门店任务。
DateTime? petCareLastAt({
  required String petId,
  required PetCareKind kind,
  required PetCareRecordsState records,
  required List<StoreTask> storeTasks,
}) {
  var latest = records.recordFor(petId, kind)?.occurredAtUtc;
  if (kind != PetCareKind.bath) return latest;
  for (final task in storeTasks) {
    final isBath =
        task.taskCode.toLowerCase().contains('bath') ||
        task.serviceName.contains('洗澡');
    if (isBath) {
      latest = latestPetCareTime(latest, task.completedAtUtc);
    }
  }
  return latest;
}

/// 「日常护理」分签上要不要亮那枚红点：当前宠物**有护理项已过建议周期**就亮。
///
/// 判据与首页照护卡、护理项到期提醒完全相同（同一个 [petCareOverdueDays] 与同一个
/// [petCareLastAt]）：红点亮着就说明真的有护理过期没做，切过去那一页的宠物卡会给出
/// 对应的护理建议。
///
/// 这是推送方案里的**兜底**一档（「不点通知也不会漏：护理项到期标、首页红点照常显示」）：
/// 到期那条推送被免打扰顺延或被用户忽略，分签上仍能看见这件事还没做。
bool petCareHasDue({
  required HomePet pet,
  required PetCareMessageCatalog messages,
  required PetCareRecordsState records,
  required List<StoreTask> storeTasks,
  required DateTime now,
}) {
  for (final item in messages.planFor(pet.breed)) {
    final last = petCareLastAt(
      petId: pet.petId,
      kind: item.kind,
      records: records,
      storeTasks: storeTasks,
    );
    final overdue = petCareOverdueDays(
      kind: item.kind,
      lastCareAtUtc: last,
      today: now,
    );
    if (overdue != null) return true;
  }
  return false;
}
