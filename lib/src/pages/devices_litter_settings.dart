// 猫砂盆设置、改名与解绑流程。

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../data/content_safety.dart';
import '../device/device_list_controller_notifier.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/prototype_dialog_close_button.dart';
import 'devices_common.dart';
import 'devices_firmware_page.dart';
import 'devices_feeder_litter_providers.dart';
import 'devices_settings_widgets.dart';

import '../theme/pet_typography.dart';

class LitterSettingsPage extends ConsumerStatefulWidget {
  const LitterSettingsPage({
    super.key,
    required this.safeBottom,
    required this.onBack,
    required this.onNotice,
    required this.onUnbound,
    this.device,
  });

  final double safeBottom;
  final VoidCallback onBack;
  final ValueChanged<String> onNotice;
  final Future<bool> Function() onUnbound;
  final DeviceSummary? device;

  @override
  ConsumerState<LitterSettingsPage> createState() => LitterSettingsPageState();
}

class LitterSettingsPageState extends ConsumerState<LitterSettingsPage> {
  late final TextEditingController _nameController;
  bool _nameEditorVisible = false;
  bool _unbindVisible = false;
  bool _firmwareVisible = false;
  String? _firmwareVersionOverride;
  bool _savingName = false;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.device?.name ?? ref.read(litterUiStateProvider).deviceName,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _openNameEditor() {
    _nameController.text =
        widget.device?.name ?? ref.read(litterUiStateProvider).deviceName;
    setState(() {
      _nameEditorVisible = true;
      _nameError = null;
    });
  }

  Future<void> _saveName() async {
    final messages = ref.read(deviceMessagesProvider);
    final next = _nameController.text.trim();
    if (next.isEmpty) {
      setState(() => _nameError = messages.deviceNameRequiredNotice);
      return;
    }
    // 设备名称是公开展示的 UGC：命中内容安全词库就地提示并留在编辑态，**不发请求**。
    // 词库与宠物昵称 / 专属形象名字同一份（`data/content_safety.dart`）；服务端
    // `device_rpc` 会用同一套词表独立判定。
    if (shortNameContainsSensitive(next)) {
      setState(() => _nameError = messages.deviceNameSensitive);
      return;
    }
    final repository = ref.read(deviceRepositoryProvider);
    if (repository == null) {
      _saveNameLocally(next);
      return;
    }
    final device = widget.device;
    final license = device?.license ?? '';
    if (license.isEmpty || !(device?.isOwner ?? true)) {
      widget.onNotice(
        ref
            .read(deviceMessagesProvider)
            .deviceRenameFailureMessage(
              const DeviceFailure(kind: DeviceFailureKind.permissionDenied),
            ),
      );
      return;
    }
    if (_savingName) return;
    setState(() => _savingName = true);
    final result = await repository.updateDeviceName(
      license: license,
      name: next,
    );
    if (!mounted) return;
    setState(() => _savingName = false);
    switch (result) {
      case DeviceSucceeded<DeviceRenameResult>(:final value):
        final previous = ref.read(litterUiStateProvider).deviceName;
        ref.read(litterUiStateProvider.notifier).saveDeviceName(value.name);
        setState(() {
          _nameEditorVisible = false;
          _nameError = null;
        });
        widget.onNotice(
          value.name == previous
              ? messages.deviceNameUnchangedNotice
              : messages.deviceNameUpdatedNotice,
        );
        unawaited(ref.read(deviceListStateProvider.notifier).refresh());
      case DeviceFailed<DeviceRenameResult>(:final failure):
        if (failure.kind == DeviceFailureKind.cancelled) return;
        widget.onNotice(
          ref.read(deviceMessagesProvider).deviceRenameFailureMessage(failure),
        );
    }
  }

