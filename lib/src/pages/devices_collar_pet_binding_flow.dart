// 项圈「绑定宠物」的共用流程：选宠弹层（地图入口）、选宠后的二次确认、绑定后的
// 本地收口。
//
// 2026-12-03 用户口径（逐字）：
//   1.「选择某只宠物时要增加二次确认是否绑定到 xx 上，然后让用户点击确认或者取消，
//      不要直接绑定防止误触。」——首次绑定也要确认（此前只有换绑才确认）。
//   2.「地图界面的去绑定宠物，点击后，弹出的应该是上面的选择宠物，而不是现在的
//      创建宠物的底部弹窗。」——地图空态「去绑定宠物」改为弹与项圈设置页同一张
//      「选择宠物」弹层（[CollarPetBindingSheetCard]），不再先落「创建宠物 / 添加
//      分享宠物」二选一。
//   3.「绑定宠物之后，返回毛球小屋界面要自动重新加载毛球运动健康。现在必须手动
//      下滑加载。」——绑定成功后由 [CollarPetBindingService.applyBound] 静默重拉
//      首页快照；首页是保活的主 Tab，切回来不会自己重取。
//
// 绑定请求本身仍走 `DeviceRepository.rebindCollarPet`；本文件只收敛「两个入口
// 共用的那份流程」，不新增接口。

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../device/device_list_controller_notifier.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../home/home_controller_notifier.dart';
import '../home/home_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_confirm_dialog.dart';
import '../widgets/furball_toast.dart';
import 'devices_collar_pet_binding_sheet.dart';

/// 绑定成功后的本地收口：清「设备 → 宠物」缓存、回写共享设备清单、刷新设备列表
/// 与首页快照。
///
/// 设置页弹层（`CollarSettingsControllerNotifier.bindPet`）与地图入口
/// （[_CollarPetBindingModal]）共用同一份，避免两条链路各写一遍。
final collarPetBindingServiceProvider = Provider<CollarPetBindingService>(
  CollarPetBindingService.new,
);

final class CollarPetBindingService {
  CollarPetBindingService(this._ref);

  final Ref _ref;

  /// 绑定成功后立即生效的本地收口。
  void applyBound({required String deviceId, required String petId}) {
    if (deviceId.isNotEmpty) {
      _ref.read(collarAssociatedPetCacheProvider).evict(deviceId);
    }
    final devices = _ref.read(deviceListStateProvider.notifier);
    devices.bindDevicePet(deviceId, petId);
    unawaited(devices.refresh());
    // 首页是保活的主 Tab：运动健康卡是否接入、三项指标都读快照里的
    // `deviceCapabilities` / `activityStats`，绑定后必须静默重拉一次，否则要等
    // 用户手动下拉（用户口径 2026-12-03：「绑定宠物之后，返回毛球小屋界面要自动
    // 重新加载毛球运动健康。现在必须手动下滑加载。」）。
    unawaited(_ref.read(homePageStateProvider.notifier).refreshDashboard());
  }
}

/// 「选择宠物」弹层的关闭结果。
final class CollarPetBindingSheetResult {
  const CollarPetBindingSheetResult.bound(String petId) : boundPetId = petId;

  const CollarPetBindingSheetResult.addPet() : boundPetId = null;

  /// 绑定成功时本次绑定到的宠物 id；「去添加宠物」时为 null。
  final String? boundPetId;

  bool get addPetRequested => boundPetId == null;
}

/// 选宠后的二次确认：首次绑定问「是否绑定到这只宠物」，换绑问当前 / 目标是谁。
///
/// 用户口径 2026-12-03：「选择某只宠物时要增加二次确认……不要直接绑定防止误触」。
/// 点的就是当前已绑定的宠物时没有绑定动作，由调用方直接关闭，不走这里。
Future<bool> confirmCollarPetBinding({
  required BuildContext context,
  required DeviceMessageCatalog messages,
  required bool rebinding,
  required String currentBoundPetName,
  required String targetPetName,
}) {
  return showFurballConfirmDialog(
    context,
    title: rebinding
        ? messages.linkedPetRebindConfirmTitle
        : messages.linkedPetBindConfirmTitle,
    message: rebinding
        ? messages.linkedPetRebindConfirmMessage(
            currentBoundPetName,
            targetPetName,
          )
        : messages.linkedPetBindConfirmMessage(targetPetName),
    confirmLabel: rebinding
        ? messages.linkedPetRebindConfirmAction
        : messages.linkedPetBindConfirmAction,
    icon: rebinding ? LucideIcons.arrowLeftRight : LucideIcons.link,
    dialogKey: ValueKey<String>(
      rebinding ? 'collar-pet-rebind-confirm' : 'collar-pet-bind-confirm',
    ),
    cancelKey: ValueKey<String>(
      rebinding ? 'collar-pet-rebind-cancel' : 'collar-pet-bind-confirm-cancel',
    ),
    confirmKey: ValueKey<String>(
      rebinding ? 'collar-pet-rebind-confirm-ok' : 'collar-pet-bind-confirm-ok',
    ),
  );
}

