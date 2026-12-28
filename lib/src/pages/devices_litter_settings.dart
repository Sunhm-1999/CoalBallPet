// 猫砂盆设置、改名与解绑流程。

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_list_controller_notifier.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_app_background.dart';
import 'devices_firmware_page.dart';
import 'devices_settings_widgets.dart';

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
  bool _unbindVisible = false;
  bool _firmwareVisible = false;
  String? _firmwareVersionOverride;

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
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
                      productName: messages.productNameFor(
                        DeviceType.litterBox,
                      ),
                      onlineStatus:
                          widget.device?.onlineStatus ??
                          DeviceOnlineStatus.unknown,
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
        if (_unbindVisible)
          Positioned.fill(
            child: _LitterDeviceUnbindDialog(
              deviceName: messages.productNameFor(DeviceType.litterBox),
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
