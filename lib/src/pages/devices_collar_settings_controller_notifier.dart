import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import 'devices_collar_pet_binding_flow.dart';

typedef CollarSettingsArgs = ({DeviceSummary? device});

final class CollarSettingsState {
  const CollarSettingsState({
    this.boundPetId = '',
    this.refreshRate = '30 秒',
    this.noticeEnabled = true,
    this.wearDetection = true,
    this.unbindVisible = false,
    this.petBindingVisible = false,
    this.bindingPetId,
    this.noticeSequence = 0,
    this.notice,
  });

  /// 当前绑定的宠物 ID（来自 `DeviceSummary.petId`；绑定成功后立即回写）。
  /// 空串表示这台项圈还没有绑定宠物。
  final String boundPetId;

  final String refreshRate;
  final bool noticeEnabled;
  final bool wearDetection;
  final bool unbindVisible;

  /// 「选择宠物」弹层是否展开。
  final bool petBindingVisible;

  /// 正在绑定（换绑）的宠物 ID；null 表示没有在途请求。
  final String? bindingPetId;

  final int noticeSequence;
  final String? notice;

  CollarSettingsState copyWith({
    String? boundPetId,
    String? refreshRate,
    bool? noticeEnabled,
    bool? wearDetection,
    bool? unbindVisible,
    bool? petBindingVisible,
    Object? bindingPetId = _unset,
    int? noticeSequence,
    String? notice,
  }) {
    return CollarSettingsState(
      boundPetId: boundPetId ?? this.boundPetId,
      refreshRate: refreshRate ?? this.refreshRate,
      noticeEnabled: noticeEnabled ?? this.noticeEnabled,
      wearDetection: wearDetection ?? this.wearDetection,
      unbindVisible: unbindVisible ?? this.unbindVisible,
      petBindingVisible: petBindingVisible ?? this.petBindingVisible,
      bindingPetId: identical(bindingPetId, _unset)
          ? this.bindingPetId
          : bindingPetId as String?,
      noticeSequence: noticeSequence ?? this.noticeSequence,
      notice: notice ?? this.notice,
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
    return CollarSettingsState(boundPetId: device?.petId?.trim() ?? '');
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
