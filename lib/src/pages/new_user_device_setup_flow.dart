import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/camera_providers.dart';
import '../camera/qr_scanner.dart';
import '../config/app_log.dart';
import '../data/content_safety.dart';
import '../device/ble_device_scanner.dart';
import '../device/device_models.dart';
import '../first_use/first_use_messages.dart';
import '../theme/pet_tokens.dart';
import '../tracker/tracker_models.dart';
import '../widgets/back_arrow.dart';
import '../widgets/device_button_spinner.dart';
import '../widgets/device_connection_mascot.dart';
import '../widgets/device_exit_board_dialog.dart';
import '../widgets/device_wifi_field.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_accent_capsule.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_sticker_icon.dart';
import '../widgets/prototype_dialog_close_button.dart';
import 'device_add_flow_bluetooth.dart';
import 'new_user_device_setup_controller_notifier.dart';
import 'new_user_device_setup_types.dart';
import 'new_user_picker_widgets.dart';

import '../theme/pet_typography.dart';

export 'new_user_device_setup_types.dart'
    show DeviceNamingSubmitState, DeviceSetupFlowStage;

class DeviceSetupFlowPage extends ConsumerStatefulWidget {
  const DeviceSetupFlowPage({
    this.primaryPet,
    this.initialDeviceName,
    super.key,
  });

  /// 绑定设备时默认选中的宠物名；为空时用目录里的默认昵称
  /// （`毛球` / `Furball`，见 `FirstUseMessageCatalog.defaultPetName`）。
  final String? primaryPet;

  /// 设备命名页输入框的预填值；为空时用目录里的默认设备名。
  final String? initialDeviceName;

  @override
  ConsumerState<DeviceSetupFlowPage> createState() =>
      _DeviceSetupFlowPageState();
}

const _deviceSetupTextScaler = TextScaler.noScaling;

class _DeviceSetupFlowPageState extends ConsumerState<DeviceSetupFlowPage> {
  // Wi-Fi 名称 / 密码是 **SSID 与口令值**（设备配网入参），任何语言下都保持原样；
  // 与 `_WifiNetworkPickerOverlay._networks` 里那份同样不译的网络名一致。
  final _wifiName = TextEditingController(text: '毛球的家');
  final _wifiPassword = TextEditingController(text: 'maoqiu2026');
  late final String _primaryPet;
  late final TextEditingController _deviceName;
  late final Object _scopeKey = Object();
  int _handledNoticeSequence = 0;
  int _handledPopSequence = 0;
  bool _listening = false;

  DeviceSetupFlowArgs get _args => (primaryPet: _primaryPet);

  (Object, DeviceSetupFlowArgs) get _scope => (_scopeKey, _args);

