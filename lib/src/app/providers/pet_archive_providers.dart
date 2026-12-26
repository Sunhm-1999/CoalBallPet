import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../pet_archive/pet_archive_api.dart';
import '../../pet_archive/pet_archive_messages.dart';
import '../../pet_archive/pet_reminder_notifier.dart';
import '../../pet_archive/pet_reminder_store.dart';
import '../../pet_archive/preview_pet_reminder_store.dart';
import '../../pet_archive/remote_pet_reminder_store.dart';
import '../../store_task/store_task_controller_notifier.dart';
import '../../store_task/store_task_repository.dart';
import 'app_providers.dart';
import 'device_ui_providers.dart';
import 'infrastructure_providers.dart';

/// 提醒文案目录（宠物提醒卡 / 提醒日历 / 预约弹层的全部用户可见文案）。
///
/// 提醒与「到店 / 护理 / 课程」排期同源，仍按 `pet_archive` 这一份服务端契约
/// （`codex/api/service_gateway_api.md` 8.29）读写，所以留在这个目录里。
final petArchiveMessagesProvider = Provider<PetArchiveMessageCatalog>(
  (ref) => PetArchiveMessageCatalog(ref.watch(appLanguageProvider)),
);

/// 提醒仓库：生产走服务端（契约见 `codex/api/service_gateway_api.md` 8.29）；
/// 门店演示链路（`storeTaskRepositoryProvider` 是 Preview）下仍用本机存储并补几条示例提醒
/// （与 `productionPetCareRecordStoreProvider` 同一套约定，预览/测试不受影响）。
final productionPetReminderStoreProvider = Provider<PetReminderStore>((ref) {
  if (ref.watch(storeTaskRepositoryProvider) is PreviewStoreTaskRepository) {
    return PreviewPetReminderStore(
      SharedPreferencesPetReminderStore(ref.watch(sharedPreferencesProvider)),
    );
  }
  return RemotePetReminderStore(
    PetArchiveApi(ref.watch(authenticatedApiClientProvider)),
  );
});

final petReminderStoreProvider = Provider<PetReminderStore>(
  (ref) => ref.watch(productionPetReminderStoreProvider),
);

/// 单只宠物的提醒清单。
final petReminderStateProvider =
    NotifierProvider.family<PetReminderNotifier, PetReminderState, String>(
      PetReminderNotifier.new,
    );
