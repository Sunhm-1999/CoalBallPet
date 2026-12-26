import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../app/providers/pet_archive_calendar_providers.dart';
import '../app/providers/profile_providers.dart';
import '../app/providers/device_ui_providers.dart';
import '../first_use/first_use_models.dart';
import '../home/home_controller_notifier.dart';
import '../home/home_models.dart';
import '../pages/new_user_pet_creation_flow.dart';
import '../pages/pet_archive_page.dart';
import '../pages/care_calendar_page.dart';
import '../theme/pet_page_transitions.dart';
import '../widgets/furball_confirm_dialog.dart';
import '../widgets/furball_toast.dart';

/// 在档案 / 日历页切换当前宠物：写回主 Tab 共用的当前宠物，两页下次进入一致。
void selectCarePet(WidgetRef ref, HomePet pet) {
  ref
      .read(profileSelectedPetProvider.notifier)
      .set(petDemoProfileFromHomePet(pet));
}

Future<void> openPetArchivePage(BuildContext context) async {
  await Navigator.of(
    context,
  ).push<void>(petSlideRoute<void>(pageBuilder: (_) => const PetArchivePage()));
}

Future<void> openCareCalendarPage(
  BuildContext context, {
  DateTime? initialDate,
}) async {
  await Navigator.of(context).push<void>(
    petSlideRoute<void>(
      pageBuilder: (_) => CareCalendarPage(initialDate: initialDate),
    ),
  );
}

/// 无宠物兜底：复用现有建档流程，返回后刷新首页宠物集合并选中新宠物。
Future<void> addCarePet(BuildContext context, WidgetRef ref) async {
  final messages = ref.read(petArchiveCalendarMessagesProvider);
  final repository = ref.read(firstUseRepositoryProvider);
  if (repository == null) {
    showFurballToast(context, message: messages.addPetUnavailable);
    return;
  }
  final hadNoPets = ref.read(homePetsProvider).isEmpty;
  final firstUseMessages = ref.read(firstUseMessagesProvider);
  final created = await Navigator.of(context).push<FirstUsePet>(
    petSlideRoute(
      pageBuilder: (_) => PetCreationFlowPage(
        repository: repository,
        messages: firstUseMessages,
      ),
    ),
  );
  if (!context.mounted || created == null) return;
  await ref
      .read(homePageStateProvider.notifier)
      .refresh(preferredPetId: created.petId, force: true);
  if (!context.mounted) return;
  final pets = ref.read(homePageStateProvider).pets;
  for (final pet in pets) {
    if (pet.petId == created.petId) {
      selectCarePet(ref, pet);
      if (hadNoPets && context.mounted) {
        // 本工程无宠物时的毛球小屋是独立的 `/new-user-home` 页面，它只在自己的
        // 建档流程里迁去 `/home`。从照护入口建第一只宠物后，走同一条落点，避免
        // 返回一个仍显示“还没有宠物”的首页。常规入口（已有宠物）仍留在本页刷新。
        Navigator.of(context).pushNamedAndRemoveUntil('/home', (_) => false);
      }
      return;
    }
  }
}

const String _careNotificationExplainedKey =
    'pet_archive_calendar.notification_explained.v1';

/// 第一次开启提醒时先解释用途，再向系统申请通知权限；被拒也不阻断保存。
///
/// 返回是否已获得通知权限。申请结果写入状态提供者，预约保存仍由调用方继续。
Future<bool> ensureCareNotificationPermission(
  BuildContext context,
  WidgetRef ref,
) async {
  final scheduler = ref.read(careArchiveNotificationSchedulerProvider);
  final messages = ref.read(petArchiveCalendarMessagesProvider);
  var status = await scheduler.readStatus();
  if (!status.supported) return false;
  if (status.enabled) return true;
  var explained = false;
  SharedPreferences? prefs;
  try {
    final loadedPrefs = await ref.read(sharedPreferencesProvider);
    prefs = loadedPrefs;
    explained = loadedPrefs.getBool(_careNotificationExplainedKey) ?? false;
  } on Object {
    prefs = null;
  }
  if (!explained) {
    if (!context.mounted) return false;
    final proceed = await showFurballConfirmDialog(
      context,
      title: messages.reminderPermissionTitle,
      message: messages.reminderPermissionBody,
      cancelLabel: messages.cancel,
      confirmLabel: messages.reminderPermissionContinue,
    );
    if (!proceed || !context.mounted) return false;
    explained = true;
    final localPrefs = prefs;
    if (localPrefs != null) {
      try {
        await localPrefs.setBool(_careNotificationExplainedKey, true);
      } on Object {
        // 记录失败时下次再解释一次，不阻断系统权限申请。
      }
    }
  }
  if (!explained) return false;
  await scheduler.requestNotificationPermission();
  ref.invalidate(careNotificationStatusProvider);
  status = await scheduler.readStatus();
  return status.enabled;
}