  @override
  void initState() {
    super.initState();
    // 默认宠物名 / 设备名是**文案**（用户可改），按当前语言取一次；语言变化不改写
    // 用户已经看到 / 改过的输入框内容。
    final messages = ref.read(firstUseMessagesProvider);
    _primaryPet = widget.primaryPet ?? messages.defaultPetName;
    _deviceName = TextEditingController(
      text: widget.initialDeviceName ?? messages.defaultDeviceName,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listening) return;
    _listening = true;
    ref.listenManual<DeviceSetupFlowState>(
      deviceSetupFlowStateProvider(_scope),
      _handleStateChanged,
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _wifiName.dispose();
    _wifiPassword.dispose();
    _deviceName.dispose();
    super.dispose();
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
        if (mounted) _toast(notice.message);
      });
    }
    if (next.popSequence > _handledPopSequence) {
      _handledPopSequence = next.popSequence;
      Navigator.of(context).pop(true);
    }
  }

  DeviceSetupFlowControllerNotifier get _notifier =>
      ref.read(deviceSetupFlowStateProvider(_scope).notifier);

  DeviceSetupFlowState get _state =>
      ref.read(deviceSetupFlowStateProvider(_scope));

  void _close() {
    _notifier.close();
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(false);
  }

  void _handleBack() {
    if (_state.exitConfirmationOpen) {
      _notifier.dismissExitConfirmation();
      return;
    }
    if (_state.wifiPickerOpen) {
      _notifier.closeWifiPicker();
      return;
    }
    if (_state.petPickerOpen) {
      _notifier.closePetPicker();
      return;
    }
    FocusScope.of(context).unfocus();
    switch (_state.flow) {
      case DeviceSetupFlowStage.scanHome:
        _close();
        return;
      case DeviceSetupFlowStage.wifiConfig:
      case DeviceSetupFlowStage.phoneQr:
      case DeviceSetupFlowStage.naming:
      case DeviceSetupFlowStage.connecting:
        _notifier.openExitConfirmation();
        return;
      case DeviceSetupFlowStage.bluetoothSearching:
      case DeviceSetupFlowStage.bluetoothFound:
      case DeviceSetupFlowStage.connectionType:
        _notifier.resetToScanHome();
        return;
    }
  }

  void _generateWifiQr() {
    FocusScope.of(context).unfocus();
    if (_wifiName.text.trim().isEmpty || _wifiPassword.text.trim().isEmpty) {
      showFurballToast(
        context,
        message: ref.read(firstUseMessagesProvider).fillWifiInfo,
        duration: const Duration(milliseconds: 4000),
      );
      return;
    }
    _notifier.generateWifiQr(
      ssid: _wifiName.text,
      password: _wifiPassword.text,
    );
  }

  void _toast(String message) {
    showFurballToast(context, message: message);
  }

  void _finish() {
    FocusScope.of(context).unfocus();
    final messages = ref.read(firstUseMessagesProvider);
    final license = _state.license;
    if (license == null) {
      _toast(messages.scanLicenseFirst);
      return;
    }
    if (_deviceName.text.trim().isEmpty) {
      _toast(messages.enterDeviceName);
      return;
    }
    final name = _deviceName.text.trim();
    if (name.length > 10) {
      _toast(messages.deviceNameLength);
      return;
    }
    // 设备名称是公开展示的 UGC：命中内容安全词库时不提交（不发请求）。
    // 词库与宠物昵称 / 专属形象名字同一份（`data/content_safety.dart`）；
    // 服务端 `device_rpc` 会用同一套词表独立判定。
    if (shortNameContainsSensitive(name)) {
      _toast(messages.deviceNameSensitive);
      return;
    }
    if (_state.namingSubmit == DeviceNamingSubmitState.loading) return;
    unawaited(_notifier.submitBinding(license: license, name: name));
  }

  @override
  Widget build(BuildContext context) {
    // 订阅口径见 [deviceSetupFlowShellOf]：不含每秒写入的倒计时字段，
    // 绑定码有效期内的 1Hz 写入不再重建整个向导树；倒计时由二维码卡内的
    // 局部 Consumer 单独 select（与 `device_add_flow_page` 同款手法）。
    final state = ref.watch(
      deviceSetupFlowStateProvider(_scope).select(deviceSetupFlowShellOf),
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBack();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: Color(0xFFF5F6F8),
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: Scaffold(
          backgroundColor: const Color(0xFFF5F6F8),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final safe = MediaQuery.paddingOf(context);
              return Center(
                child: SizedBox(
                  width: math.min(
                    constraints.maxWidth,
                    PetLayout.contentMaxWidth,
                  ),
                  height: constraints.maxHeight,
                  child: NewUserDeviceSetupPage(
                    safeTop: safe.top,
                    safeBottom: safe.bottom,
                    flow: state.flow,
                    wifiName: _wifiName,
                    wifiPassword: _wifiPassword,
                    deviceName: _deviceName,
                    boundPet: state.boundPet,
                    primaryPet: _primaryPet,
                    petPickerOpen: state.petPickerOpen,
                    wifiPickerOpen: state.wifiPickerOpen,
                    namingSubmit: state.namingSubmit,
                    exitConfirmationOpen: state.exitConfirmationOpen,
                    onBack: _handleBack,
                    onBluetooth: _notifier.beginBluetoothSearch,
                    onRetryBluetooth: _notifier.beginBluetoothSearch,
                    onPhoneQr: _notifier.openConnectionType,
                    onSelectWifi: () => _notifier.selectNetwork(true),
                    onSelect4g: () => _notifier.selectNetwork(false),
                    onGenerateWifiQr: _generateWifiQr,
                    onOpenWifiPicker: _notifier.openWifiPicker,
                    onCloseWifiPicker: _notifier.closeWifiPicker,
                    onSelectWifiNetwork: (value) {
                      _wifiName.text = value;
                      _notifier.selectWifiNetwork();
                    },
                    onConnectBluetooth: _notifier.connectBluetooth,
                    onConfirmScan: () =>
                        unawaited(_notifier.continueFromLicense()),
                    onLicenseDetected: _notifier.handleLicenseDetected,
                    onConfirmPhoneQr: () =>
                        unawaited(_notifier.confirmDeviceScanned()),
                    bindCode: state.bindCode,
                    phoneQrPayload: state.phoneQrPayload,
                    phoneQrRegionPending: state.phoneQrRegionPending,
                    countdownScope: _scope,
                    bleCandidate: state.bleCandidate,
                    bleFailure: state.bleFailure,
                    bindCodeLoading: state.bindCodeLoading,
                    bindCodeExpired: state.bindCodeExpired,
                    onRefreshBindCode: () =>
                        unawaited(_notifier.allocateBindCode()),
                    onOpenPetPicker: _notifier.openPetPicker,
                    onClosePetPicker: _notifier.closePetPicker,
                    onSelectPet: _notifier.selectPet,
                    onFinish: _finish,
                    onCancelExit: _notifier.cancelExitConfirmation,
                    onConfirmExit: () {
                      FocusScope.of(context).unfocus();
                      _notifier.confirmExitConfirmation();
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class NewUserDeviceSetupPage extends ConsumerStatefulWidget {
  const NewUserDeviceSetupPage({
    required this.safeTop,
    required this.safeBottom,
    required this.flow,
    required this.wifiName,
    required this.wifiPassword,
    required this.deviceName,
    required this.boundPet,
    required this.primaryPet,
    required this.petPickerOpen,
    required this.wifiPickerOpen,
    required this.exitConfirmationOpen,
    required this.onBack,
    required this.onBluetooth,
    required this.onRetryBluetooth,
    required this.onPhoneQr,
    required this.onSelectWifi,
    required this.onSelect4g,
    required this.onGenerateWifiQr,
    required this.onOpenWifiPicker,
    required this.onCloseWifiPicker,
    required this.onSelectWifiNetwork,
    required this.onConnectBluetooth,
    required this.onConfirmPhoneQr,
    required this.onOpenPetPicker,
    required this.onClosePetPicker,
    required this.onSelectPet,
    required this.onFinish,
    required this.onCancelExit,
    required this.onConfirmExit,
    this.namingSubmit = DeviceNamingSubmitState.idle,
    this.preview = false,
    this.onLicenseDetected,
    this.onConfirmScan,
    this.bindCode,
    this.phoneQrPayload,
    this.phoneQrRegionPending = false,
    required this.countdownScope,
    this.bleCandidate,
    this.bleFailure,
    this.bindCodeLoading = false,
    this.bindCodeExpired = false,
    this.onRefreshBindCode,
    super.key,
  });

  final double safeTop;
  final double safeBottom;
  final DeviceSetupFlowStage flow;
  final TextEditingController wifiName;
  final TextEditingController wifiPassword;
  final TextEditingController deviceName;
  final String boundPet;
  final String primaryPet;
  final bool petPickerOpen;
  final bool wifiPickerOpen;
  final bool exitConfirmationOpen;
  final VoidCallback onBack;
  final VoidCallback onBluetooth;

  /// 扫描起不来时的重扫入口，与首次进入扫描走同一条路径（重新起真扫描）：
  /// 其余失败原因（无权限 / 设备不支持 / 蓝牙暂时不可用 / 搜索失败）由失败卡上的
  /// 「重新搜索」按钮触发；「蓝牙未开」那一态没有按钮，改由失败卡在 App 回到前台时
  /// 自动调用（用户口径 2026-10-13，见 `DeviceAddBluetoothErrorCard`）。
  final VoidCallback onRetryBluetooth;
  final VoidCallback onPhoneQr;
  final VoidCallback onSelectWifi;
  final VoidCallback onSelect4g;
  final VoidCallback onGenerateWifiQr;
  final VoidCallback onOpenWifiPicker;
  final VoidCallback onCloseWifiPicker;
  final ValueChanged<String> onSelectWifiNetwork;
  final VoidCallback onConnectBluetooth;
  final VoidCallback onConfirmPhoneQr;
  final VoidCallback onOpenPetPicker;
  final VoidCallback onClosePetPicker;
  final ValueChanged<String> onSelectPet;
  final VoidCallback onFinish;
  final VoidCallback onCancelExit;
  final VoidCallback onConfirmExit;
  final DeviceNamingSubmitState namingSubmit;
  final bool preview;
  final ValueChanged<String>? onLicenseDetected;
  final VoidCallback? onConfirmScan;
  final DeviceBindCode? bindCode;

  /// 二维码内容：Wi-Fi 设备是带 Wi-Fi 参数与安装地区的配网协议串
  /// （`v=1&n=…&p=…&i=…&c=…&z=…`），4G 设备是绑定码本身。
  final String? phoneQrPayload;

  /// 二维码内容是否还在等安装地区解析（Wi-Fi 设备才有意义）。
  final bool phoneQrRegionPending;

  /// 绑定码倒计时的订阅作用域：二维码卡内的局部 Consumer 用它 select
  /// `bindCodeRemainingSeconds`，避免 1Hz 写入带动整页重建。
  final DeviceSetupFlowScope countdownScope;

  /// 「蓝牙添加」真扫到的设备（扫到第一台才有值，此时流程停在「发现附近设备」）。
  final DeviceAddBleCandidate? bleCandidate;

  /// 「蓝牙添加」扫描起不来的原因：非空时扫描区展示失败提示——「蓝牙未开」给控制
  /// 中心指引且不摆按钮（开好蓝牙切回 App 会自动重扫），其余原因仍带「重新搜索」。
  final BleScannerFailure? bleFailure;
  final bool bindCodeLoading;
  final bool bindCodeExpired;
  final VoidCallback? onRefreshBindCode;

  @override
  ConsumerState<NewUserDeviceSetupPage> createState() =>
      _NewUserDeviceSetupPageState();
}

class _NewUserDeviceSetupPageState extends ConsumerState<NewUserDeviceSetupPage>
    with TickerProviderStateMixin {
  late final AnimationController _scanController;
  late final AnimationController _floatController;
  late final AnimationController _pulseController;
  late final AnimationController _connectionController;
  bool? _animationsDisabled;

  @override
  void initState() {
    super.initState();
    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _connectionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4800),
    );
  }

  @override
  void didUpdateWidget(covariant NewUserDeviceSetupPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.exitConfirmationOpen != oldWidget.exitConfirmationOpen) {
      _syncAmbientAnimations();
    }
    if (widget.flow == DeviceSetupFlowStage.connecting &&
        oldWidget.flow != DeviceSetupFlowStage.connecting) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _connectionController.value = 1;
      } else {
        unawaited(_connectionController.forward(from: 0));
      }
    } else if (widget.flow != DeviceSetupFlowStage.connecting) {
      _connectionController
        ..stop()
        ..value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (_animationsDisabled == disabled) return;
    _animationsDisabled = disabled;
    if (disabled) {
      _scanController
        ..stop()
        ..value = 0.5;
      _floatController
        ..stop()
        ..value = 1;
      _pulseController
        ..stop()
        ..value = 0.5;
      if (widget.flow == DeviceSetupFlowStage.connecting) {
        _connectionController.value = 1;
      }
    } else {
      unawaited(_scanController.repeat(reverse: true));
      unawaited(_floatController.repeat(reverse: true));
      unawaited(_pulseController.repeat());
    }
  }

  /// 环境动效（扫描/浮动/脉冲）的启停。
  ///
  /// 退出确认浮层是**整屏** `BackdropFilter(sigma 5)`（见 `_DeviceExitConfirmation`），
  /// 与这三个逐帧动画同处一棵渲染树：不停的话浮层停留期间同一图层每帧被弄脏 →
  /// 整屏高斯模糊每帧重算（全 App 最贵的绘制原语）。浮层下动画本就不可见，
  /// 故暂停、关闭后按原节律恢复（时长/曲线/中间帧语义不变）。
  ///
  /// `_animationsDisabled` 为 null（尚未判定）或 true 时一律不动：固定取值由
  /// `didChangeDependencies` 负责，这里不得把控制器重新拉起来。
  void _syncAmbientAnimations() {
    if (_animationsDisabled != false) return;
    if (widget.exitConfirmationOpen) {
      _scanController.stop();
      _floatController.stop();
      _pulseController.stop();
      return;
    }
    unawaited(_scanController.repeat(reverse: true));
    unawaited(_floatController.repeat(reverse: true));
    unawaited(_pulseController.repeat());
  }

  @override
  void dispose() {
    _scanController.dispose();
    _floatController.dispose();
    _pulseController.dispose();
    _connectionController.dispose();
    super.dispose();
  }

  String _title(FirstUseMessageCatalog messages) => switch (widget.flow) {
    DeviceSetupFlowStage.scanHome => messages.deviceStageScanHomeTitle,
    DeviceSetupFlowStage.bluetoothSearching =>
      messages.deviceStageBluetoothSearchingTitle,
    DeviceSetupFlowStage.bluetoothFound =>
      messages.deviceStageBluetoothFoundTitle,
    DeviceSetupFlowStage.connectionType =>
      messages.deviceStageConnectionTypeTitle,
    DeviceSetupFlowStage.wifiConfig => messages.deviceStageWifiConfigTitle,
    DeviceSetupFlowStage.phoneQr => messages.deviceStagePhoneQrTitle,
    DeviceSetupFlowStage.connecting => messages.deviceStageConnectingTitle,
    DeviceSetupFlowStage.naming => messages.deviceStageNamingTitle,
  };

  String _subtitle(FirstUseMessageCatalog messages) => switch (widget.flow) {
    DeviceSetupFlowStage.scanHome => messages.deviceStageScanHomeSubtitle,
    DeviceSetupFlowStage.bluetoothSearching =>
      messages.deviceStageBluetoothSearchingSubtitle,
    DeviceSetupFlowStage.bluetoothFound =>
      messages.deviceStageBluetoothFoundSubtitle,
    DeviceSetupFlowStage.connectionType =>
      messages.deviceStageConnectionTypeSubtitle,
    DeviceSetupFlowStage.wifiConfig => messages.deviceStageWifiConfigSubtitle,
    DeviceSetupFlowStage.phoneQr => messages.deviceStagePhoneQrSubtitle,
    DeviceSetupFlowStage.connecting => messages.deviceStageConnectingSubtitle,
    DeviceSetupFlowStage.naming => messages.deviceStageNamingSubtitle,
  };

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(firstUseMessagesProvider);
    return Material(
      key: const ValueKey('new-user-device-setup'),
      color: Colors.transparent,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final contentHeight = math.max(
            constraints.maxHeight,
            widget.safeTop + 716 + widget.safeBottom,
          );
          final isScanHome = widget.flow == DeviceSetupFlowStage.scanHome;

          return Stack(
            children: [
              if (!isScanHome)
                const Positioned.fill(
                  child: RepaintBoundary(child: PetAppBackground()),
                ),
              Positioned.fill(
                child: SingleChildScrollView(
                  padding: EdgeInsets.zero,
                  physics: isScanHome
                      ? const NeverScrollableScrollPhysics()
                      : const ClampingScrollPhysics(),
                  child: SizedBox(
                    width: constraints.maxWidth,
                    height: contentHeight,
                    child: Stack(
                      children: [
                        Positioned(
                          left: 20,
                          right: 20,
                          // 2026-11-17 用户口径（逐字）：「所有的标题和顶部的间距应该
                          // 是一样的」——这条 44dp 页头原先贴 `safeTop + 6`，标题中心
                          // 比 76dp 页头中线高 10dp；按标准页头中线落位
                          // （(76 - 44) / 2 = 16），页头高度与返回键版位不变。
                          top:
                              widget.safeTop +
                              (PetSizes.pageHeaderHeight - 44) / 2,
                          height: 44,
                          child: _DeviceSetupHeader(
                            messages: messages,
                            title: _title(messages),
                            subtitle: _subtitle(messages),
                            dark: isScanHome,
                            onBack: widget.onBack,
                          ),
                        ),
                        if (isScanHome)
                          Positioned(
                            left: 0,
                            right: 0,
                            top: 0,
                            bottom: 0,
                            child: _DeviceScanHome(
                              messages: messages,
                              scanAnimation: _scanController,
                              safeBottom: widget.safeBottom,
                              onBluetooth: widget.onBluetooth,
                              onPhoneQr: widget.onPhoneQr,
                              preview: widget.preview,
                              onLicenseDetected: widget.onLicenseDetected,
                              onConfirmScan: widget.onConfirmScan,
                            ),
                          )
                        else if (widget.flow ==
                            DeviceSetupFlowStage.connectionType)
                          Positioned(
                            left: 20,
                            right: 20,
                            top: widget.safeTop + 89,
                            child: _DeviceConnectionTypePanel(
                              messages: messages,
                              onWifi: widget.onSelectWifi,
                              on4g: widget.onSelect4g,
                            ),
                          )
                        else if (widget.flow == DeviceSetupFlowStage.wifiConfig)
                          Positioned(
                            left: 20,
                            right: 20,
                            top: widget.safeTop + 89,
                            child: _DeviceWifiPanel(
                              messages: messages,
                              wifiName: widget.wifiName,
                              wifiPassword: widget.wifiPassword,
                              onOpenWifiPicker: widget.onOpenWifiPicker,
                            ),
                          )
                        else if (widget.flow == DeviceSetupFlowStage.naming)
                          Positioned(
                            left: 20,
                            right: 20,
                            top: widget.safeTop + 89,
                            bottom: 20 + widget.safeBottom,
                            child: _DeviceNamePanel(
                              messages: messages,
                              deviceName: widget.deviceName,
                              onFinish: widget.onFinish,
                              submitState: widget.namingSubmit,
                            ),
                          )
                        else
                          Positioned(
                            left: 20,
                            right: 20,
                            top: widget.safeTop + 89,
                            child: _DeviceMethodPanel(
                              messages: messages,
                              flow: widget.flow,
                              floatAnimation: _floatController,
                              pulseAnimation: _pulseController,
                              connectionAnimation: _connectionController,
                              phoneQrPayload: widget.phoneQrPayload,
                              phoneQrRegionPending: widget.phoneQrRegionPending,
                              countdownScope: widget.countdownScope,
                              bindCodeLoading: widget.bindCodeLoading,
                              bindCodeExpired: widget.bindCodeExpired,
                              onRefreshBindCode: widget.onRefreshBindCode,
                              bleCandidate: widget.bleCandidate,
                              bleFailure: widget.bleFailure,
                              onRetryBluetooth: widget.onRetryBluetooth,
                              onPrimary: switch (widget.flow) {
                                DeviceSetupFlowStage.bluetoothFound =>
                                  widget.onConnectBluetooth,
                                _ => null,
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (widget.flow == DeviceSetupFlowStage.phoneQr)
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 20 + widget.safeBottom,
                  height: 52,
                  child: _DevicePrimaryButton(
                    label: messages.deviceStagePhoneQrButton,
                    onTap: widget.onConfirmPhoneQr,
                  ),
                ),
              if (widget.flow == DeviceSetupFlowStage.wifiConfig)
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 20 + widget.safeBottom,
                  height: 52,
                  child: _DevicePrimaryButton(
                    label: messages.wifiConfigDoneAction,
                    onTap: widget.onGenerateWifiQr,
                  ),
                ),
              if (widget.petPickerOpen)
                _DevicePetPickerOverlay(
                  messages: messages,
                  safeBottom: widget.safeBottom,
                  selected: widget.boundPet,
                  primaryPet: widget.primaryPet,
                  onClose: widget.onClosePetPicker,
                  onSelect: widget.onSelectPet,
                ),
              if (widget.wifiPickerOpen)
                _WifiNetworkPickerOverlay(
                  messages: messages,
                  safeBottom: widget.safeBottom,
                  selected: widget.wifiName.text,
                  onClose: widget.onCloseWifiPicker,
                  onSelect: widget.onSelectWifiNetwork,
                ),
              if (widget.exitConfirmationOpen)
                _DeviceExitConfirmation(
                  messages: messages,
                  onCancel: widget.onCancelExit,
                  onConfirm: widget.onConfirmExit,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _DeviceSetupHeader extends StatelessWidget {
  const _DeviceSetupHeader({
    required this.messages,
    required this.title,
    required this.subtitle,
    required this.dark,
    required this.onBack,
  });

  final FirstUseMessageCatalog messages;
  final String title;
  final String subtitle;

  /// 深色扫描画面档：**只影响标题 / 副标题的字色**（暖白）；返回键恒为全 App 统一的
  /// 奶白圆面 + 深墨细箭头（2026-10 用户口径「app所有的返回按钮都用这个」）。
  final bool dark;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Semantics(
            button: true,
            label: messages.backSemantic,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onBack,
              // 返回键**不随 [dark] 换材质**：全 App 只有这一套——奶白圆面 +
              // 深墨细箭头（2026-10 用户口径「app所有的返回按钮都用这个」）。
              // [dark] 只决定标题 / 副标题字色，保证压在深色扫描画面上时仍读得出。
              child: const SizedBox.square(
                key: ValueKey('new-user-device-back'),
                dimension: 42,
                child: BackArrowIcon(),
              ),
            ),
          ),
        ),
        Text(
          title,
          key: const ValueKey('new-user-device-title'),
          maxLines: 1,
          overflow: TextOverflow.clip,
          textScaler: _deviceSetupTextScaler,
          style: TextStyle(
            color: dark ? const Color(0xFFF5F8FC) : const Color(0xFF111827),
            fontSize: PetTextSize.pageTitle,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.bold,
          ),
        ),
        Offstage(
          offstage: true,
          child: Text(
            subtitle,
            key: const ValueKey('new-user-device-subtitle'),
          ),
        ),
      ],
    );
  }
}

class _DeviceScanHome extends ConsumerStatefulWidget {
  const _DeviceScanHome({
    required this.messages,
    required this.scanAnimation,
    required this.safeBottom,
    required this.onBluetooth,
    required this.onPhoneQr,
    this.preview = false,
    this.onLicenseDetected,
    this.onConfirmScan,
  });

  final FirstUseMessageCatalog messages;
  final Animation<double> scanAnimation;
  final double safeBottom;
  final VoidCallback onBluetooth;
  final VoidCallback onPhoneQr;
  final bool preview;
  final ValueChanged<String>? onLicenseDetected;
  final VoidCallback? onConfirmScan;

  @override
  ConsumerState<_DeviceScanHome> createState() => _DeviceScanHomeState();
}

class _DeviceScanHomeState extends ConsumerState<_DeviceScanHome> {
  String? _detectedLicense;

  void _handleQrDetected(String license) {
    if (_detectedLicense == license) return;
    appLog('[DEVICE_QR_SCAN] 识别到设备二维码：$license');
    setState(() => _detectedLicense = license);
    widget.onLicenseDetected?.call(license);
  }

  void _rescan() => setState(() => _detectedLicense = null);

  void _copyLicense() {
    final license = _detectedLicense;
    if (license == null) return;
    unawaited(Clipboard.setData(ClipboardData(text: license)));
    showFurballToast(
      context,
      message: widget.messages.licenseCopied,
      duration: const Duration(milliseconds: 1500),
    );
  }

  @override
  Widget build(BuildContext context) {
    final driverFactory =
        ref.read(qrScannerDriverFactoryProvider) ??
        (widget.preview
            ? createPreviewQrScannerDriver
            : createDeviceQrScannerDriver);
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportHeight = constraints.maxHeight;
        return Stack(
          fit: StackFit.expand,
          children: [
            QrScannerView(
              key: const ValueKey('new-user-device-camera-preview'),
              driverFactory: driverFactory,
              onDetected: _handleQrDetected,
            ),
            QrScannerViewfinder(
              animation: widget.scanAnimation,
              frameSize: 252,
              frameKey: const ValueKey('new-user-device-scan-visual'),
              license: _detectedLicense,
              onRescan: _rescan,
              onCopy: _copyLicense,
              onContinue: widget.onConfirmScan,
              keyPrefix: 'new-user-device-scan',
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: viewportHeight / 2 + 126 + 28,
              // 取景框上方：毛小球在上、提示文案在它下面（与设备页添加设备扫描页、
              // 「帮助与反馈」共用同一枚 `MaoqiuButlerOrb`）。
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const RepaintBoundary(
                    child: MaoqiuButlerOrb(
                      size: 96,
                      animationKeyPrefix: 'new-user-device-scan-orb',
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    key: const ValueKey('new-user-device-scan-heading'),
                    height: 24,
                    child: Text(
                      widget.messages.aimAtDeviceQr,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: Color(0xFFF5F8FC),
                        fontSize: PetTextSize.bodyLarge,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _DeviceMethodHome(
                messages: widget.messages,
                safeBottom: widget.safeBottom,
                onBluetooth: widget.onBluetooth,
                onPhoneQr: widget.onPhoneQr,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DeviceMethodHome extends StatefulWidget {
  const _DeviceMethodHome({
    required this.messages,
    required this.safeBottom,
    required this.onBluetooth,
    required this.onPhoneQr,
  });

  final FirstUseMessageCatalog messages;
  final double safeBottom;
  final VoidCallback onBluetooth;
  final VoidCallback onPhoneQr;

  @override
  State<_DeviceMethodHome> createState() => _DeviceMethodHomeState();
}

class _DeviceMethodHomeState extends State<_DeviceMethodHome> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: AnimatedContainer(
        key: const ValueKey('new-user-device-method-home'),
        duration: reducedMotion
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: const Cubic(0.22, 0.8, 0.22, 1),
        height: (_expanded ? 199 : 68) + widget.safeBottom,
        padding: EdgeInsets.fromLTRB(
          20,
          9,
          20,
          (_expanded ? 18 : 13) + widget.safeBottom,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F8FC),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          boxShadow: [
            BoxShadow(
              color: _expanded
                  ? const Color(0x29493025)
                  : const Color(0x2E0C0908),
              offset: Offset(0, _expanded ? -14 : -10),
              blurRadius: _expanded ? 32 : 28,
            ),
          ],
        ),
        clipBehavior: Clip.hardEdge,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 46,
              child: GestureDetector(
                key: const ValueKey('new-user-device-method-toggle'),
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _expanded = !_expanded),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      // 展开后换成「选择添加方式」：此时下面已经是可选的方式卡片
                      // （与设备添加扫码页同一口径，用户 2026-10-10）。
                      _expanded
                          ? widget.messages.selectAddMethod
                          : widget.messages.otherAddMethods,
                      textScaler: _deviceSetupTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.body,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Transform.rotate(
                      angle: _expanded ? math.pi : 0,
                      child: const SizedBox(
                        width: 12,
                        height: 12,
                        child: CustomPaint(
                          painter: _DeviceMethodChevronPainter(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_expanded)
              Positioned(
                left: 0,
                right: 0,
                top: 52,
                height: 56,
                child: _DeviceMethodCard(
                  key: const ValueKey('new-user-device-method-bluetooth'),
                  label: widget.messages.addViaBluetooth,
                  iconKind: 0,
                  onTap: widget.onBluetooth,
                ),
              ),
            if (_expanded)
              Positioned(
                left: 0,
                right: 0,
                top: 116,
                height: 56,
                child: _DeviceMethodCard(
                  key: const ValueKey('new-user-device-method-phone-qr'),
                  label: widget.messages.addViaPhoneQr,
                  iconKind: 1,
                  onTap: widget.onPhoneQr,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DeviceMethodCard extends StatelessWidget {
  const _DeviceMethodCard({
    required this.label,
    required this.iconKind,
    required this.onTap,
    super.key,
  });

  final String label;
  final int iconKind;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            // 扁平口径（用户 2026-12）：白底 + 一条暖发丝描边（次行动档），原来
            // 那层落影下线；几何（56 高 / 圆角 18 / 内衬）与图标、文案一行未动。
            color: PetFlatButtons.secondaryFace,
            border: Border.all(
              color: PetFlatButtons.secondaryBorder,
              width: PetFlatButtons.borderWidth,
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              // 2026-10-27 用户口径（附素材）：图标换成 3D 贴纸（与扫码页同一套）。
              // 2026-10-28：与添加设备流程统一到 36（先 38 → 32，再收到 36）。
              SizedBox.square(
                dimension: 36,
                child: PetStickerIcon(
                  iconKind == 0
                      ? PetAssets.deviceAddBluetoothIcon
                      : PetAssets.deviceAddPhoneQrIcon,
                  size: 36,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  textScaler: _deviceSetupTextScaler,
                  style: const TextStyle(
                    color: PetFlatButtons.secondaryInk,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 3),
              const SizedBox(
                width: 17,
                height: 17,
                child: Center(
                  child: SizedBox(
                    width: 5,
                    height: 9,
                    child: CustomPaint(painter: _DeviceForwardPainter()),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 「发现附近设备」卡片上的设备号：毛球设备用广播里的 License，几米宠物定位器
/// 只有广播 MAC，按平台口径换算成设备号（与主链路 `selectBleDevice` 同一换算）。
String _bleDeviceIdOf(DeviceAddBleCandidate candidate) => switch (candidate) {
  MokuAddCandidate(:final device) => device.license,
  TrackerAddCandidate(:final tracker) => trackerLicenseFromMac(
    tracker.remoteId,
  ),
};

class _DeviceMethodPanel extends StatelessWidget {
  const _DeviceMethodPanel({
    required this.messages,
    required this.flow,
    required this.floatAnimation,
    required this.pulseAnimation,
    required this.connectionAnimation,
    required this.onPrimary,
    this.phoneQrPayload,
    this.phoneQrRegionPending = false,
    required this.countdownScope,
    this.bindCodeLoading = false,
    this.bindCodeExpired = false,
    this.onRefreshBindCode,
    this.bleCandidate,
    this.bleFailure,
    this.onRetryBluetooth,
  });

  final FirstUseMessageCatalog messages;
  final DeviceSetupFlowStage flow;
  final Animation<double> floatAnimation;
  final Animation<double> pulseAnimation;
  final Animation<double> connectionAnimation;
  final VoidCallback? onPrimary;

  /// 二维码内容：Wi-Fi 设备是配网协议串，4G 设备是绑定码本身。
  final String? phoneQrPayload;

  /// 二维码内容是否还在等安装地区解析（Wi-Fi 设备才有意义）。
  final bool phoneQrRegionPending;

  final DeviceSetupFlowScope countdownScope;
  final bool bindCodeLoading;
  final bool bindCodeExpired;
  final VoidCallback? onRefreshBindCode;
  final DeviceAddBleCandidate? bleCandidate;
  final BleScannerFailure? bleFailure;
  final VoidCallback? onRetryBluetooth;

  bool get _isSearching => flow == DeviceSetupFlowStage.bluetoothSearching;
  bool get _isQr => flow == DeviceSetupFlowStage.phoneQr;
  bool get _isConnecting => flow == DeviceSetupFlowStage.connecting;

  @override
  Widget build(BuildContext context) {
    if (_isQr) {
      return _DevicePhoneQrPanel(
        messages: messages,
        data: phoneQrPayload,
        countdownScope: countdownScope,
        // 安装地区还在解析时同样按加载态展示：不能先闪一帧「生成失败」。
        loading: bindCodeLoading || phoneQrRegionPending,
        expired: bindCodeExpired,
        onRefresh: onRefreshBindCode,
      );
    }

    if (_isConnecting) {
      return SizedBox(
        key: ValueKey('new-user-device-panel-${flow.name}'),
        height: 500,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const Positioned(
              left: 0,
              right: 0,
              top: 42,
              height: 118,
              child: Center(
                child: DeviceConnectionMascotVisual(
                  key: ValueKey('new-user-device-connecting-orb'),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 176,
              height: 30,
              child: Center(
                key: const ValueKey('new-user-device-connecting-title'),
                child: Text(
                  messages.connectingSoonTitle,
                  textScaler: _deviceSetupTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.pageTitle,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 5,
              right: 5,
              top: 229,
              child: _ConnectionProgress(
                messages: messages,
                animation: connectionAnimation,
              ),
            ),
          ],
        ),
      );
    }

    final found = flow == DeviceSetupFlowStage.bluetoothFound;
    // 扫描起不来（用户口径 2026-10-13）：「提示文案应该在毛小球下面」——毛球下方
    // 直接放失败提示，不再摆「正在搜索附近设备 / 请保持设备通电并重置设备」（那两句是
    // 「正在搜」的语境，与失败态并列会互相打架）；毛球也不再冒搜索脉冲（见
    // `_BluetoothDeviceVisual` 的 `searching`）。
    final failed = bleFailure != null;

    return SizedBox(
      key: ValueKey('new-user-device-panel-${flow.name}'),
      height: 430,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 42,
            height: 118,
            child: _BluetoothDeviceVisual(
              searching: _isSearching && !failed,
              floatAnimation: floatAnimation,
              pulseAnimation: pulseAnimation,
            ),
          ),
          if (!failed)
            Positioned(
              left: 0,
              right: 0,
              top: 176,
              height: 30,
              child: Center(
                child: Text(
                  found
                      ? messages.foundNearbyTitle
                      : messages.searchingNearbyTitle,
                  textScaler: _deviceSetupTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.pageTitle,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
            ),
          if (!failed)
            Positioned(
              left: 30,
              right: 30,
              top: 213,
              height: 19.2,
              child: Center(
                child: Text(
                  messages.keepDevicePoweredReset,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  textScaler: _deviceSetupTextScaler,
                  style: const TextStyle(
                    color: PetColors.textWarmMuted,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.body,
                  ),
                ),
              ),
            ),
          if (found)
            if (bleCandidate case final candidate?)
              Positioned(
                left: 0,
                right: 0,
                top: 249.1875,
                height: 76,
                child: _DeviceStatusCard(
                  messages: messages,
                  icon: '⌁',
                  // 设备名与设备号都来自这次真扫到的广播（早期这里是写死的
                  // 「毛球智能喂食器 / MQ-Feed 2026」假设备）。
                  title: candidate.name,
                  subtitle: messages.deviceIdLine(_bleDeviceIdOf(candidate)),
                  onAction: onPrimary,
                ),
              ),
          if (bleFailure case final failure?)
            Positioned(
              left: 0,
              right: 0,
              // 毛球区（top 42 + 118）之下 16dp，提示紧贴毛小球。
              top: 176,
              // 与主链路「添加设备」共用同一张失败卡：文案按失败原因分支
              // （蓝牙未开 / 无权限 / 不支持）；「蓝牙未开」只给控制中心指引并在回
              // 前台时自动重扫，其余原因仍给「重新搜索」。
              child: DeviceAddBluetoothErrorCard(
                failure: failure,
                onRetry: onRetryBluetooth ?? () {},
              ),
            ),
        ],
      ),
    );
  }
}

class _DevicePhoneQrPanel extends StatelessWidget {
  const _DevicePhoneQrPanel({
    required this.messages,
    required this.data,
    required this.countdownScope,
    required this.loading,
    required this.expired,
    required this.onRefresh,
  });

  final FirstUseMessageCatalog messages;

  /// 二维码内容（Wi-Fi 设备是配网协议串，4G 设备是绑定码本身）。
  final String? data;
  final DeviceSetupFlowScope countdownScope;
  final bool loading;
  final bool expired;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('new-user-device-panel-phoneQr'),
      height: 692,
      child: Stack(
        children: [
          const Positioned(
            left: 0,
            right: 0,
            top: 42,
            height: 118,
            child: Center(
              child: SizedBox(
                width: 118,
                height: 118,
                child: Center(
                  child: RepaintBoundary(
                    child: MaoqiuButlerOrb(
                      size: 108,
                      animationKeyPrefix: 'new-user-device-qr-orb',
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 164,
            height: 38,
            child: Center(
              child: Text(
                messages.qrDistanceHint,
                maxLines: 2,
                textAlign: TextAlign.center,
                textScaler: _deviceSetupTextScaler,
                style: const TextStyle(
                  color: PetColors.textWarmMuted,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 210,
            height: 244,
            child: Center(child: _deviceQrContent()),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 462,
            height: 20,
            child: Center(
              child: _BindCodeCountdownLabel(
                messages: messages,
                scope: countdownScope,
                expired: expired,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 494,
            height: 42,
            child: Center(
              child: GestureDetector(
                key: const ValueKey('new-user-device-phone-qr-refresh'),
                behavior: HitTestBehavior.opaque,
                onTap: loading ? null : onRefresh,
                child: SizedBox(
                  height: 42,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 15,
                        height: 15,
                        child: CustomPaint(painter: _DeviceRefreshPainter()),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        messages.refreshQrAction,
                        textScaler: _deviceSetupTextScaler,
                        style: const TextStyle(
                          color: PetColors.coralDeep,
                          fontSize: PetTextSize.body,
                          height: PetTextHeight.body,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _deviceQrContent() {
    if (loading) {
      return SizedBox(
        key: const ValueKey('new-user-device-phone-qr'),
        width: 244,
        height: 244,
        child: Container(
          decoration: BoxDecoration(
            color: PetColors.surface,
            borderRadius: BorderRadius.circular(14),
          ),
          alignment: Alignment.center,
          child: const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: PetColors.coralDeep,
            ),
          ),
        ),
      );
    }
    final data = this.data;
    if (data == null || expired) {
      return SizedBox(
        key: const ValueKey('new-user-device-phone-qr'),
        width: 244,
        height: 244,
        child: Container(
          decoration: BoxDecoration(
            color: PetColors.surface,
            borderRadius: BorderRadius.circular(14),
          ),
          alignment: Alignment.center,
          child: Text(
            expired ? messages.qrExpiredShort : messages.qrGenerateFailedShort,
            textScaler: _deviceSetupTextScaler,
            style: const TextStyle(
              color: PetColors.textWarmMuted,
              fontSize: PetTextSize.label,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ),
      );
    }
    return SizedBox(
      key: const ValueKey('new-user-device-phone-qr'),
      width: 244,
      height: 244,
      child: Container(
        decoration: BoxDecoration(
          color: PetColors.surface,
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.all(14),
        child: QrImageView(
          data: data,
          version: QrVersions.auto,
          size: 216,
          backgroundColor: Colors.white,
          errorStateBuilder: (context, error) =>
              Text(messages.qrGenerateFailedShort),
        ),
      ),
    );
  }
}

/// 绑定码倒计时文案（唯一实现）。
///
/// 只订阅 [deviceSetupBindCodeRemainingOf]：绑定码有效期内该字段每秒写入一次，
/// 局部订阅让 1Hz 写入只重建这一个 [Text]，二维码卡（吉祥物/二维码/刷新按钮）
/// 与整个向导树都不再随之重建。`expired` 来自外壳口径（过期那一次仍会随外壳刷新）。
class _BindCodeCountdownLabel extends ConsumerWidget {
  const _BindCodeCountdownLabel({
    required this.messages,
    required this.scope,
    required this.expired,
  });

  final FirstUseMessageCatalog messages;
  final DeviceSetupFlowScope scope;
  final bool expired;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (expired) return _text(messages.qrExpiredTapRefresh);
    final remainingSeconds = ref.watch(
      deviceSetupFlowStateProvider(
        scope,
      ).select(deviceSetupBindCodeRemainingOf),
    );
    final minutes = remainingSeconds ~/ 60;
    final seconds = remainingSeconds % 60;
    return _text(
      messages.qrRemaining(
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}',
      ),
    );
  }

  Widget _text(String label) {
    return Text(
      label,
      key: const ValueKey('new-user-device-phone-qr-countdown'),
      textScaler: _deviceSetupTextScaler,
      style: TextStyle(
        color: expired ? PetColors.coralDeep : const Color(0xFF4B5563),
        fontSize: PetTextSize.caption,
        height: PetTextHeight.body,
        fontWeight: PetTextWeight.bold,
      ),
    );
  }
}

class _BluetoothDeviceVisual extends StatelessWidget {
  const _BluetoothDeviceVisual({
    required this.searching,
    required this.floatAnimation,
    required this.pulseAnimation,
  });

  final bool searching;
  final Animation<double> floatAnimation;
  final Animation<double> pulseAnimation;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([floatAnimation, pulseAnimation]),
          builder: (context, child) {
            final floatY =
                -5 * Curves.easeInOut.transform(floatAnimation.value);
            return Transform.translate(
              offset: Offset(0, floatY),
              child: SizedBox(
                width: 118,
                height: 118,
                child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    CustomPaint(
                      size: const Size.square(118),
                      painter: _BluetoothRingsPainter(
                        searching: searching,
                        pulseProgress: pulseAnimation.value,
                      ),
                    ),
                    const MaoqiuButlerOrb(
                      size: 96,
                      animationKeyPrefix: 'new-user-device-ble-orb',
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DeviceStatusCard extends StatelessWidget {
  const _DeviceStatusCard({
    required this.messages,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onAction,
  });

  final FirstUseMessageCatalog messages;
  final String icon;
  final String title;
  final String subtitle;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('new-user-device-status'),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F8FC),
        border: Border.all(color: const Color(0xFFF2DDD3)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C0F172A),
            offset: Offset(0, 10),
            blurRadius: 22,
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFF2F8FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: icon == '⌁'
                ? const SizedBox(
                    width: 19,
                    height: 19,
                    child: CustomPaint(painter: _NearbySignalPainter()),
                  )
                : Text(
                    icon,
                    textScaler: _deviceSetupTextScaler,
                    style: const TextStyle(
                      color: Color(0xFF16A34A),
                      fontSize: PetTextSize.section,
                      height: PetTextHeight.fixed,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  textScaler: _deviceSetupTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  textScaler: _deviceSetupTextScaler,
                  style: const TextStyle(
                    color: PetColors.textWarmMuted,
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.body,
                  ),
                ),
              ],
            ),
          ),
          if (onAction != null) ...[
            const SizedBox(width: 8),
            // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，用户口径
            // 2026-10-15）：几何沿用原值——可见高 40dp、字号 12 / 白字 w800，圆角并入
            // 规范的 [PetRadius.control]；原实现是裸 `GestureDetector`（没有按压缩放），
            // 故 `feedback: none` 保留手感。这颗是全 App 少数**按内容宽收缩**的按钮
            // （在 `Row` 里、无界主轴），面片自带的 [PetAccentCapsuleFace.defaultRimWidth]
            // 发丝亮边占位要从原来的 16dp 里扣掉，按钮外框宽度与文案位置才与改前一致。
            PetPrimaryActionButton(
              key: const ValueKey('new-user-device-inline-connect'),
              label: messages.connectAction,
              onTap: onAction,
              height: 40,
              fontSize: PetTextSize.caption / PetType.fixedScale,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16 - PetAccentCapsuleFace.defaultRimWidth,
              ),
              feedback: PetPressFeedback.none,
            ),
          ],
        ],
      ),
    );
  }
}

class _ConnectionProgress extends StatelessWidget {
  const _ConnectionProgress({required this.messages, required this.animation});

  final FirstUseMessageCatalog messages;
  final Animation<double> animation;

  static const _fillCurve = Cubic(0.22, 0.8, 0.22, 1);

  static int _percentFor(double controllerValue) {
    final completedTicks = (controllerValue * 15 + 0.000001).floor().clamp(
      0,
      15,
    );
    if (completedTicks <= 10) return completedTicks * 8;
    return 80 + (completedTicks - 10) * 4;
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, child) {
          final percent = _percentFor(animation.value);
          return Semantics(
            label: messages.connectionProgressSemantic,
            value: '$percent%',
            child: Container(
              key: const ValueKey('new-user-device-connection-progress'),
              height: 69,
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F6F8),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  SizedBox(
                    height: 21,
                    child: Row(
                      children: [
                        Text(
                          messages.connectionProgressLabel,
                          textScaler: _deviceSetupTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.body,
                            height: PetTextHeight.body,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '$percent%',
                          key: const ValueKey(
                            'new-user-device-connection-percent',
                          ),
                          textScaler: _deviceSetupTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.label,
                            height: PetTextHeight.body,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                      begin: reduceMotion ? percent / 100 : 0,
                      end: percent / 100,
                    ),
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 350),
                    curve: _fillCurve,
                    builder: (context, visualProgress, _) {
                      return SizedBox(
                        key: const ValueKey('new-user-device-connection-track'),
                        width: double.infinity,
                        height: 10,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              const ColoredBox(color: Color(0xFFEEF0F4)),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  key: const ValueKey(
                                    'new-user-device-connection-fill',
                                  ),
                                  widthFactor: visualProgress,
                                  heightFactor: 1,
                                  child: const DecoratedBox(
                                    key: ValueKey(
                                      'new-user-device-connection-fill-paint',
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.all(
                                        Radius.circular(99),
                                      ),
                                      gradient: LinearGradient(
                                        colors: [
                                          Color(0xFF4397F7),
                                          Color(0xFFF6B36E),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DeviceNamePanel extends StatelessWidget {
  const _DeviceNamePanel({
    required this.messages,
    required this.deviceName,
    required this.onFinish,
    required this.submitState,
  });

  final FirstUseMessageCatalog messages;
  final TextEditingController deviceName;
  final VoidCallback onFinish;
  final DeviceNamingSubmitState submitState;

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      key: const ValueKey('new-user-device-name-panel'),
      child: Stack(
        children: [
          const Positioned(
            left: 0,
            right: 0,
            top: 42,
            height: 118,
            child: Center(
              child: SizedBox(
                width: 118,
                height: 118,
                child: Center(
                  child: RepaintBoundary(
                    child: MaoqiuButlerOrb(
                      size: 108,
                      animationKeyPrefix: 'new-user-device-naming-orb',
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 176,
            height: 30,
            child: Center(
              child: Text(
                messages.deviceAddedTitle,
                textScaler: _deviceSetupTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.pageTitle,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 213,
            height: 18,
            child: Center(
              child: Text(
                messages.giveDeviceNameHint,
                textScaler: _deviceSetupTextScaler,
                style: const TextStyle(
                  color: PetColors.textWarmMuted,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 259,
            height: 18.85,
            child: Text(
              messages.deviceNameField,
              textScaler: _deviceSetupTextScaler,
              style: const TextStyle(
                color: PetColors.textWarmMuted,
                fontSize: PetTextSize.label,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 294.5,
            height: 53,
            child: DecoratedBox(
              key: const ValueKey('new-user-device-name-frame'),
              decoration: BoxDecoration(
                color: PetColors.surface,
                border: Border.all(color: const Color(0xFFE5E7EB)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: deviceName,
                builder: (context, value, _) => Stack(
                  children: [
                    Positioned.fill(
                      left: 15,
                      right: 15,
                      top: 1,
                      bottom: 1,
                      child: MediaQuery(
                        data: MediaQuery.of(
                          context,
                        ).copyWith(textScaler: _deviceSetupTextScaler),
                        child: TextField(
                          key: const ValueKey('new-user-device-name-input'),
                          controller: deviceName,
                          maxLength: 10,
                          maxLines: 1,
                          // 不要设置 autocorrect/enableSuggestions=false，否则 Android 会把
                          // 输入类型映射成密码变体，小米会强制弹出无法输入中文拼音的安全键盘。
                          keyboardType: TextInputType.text,
                          textAlignVertical: TextAlignVertical.center,
                          cursorColor: const Color(0xFF111827),
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.bodyLarge,
                            height: PetTextHeight.body,
                            fontWeight: PetTextWeight.regular,
                          ),
                          decoration: const InputDecoration(
                            isCollapsed: true,
                            counterText: '',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            contentPadding: EdgeInsets.fromLTRB(
                              0,
                              13.5,
                              78,
                              13.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: value.text.isEmpty ? 15 : 47,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: Text(
                          '${value.text.characters.length}/10',
                          key: const ValueKey('new-user-device-name-count'),
                          textScaler: _deviceSetupTextScaler,
                          style: const TextStyle(
                            color: Color(0xFF4B5563),
                            fontSize: PetTextSize.micro,
                            height: PetTextHeight.fixed,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    if (value.text.isNotEmpty)
                      Positioned(
                        right: 3,
                        top: 4.5,
                        child: GestureDetector(
                          key: const ValueKey('new-user-device-name-clear'),
                          behavior: HitTestBehavior.opaque,
                          onTap: deviceName.clear,
                          child: const SizedBox(
                            width: 44,
                            height: 44,
                            child: Center(
                              child: SizedBox(
                                width: 14,
                                height: 14,
                                child: CustomPaint(
                                  painter: DeviceClearPainter(),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 52,
            child: _DevicePrimaryButton(
              label: switch (submitState) {
                DeviceNamingSubmitState.idle => messages.doneAction,
                DeviceNamingSubmitState.loading => messages.addingAction,
                DeviceNamingSubmitState.success => messages.deviceAddSuccess,
              },
              loading: submitState == DeviceNamingSubmitState.loading,
              success: submitState == DeviceNamingSubmitState.success,
              onTap: submitState == DeviceNamingSubmitState.idle
                  ? onFinish
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _DevicePetPickerOverlay extends StatelessWidget {
  const _DevicePetPickerOverlay({
    required this.messages,
    required this.safeBottom,
    required this.selected,
    required this.primaryPet,
    required this.onClose,
    required this.onSelect,
  });

  /// 备选宠物的**身份值**（落库 / 选中判定 / `ValueKey` 都用它，不译）。
  static const String _secondaryPet = '团团';

  final FirstUseMessageCatalog messages;
  final double safeBottom;
  final String selected;
  final String primaryPet;
  final VoidCallback onClose;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onClose,
              child: const ColoredBox(color: Color(0x5C111827)),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: PetBottomSheetSurface(
              key: const ValueKey('new-user-device-pet-picker'),
              padding: EdgeInsets.fromLTRB(20, 16, 20, 22 + safeBottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    messages.selectBoundPetTitle,
                    textScaler: _deviceSetupTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.section,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 15),
                  _DevicePetChoice(
                    key: const ValueKey('new-user-device-pet-毛球'),
                    name: primaryPet,
                    displayName: primaryPet,
                    selected: selected == primaryPet,
                    onTap: () => onSelect(primaryPet),
                  ),
                  const SizedBox(height: 9),
                  _DevicePetChoice(
                    key: const ValueKey('new-user-device-pet-团团'),
                    name: _secondaryPet,
                    displayName: messages.devicePetSecondaryName,
                    selected: selected == _secondaryPet,
                    onTap: () => onSelect(_secondaryPet),
                  ),
                  const SizedBox(height: 9),
                  NewUserSheetAction(
                    label: messages.cancelAction,
                    muted: true,
                    onTap: onClose,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DevicePetChoice extends StatelessWidget {
  const _DevicePetChoice({
    required this.name,
    required this.displayName,
    required this.selected,
    required this.onTap,
    super.key,
  });

  /// 宠物的**身份值**（选中判定与回传用；可能随语言展示成别的名字）。
  final String name;

  /// 展示名（按语言取；`name` 本身不译）。
  final String displayName;

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          // 2026-11-27 列表选中：白底 + 1.5dp 珊瑚发丝框；
          // 未选中维持白底 + 暖发丝边。几何（64 高 / 圆角 17 / 头像 42）与
          // 行尾勾选标记全部保留。
          color: selected
              ? PetListSelectStyle.face
              : PetFlatButtons.secondaryFace,
          border: selected
              ? PetListSelectStyle.border
              : Border.all(
                  color: PetFlatButtons.secondaryBorder,
                  width: PetFlatButtons.borderWidth,
                ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: PetColors.surface,
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x130F172A),
                    offset: Offset(0, 3),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  PetAssets.petSamoyed,
                  fit: BoxFit.cover,
                  alignment: name == '团团'
                      ? const Alignment(0.6, -0.1)
                      : const Alignment(-0.25, -0.35),
                  cacheWidth: 128,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                displayName,
                textScaler: _deviceSetupTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.body,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
            // 与「命名设备」页同口径（用户口径 2026-10-14）：未选中项不再显示
            // 「›」箭头，只有选中项显示勾选标记。
            if (selected)
              const Text(
                '✓',
                textScaler: _deviceSetupTextScaler,
                style: TextStyle(
                  color: PetColors.coralDeep,
                  fontSize: PetTextSize.cardTitle,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DevicePrimaryButton extends StatelessWidget {
  const _DevicePrimaryButton({
    required this.label,
    required this.onTap,
    this.loading = false,
    this.success = false,
  });

  final String label;
  final VoidCallback? onTap;

  /// 加载态：**显式入参**，不再靠 `label == '正在添加…'` 这种文案比较判定
  /// （文案一旦按语言变，比较就会失配）。
  final bool loading;

  final bool success;

  /// 可见高度（含上下各一条发丝亮边）：三个调用点都把它放在
  /// `height: 52` 的 `Positioned` 里，原实现由这份紧约束撑开，取值不变。
  static const double _visibleHeight = 52;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    // 普通态（单行文案）：材质换成全 App 唯一的珊瑚玻璃胶囊
    // （[PetPrimaryActionButton]，用户口径 2026-10-15）。几何见 [_visibleHeight] 与
    // 原「字号 15 / 白字 w800」，圆角并入规范的 [PetRadius.control]；原实现是裸
    // `GestureDetector`（没有按压缩放），故 `feedback: none` 保留手感。
    if (!loading && !success) {
      return PetPrimaryActionButton(
        key: ValueKey('new-user-device-primary-$label'),
        label: label,
        onTap: onTap,
        height: _visibleHeight,
        fontSize: PetTextSize.cardTitle / PetType.fixedScale,
        feedback: PetPressFeedback.none,
      );
    }
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: GestureDetector(
        key: ValueKey('new-user-device-primary-$label'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: RepaintBoundary(
          child: AnimatedScale(
            scale: success ? 0.985 : 1,
            duration: reducedMotion
                ? Duration.zero
                : const Duration(milliseconds: 180),
            curve: const Cubic(0.22, 0.8, 0.22, 1),
            // 「添加成功」是绿色渐变（不是珊瑚），材质不属于本次珊瑚口径
            // （AGENTS §29/§60：颜色不动），这一段连同 20dp 白圈✓ 与文案原样保留。
            child: success
                ? AnimatedContainer(
                    duration: reducedMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: const Cubic(0.22, 0.8, 0.22, 1),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      // 扁平口径（用户 2026-12）：「添加成功」走共享的扁平
                      // `success` 档——成功绿实底 + 白字，原来那条左右两段渐变与
                      // 它的一层落影下线；几何（52 高 / 圆角 control）、20dp 白圈✓
                      // 与文案一行未动。
                      color: PetFlatButtons.successFace,
                      borderRadius: BorderRadius.circular(PetRadius.control),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: PetColors.surface,
                            shape: BoxShape.circle,
                          ),
                          child: const Text(
                            '✓',
                            textScaler: _deviceSetupTextScaler,
                            style: TextStyle(
                              color: Color(0xFF5D9A70),
                              fontSize: PetTextSize.caption,
                              height: PetTextHeight.fixed,
                              fontWeight: PetTextWeight.heavy,
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          label,
                          textScaler: _deviceSetupTextScaler,
                          style: const TextStyle(
                            color: PetColors.onCoral,
                            fontSize: PetTextSize.cardTitle,
                            height: PetTextHeight.body,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ],
                    ),
                  )
                // 进行中态：内容是「共享白圈 + 文案」的图标行（不是单行文案），按
                // AGENTS §60 保留 `DeviceButtonSpinner` 与「正在添加…」文案，只把原来
                // 那块实色珊瑚底（0xFFE48F79）换成同一个珊瑚玻璃胶囊面。
                : PetAccentCapsuleFace(
                    height: _visibleHeight,
                    depth: 4,
                    radius: PetRadius.control,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const DeviceButtonSpinner(),
                        const SizedBox(width: 7),
                        Text(
                          label,
                          textScaler: _deviceSetupTextScaler,
                          style: const TextStyle(
                            color: PetColors.onCoral,
                            fontSize: PetTextSize.cardTitle,
                            height: PetTextHeight.body,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _DeviceConnectionTypePanel extends StatelessWidget {
  const _DeviceConnectionTypePanel({
    required this.messages,
    required this.onWifi,
    required this.on4g,
  });

  final FirstUseMessageCatalog messages;
  final VoidCallback onWifi;
  final VoidCallback on4g;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('new-user-device-connection-type'),
      height: 470,
      child: Stack(
        children: [
          const Positioned(
            left: 0,
            right: 0,
            top: 42,
            child: Center(
              child: SizedBox(
                width: 118,
                height: 118,
                child: Center(
                  child: RepaintBoundary(
                    child: MaoqiuButlerOrb(
                      size: 108,
                      animationKeyPrefix: 'new-user-device-network-orb',
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 176,
            height: 22.4,
            child: Center(
              child: Text(
                messages.resetThenChooseNetwork,
                textAlign: TextAlign.center,
                textScaler: _deviceSetupTextScaler,
                style: const TextStyle(
                  color: PetColors.textWarmMuted,
                  fontSize: PetTextSize.body,
                  height: PetTextHeight.body,
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 222.390625,
            child: Column(
              children: [
                _NetworkTypeCard(
                  key: const ValueKey('new-user-device-network-wifi'),
                  badge: 'Wi-Fi',
                  title: messages.wifiDeviceTitle,
                  subtitle: messages.wifiDeviceSubtitle,
                  onTap: onWifi,
                ),
                const SizedBox(height: 11),
                _NetworkTypeCard(
                  key: const ValueKey('new-user-device-network-4g'),
                  badge: '4G',
                  title: messages.fourGDeviceTitle,
                  subtitle: messages.fourGDeviceSubtitle,
                  onTap: on4g,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NetworkTypeCard extends StatelessWidget {
  const _NetworkTypeCard({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.onTap,
    super.key,
  });

  final String badge;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$badge $title $subtitle',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          // 2026-10-28 用户口径「两个按钮的高度太高了」——与设备添加流程的网络选择卡
          // 同款，同步 78 → 66。
          height: 66,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            // 扁平口径（用户 2026-12）：白底 + 一条暖发丝描边（次行动档），原来
            // 那层落影下线；几何（78 高 / 圆角 20 / 内衬 12）与图标、文案未动。
            color: PetFlatButtons.secondaryFace,
            border: Border.all(
              color: PetFlatButtons.secondaryBorder,
              width: PetFlatButtons.borderWidth,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              // 2026-10-27 用户口径：「设备扫手机添加里面的 wifi 设备和 4g 设备的图标
              // 换一下」——与设备添加流程那张卡同一枚贴纸（40dp），原来这里 52dp 渐变
              // 底板里用 `CustomPaint` 画的信号图形一并下线。
              // 2026-10-28：与添加设备流程统一到 36（先 40 → 34，再收到 36）。
              SizedBox.square(
                dimension: 36,
                child: PetStickerIcon(
                  badge == 'Wi-Fi'
                      ? PetAssets.deviceAddWifiIcon
                      : PetAssets.deviceAdd4gIcon,
                  size: 36,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      textScaler: _deviceSetupTextScaler,
                      style: const TextStyle(
                        color: PetFlatButtons.secondaryInk,
                        fontSize: PetTextSize.cardTitle,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: _deviceSetupTextScaler,
                      style: const TextStyle(
                        color: PetFlatButtons.softInk,
                        fontSize: PetTextSize.micro,
                        height: PetTextHeight.body,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(
                width: 20,
                height: 20,
                child: Center(
                  child: SizedBox(
                    width: 6,
                    height: 10,
                    child: CustomPaint(painter: _DeviceForwardPainter()),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeviceWifiPanel extends StatelessWidget {
  const _DeviceWifiPanel({
    required this.messages,
    required this.wifiName,
    required this.wifiPassword,
    required this.onOpenWifiPicker,
  });

  final FirstUseMessageCatalog messages;
  final TextEditingController wifiName;
  final TextEditingController wifiPassword;
  final VoidCallback onOpenWifiPicker;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('new-user-device-wifi-panel'),
      height: 692,
      child: Stack(
        children: [
          const Positioned(
            left: 0,
            right: 0,
            top: 42,
            height: 118,
            child: Center(
              child: SizedBox(
                width: 118,
                height: 118,
                child: Center(
                  child: RepaintBoundary(
                    child: MaoqiuButlerOrb(
                      size: 108,
                      animationKeyPrefix: 'new-user-device-wifi-orb',
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 176,
            height: 38.4,
            child: Center(
              child: SizedBox(
                width: 300,
                child: Text(
                  messages.wifiNetworkHint,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  textScaler: _deviceSetupTextScaler,
                  style: const TextStyle(
                    color: PetColors.textWarmMuted,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.body,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 236.375,
            child: DeviceWifiField(
              label: messages.wifiNameField,
              hint: messages.wifiNameHint,
              controller: wifiName,
              keyName: 'name',
              trailingLabel: messages.switchNetworkAction,
              onTrailing: onOpenWifiPicker,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 331.875,
            child: DeviceWifiField(
              label: messages.wifiPasswordField,
              hint: messages.wifiPasswordHint,
              controller: wifiPassword,
              keyName: 'password',
              obscureText: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _DeviceExitConfirmation extends StatelessWidget {
  const _DeviceExitConfirmation({
    required this.messages,
    required this.onCancel,
    required this.onConfirm,
  });

  final FirstUseMessageCatalog messages;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      key: const ValueKey('new-user-device-exit-confirmation'),
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onCancel,
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                child: const ColoredBox(color: Color(0x57372B26)),
              ),
            ),
          ),
          Center(
            child: DeviceExitBoardDialog(
              key: const ValueKey('new-user-device-exit-dialog'),
              title: messages.exitDeviceSetupTitle,
              hint: messages.exitDeviceSetupBody,
              cancelLabel: messages.keepAddingAction,
              confirmLabel: messages.confirmBackAction,
              cancelKey: const ValueKey('new-user-device-exit-cancel'),
              confirmKey: const ValueKey('new-user-device-exit-confirm'),
              onCancel: onCancel,
              onConfirm: onConfirm,
            ),
          ),
        ],
      ),
    );
  }
}

class _WifiNetworkPickerOverlay extends StatelessWidget {
  const _WifiNetworkPickerOverlay({
    required this.messages,
    required this.safeBottom,
    required this.selected,
    required this.onClose,
    required this.onSelect,
  });

  /// 模拟扫描结果：**第一列是 SSID 值**（会写进 Wi-Fi 名称输入框、也是选中判定
  /// 与 `ValueKey` 的依据）——任何语言下都不翻译；**第二列是信号描述文案**，
  /// 按语言经 [_signalLabel] 映射（键与下表逐项对应）。
  static const _networks = <(String, String)>[
    ('毛球的家', '已连接 · 信号良好'),
    ('MaoQiu Home 2.4G', '信号良好'),
    ('客厅网络', '信号较强'),
    ('书房网络', '信号良好'),
    ('MaoQiu Guest', '信号一般'),
    // 5GHz 网络同样可选（2026-11-11 放开限制），只保留中性的频段提示。
    ('HOME-5G', '信号良好 · 5GHz'),
  ];

  static String _signalLabel(FirstUseMessageCatalog messages, String zh) =>
      switch (zh) {
        '已连接 · 信号良好' => messages.wifiSignalConnectedStrong,
        '信号良好' => messages.wifiSignalStrong,
        '信号较强' => messages.wifiSignalGood,
        '信号一般' => messages.wifiSignalFair,
        '信号良好 · 5GHz' => '${messages.wifiSignalStrong} · 5GHz',
        _ => zh,
      };

  final FirstUseMessageCatalog messages;
  final double safeBottom;
  final String selected;
  final VoidCallback onClose;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onClose,
              child: const ColoredBox(color: Color(0x61111827)),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: PetBottomSheetSurface(
              key: const ValueKey('new-user-device-wifi-picker'),
              constraints: const BoxConstraints(maxHeight: 520),
              padding: EdgeInsets.fromLTRB(20, 16, 20, 22 + safeBottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 36,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Text(
                          messages.chooseWifiNetworkTitle,
                          textScaler: _deviceSetupTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.pageTitle,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                        Positioned(
                          right: 0,
                          child: PrototypeDialogCloseButton(
                            semanticLabel: messages.closeSemantic,
                            onPressed: onClose,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Flexible(
                    child: ListView.separated(
                      key: const ValueKey('new-user-device-wifi-list'),
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: _networks.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        final network = _networks[index];
                        final active = network.$1 == selected;
                        return GestureDetector(
                          key: ValueKey(
                            'new-user-device-wifi-network-${network.$1}',
                          ),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onSelect(network.$1),
                          child: Container(
                            height: 58,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              // 2026-11-27 列表选中：白底 + 1.5dp 珊瑚发丝框；
                              // 行尾原有勾选指示器保留，文案不变。
                              color: active
                                  ? PetListSelectStyle.face
                                  : Colors.white,
                              border: active
                                  ? PetListSelectStyle.border
                                  : Border.all(color: const Color(0xFFE5E7EB)),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF2F8FF),
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: const SizedBox(
                                    width: 23,
                                    height: 23,
                                    child: CustomPaint(painter: _WifiPainter()),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        network.$1,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textScaler: _deviceSetupTextScaler,
                                        style: const TextStyle(
                                          color: PetColors.text,
                                          fontSize: PetTextSize.label,
                                          fontWeight: PetTextWeight.heavy,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _signalLabel(messages, network.$2),
                                        textScaler: _deviceSetupTextScaler,
                                        style: const TextStyle(
                                          color: PetColors.textWarmMuted,
                                          fontSize: PetTextSize.micro,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (active)
                                  Container(
                                    width: 20,
                                    height: 20,
                                    alignment: Alignment.center,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF4397F7),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Text(
                                      '✓',
                                      textScaler: _deviceSetupTextScaler,
                                      style: TextStyle(
                                        color: PetColors.onCoral,
                                        fontSize: PetTextSize.caption,
                                        fontWeight: PetTextWeight.heavy,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeviceMethodChevronPainter extends CustomPainter {
  const _DeviceMethodChevronPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(2, size.height * 0.65)
      ..lineTo(size.width / 2, size.height * 0.35)
      ..lineTo(size.width - 2, size.height * 0.65);
    canvas.drawPath(
      path,
      Paint()
        ..color = PetColors.coralDeep
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DeviceRefreshPainter extends CustomPainter {
  const _DeviceRefreshPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = PetColors.coralDeep
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final rect = Rect.fromLTWH(2.2, 2.2, size.width - 4.4, size.height - 4.4);
    canvas.drawArc(rect, -math.pi * 0.15, math.pi * 1.55, false, paint);
    final tip = Offset(2.25, size.height * 0.43);
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(tip.dx, tip.dy - 4)
        ..lineTo(tip.dx + 4, tip.dy),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BluetoothRingsPainter extends CustomPainter {
  const _BluetoothRingsPainter({
    required this.searching,
    required this.pulseProgress,
  });

  final bool searching;
  final double pulseProgress;

  @override
  void paint(Canvas canvas, Size size) {
    // 没在搜索时（扫描失败态）不冒脉冲：用户口径 2026-10-13「没开蓝牙，毛小球应该
    // 没有那种波动效果」。此前 `searching` 只被 `shouldRepaint` 读、paint 里一律画环，
    // 于是失败态仍在扩散。
    if (!searching) return;
    final center = size.center(Offset.zero);
    _drawPulse(canvas, center, pulseProgress);
    _drawPulse(canvas, center, (pulseProgress - 0.4667) % 1);
  }

  void _drawPulse(Canvas canvas, Offset center, double progress) {
    final normalized = progress < 0 ? progress + 1 : progress;
    final radius = ui.lerpDouble(54.7, 117.8, normalized)!;
    final alpha = ((1 - normalized) * 0.23 * 255).round();
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Color.fromARGB(alpha, 242, 119, 108)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _BluetoothRingsPainter oldDelegate) {
    return searching != oldDelegate.searching ||
        pulseProgress != oldDelegate.pulseProgress;
  }
}

class _WifiPainter extends CustomPainter {
  const _WifiPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = const Color(0xFF4397F7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(4, 8)
        ..cubicTo(8, 4, 16, 4, 20, 8)
        ..moveTo(7, 12)
        ..cubicTo(10, 9, 14, 9, 17, 12)
        ..moveTo(10, 16)
        ..cubicTo(11, 15, 13, 15, 14, 16),
      paint,
    );
    canvas.drawCircle(
      const Offset(12, 20),
      0.8,
      Paint()..color = const Color(0xFF4397F7),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DeviceForwardPainter extends CustomPainter {
  const _DeviceForwardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF4397F7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(0.75, 0.75)
        ..lineTo(size.width - 0.75, size.height / 2)
        ..lineTo(0.75, size.height - 0.75),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _NearbySignalPainter extends CustomPainter {
  const _NearbySignalPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = PetColors.coralDeep
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    final center = Offset(size.width / 2, size.height / 2 + 1);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 6.5),
      math.pi * 1.12,
      math.pi * 0.76,
      false,
      paint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 3.6),
      math.pi * 1.12,
      math.pi * 0.76,
      false,
      paint,
    );
    canvas.drawCircle(
      Offset(center.dx, center.dy + 3.3),
      1.2,
      Paint()..color = PetColors.coralDeep,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
