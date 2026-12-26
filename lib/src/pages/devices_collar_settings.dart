// ignore_for_file: unused_element, unused_field, unused_element_parameter, prefer_final_fields

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../device/device_list_controller_notifier.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../first_use/first_use_models.dart';
import '../home/home_controller_notifier.dart';
import '../home/home_models.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/pet_app_background.dart';
import 'devices_settings_widgets.dart';
import 'devices_firmware_page.dart';
import 'devices_collar_avatar.dart';
import 'devices_collar_pet_binding_flow.dart';
import 'devices_collar_pet_binding_sheet.dart';
import 'devices_collar_settings_controller_notifier.dart';
import 'devices_common_constants.dart';
import 'new_user_pet_creation_flow.dart';
import 'dart:async';

class CollarSettingsPage extends ConsumerStatefulWidget {
  const CollarSettingsPage({
    super.key,
    required this.safeBottom,
    required this.onBack,
    required this.onNotice,
    required this.onUnbound,
    this.initialDeviceName,
    this.device,
  });

  final double safeBottom;
  final VoidCallback onBack;
  final ValueChanged<String> onNotice;
  final Future<bool> Function() onUnbound;
  final String? initialDeviceName;
  final DeviceSummary? device;

  @override
  ConsumerState<CollarSettingsPage> createState() => CollarSettingsPageState();
}

class CollarSettingsPageState extends ConsumerState<CollarSettingsPage> {
  late final TextEditingController _nameController;
  late final Object _scopeKey;
  int _handledNoticeSequence = 0;
  bool _listening = false;
  bool _firmwareVisible = false;
  String? _firmwareVersionOverride;

  CollarSettingsArgs get _args =>
      (initialDeviceName: widget.initialDeviceName, device: widget.device);

  (Object, CollarSettingsArgs) get _providerKey => (_scopeKey, _args);