  /// 预览/未注入数据源时的本地改名效果（沿用原语义）。
  void _saveNameLocally(String next) {
    final clipped = next.characters.take(10).toString();
    final changed = clipped != ref.read(litterUiStateProvider).deviceName;
    ref.read(litterUiStateProvider.notifier).saveDeviceName(clipped);
    ref
        .read(deviceListStateProvider.notifier)
        .renameDevice(widget.device?.deviceId ?? '', clipped);
    setState(() {
      _nameEditorVisible = false;
      _nameError = null;
    });
    final messages = ref.read(deviceMessagesProvider);
    widget.onNotice(
      changed
          ? messages.deviceNameUpdatedNotice
          : messages.deviceNameUnchangedNotice,
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    final state = ref.watch(litterUiStateProvider);
    if (_firmwareVisible) return _buildFirmwarePage();
    return Stack(
      key: const ValueKey('litter-settings-page'),
      children: [
        const Positioned.fill(child: PetAppBackground()),
        // 顶部统一使用标准 AppBar 作为标题栏：由 AppBar 自动预留状态栏安全区，
        // 内容滚动区位于标题栏之下，内容不穿过标题。
        Positioned.fill(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DeviceSettingsAppBar(
                key: const ValueKey('litter-settings-header'),
                title: messages.settingsTitle,
                onBack: widget.onBack,
              ),
              Expanded(
                child: ListView(
                  key: const ValueKey('litter-settings-scroll'),
                  primary: false,
                  padding: EdgeInsets.fromLTRB(
                    18,
                    8,
                    18,
                    36 + widget.safeBottom,
                  ),
                  children: [
                    DeviceSettingsOverviewCard(
                      imageAsset: PetAssets.deviceLitter,
                      deviceName: widget.device?.name ?? state.deviceName,
                      onlineStatus:
                          widget.device?.onlineStatus ??
                          DeviceOnlineStatus.unknown,
                      onEditName: _openNameEditor,
                      onCopy: _copyInfo,
                      keyPrefix: 'litter',
                      messages: messages,
                      infoRows: [
                        DeviceSettingsOverviewInfo(
                          label: messages.deviceIdLabel,
                          value: _infoLicense(),
                        ),
                        DeviceSettingsOverviewInfo(
                          label: messages.deviceModelLabel,
                          value: _infoModel('MQ-Litter L1'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DeviceSettingsPanel(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          DeviceSettingsInfoRow(
                            label: messages.firmwareVersionLabel,
                            value: _infoFirmware(),
                            messages: messages,
                            onTap: () =>
                                setState(() => _firmwareVisible = true),
                            last: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    DeviceSettingsBottomActions(
                      messages: messages,
                      onUnbind: () => setState(() => _unbindVisible = true),
                      leave: widget.device?.isOwner == false,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_nameEditorVisible)
          Positioned.fill(
            child: _LitterDeviceNameEditor(
              controller: _nameController,
              error: _nameError,
              saving: _savingName,
              messages: messages,
              onCancel: () => setState(() => _nameEditorVisible = false),
              onSave: _saveName,
            ),
          ),
        if (_unbindVisible)
          Positioned.fill(
            child: _LitterDeviceUnbindDialog(
              deviceName: state.deviceName,
              safeBottom: widget.safeBottom,
              leave: widget.device?.isOwner == false,
              messages: messages,
              onCancel: () => setState(() => _unbindVisible = false),
              onConfirm: widget.onUnbound,
            ),
          ),
      ],
    );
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

class _LitterDeviceNameEditor extends StatefulWidget {
  const _LitterDeviceNameEditor({
    required this.controller,
    required this.error,
    required this.onCancel,
    required this.onSave,
    required this.messages,
    this.saving = false,
  });

  final TextEditingController controller;
  final String? error;
  final VoidCallback onCancel;
  final VoidCallback onSave;
  final DeviceMessageCatalog messages;
  final bool saving;

  @override
  State<_LitterDeviceNameEditor> createState() =>
      _LitterDeviceNameEditorState();
}

class _LitterDeviceNameEditorState extends State<_LitterDeviceNameEditor> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: const ValueKey('litter-device-name-editor'),
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onCancel,
            child: const ColoredBox(color: Color(0x6B111827)),
          ),
        ),
        // 2026-10-26 用户口径「不应该跟着底部移动出来，应该是固定在上方的」：
        // 与 `DeviceNameEditor` 同口径——固定在顶部安全区下方，键盘弹出时不再跟随
        // `viewInsets` 上下移动。
        Positioned(
          top: MediaQuery.paddingOf(context).top + 76,
          left: 0,
          right: 0,
          bottom: 0,
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Container(
                key: const ValueKey('litter-device-name-dialog'),
                height: 200,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F8FC),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x290F172A),
                      offset: Offset(0, 18),
                      blurRadius: 46,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 44,
                      child: Row(
                        children: [
                          const SizedBox.square(dimension: 40),
                          Expanded(
                            child: Text(
                              widget.messages.renameDeviceTitle,
                              textAlign: TextAlign.center,
                              textScaler: deviceTextScaler,
                              style: const TextStyle(
                                color: PetColors.text,
                                fontSize: PetTextSize.pageTitle,
                                fontWeight: PetTextWeight.bold,
                              ),
                            ),
                          ),
                          PrototypeDialogCloseButton(
                            semanticLabel:
                                widget.messages.closeRenameDeviceSemantics,
                            onPressed: widget.onCancel,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    // 2026-11-12 用户口径（逐字）：「输入框的左上角还有设备名称的
                    // 标题，删除」。
                    // 2026-11-12 用户口径（逐字）：「修改设备名称，输入框应该在弹窗
                    // 上下居中」——输入框用 Expanded + Center 垂直居中。
                    Expanded(
                      child: Center(
                        child: Focus(
                          onFocusChange: (focused) =>
                              setState(() => _focused = focused),
                          child: Container(
                            height: 52,
                            padding: const EdgeInsets.only(left: 14),
                            decoration: BoxDecoration(
                              color: PetColors.surface,
                              border: Border.all(
                                color: _focused
                                    ? const Color(0xFFEA886C)
                                    : const Color(0xFFE5E7EB),
                              ),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: _focused
                                  ? const [
                                      BoxShadow(
                                        color: Color(0x21EA886C),
                                        spreadRadius: 3,
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: PetType.withFixedTextScaling(
                                    context: context,
                                    child: TextField(
                                      key: const ValueKey(
                                        'litter-device-name-input',
                                      ),
                                      controller: widget.controller,
                                      autofocus: true,
                                      maxLines: 1,
                                      inputFormatters: [
                                        LengthLimitingTextInputFormatter(10),
                                      ],
                                      onSubmitted: (_) => widget.onSave(),
                                      style: const TextStyle(
                                        color: PetColors.text,
                                        fontSize: PetTextSize.cardTitle,
                                        fontWeight: PetTextWeight.bold,
                                      ),
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        contentPadding: EdgeInsets.zero,
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // 字数与清空按钮只依赖输入框内容：用
                                // [ValueListenableBuilder] 局部重建（原先 controller
                                // 监听里 `setState(() {})` 会按每次按键重建整个弹窗）。
                                ValueListenableBuilder<TextEditingValue>(
                                  valueListenable: widget.controller,
                                  builder: (context, value, _) => Text(
                                    '${value.text.characters.length}/10',
                                    textScaler: deviceTextScaler,
                                    style: const TextStyle(
                                      color: Color(0xFF4B5563),
                                      fontSize: PetTextSize.micro,
                                      fontWeight: PetTextWeight.bold,
                                    ),
                                  ),
                                ),
                                // 2026-11-12 用户口径（逐字）：「输入框右边的一键清除
                                // 按钮删掉」。
                                const SizedBox(width: 12),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 20,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 7, left: 2),
                        child: Text(
                          widget.error ?? '',
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: Color(0xFF135DB3),
                            fontSize: PetTextSize.caption,
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        // 2026-11-12 用户口径（逐字）：「取消和保存按钮不一样大」。
                        Expanded(
                          child: DeviceSettingsDialogButton(
                            label: widget.messages.cancelLabel,
                            onTap: widget.onCancel,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: DeviceSettingsDialogButton(
                            label: widget.messages.saveLabel,
                            primary: true,
                            loading: widget.saving,
                            onTap: widget.saving ? null : widget.onSave,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LitterDeviceUnbindDialog extends StatefulWidget {
  const _LitterDeviceUnbindDialog({
    required this.deviceName,
    required this.safeBottom,
    required this.onCancel,
    required this.onConfirm,
    required this.messages,
    this.leave = false,
  });

  final String deviceName;
  final double safeBottom;
  final VoidCallback onCancel;
  final Future<bool> Function() onConfirm;
  final DeviceMessageCatalog messages;
  final bool leave;

  @override
  State<_LitterDeviceUnbindDialog> createState() =>
      _LitterDeviceUnbindDialogState();
}

class _LitterDeviceUnbindDialogState extends State<_LitterDeviceUnbindDialog> {
  bool _busy = false;

  Future<void> _confirm() async {
    if (_busy) return;
    setState(() => _busy = true);
    // 点击即关弹窗 + 页面中转圈，不再等 650ms 再发请求（用户口径 2026-11-25）。
    await runUnbindWithLoadingOverlay(
      context,
      closeDialog: widget.onCancel,
      action: widget.onConfirm,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: const ValueKey('litter-device-unbind-dialog'),
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _busy ? null : widget.onCancel,
            child: const ColoredBox(color: Color(0x6B111827)),
          ),
        ),
        DeviceUnbindBoardCard(
          deviceName: widget.deviceName,
          leave: widget.leave,
          messages: widget.messages,
          busy: _busy,
          onCancel: widget.onCancel,
          onConfirm: _confirm,
        ),
      ],
    );
  }
}
