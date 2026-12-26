import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../data/content_safety.dart';
import '../device/device_list_controller_notifier.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import 'devices_collar_pet_binding_flow.dart';

typedef CollarSettingsArgs = ({
  String? initialDeviceName,
  DeviceSummary? device,
});

final class CollarSettingsState {
  const CollarSettingsState({
    required this.deviceName,
    this.boundPetId = '',
    this.refreshRate = '30 秒',
    this.noticeEnabled = true,
    this.wearDetection = true,
    this.nameEditorVisible = false,
    this.unbindVisible = false,
    this.petBindingVisible = false,
    this.bindingPetId,
    this.nameError,
    this.noticeSequence = 0,
    this.notice,
    this.savingName = false,
  });

  final String deviceName;

  /// 当前绑定的宠物 ID（来自 `DeviceSummary.petId`；绑定成功后立即回写）。
  /// 空串表示这台项圈还没有绑定宠物。
  final String boundPetId;

  final String refreshRate;
  final bool noticeEnabled;
  final bool wearDetection;
  final bool nameEditorVisible;
  final bool unbindVisible;

  /// 「选择宠物」弹层是否展开。
  final bool petBindingVisible;

  /// 正在绑定（换绑）的宠物 ID；null 表示没有在途请求。
  final String? bindingPetId;

  final String? nameError;
  final int noticeSequence;
  final String? notice;
  final bool savingName;

  CollarSettingsState copyWith({
    String? deviceName,
    String? boundPetId,
    String? refreshRate,
    bool? noticeEnabled,
    bool? wearDetection,
    bool? nameEditorVisible,
    bool? unbindVisible,
    bool? petBindingVisible,
    Object? bindingPetId = _unset,
    Object? nameError = _unset,
    int? noticeSequence,
    String? notice,
    bool? savingName,
  }) {
    return CollarSettingsState(
      deviceName: deviceName ?? this.deviceName,
      boundPetId: boundPetId ?? this.boundPetId,
      refreshRate: refreshRate ?? this.refreshRate,
      noticeEnabled: noticeEnabled ?? this.noticeEnabled,
      wearDetection: wearDetection ?? this.wearDetection,
      nameEditorVisible: nameEditorVisible ?? this.nameEditorVisible,
      unbindVisible: unbindVisible ?? this.unbindVisible,
      petBindingVisible: petBindingVisible ?? this.petBindingVisible,
      bindingPetId: identical(bindingPetId, _unset)
          ? this.bindingPetId
          : bindingPetId as String?,
      nameError: identical(nameError, _unset)
          ? this.nameError
          : nameError as String?,
      noticeSequence: noticeSequence ?? this.noticeSequence,
      notice: notice ?? this.notice,
      savingName: savingName ?? this.savingName,
    );
  }

  static const Object _unset = Object();
}

