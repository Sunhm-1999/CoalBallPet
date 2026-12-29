// 项圈未绑定宠物时，地图空态「去绑定宠物」的统一落点。
//
// 2026-12-03 用户口径（逐字）：「地图界面的去绑定宠物，点击后，弹出的应该是上面的
// 选择宠物，而不是现在的创建宠物的底部弹窗。」——账号里已经有可绑定的宠物时，这里
// 直接弹与项圈设置页同一张「选择宠物」弹层（`showCollarPetBindingSheet`），选中后
// 二次确认、绑定到这台项圈；只有一只可绑定的宠物都没有时，才落回「创建宠物 /
// 添加分享宠物」二选一并自动绑定（分享宠物服务端不允许绑到项圈，加入后只提示）。
//
// 选宠弹层、二次确认与绑定后收口都在 `devices_collar_pet_binding_flow.dart`，
// 这里只负责地图入口的入口判定与「去添加宠物」分支。

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../first_use/first_use_models.dart';
import '../first_use/first_use_repository.dart';
import '../home/home_controller_notifier.dart';
import '../home/home_models.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/home_sheets.dart';
import 'devices_collar_pet_binding_flow.dart';
import 'new_user_pet_creation_flow.dart';

/// 项圈未绑定宠物时，地图空态「去绑定宠物」的统一落点。
Future<void> openCollarPetBindingEntry({
  required BuildContext context,
  required WidgetRef ref,
  required DeviceSummary? device,
  required DeviceMessageCatalog messages,
  required ValueChanged<String> onNotice,
}) async {
  final target = device;
  final deviceId = target?.deviceId.trim() ?? '';

  if (target == null || deviceId.isEmpty) {
    onNotice(messages.collarNoDeviceNotice);
    return;
  }
  // 分享成员没有绑定权限。
  if (!target.isOwner) {
    onNotice(
      messages.linkedPetBindFailureMessage(
        const DeviceFailure(kind: DeviceFailureKind.permissionDenied),
      ),
    );
    return;
  }

  // 有可绑定的宠物：先让用户从已有宠物里选（与设置页同一张弹层）。
  final hasOwnedPet = ref
      .read(homePetsProvider)
      .any((pet) => pet.relationship == HomePetRelationship.owner);
  if (hasOwnedPet) {
    final result = await showCollarPetBindingSheet(
      context: context,
      device: target,
      messages: messages,
    );
    if (!context.mounted || result == null) return;
    if (result.boundPetId case final petId? when petId.isNotEmpty) {
      onNotice(messages.linkedPetBoundNotice(_petNameFor(ref, petId)));
      return;
    }
    // 「去添加宠物」：继续走下面的建档流程，建完直接绑到这台项圈。
  }

  await _addPetAndBind(
    context: context,
    ref: ref,
    deviceId: deviceId,
    messages: messages,
    onNotice: onNotice,
  );
}

String _petNameFor(WidgetRef ref, String petId) {
  for (final pet in ref.read(homePetsProvider)) {
    if (pet.petId == petId) return pet.name;
  }
  return '';
}

/// 「添加宠物」二选一 → 建档 / 扫码加入 → 把新宠物自动绑到这台项圈。
///
/// 建档 / 扫码加入成功后，把新宠物自动绑到这台项圈，回到地图即按新宠物加载。
Future<void> _addPetAndBind({
  required BuildContext context,
  required WidgetRef ref,
  required String deviceId,
  required DeviceMessageCatalog messages,
  required ValueChanged<String> onNotice,
}) async {
  final firstUseRepository = ref.read(firstUseRepositoryProvider);
  final firstUseMessages = ref.read(firstUseMessagesProvider);
  final homeMessages = ref.read(homeMessagesProvider);
  final choice = await showModalBottomSheet<PetEntryChoice>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    constraints: const BoxConstraints(maxWidth: 600),
    sheetAnimationStyle: const AnimationStyle(
      duration: PetMotion.slow,
      reverseDuration: PetMotion.normal,
    ),
    builder: (_) => PetEntryChoiceSheet(messages: homeMessages),
  );
  if (!context.mounted || choice == null) return;

  if (firstUseRepository == null) {
    onNotice(
      firstUseMessages.present(
        const FirstUseFailure(kind: FirstUseFailureKind.unsupportedPlatform),
      ),
    );
    return;
  }
  FirstUsePet? pet;
  if (choice == PetEntryChoice.create) {
    // 与毛球小屋同一口径：等当前帧走完再 push，新页面的首帧才不会吃掉转场开头。
    await WidgetsBinding.instance.endOfFrame;
    if (!context.mounted) return;
    pet = await Navigator.of(context).push<FirstUsePet>(
      petSlideRoute<FirstUsePet>(
        pageBuilder: (_) => PetCreationFlowPage(
          repository: firstUseRepository,
          messages: firstUseMessages,
        ),
      ),
    );
  } else {
    pet = await Navigator.of(context).push<FirstUsePet>(
      petSlideRoute<FirstUsePet>(pageBuilder: (_) => const SharedPetScanPage()),
    );
  }
  if (!context.mounted || pet == null) return;
  final petId = pet.petId.trim();
  if (petId.isEmpty) return;

  // 扫码加入的是「分享宠物」（caregiver），服务端只允许把**自己管理**的宠物绑到
  // 项圈（`DEVICE_PET_ACCESS_DENIED`）；这种结果按「已添加分享宠物」收口，不再
  // 发一次注定失败的绑定请求，也不能假装绑定成功。
  if (pet.relationship != PetRelationship.owner) {
    await ref.read(homePageStateProvider.notifier).refresh();
    if (!context.mounted) return;
    onNotice(firstUseMessages.sharedPetAdded);
    return;
  }

  // 新宠物要先进入共享宠物列表：绑定成功后设备卡片、地图与「绑定宠物」行都要按
  // petId 取到它的名字 / 头像。
  await ref.read(homePageStateProvider.notifier).refresh();
  if (!context.mounted) return;

  final repository = ref.read(deviceRepositoryProvider);
  if (repository == null) {
    onNotice(
      messages.linkedPetBindFailureMessage(
        const DeviceFailure(kind: DeviceFailureKind.unsupportedPlatform),
      ),
    );
    return;
  }
  final result = await repository.rebindCollarPet(
    deviceId: deviceId,
    petId: petId,
  );
  if (!context.mounted) return;
  switch (result) {
    case DeviceSucceeded<CollarPetRebindResult>():
      // 与设置页的绑定成功收尾同一份：清缓存、回写设备清单、刷新首页快照。
      ref
          .read(collarPetBindingServiceProvider)
          .applyBound(deviceId: deviceId, petId: petId);
      onNotice(messages.linkedPetBoundNotice(pet.name));
    case DeviceFailed<CollarPetRebindResult>(failure: final failure):
      if (failure.kind == DeviceFailureKind.cancelled) return;
      onNotice(messages.linkedPetBindFailureMessage(failure));
  }
}