  @override
  void initState() {
    super.initState();
    _scopeKey = Object();
    _nameController = TextEditingController(
      text: widget.device?.name ?? widget.initialDeviceName ?? '毛球项圈',
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listening) return;
    _listening = true;
    ref.listenManual<CollarSettingsState>(
      collarSettingsStateProvider(_providerKey),
      _handleStateChanged,
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _handleStateChanged(
    CollarSettingsState? previous,
    CollarSettingsState next,
  ) {
    if (!mounted) return;
    final notice = next.notice;
    if (next.noticeSequence > _handledNoticeSequence && notice != null) {
      _handledNoticeSequence = next.noticeSequence;
      widget.onNotice(notice);
    }
  }

  void _openNameEditor() {
    final state = ref.read(collarSettingsStateProvider(_providerKey));
    _nameController.text = state.deviceName;
    ref
        .read(collarSettingsStateProvider(_providerKey).notifier)
        .openNameEditor();
  }

  void _saveName() {
    unawaited(
      ref
          .read(collarSettingsStateProvider(_providerKey).notifier)
          .saveName(_nameController.text),
    );
  }

  // 概览卡「分享设备」入口已下线：项圈不做设备分享
  // （用户口径：除摄像头外所有设备都去掉分享功能）。
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(collarSettingsStateProvider(_providerKey));
    final messages = ref.watch(deviceMessagesProvider);
    // 只列「自己管理」的宠物：分享来的宠物不能绑到自己的项圈（服务端同样会 403）。
    final ownedPets = ref
        .watch(homePetsProvider)
        .where((pet) => pet.relationship == HomePetRelationship.owner)
        .toList(growable: false);
    if (_firmwareVisible) {
      return _buildFirmwarePage();
    }
    return Stack(
      key: const ValueKey('collar-settings-page'),
      children: [
        const Positioned.fill(
          child: RepaintBoundary(child: PetAppBackground()),
        ),
        // 顶部统一使用标准 AppBar 作为标题栏：由 AppBar 自动预留状态栏安全区，
        // 内容滚动区位于标题栏之下，内容不穿过标题。
        Positioned.fill(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DeviceSettingsAppBar(
                key: const ValueKey('collar-settings-header'),
                title: messages.settingsTitle,
                onBack: widget.onBack,
              ),
              Expanded(
                child: ListView(
                  key: const ValueKey('collar-settings-scroll'),
                  padding: EdgeInsets.fromLTRB(
                    18,
                    8,
                    18,
                    36 + widget.safeBottom,
                  ),
                  children: [
                    DeviceSettingsOverviewCard(
                      imageAsset: PetAssets.deviceCollar,
                      deviceName: state.deviceName,
                      onlineStatus:
                          widget.device?.onlineStatus ??
                          DeviceOnlineStatus.unknown,
                      onEditName: _openNameEditor,
                      onCopy: _copyInfo,
                      keyPrefix: 'collar',
                      messages: messages,
                      infoRows: [
                        DeviceSettingsOverviewInfo(
                          label: messages.deviceIdLabel,
                          value: _infoLicense(),
                          // 2026-11-19 用户口径（逐字）：「所有的横线分割线去掉」——
                          // 设备编号这行下方不再画发丝线，产品型号那行本来就没有。
                          showDivider: false,
                        ),
                        DeviceSettingsOverviewInfo(
                          label: messages.deviceModelLabel,
                          value: _infoModel('MQ-Collar C1'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // 2026-11-19 用户口径（逐字）：「绑定宠物和固件版本也是，一张卡片，
                    // 没有分隔线」——两行合并进同一张卡：绑定宠物 → 固件版本，
                    // 两行都 `last: true`，卡内不画行底分割线。
                    DeviceSettingsPanel(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          DeviceSettingsActionRow(
                            title: messages.linkedPetTitle,
                            last: true,
                            onRowTap: _canBindPet ? _openPetBinding : null,
                            rowSemanticLabel: messages.linkedPetRowSemantics(
                              _petNameFor(state.boundPetId),
                              bound: state.boundPetId.isNotEmpty,
                            ),
                            trailing: state.boundPetId.isEmpty
                                ? ExcludeSemantics(
                                    child: _CollarLinkedPetStatus(
                                      messages: messages,
                                      actionable: _canBindPet,
                                    ),
                                  )
                                : ExcludeSemantics(
                                    child: CollarAssociatedPetAvatar(
                                      petId: state.boundPetId,
                                      deviceId: widget.device?.deviceId ?? '',
                                    ),
                                  ),
                          ),
                          DeviceSettingsInfoRow(
                            label: messages.firmwareVersionLabel,
                            value: _infoFirmware(),
                            messages: messages,
                            last: true,
                            onTap: () =>
                                setState(() => _firmwareVisible = true),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    DeviceSettingsBottomActions(
                      messages: messages,
                      onUnbind: ref
                          .read(
                            collarSettingsStateProvider(_providerKey).notifier,
                          )
                          .openUnbind,
                      leave: widget.device?.isOwner == false,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (state.nameEditorVisible)
          Positioned.fill(
            child: DeviceNameEditor(
              controller: _nameController,
              error: state.nameError,
              saving: state.savingName,
              messages: messages,
              onCancel: ref
                  .read(collarSettingsStateProvider(_providerKey).notifier)
                  .closeNameEditor,
              onSave: _saveName,
            ),
          ),
        if (state.unbindVisible)
          Positioned.fill(
            child: DeviceUnbindDialog(
              deviceName: state.deviceName,
              safeBottom: widget.safeBottom,
              leave: widget.device?.isOwner == false,
              messages: messages,
              onCancel: ref
                  .read(collarSettingsStateProvider(_providerKey).notifier)
                  .closeUnbind,
              onConfirm: () async {
                final ok = await widget.onUnbound();
                if (!mounted) return false;
                if (ok) {
                  // 解绑 / 退出共享成功直接回设备层：设备从列表消失即确认。
                  // 不在设置页弹「已解绑」，否则 toast 会跟着页面退场盖到设备页
                  // （2026-12-03 用户口径：解绑成功可以不弹）。
                  ref
                      .read(collarSettingsStateProvider(_providerKey).notifier)
                      .closeUnbind();
                  widget.onBack();
                }
                return ok;
              },
            ),
          ),
        if (state.petBindingVisible)
          Positioned.fill(
            child: CollarPetBindingSheet(
              pets: ownedPets,
              boundPetId: state.boundPetId,
              bindingPetId: state.bindingPetId,
              messages: messages,
              safeBottom: widget.safeBottom,
              onClose: ref
                  .read(collarSettingsStateProvider(_providerKey).notifier)
                  .closePetBinding,
              onSelectPet: _handleSelectPet,
              onAddPet: _openPetCreation,
              canAddPet: ref.read(firstUseRepositoryProvider) != null,
            ),
          ),
      ],
    );
  }

  /// 只有设备所有者能改绑定关系：分享成员在服务端会被拒（409/403）。
  bool get _canBindPet => widget.device?.isOwner ?? true;

  /// 按 petId 取宠物名（提示语 / 读屏 / 换绑确认用）；列表里没有时返回空串。
  String _petNameFor(String petId) {
    if (petId.isEmpty) return '';
    for (final pet in ref.read(homePetsProvider)) {
      if (pet.petId == petId) return pet.name;
    }
    return '';
  }

  void _openPetBinding() {
    ref
        .read(collarSettingsStateProvider(_providerKey).notifier)
        .openPetBinding();
  }

  /// 选中一只宠物：先弹二次确认（首次绑定 / 换绑同一口径），取消则留在选择弹层；
  /// 点的就是当前已绑定的宠物时没有绑定动作，直接走原逻辑收口。
  ///
  /// 用户口径 2026-12-03（逐字）：「选择某只宠物时要增加二次确认是否绑定到 xx 上，
  /// 然后让用户点击确认或者取消，不要直接绑定防止误触」——此前只有换绑才确认，
  /// 首次绑定点了就发请求。
  Future<void> _handleSelectPet(String petId) async {
    final target = petId.trim();
    final state = ref.read(collarSettingsStateProvider(_providerKey));
    if (target.isEmpty || state.bindingPetId != null) return;
    final notifier = ref.read(
      collarSettingsStateProvider(_providerKey).notifier,
    );
    if (state.boundPetId == target) {
      await notifier.bindPet(target);
      return;
    }
    final confirmed = await confirmCollarPetBinding(
      context: context,
      messages: ref.read(deviceMessagesProvider),
      rebinding: state.boundPetId.isNotEmpty,
      currentBoundPetName: _petNameFor(state.boundPetId),
      targetPetName: _petNameFor(target),
    );
    if (!mounted || !confirmed) return;
    await notifier.bindPet(target);
  }

  /// 弹层空态里的「去添加宠物」：走「我的」页同一套建档流程，建完直接绑到这台项圈。
  Future<void> _openPetCreation() async {
    final repository = ref.read(firstUseRepositoryProvider);
    if (repository == null) return;
    final pet = await Navigator.of(context).push<FirstUsePet>(
      petSlideRoute<FirstUsePet>(
        pageBuilder: (_) => PetCreationFlowPage(
          repository: repository,
          messages: ref.read(firstUseMessagesProvider),
        ),
      ),
    );
    if (!mounted || pet == null) return;
    // 新宠物要先进共享宠物列表，绑定成功后设置页的弹层才会把它显示成「已选中」。
    await ref.read(homePageStateProvider.notifier).refresh();
    if (!mounted) return;
    await ref
        .read(collarSettingsStateProvider(_providerKey).notifier)
        .bindPet(pet.petId);
  }

  Widget _buildFirmwarePage() {
    return FirmwareUpgradePage(
      currentVersion: _infoFirmware(),
      license: widget.device?.license ?? '',
      onUpgradeSucceeded: _onFirmwareUpgraded,
      onBack: () => setState(() => _firmwareVisible = false),
    );
  }

  String _infoModel(String fallback) =>
      widget.device?.productModelOr(fallback) ?? fallback;

  String _infoFirmware() {
    final firmwareVersion =
        _firmwareVersionOverride ?? widget.device?.firmwareVersion;
    return (firmwareVersion == null || firmwareVersion.isEmpty)
        ? ref.read(deviceMessagesProvider).firmwareFallbackVersion
        : firmwareVersion;
  }

  void _onFirmwareUpgraded(String version) {
    setState(() => _firmwareVersionOverride = version);
    ref
        .read(deviceListStateProvider.notifier)
        .updateFirmwareVersion(widget.device?.deviceId ?? '', version);
  }

  String _infoLicense() {
    final license = widget.device?.license;
    return (license == null || license.isEmpty) ? 'MQ-2026-0718' : license;
  }

  Future<void> _copyInfo(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      widget.onNotice(ref.read(deviceMessagesProvider).infoCopiedNotice);
    }
  }
}

/// 未绑定宠物时「绑定宠物」行右侧的动作文案：只有珊瑚色「去绑定」。
///
/// 2026-12-02 用户口径（逐字）：「应该只有一个去绑定就可以了，不需要一个未绑定的额外
/// 文案提示了」——不再并排「未绑定」。2026-10-14 已明确去掉这一行最右边的「›」箭头，
/// 因此可点状态只用文字表达。
class _CollarLinkedPetStatus extends StatelessWidget {
  const _CollarLinkedPetStatus({
    required this.messages,
    required this.actionable,
  });

  final DeviceMessageCatalog messages;

  /// 非所有者（分享成员）没有绑定权限：右侧留空，与服务端权限口径一致。
  final bool actionable;

  @override
  Widget build(BuildContext context) {
    if (!actionable) return const SizedBox.shrink();
    return Text(
      messages.linkedPetBindAction,
      textScaler: deviceTextScaler,
      style: const TextStyle(
        color: PetColors.coralDeep,
        fontSize: PetTextSize.label,
        fontWeight: PetTextWeight.heavy,
      ),
    );
  }
}
