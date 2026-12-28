import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_models.dart';
import '../device/device_product_names.dart';
import 'new_user_device_setup_controller_notifier.dart';
import 'new_user_device_setup_flow.dart';
import 'new_user_device_setup_types.dart';

class NewUserHomeDeviceSetupOverlay extends ConsumerStatefulWidget {
  const NewUserHomeDeviceSetupOverlay({
    required this.scopeKey,
    required this.args,
    required this.safeTop,
    required this.safeBottom,
    required this.preview,
    required this.wifiName,
    required this.wifiPassword,
    required this.onBack,
    required this.onCancelExit,
    required this.onConfirmExit,
    required this.onCompleted,
    required this.onShowToast,
    super.key,
  });

  final Object scopeKey;
  final DeviceSetupFlowArgs args;
  final double safeTop;
  final double safeBottom;
  final bool preview;
  final TextEditingController wifiName;
  final TextEditingController wifiPassword;
  final VoidCallback onBack;
  final VoidCallback onCancelExit;
  final VoidCallback onConfirmExit;

  /// 设备绑定流程收尾回调。
  final VoidCallback onCompleted;
  final ValueChanged<String> onShowToast;

  @override
  ConsumerState<NewUserHomeDeviceSetupOverlay> createState() =>
      _NewUserHomeDeviceSetupOverlayState();
}

class _NewUserHomeDeviceSetupOverlayState
    extends ConsumerState<NewUserHomeDeviceSetupOverlay> {
  int _handledNoticeSequence = 0;
  int _handledPopSequence = 0;
  bool _listening = false;

  DeviceSetupFlowControllerNotifier get _notifier => ref.read(
    deviceSetupFlowStateProvider((widget.scopeKey, widget.args)).notifier,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listening) return;
    _listening = true;
    ref.listenManual<DeviceSetupFlowState>(
      deviceSetupFlowStateProvider((widget.scopeKey, widget.args)),
      _handleStateChanged,
      fireImmediately: true,
    );
  }

  void _handleStateChanged(
    DeviceSetupFlowState? previous,
    DeviceSetupFlowState next,
  ) {
    if (!mounted) return;
    final notice = next.notice;
    if (next.noticeSequence > _handledNoticeSequence && notice != null) {
      _handledNoticeSequence = next.noticeSequence;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onShowToast(notice.message);
      });
    }
    if (next.popSequence > _handledPopSequence) {
      _handledPopSequence = next.popSequence;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onCompleted();
      });
    }
  }

  void _generateWifiQr() {
    FocusScope.of(context).unfocus();
    if (widget.wifiName.text.trim().isEmpty ||
        widget.wifiPassword.text.trim().isEmpty) {
      widget.onShowToast(ref.read(firstUseMessagesProvider).fillWifiInfo);
      return;
    }
    // Wi-Fi 参数要随二维码一起交给设备（协议见 `protocol/wifi_provision_qr.dart`）。
    _notifier.generateWifiQr(
      ssid: widget.wifiName.text,
      password: widget.wifiPassword.text,
    );
  }

  void _finish() {
    FocusScope.of(context).unfocus();
    final messages = ref.read(firstUseMessagesProvider);
    final state = ref.read(
      deviceSetupFlowStateProvider((widget.scopeKey, widget.args)),
    );
    final license = state.license;
    if (license == null) {
      widget.onShowToast(messages.scanLicenseFirst);
      return;
    }
    if (state.namingSubmit == DeviceNamingSubmitState.loading) return;
    // 不再自定义设备名：绑定接口提交紧凑官方名占位。
    unawaited(
      _notifier.submitBinding(
        license: license,
        name: deviceBindName(DeviceType.unknown),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 订阅口径见 [deviceSetupFlowShellOf]：不含每秒写入的倒计时字段
    //（倒计时由二维码卡内的局部 Consumer 单独 select）。
    final state = ref.watch(
      deviceSetupFlowStateProvider((
        widget.scopeKey,
        widget.args,
      )).select(deviceSetupFlowShellOf),
    );
    return NewUserDeviceSetupPage(
      safeTop: widget.safeTop,
      safeBottom: widget.safeBottom,
      flow: state.flow,
      wifiName: widget.wifiName,
      wifiPassword: widget.wifiPassword,
      boundPet: state.boundPet,
      primaryPet: widget.args.primaryPet,
      petPickerOpen: state.petPickerOpen,
      wifiPickerOpen: state.wifiPickerOpen,
      exitConfirmationOpen: state.exitConfirmationOpen,
      onBack: widget.onBack,
      onBluetooth: _notifier.beginBluetoothSearch,
      onRetryBluetooth: _notifier.beginBluetoothSearch,
      onPhoneQr: _notifier.openConnectionType,
      onSelectWifi: () => _notifier.selectNetwork(true),
      onSelect4g: () => _notifier.selectNetwork(false),
      onGenerateWifiQr: _generateWifiQr,
      onOpenWifiPicker: _notifier.openWifiPicker,
      onCloseWifiPicker: _notifier.closeWifiPicker,
      onSelectWifiNetwork: (value) {
        widget.wifiName.text = value;
        _notifier.selectWifiNetwork();
        // `value` 是 **SSID 值**（不译），只把「已选择 $value」这句提示按语言取。
        widget.onShowToast(
          ref.read(firstUseMessagesProvider).selectedNetworkToast(value),
        );
      },
      onConnectBluetooth: _notifier.connectBluetooth,
      onConfirmScan: () => unawaited(_notifier.continueFromLicense()),
      onLicenseDetected: _notifier.handleLicenseDetected,
      onConfirmPhoneQr: () => unawaited(_notifier.confirmDeviceScanned()),
      bindCode: state.bindCode,
      phoneQrPayload: state.phoneQrPayload,
      phoneQrRegionPending: state.phoneQrRegionPending,
      countdownScope: (widget.scopeKey, widget.args),
      bleCandidate: state.bleCandidate,
      bleFailure: state.bleFailure,
      bindCodeLoading: state.bindCodeLoading,
      bindCodeExpired: state.bindCodeExpired,
      onRefreshBindCode: () => unawaited(_notifier.allocateBindCode()),
      onOpenPetPicker: _notifier.openPetPicker,
      onClosePetPicker: _notifier.closePetPicker,
      onSelectPet: _notifier.selectPet,
      onFinish: _finish,
      onCancelExit: widget.onCancelExit,
      onConfirmExit: widget.onConfirmExit,
      preview: widget.preview,
      namingSubmit: state.namingSubmit,
    );
  }
}