/// 用底部弹层打开「选择宠物」（地图空态「去绑定宠物」的落点）。
///
/// 返回 null＝用户直接关闭；否则是绑定结果。绑定成功后
/// [CollarPetBindingService.applyBound] 已经把本地状态收口，宿主只需要提示与
/// 刷新自己的界面。绑定失败在弹层内 toast，弹层保持打开，用户可以直接重试。
Future<CollarPetBindingSheetResult?> showCollarPetBindingSheet({
  required BuildContext context,
  required DeviceSummary device,
  required DeviceMessageCatalog messages,
}) {
  return showModalBottomSheet<CollarPetBindingSheetResult>(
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
    builder: (_) => _CollarPetBindingModal(device: device, messages: messages),
  );
}

/// 地图入口的弹层：自己持有「正在绑定」状态，选宠 → 二次确认 → 发请求 → 成功后
/// 收口并关闭。
class _CollarPetBindingModal extends ConsumerStatefulWidget {
  const _CollarPetBindingModal({required this.device, required this.messages});

  final DeviceSummary device;
  final DeviceMessageCatalog messages;

  @override
  ConsumerState<_CollarPetBindingModal> createState() =>
      _CollarPetBindingModalState();
}

class _CollarPetBindingModalState
    extends ConsumerState<_CollarPetBindingModal> {
  static const _toastDuration = Duration(milliseconds: 2200);

  String? _bindingPetId;

  String get _deviceId => widget.device.deviceId.trim();

  String get _boundPetId => widget.device.petId?.trim() ?? '';

  /// 只列「自己管理」的宠物：分享来的宠物不能绑到自己的项圈（服务端同样会 403）。
  List<HomePet> _ownedPets() => ref
      .read(homePetsProvider)
      .where((pet) => pet.relationship == HomePetRelationship.owner)
      .toList(growable: false);

  String _petNameIn(List<HomePet> pets, String petId) {
    for (final pet in pets) {
      if (pet.petId == petId) return pet.name;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final pets = ref
        .watch(homePetsProvider)
        .where((pet) => pet.relationship == HomePetRelationship.owner)
        .toList(growable: false);
    return CollarPetBindingSheetCard(
      pets: pets,
      boundPetId: _boundPetId,
      bindingPetId: _bindingPetId,
      messages: widget.messages,
      safeBottom: MediaQuery.paddingOf(context).bottom,
      onClose: () => Navigator.of(context).pop(),
      onSelectPet: _handleSelectPet,
      onAddPet: () =>
          Navigator.of(context).pop(const CollarPetBindingSheetResult.addPet()),
      canAddPet: ref.watch(firstUseRepositoryProvider) != null,
    );
  }

  Future<void> _handleSelectPet(String rawPetId) async {
    final petId = rawPetId.trim();
    if (petId.isEmpty || _bindingPetId != null) return;
    // 点的就是当前绑定的宠物：没有绑定动作，直接关闭（与设置页同一口径）。
    if (petId == _boundPetId) {
      Navigator.of(context).pop();
      return;
    }
    final pets = _ownedPets();
    final confirmed = await confirmCollarPetBinding(
      context: context,
      messages: widget.messages,
      rebinding: _boundPetId.isNotEmpty,
      currentBoundPetName: _petNameIn(pets, _boundPetId),
      targetPetName: _petNameIn(pets, petId),
    );
    if (!mounted || !confirmed) return;
    final repository = ref.read(deviceRepositoryProvider);
    if (repository == null) {
      _showToast(
        widget.messages.linkedPetBindFailureMessage(
          const DeviceFailure(kind: DeviceFailureKind.unsupportedPlatform),
        ),
      );
      return;
    }
    setState(() => _bindingPetId = petId);
    // 服务实例先取出来：用户可能在请求期间用系统返回 / 点遮罩关掉弹层，绑定结果
    // 仍必须落到本地状态（设备清单 / 首页快照），不能因为弹层已卸载就丢掉。
    final binder = ref.read(collarPetBindingServiceProvider);
    final result = await repository.rebindCollarPet(
      deviceId: _deviceId,
      petId: petId,
    );
    if (result case DeviceSucceeded<CollarPetRebindResult>()) {
      binder.applyBound(deviceId: _deviceId, petId: petId);
    }
    if (!mounted) return;
    switch (result) {
      case DeviceSucceeded<CollarPetRebindResult>():
        Navigator.of(context).pop(CollarPetBindingSheetResult.bound(petId));
      case DeviceFailed<CollarPetRebindResult>(failure: final failure):
        setState(() => _bindingPetId = null);
        if (failure.kind == DeviceFailureKind.cancelled) return;
        // 弹层留在原地（选中态可重试）：toast 从弹层自己的 route 弹出，落在
        // 弹层上方；若交给页面的宿主 toast，会被弹层盖住且被路由归属过滤掉。
        _showToast(widget.messages.linkedPetBindFailureMessage(failure));
    }
  }

  void _showToast(String message) {
    if (!mounted || message.isEmpty) return;
    showFurballToast(context, message: message, duration: _toastDuration);
  }
}
