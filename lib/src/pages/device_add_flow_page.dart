import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_client.dart';
import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../device/ble_device_scanner.dart';
import '../device/device_add_flow_controller_notifier.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../app/providers/app_providers.dart';
import '../data/content_safety.dart';
import '../home/home_models.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_app_background.dart';
import 'device_add_flow_bluetooth.dart';
import 'device_add_flow_connection.dart';
import 'device_add_flow_naming.dart';
import 'device_add_flow_network.dart';
import 'device_add_flow_phone_qr.dart';
import 'device_add_flow_scan.dart';
import 'device_add_flow_wifi.dart';
import 'device_add_flow_widgets.dart';
import '../theme/pet_tokens.dart';

typedef _DeviceAddFlowView = ({
  DeviceAddStep step,
  bool wifiConfigSending,
  bool binding,
  bool polling,
  double provisionProgress,
  bool connectionFailed,
  DeviceWifiPickerData wifiNetworkPickerData,
  bool bleScanning,
  List<DeviceAddBleCandidate> bleCandidates,
  BleScannerFailure? bleFailure,
  DeviceBindCode? bindCode,
  bool bindCodeExpired,
  bool bindCodeLoading,
  String? phoneQrPayload,
  bool phoneQrRegionPending,
  List<HomePet> pets,
  bool petsLoading,
  bool petsLoaded,
  String? selectedPetId,
  DeviceType deviceType,
  bool scanHomeMethodsExpanded,
});

class DeviceAddFlowPage extends ConsumerStatefulWidget {
  const DeviceAddFlowPage({this.onLicenseDetected, super.key});

  /// Called when a device QR code is successfully decoded.
  ///
  /// Backend/license verification is not implemented yet; this callback
  /// exposes the raw payload for the upcoming API integration.
  final ValueChanged<String>? onLicenseDetected;

  @override
  ConsumerState<DeviceAddFlowPage> createState() => _DeviceAddFlowPageState();
}