final class CollarSettingsControllerNotifier
    extends Notifier<CollarSettingsState> {
  CollarSettingsControllerNotifier(this.args);

  final CollarSettingsArgs args;

  @override
  CollarSettingsState build() {
    final device = args.device;
    return CollarSettingsState(
      deviceName: device?.name ?? args.initialDeviceName ?? '毛球项圈',
      boundPetId: device?.petId?.trim() ?? '',
    );
  }

  void openNameEditor() {
    state = state.copyWith(nameEditorVisible: true, nameError: null);
  }

  void closeNameEditor() {
    state = state.copyWith(nameEditorVisible: false, nameError: null);
  }

  Future<void> saveName(String raw) async {
    final next = raw.trim();
    if (next.isEmpty) {
      state = state.copyWith(
        nameError: ref.read(deviceMessagesProvider).deviceNameRequiredNotice,
      );
      return;
    }
    // 设备名称是公开展示的 UGC：命中内容安全词库就地提示并留在编辑态，**不发请求**。
    // 词库与宠物昵称 / 专属形象名字同一份（`data/content_safety.dart`）；
    // 服务端 `device_rpc` 会用同一套词表独立判定。
    if (shortNameContainsSensitive(next)) {
      state = state.copyWith(
        nameError: ref.read(deviceMessagesProvider).deviceNameSensitive,
      );
      return;
    }
    final repository = ref.read(deviceRepositoryProvider);
    if (repository == null) {
      _saveNameLocally(next);
      return;
    }
    final device = args.device;
    final license = device?.license ?? '';
    if (license.isEmpty || !(device?.isOwner ?? true)) {
      _notify(
        ref
            .read(deviceMessagesProvider)
            .deviceRenameFailureMessage(
              const DeviceFailure(kind: DeviceFailureKind.permissionDenied),
            ),
      );
      return;
    }
    final previous = state.deviceName;
    state = state.copyWith(savingName: true, nameError: null);
    final result = await repository.updateDeviceName(
      license: license,
      name: next,
    );
    if (!ref.mounted) return;
    state = state.copyWith(savingName: false);
    switch (result) {
      case DeviceSucceeded<DeviceRenameResult>(:final value):
        final changed = value.name != previous;
        state = state.copyWith(
          deviceName: value.name,
          nameEditorVisible: false,
          nameError: null,
        );
        _notify(
          changed
              ? ref.read(deviceMessagesProvider).deviceNameUpdatedNotice
              : ref.read(deviceMessagesProvider).deviceNameUnchangedNotice,
        );
        unawaited(ref.read(deviceListStateProvider.notifier).refresh());
      case DeviceFailed<DeviceRenameResult>(:final failure):
        if (failure.kind == DeviceFailureKind.cancelled) return;
        _notify(
          ref.read(deviceMessagesProvider).deviceRenameFailureMessage(failure),
        );
    }
  }

  /// 预览/未注入数据源时的本地改名效果（沿用原语义）。
  void _saveNameLocally(String next) {
    final changed = next != state.deviceName;
    state = state.copyWith(
      deviceName: next,
      nameEditorVisible: false,
      nameError: null,
    );
    ref
        .read(deviceListStateProvider.notifier)
        .renameDevice(args.device?.deviceId ?? '', next);
    final messages = ref.read(deviceMessagesProvider);
    _notify(
      changed
          ? messages.deviceNameUpdatedNotice
          : messages.deviceNameUnchangedNotice,
    );
  }

  void openUnbind() {
    state = state.copyWith(unbindVisible: true);
  }

  void closeUnbind() {
    state = state.copyWith(unbindVisible: false);
  }

  /// 打开「选择宠物」弹层。分享成员（非所有者）不能改绑定关系。
  void openPetBinding() {
    if (state.petBindingVisible) return;
    final messages = ref.read(deviceMessagesProvider);
    if (!(args.device?.isOwner ?? true)) {
      _notify(
        messages.linkedPetBindFailureMessage(
          const DeviceFailure(kind: DeviceFailureKind.permissionDenied),
        ),
      );
      return;
    }
    state = state.copyWith(petBindingVisible: true);
  }

  /// 关闭「选择宠物」弹层；绑定在途时不允许关闭，避免用户以为没生效。
  void closePetBinding() {
    if (state.bindingPetId != null) return;
    state = state.copyWith(petBindingVisible: false);
  }

  /// 把当前项圈绑定到 [rawPetId]（也在换绑时复用同一接口）。
  ///
  /// 成功后立刻回写本地状态与共享设备清单，让「绑定宠物」行、设备卡片头像和
  /// 项圈功能层（语音 / 运动 / 定位）都用新宠物，再异步刷新一次设备列表对齐服务端。
  Future<void> bindPet(String rawPetId) async {
    final petId = rawPetId.trim();
    if (petId.isEmpty || state.bindingPetId != null) return;
    if (petId == state.boundPetId) {
      state = state.copyWith(petBindingVisible: false);
      return;
    }
    final messages = ref.read(deviceMessagesProvider);
    final device = args.device;
    if (!(device?.isOwner ?? true)) {
      _notify(
        messages.linkedPetBindFailureMessage(
          const DeviceFailure(kind: DeviceFailureKind.permissionDenied),
        ),
      );
      return;
    }
    final deviceId = device?.deviceId.trim() ?? '';
    final repository = ref.read(deviceRepositoryProvider);
    if (repository == null || deviceId.isEmpty) {
      // 预览 / 未注入数据源：保持与原「本地成功」一致的语义，不发请求。
      _applyBoundPet(petId);
      _notify(messages.linkedPetBoundNotice(_petNameFor(petId)));
      return;
    }
    state = state.copyWith(bindingPetId: petId);
    final result = await repository.rebindCollarPet(
      deviceId: deviceId,
      petId: petId,
    );
    if (!ref.mounted) return;
    switch (result) {
      case DeviceSucceeded<CollarPetRebindResult>():
        _applyBoundPet(petId);
        _notify(messages.linkedPetBoundNotice(_petNameFor(petId)));
      case DeviceFailed<CollarPetRebindResult>(failure: final failure):
        state = state.copyWith(bindingPetId: null);
        if (failure.kind == DeviceFailureKind.cancelled) return;
        _notify(messages.linkedPetBindFailureMessage(failure));
    }
  }

  /// 绑定成功后统一收尾：关弹层、回写行内状态，再把缓存 / 设备清单 / 首页快照
  /// 交给共享的 `CollarPetBindingService`（与地图入口同一份）。
  void _applyBoundPet(String petId) {
    state = state.copyWith(
      boundPetId: petId,
      bindingPetId: null,
      petBindingVisible: false,
    );
    ref
        .read(collarPetBindingServiceProvider)
        .applyBound(deviceId: args.device?.deviceId ?? '', petId: petId);
  }

  /// 按 petId 取宠物名（提示语用）；列表里没有时返回空串。
  String _petNameFor(String petId) {
    for (final pet in ref.read(homePetsProvider)) {
      if (pet.petId == petId) return pet.name;
    }
    return '';
  }

  void _notify(String message) {
    state = state.copyWith(
      noticeSequence: state.noticeSequence + 1,
      notice: message,
    );
  }
}

final collarSettingsStateProvider = NotifierProvider.autoDispose
    .family<
      CollarSettingsControllerNotifier,
      CollarSettingsState,
      (Object, CollarSettingsArgs)
    >((key) => CollarSettingsControllerNotifier(key.$2));