class _DeviceAddFlowPageState extends ConsumerState<DeviceAddFlowPage>
    with TickerProviderStateMixin {
  late final AnimationController _scanController;
  late final AnimationController _floatController;
  late final AnimationController _pulseController;
  late final TextEditingController _wifiName;
  late final TextEditingController _wifiPassword;
  late final TextEditingController _deviceName;
  bool _exitConfirmationOpen = false;

  /// 扫码首页：相机权限是否被拒（由 `DeviceAddScanHomePanel` 回调上来）。
  ///
  /// 只影响**页头与状态栏的深色档**：有权限时页头透明压在相机上、用暖白字；
  /// 没权限时页面铺的是草坪插画底、用深墨字（2026-11-20）。
  bool _scanCameraDenied = false;

  bool _wifiNetworkPickerOpen = false;

  /// 当前正在计时的内层步骤 pageId（wifi / 扫码 / 连接 / 命名）。
  String? _trackedStepPageId;

  late final AnalyticsClient _analytics;

  /// 命名页自动生成名称的最近一次取值：用来区分「还是自动名」与「用户手改过」。
  String? _autoDeviceName;

  /// 用户是否手动改过设备名；手改后不再被宠物切换覆盖。
  bool _deviceNameEdited = false;

  /// 正在程序化写入自动名（避免被当成用户编辑）。
  bool _applyingAutoDeviceName = false;

  DeviceAddFlowControllerNotifier get _flow =>
      ref.read(deviceAddFlowStateProvider.notifier);

  @override
  void initState() {
    super.initState();
    _analytics = ref.read(analyticsClientProvider);
    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1850),
    );
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1850),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _wifiName = TextEditingController();
    _wifiPassword = TextEditingController();
    // 命名页输入框预填默认设备名（用户口径 2026-10-12：原来是空白，用户得自己从零输入）。
    // 文案走目录，`initState` 里用 `ref.read`（与建档流程的默认宠物名同款做法）。
    _deviceName = TextEditingController(
      text: ref.read(deviceMessagesProvider).addFlowDefaultDeviceName,
    );
    _autoDeviceName = _deviceName.text;
    _deviceName.addListener(_handleDeviceNameChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disable = MediaQuery.disableAnimationsOf(context);
    if (disable) {
      _scanController
        ..stop()
        ..value = 0.52;
      _floatController
        ..stop()
        ..value = 0.35;
      _pulseController
        ..stop()
        ..value = 0.5;
      return;
    }
    if (!_scanController.isAnimating) {
      unawaited(_scanController.repeat(reverse: true));
    }
    if (!_floatController.isAnimating) {
      unawaited(_floatController.repeat(reverse: true));
    }
    if (!_pulseController.isAnimating) {
      unawaited(_pulseController.repeat());
    }
  }

  /// 环境动效（扫描/浮动/脉冲）的启停。
  ///
  /// 退出确认浮层是**整屏** `BackdropFilter(sigma 5)`（见
  /// `DeviceAddExitConfirmationOverlay`），与这三个逐帧动画同处一棵渲染树：
  /// 不停的话浮层停留期间同一图层每帧被弄脏 → 整屏高斯模糊每帧重算
  /// （这是全 App 最贵的绘制原语）。浮层下这些动画本就不可见，故统一在此暂停、
  /// 关闭后按原节律恢复（时长/曲线/中间帧语义不变）。
  void _syncAmbientAnimations() {
    if (!mounted) return;
    // `disableAnimations` 分支的固定取值由 `didChangeDependencies` 负责，
    // 这里不得把控制器重新拉起来。
    if (MediaQuery.disableAnimationsOf(context)) return;
    if (_exitConfirmationOpen) {
      _scanController.stop();
      _floatController.stop();
      _pulseController.stop();
      return;
    }
    if (!_scanController.isAnimating) {
      unawaited(_scanController.repeat(reverse: true));
    }
    if (!_floatController.isAnimating) {
      unawaited(_floatController.repeat(reverse: true));
    }
    if (!_pulseController.isAnimating) {
      unawaited(_pulseController.repeat());
    }
  }

  /// 退出确认浮层的开关（三处调用点共用，保证动效暂停/恢复不被漏掉）。
  void _setExitConfirmationOpen(bool open) {
    if (_exitConfirmationOpen == open) return;
    setState(() => _exitConfirmationOpen = open);
    _syncAmbientAnimations();
  }

  @override
  void dispose() {
    final String? stepPageId = _trackedStepPageId;
    if (stepPageId != null) {
      _analytics.pageLeave(stepPageId, leave: 'back');
      _trackedStepPageId = null;
    }
    _scanController.dispose();
    _floatController.dispose();
    _pulseController.dispose();
    _wifiName.dispose();
    _wifiPassword.dispose();
    _deviceName.dispose();
    super.dispose();
  }

  /// 添加设备流程内的步骤曝光：wifi / 扫码 / 连接 / 命名各自是一段独立页面，
  /// 只靠外层 `device.add_flow` 会把用户停在失败页的时间全算到流程首页。
  ///
  /// 扫码首页与搜索/选择联网方式仍归外层 `device.add_flow`，不重复上报。
  void _trackStepChange(DeviceAddStep step) {
    final String? next = _stepPageId(step);
    final String? previous = _trackedStepPageId;
    if (previous == next) return;
    if (previous != null) {
      _analytics.pageLeave(previous, leave: 'push');
    }
    _trackedStepPageId = next;
    if (next != null) {
      _analytics.pageView(
        next,
        entry: 'push',
        flowId: AnalyticsFlowId.deviceAdd,
      );
    }
  }

  /// 步骤 → 内层 pageId；不单独登记的步骤返回 null（计入外层流程页）。
  String? _stepPageId(DeviceAddStep step) => switch (step) {
    DeviceAddStep.wifiConfig => AnalyticsPageId.deviceWifiConfig,
    DeviceAddStep.phoneQr => AnalyticsPageId.devicePhoneQr,
    DeviceAddStep.connecting => AnalyticsPageId.deviceConnecting,
    DeviceAddStep.naming => AnalyticsPageId.deviceNaming,
    DeviceAddStep.scanHome ||
    DeviceAddStep.bluetoothSearching ||
    DeviceAddStep.connectionType => null,
  };

  /// 分步标题：`DeviceAddStep` 是页面层枚举，映射留在页面里（值不动），
  /// 展示文案按当前语言从词表取。
  String _titleFor(DeviceAddStep step, DeviceMessageCatalog messages) =>
      switch (step) {
        DeviceAddStep.scanHome => messages.addDeviceLabel,
        DeviceAddStep.bluetoothSearching =>
          messages.addDeviceStepBluetoothSearchingTitle,
        DeviceAddStep.connectionType =>
          messages.addDeviceStepConnectionTypeTitle,
        DeviceAddStep.wifiConfig => messages.addDeviceStepWifiConfigTitle,
        DeviceAddStep.phoneQr => messages.addDeviceStepPhoneQrTitle,
        DeviceAddStep.connecting => messages.addDeviceStepConnectingTitle,
        DeviceAddStep.naming => messages.addDeviceStepNamingTitle,
      };

  void _handleBack() {
    if (_exitConfirmationOpen) {
      _setExitConfirmationOpen(false);
      return;
    }
    if (_wifiNetworkPickerOpen) {
      _closeWifiNetworkPicker();
      return;
    }
    // 2026-10-27 用户口径：「从选择联网方式页面返回，应该是展开底部的弹窗的状态，
    // 而不是自动关闭」——这一步不是「退出添加」，而是退一步回扫码首页；面板的展开态
    // 由流程状态保留（`scanHomeMethodsExpanded`），回来就是展开的样子。
    if (ref.read(deviceAddFlowStateProvider).step ==
        DeviceAddStep.connectionType) {
      FocusScope.of(context).unfocus();
      _flow.cancelAddAndReturnToScanHome();
      return;
    }
    if (_flow.previousStep == null) {
      Navigator.of(context).pop();
      return;
    }
    FocusScope.of(context).unfocus();
    _setExitConfirmationOpen(true);
  }

  void _confirmExit() {
    _setExitConfirmationOpen(false);
    _wifiName.clear();
    _wifiPassword.clear();
    _deviceName.clear();
    // 输入框已清空，自动名的「上一次取值」也要一起复位：否则再次添加同类设备时
    // `_syncAutoDeviceName` 会因为自动名没变而提前返回，命名页停在空白（2026-12-02
    // 用户反馈：没有宠物时添加项圈，默认名没有出现）。
    _autoDeviceName = null;
    _deviceNameEdited = false;
    _flow.cancelAddAndReturnToScanHome();
  }

  void _showToast(String message) {
    showFurballToast(context, message: message);
  }

  /// 添加方式分流分母（04-A §14 `method_select`）。
  void _trackMethod(String method) {
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.methodSelect,
          etype: AnalyticsEtype.click,
          pageId: AnalyticsPageId.deviceAddFlow,
          flowId: AnalyticsFlowId.deviceAdd,
          params: <String, Object?>{'method': method},
        );
  }

  void _startBluetooth() {
    _trackMethod('ble');
    unawaited(_flow.startBluetoothScan());
  }

  void _selectBleDevice(DeviceAddBleCandidate candidate) {
    final opensPicker = _flow.selectBleDevice(candidate);
    if (opensPicker && mounted) {
      setState(() => _wifiNetworkPickerOpen = true);
    }
  }

  void _handleLicenseDetected(String license) {
    _flow.setLicense(license);
    widget.onLicenseDetected?.call(license);
  }

  void _continueFromLicense() {
    unawaited(_flow.continueFromLicense());
  }

  void _loadPets() {
    unawaited(_flow.loadPets());
  }

  void _submitBinding() {
    FocusScope.of(context).unfocus();
    final name = _deviceName.text.trim();
    // 设备名称是公开展示的 UGC：命中内容安全词库时不提交（不发请求）。
    // 词库与宠物昵称 / 专属形象名字同一份（`data/content_safety.dart`）；
    // 服务端 `device_rpc` 会用同一套词表独立判定。
    if (shortNameContainsSensitive(name)) {
      _showToast(ref.read(deviceMessagesProvider).deviceNameSensitive);
      return;
    }
    unawaited(_flow.submitBinding(name: name));
  }

  void _openPhoneQrNetworkChoice() {
    _trackMethod('phone_qr');
    _flow.openPhoneQrNetworkChoice();
  }

  void _selectWifiNetworkType() {
    _trackMethod('wifi');
    _flow.selectWifiNetworkType();
  }

  void _select4gNetworkType() {
    _flow.select4gNetworkType();
  }

  void _openWifiNetworkPicker() {
    FocusScope.of(context).unfocus();
    final flow = ref.read(deviceAddFlowStateProvider);
    final remoteId = flow.selectedBleRemoteId;
    final started =
        flow.wifiConfigBackStep == DeviceAddStep.bluetoothSearching &&
            remoteId != null
        ? _flow.requestDeviceWifiNetworks(remoteId)
        : _flow.scanPhoneWifiNetworks();
    if (started && mounted) {
      setState(() => _wifiNetworkPickerOpen = true);
    }
  }

  void _closeWifiNetworkPicker() {
    _flow.cancelWifiScan();
    setState(() => _wifiNetworkPickerOpen = false);
  }

  void _selectWifiNetwork(String network) {
    FocusScope.of(context).unfocus();
    _flow.cancelWifiScan();
    setState(() {
      _wifiName.text = network;
      _wifiName.selection = TextSelection.collapsed(offset: network.length);
      _wifiNetworkPickerOpen = false;
    });
  }

  void _handleWifiConfigComplete() {
    _flow.handleWifiConfigComplete(
      ssid: _wifiName.text.trim(),
      password: _wifiPassword.text,
    );
  }

  void _handleDeviceScanned() {
    unawaited(_flow.handleDeviceScanned());
  }

  /// 用户手改设备名时记下来：之后切换宠物不再覆盖用户输入。
  void _handleDeviceNameChanged() {
    if (_applyingAutoDeviceName) return;
    final text = _deviceName.text;
    if (text == _autoDeviceName) {
      _deviceNameEdited = false;
      return;
    }
    // 清空视为「还没起名」，允许下一次自动命名补上。
    _deviceNameEdited = text.trim().isNotEmpty;
  }

  /// 当前状态下的自动设备名：项圈按「绑定宠物」生成，其余设备沿用通用默认名。
  String _autoNameFor(DeviceAddFlowState state) {
    final messages = ref.read(deviceMessagesProvider);
    if (state.deviceType != DeviceType.collar) {
      return messages.addFlowDefaultDeviceName;
    }
    final pet = _selectedPet(state.pets, state.selectedPetId);
    if (pet == null) return messages.addFlowDefaultCollarName;
    return messages.addFlowCollarNameForPet(pet.name);
  }

  /// 同步命名页输入框：还没手改（或已清空）时写入自动名，手改过则保持原样。
  void _syncAutoDeviceName(DeviceAddFlowState state) {
    final autoName = _autoNameFor(state);
    if (autoName == _autoDeviceName) return;
    final canApply = !_deviceNameEdited || _deviceName.text.trim().isEmpty;
    _autoDeviceName = autoName;
    if (!canApply) return;
    _applyingAutoDeviceName = true;
    _deviceName.value = TextEditingValue(
      text: autoName,
      selection: TextSelection.collapsed(offset: autoName.length),
    );
    _applyingAutoDeviceName = false;
  }

  /// 把流程状态收口成宿主页消费的结果。
  DeviceAddFlowResult _resultFor(DeviceAddFlowState state) =>
      const DeviceAddFlowResult(added: true);

  /// 找出本次绑定选中的宠物：告警卡片主视觉用它（项圈未绑宠物时为 null）。
  HomePet? _selectedPet(List<HomePet> pets, String? petId) {
    if (petId == null) return null;
    for (final pet in pets) {
      if (pet.petId == petId) return pet;
    }
    return null;
  }

  void _retryConnection() {
    if (ref.read(deviceAddFlowStateProvider).polling) return;
    // 进度条现在跟真实里程碑走，重试就是重新下发一次 Wi-Fi 参数。
    _handleWifiConfigComplete();
  }

  /// 连接页失败态的重试（手机扫码配网等服务端确认超时）：重新等设备上报一次。
  void _retryDeviceConnection() {
    if (ref.read(deviceAddFlowStateProvider).polling) return;
    unawaited(_flow.retryDeviceConnection());
  }

  @override
  Widget build(BuildContext context) {
    final flow = ref.watch(
      deviceAddFlowStateProvider.select(
        (s) => (
          step: s.step,
          wifiConfigSending: s.wifiConfigSending,
          binding: s.binding,
          polling: s.polling,
          provisionProgress: s.provisionProgress,
          connectionFailed: s.connectionFailed,
          wifiNetworkPickerData: s.wifiNetworkPickerData,
          bleScanning: s.bleScanning,
          bleCandidates: s.bleCandidates,
          bleFailure: s.bleFailure,
          bindCode: s.bindCode,
          bindCodeExpired: s.bindCodeExpired,
          bindCodeLoading: s.bindCodeLoading,
          phoneQrPayload: s.phoneQrPayload,
          phoneQrRegionPending: s.phoneQrRegionPending,
          pets: s.pets,
          petsLoading: s.petsLoading,
          petsLoaded: s.petsLoaded,
          selectedPetId: s.selectedPetId,
          deviceType: s.deviceType,
          scanHomeMethodsExpanded: s.scanHomeMethodsExpanded,
        ),
      ),
    );
    ref.listen<DeviceAddFlowState>(deviceAddFlowStateProvider, (
      previous,
      next,
    ) {
      if (previous != null && previous.step != next.step) {
        _trackStepChange(next.step);
      }
      if (next.noticeSequence != (previous?.noticeSequence ?? 0) &&
          next.notice != null) {
        _showToast(next.notice!.message);
      }
      // 命名页自动名称：进入命名页、确认设备是项圈、换了绑定宠物时同步
      // （用户手改过的名字不覆盖）。
      if (next.step == DeviceAddStep.naming &&
          (previous?.step != DeviceAddStep.naming ||
              previous?.deviceType != next.deviceType ||
              previous?.selectedPetId != next.selectedPetId)) {
        _syncAutoDeviceName(next);
      }
      if (next.popSequence != (previous?.popSequence ?? 0)) {
        Navigator.of(context).pop(_resultFor(next));
      }
      // 连接页进度条由 `flow.provisionProgress` 单点驱动：蓝牙配网跟设备真实里程碑，
      // 手机扫码跟「已等待时长」渐近到 99%（controller 的 `_startPhoneQrProgress`），
      // 不再需要进入/离开页面时重置动画。
    });

    // 只读安全区：用 `paddingOf` 取 aspect，键盘/亮度/字号变化不再重建本页，
    // 取值与 `MediaQuery.of(context).padding` 完全相同。
    final safePadding = MediaQuery.paddingOf(context);
    final safeTop = safePadding.top;
    final safeBottom = safePadding.bottom;
    final messages = ref.watch(deviceMessagesProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFFF5F8FC),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: PopScope(
        canPop: flow.step == DeviceAddStep.scanHome,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          _handleBack();
        },
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          backgroundColor: const Color(0xFFF5F6F8),
          body: LayoutBuilder(
            builder: (context, viewport) {
              final pageWidth = math.min(
                viewport.maxWidth,
                PetLayout.contentMaxWidth,
              );
              return Center(
                child: SizedBox(
                  width: pageWidth,
                  height: viewport.maxHeight,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      final height = constraints.maxHeight;
                      final isScanHome = flow.step == DeviceAddStep.scanHome;
                      final contentHeight = math.max(
                        height,
                        isScanHome ? height : safeTop + 760 + safeBottom,
                      );
                      return Stack(
                        children: [
                          if (!isScanHome)
                            const Positioned.fill(
                              // 2026-11-09 用户口径（逐字）：「命名设备页面的页面背景
                              // 怎么不是统一的页面背景」——「命名」这一步原先单独铺了
                              // 一层暖粉纯色（`0xFFFFF5F2`），与其它步骤 / 全 App 的
                              // 「草坪插画 + 高斯模糊 + 暖白蒙层」不一致；这里去掉特例，
                              // 整条添加设备流程（扫码首页除外，那是相机黑底）共用
                              // 同一张页底。
                              child: PetAppBackground(),
                            ),
                          if (isScanHome) ...[
                            // 页面背景：**没权限时**透出（相机不挂）；有权限时被全屏相机
                            // 覆盖，读起来仍是「透明页头压在相机上 + 框外压暗」的扫码页。
                            const Positioned.fill(child: PetAppBackground()),
                            Positioned.fill(
                              child: AnnotatedRegion<SystemUiOverlayStyle>(
                                // 有权限：相机全屏、框外压暗，状态栏用浅色图标；
                                // 没权限：草坪插画底，状态栏与导航栏都改深色档。
                                value: _scanCameraDenied
                                    ? const SystemUiOverlayStyle(
                                        statusBarColor: Colors.transparent,
                                        statusBarIconBrightness:
                                            Brightness.dark,
                                        statusBarBrightness: Brightness.light,
                                        systemNavigationBarColor: Color(
                                          0xFFF5F8FC,
                                        ),
                                        systemNavigationBarIconBrightness:
                                            Brightness.dark,
                                      )
                                    : const SystemUiOverlayStyle(
                                        statusBarColor: Colors.transparent,
                                        statusBarIconBrightness:
                                            Brightness.light,
                                        statusBarBrightness: Brightness.dark,
                                        systemNavigationBarColor: Color(
                                          0xFF000000,
                                        ),
                                        systemNavigationBarIconBrightness:
                                            Brightness.light,
                                      ),
                                child: DeviceAddScanHomePanel(
                                  scanAnimation: _scanController,
                                  safeBottom: safeBottom,
                                  otherMethodsExpanded:
                                      flow.scanHomeMethodsExpanded,
                                  onToggleOtherMethods:
                                      _flow.toggleScanHomeMethods,
                                  onBluetooth: _startBluetooth,
                                  onPhoneQr: _openPhoneQrNetworkChoice,
                                  onLicenseDetected: _handleLicenseDetected,
                                  onContinue: _continueFromLicense,
                                  onCameraPermissionDeniedChanged: (denied) {
                                    if (_scanCameraDenied == denied) return;
                                    setState(() => _scanCameraDenied = denied);
                                  },
                                ),
                              ),
                            ),
                            Positioned(
                              left: 20,
                              right: 20,
                              // 2026-11-17 用户口径（逐字）：「所有的标题和顶部的间距
                              // 应该是一样的」——这条 44dp 页头原先贴 `safeTop + 6`，
                              // 标题中心比 76dp 页头的 38dp 中线高 10dp；按标准页头
                              // 中线重新落位（(76 - 44) / 2 = 16），页头高度与返回键版位不变。
                              top:
                                  safeTop +
                                  (PetSizes.pageHeaderHeight - 44) / 2,
                              height: 44,
                              // 透明页头：有权限时压在相机上（暖白字），没权限时
                              // 压在页面背景上（深墨字）。
                              child: DeviceAddHeader(
                                title: _titleFor(flow.step, messages),
                                onBack: _handleBack,
                                dark: !_scanCameraDenied,
                              ),
                            ),
                          ] else
                            SingleChildScrollView(
                              padding: EdgeInsets.zero,
                              physics: const ClampingScrollPhysics(),
                              child: SizedBox(
                                width: width,
                                height: contentHeight,
                                child: Stack(
                                  children: [
                                    Positioned(
                                      left: 20,
                                      right: 20,
                                      // 与扫码首页那条页头同一条中线（见上）。
                                      top:
                                          safeTop +
                                          (PetSizes.pageHeaderHeight - 44) / 2,
                                      height: 44,
                                      child: DeviceAddHeader(
                                        title: _titleFor(flow.step, messages),
                                        onBack: _handleBack,
                                      ),
                                    ),
                                    Positioned(
                                      left: 20,
                                      right: 20,
                                      top: safeTop + 89,
                                      bottom: 20 + safeBottom,
                                      child: _buildStepPanel(flow, messages),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (flow.step == DeviceAddStep.wifiConfig)
                            Positioned(
                              left: 20,
                              right: 20,
                              bottom: 20 + safeBottom,
                              height: 52,
                              child: DeviceAddPrimaryButton(
                                label: flow.wifiConfigSending
                                    ? messages.addFlowWifiSendingLabel
                                    : messages.addFlowWifiDoneLabel,
                                onTap: flow.wifiConfigSending
                                    ? null
                                    : _handleWifiConfigComplete,
                              ),
                            ),
                          if (flow.step == DeviceAddStep.phoneQr)
                            Positioned(
                              left: 20,
                              right: 20,
                              bottom: 20 + safeBottom,
                              height: 52,
                              child: DeviceAddPrimaryButton(
                                label: messages.addFlowDeviceScannedLabel,
                                onTap: _handleDeviceScanned,
                              ),
                            ),
                          if (flow.step == DeviceAddStep.naming)
                            Positioned(
                              left: 20,
                              right: 20,
                              bottom: 20 + safeBottom,
                              // 高度与 `deviceAddNamingFooterReserve` 同源：命名页的
                              // 宠物卡按同一数值在底部让位，避免遮挡最后一只宠物。
                              height: deviceAddNamingPrimaryButtonHeight,
                              child: DeviceAddPrimaryButton(
                                // 2026-11-25 用户口径（逐字）：「命名设备页面，点击
                                // 底部的完成按钮，按钮不要变样式和文案」——绑定中
                                // 不再把按钮换成「绑定中…」、也不再切成米白禁用态：
                                // 按钮恒为「完成」且保持常态珊瑚底。重复点击由
                                // `submitBinding` 内部的 `state.binding` 守卫挡掉
                                //（见 `device_add_flow_controller_notifier.dart`）。
                                // 输入框 / 宠物卡的绑定期禁用（`flow.binding`）保持不动。
                                label: messages.doneLabel,
                                onTap: _submitBinding,
                              ),
                            ),
                          if (flow.step == DeviceAddStep.connecting &&
                              !flow.polling &&
                              (flow.provisionProgress >= 1 ||
                                  flow.connectionFailed))
                            Positioned(
                              left: 20,
                              right: 20,
                              bottom: 20 + safeBottom,
                              height: 52,
                              child: DeviceAddPrimaryButton(
                                label: messages.addFlowRetryNowLabel,
                                // 两条重试路径：蓝牙配网的进度到顶后重发 Wi-Fi 参数；
                                // 手机扫码配网的失败态重新等设备上报（用户口径 2026-10-10）。
                                onTap: flow.connectionFailed
                                    ? _retryDeviceConnection
                                    : _retryConnection,
                              ),
                            ),
                          if (_exitConfirmationOpen)
                            DeviceAddExitConfirmationOverlay(
                              messages: messages,
                              onCancel: () => _setExitConfirmationOpen(false),
                              onConfirm: _confirmExit,
                            ),
                          if (_wifiNetworkPickerOpen)
                            DeviceAddWifiNetworkPickerOverlay(
                              safeBottom: safeBottom,
                              selected: _wifiName.text.trim(),
                              data: flow.wifiNetworkPickerData,
                              onClose: _closeWifiNetworkPicker,
                              onSelect: _selectWifiNetwork,
                            ),
                        ],
                      );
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

  Widget _buildStepPanel(
    _DeviceAddFlowView flow,
    DeviceMessageCatalog messages,
  ) {
    return switch (flow.step) {
      DeviceAddStep.bluetoothSearching => DeviceAddBluetoothPanel(
        floatAnimation: _floatController,
        pulseAnimation: _pulseController,
        scanning: flow.bleScanning,
        candidates: flow.bleCandidates,
        failure: flow.bleFailure,
        onRetry: _startBluetooth,
        onSelect: _selectBleDevice,
      ),
      DeviceAddStep.connectionType => DeviceAddNetworkChoicePanel(
        onWifi: _selectWifiNetworkType,
        on4g: _select4gNetworkType,
      ),
      DeviceAddStep.wifiConfig => DeviceAddWifiConfigPanel(
        wifiName: _wifiName,
        wifiPassword: _wifiPassword,
        onOpenWifiPicker: _openWifiNetworkPicker,
      ),
      DeviceAddStep.phoneQr => Consumer(
        // 倒计时字段每秒写入一次（绑定码 10 分钟有效期 = 上界 600 次）：
        // 只让它重建这张二维码卡，不再带动整页向导树（二维码/WiFi 选择器/
        // BLE 候选/宠物选择/步骤条）按 1Hz 重建。`expired` 仍在页面 record 里，
        // 归零那一次仍会正常刷新为「已过期」。与 auth_page 验证码倒计时同款手法。
        builder: (context, ref, _) => DeviceAddPhoneQrPanel(
          data: flow.phoneQrPayload,
          remainingSeconds: ref.watch(
            deviceAddFlowStateProvider.select(
              (s) => s.bindCodeRemainingSeconds,
            ),
          ),
          expired: flow.bindCodeExpired,
          // Wi-Fi 设备要等安装地区解析完成，二维码内容才算稳定：这段等待与
          // 「绑定码加载中」一样按加载态展示，不能先闪一帧「生成失败」。
          loading: flow.bindCodeLoading || flow.phoneQrRegionPending,
          messages: messages,
          onRefresh: _flow.allocateBindCode,
        ),
      ),
      DeviceAddStep.connecting => DeviceAddConnectionPanel(
        progress: flow.provisionProgress,
        // 进度条在连接页全程显示：补满 100% 后仍留满格直到跳命名页，
        // 不再用 `provisionProgress >= 1` 把它整条藏掉（用户口径 2026-10-12：
        // 收尾补满 100% 反而让连接页「没有进度条了」）。
        messages: messages,
        failed: flow.connectionFailed,
        // 失败说明按链路取：手机扫码配网（手里有绑码）提示检查手机网络；
        // 扫机身二维码（没有绑码）等的是设备自己联网，提示确认设备在线（用户口径 2026-10-12）。
        failureHint: flow.bindCode == null
            ? messages.addFlowDeviceConnectionFailedHint
            : null,
      ),
      DeviceAddStep.naming => DeviceAddDeviceNamePanel(
        controller: _deviceName,
        binding: flow.binding,
        deviceType: flow.deviceType,
        pets: flow.pets,
        petsLoading: flow.petsLoading,
        petsLoaded: flow.petsLoaded,
        selectedPetId: flow.selectedPetId,
        onSelectPet: _flow.selectPet,
        onRetryPets: _loadPets,
        messages: messages,
      ),
      DeviceAddStep.scanHome => const SizedBox.shrink(),
    };
  }
}
