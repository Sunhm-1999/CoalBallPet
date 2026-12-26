import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../config/app_log.dart';
import '../device/ble_device_scanner.dart';
import '../device/device_models.dart';
import '../device/device_provision_region.dart';
import '../device/device_repository.dart';
import '../device/ble_wifi_provisioner.dart';
import '../first_use/first_use_messages.dart';
import '../protocol/wifi_provision_qr.dart';
import 'new_user_device_setup_types.dart';

final deviceSetupFlowStateProvider = NotifierProvider.autoDispose
    .family<
      DeviceSetupFlowControllerNotifier,
      DeviceSetupFlowState,
      (Object, DeviceSetupFlowArgs)
    >((key) => DeviceSetupFlowControllerNotifier(key.$2));

final class DeviceSetupFlowControllerNotifier
    extends Notifier<DeviceSetupFlowState> {
  DeviceSetupFlowControllerNotifier(this.args);

  final DeviceSetupFlowArgs args;

  Timer? _bindCodeCountdownTimer;
  Timer? _finishTimer;
  BleScanSession? _bleScanSession;
  int _pollGeneration = 0;
  int _regionGeneration = 0;
  int _noticeSequence = 0;
  int _popSequence = 0;
  bool _disposed = false;

  DeviceRepository get _repository =>
      ref.read(deviceRepositoryProvider) ?? const PreviewDeviceRepository();

  DateTime Function() get _now => ref.read(appClockProvider);

  /// 提示文案目录：本 Notifier 产出的是**用户可见 toast**，按当前语言取。
  ///
  /// 走 `ref.read` 而不是往 [DeviceSetupFlowArgs] 里塞一份：family 键
  /// （`DeviceSetupFlowArgs`）保持只有 `primaryPet`，语言切换时由 `ref.read`
  /// 取到最新目录，不必让作用域重建。
  FirstUseMessageCatalog get _messages => ref.read(firstUseMessagesProvider);

  @override
  DeviceSetupFlowState build() {
    ref.onDispose(() {
      _disposed = true;
      _pollGeneration += 1;
      _regionGeneration += 1;
      _cancelTimers();
      _finishTimer?.cancel();
    });
    return DeviceSetupFlowState.initial(args.primaryPet);
  }

  void handleLicenseDetected(String license) {
    appLog('[DEVICE_QR_SCAN] 识别到设备二维码：$license');
    state = state.copyWith(license: license);
  }

  /// 「蓝牙添加」：起一次**真实** BLE 扫描。
  ///
  /// 早期这里是 `Timer(1500 毫秒)` 造一台假设备（写死 `MQ-Feed 2026`）。现在与
  /// 「添加设备」页共用同一个扫描器：扫到第一台就停在「发现附近设备」，扫不到
  /// 就**一直保持扫描中**（不超时、不假造设备），扫描起不来则如实报错并可重试。
  void beginBluetoothSearch() {
    _cancelTimers();
    appLog('[DEVICE_SETUP_BLE] 打开蓝牙搜索');
    state = state.copyWith(
      flow: DeviceSetupFlowStage.bluetoothSearching,
      bleCandidate: null,
      bleFailure: null,
    );
    final session = BleScanSession(
      scanner: ref.read(deviceAddBleDeviceScannerFactoryProvider)(),
      onCandidate: _handleBleCandidate,
      onFailure: _handleBleFailure,
      logTag: 'DEVICE_SETUP_BLE',
    );
    _bleScanSession = session;
    session.start();
  }

  void _handleBleCandidate(DeviceAddBleCandidate candidate) {
    if (_disposed) return;
    if (state.flow != DeviceSetupFlowStage.bluetoothSearching) return;
    appLog(
      '[DEVICE_SETUP_BLE] UI 收到设备 ${candidate.remoteId} '
      'name=${candidate.name} rssi=${candidate.rssi} '
      'kind=${candidate.runtimeType}',
    );
    // 候选上屏（屏蔽开关仍在，见 kReportBleScanCandidates）。
    if (!kReportBleScanCandidates) return;
    // 本流程的界面只展示一台设备：扫到第一台即定格并在「发现附近设备」停扫。
    // 主链路是持续扫描、候选列表实时刷新，两条入口在这里刻意不同。
    state = state.copyWith(
      flow: DeviceSetupFlowStage.bluetoothFound,
      bleCandidate: candidate,
      bleFailure: null,
    );
    _stopBluetoothScan();
  }

  void _handleBleFailure(BleScannerFailure failure) {
    if (_disposed) return;
    if (state.flow != DeviceSetupFlowStage.bluetoothSearching) return;
    appLog('[DEVICE_SETUP_BLE] 扫描失败 $failure');
    state = state.copyWith(bleFailure: failure);
  }

  void _stopBluetoothScan() {
    final session = _bleScanSession;
    _bleScanSession = null;
    if (session != null) {
      unawaited(session.stop());
    }
  }

  void openConnectionType() {
    _cancelTimers();
    state = state.copyWith(flow: DeviceSetupFlowStage.connectionType);
  }

  void connectBluetooth() {
    _cancelTimers();
    state = state.copyWith(flow: DeviceSetupFlowStage.wifiConfig);
  }

  void selectNetwork(bool wifi) {
    _cancelTimers();
    state = state.copyWith(
      flow: wifi
          ? DeviceSetupFlowStage.wifiConfig
          : DeviceSetupFlowStage.phoneQr,
      // 换联网方式就把上一次的 Wi-Fi 参数与二维码内容清干净：4G 设备的二维码
      // 只放绑定码，Wi-Fi 设备要等重新填完 Wi-Fi 再出码。
      provisionSsid: null,
      provisionPassword: null,
      provisionRegion: null,
      phoneQrPayload: null,
    );
    if (!wifi) unawaited(allocateBindCode());
  }

  /// 生成「设备扫手机二维码」的 Wi-Fi 配网二维码。
  ///
  /// 二维码必须带上 SSID / 密码 / 安装地区（协议见 `protocol/wifi_provision_qr.dart`），
  /// 所以这里先记住 Wi-Fi 参数，再分配绑定码并解析手机侧安装地区。
  void generateWifiQr({required String ssid, required String password}) {
    state = state.copyWith(
      flow: DeviceSetupFlowStage.phoneQr,
      // SSID / 密码原样保留：前后空格也可能是真实值。
      provisionSsid: ssid,
      provisionPassword: password,
      provisionRegion: null,
      phoneQrPayload: null,
    );
    unawaited(allocateBindCode());
    unawaited(_resolveProvisionRegion());
  }

  /// 解析手机侧安装地区（国家码 + IANA 时区）；失败按兜底地区继续，不阻断配网。
  Future<void> _resolveProvisionRegion() async {
    final generation = ++_regionGeneration;
    DeviceProvisionRegion region;
    try {
      region = await ref.read(deviceProvisionRegionResolverProvider).resolve();
    } on Object catch (error) {
      appLog('[DEVICE_SETUP] 解析安装地区失败，使用兜底地区：$error');
      region = DeviceProvisionRegion.fallback;
    }
    if (_disposed || generation != _regionGeneration) return;
    state = state.copyWith(provisionRegion: region);
    _refreshPhoneQrPayload();
  }

  /// 按当前绑定码 / Wi-Fi 参数 / 安装地区重算二维码内容。
  void _refreshPhoneQrPayload() {
    final payload = _buildPhoneQrPayload();
    if (payload == state.phoneQrPayload) return;
    state = state.copyWith(phoneQrPayload: payload);
  }

  String? _buildPhoneQrPayload() {
    final bindCode = state.bindCode?.value;
    final ssid = state.provisionSsid;
    // 4G 设备：二维码内容就是绑定码本身（设备只认绑定码，不需要 Wi-Fi 参数）。
    if (ssid == null) return bindCode;
    final region = state.provisionRegion;
    if (bindCode == null || region == null) return null;
    return WifiProvisionQrProtocol.tryBuild(
      ssid: ssid,
      password: state.provisionPassword ?? '',
      bindCode: bindCode,
      countryCode: region.countryCode,
      timeZoneId: region.timeZoneId,
    );
  }

  Future<void> continueFromLicense() async {
    if (state.polling) return;
    final license = state.license;
    if (license == null) return;
    state = state.copyWith(polling: true);
    try {
      // 绑定预检：已绑定/被他人绑定/未注册直接终止，未绑定继续查在线状态。
      final binding = await _repository.getLicenseBindingStatus(license);
      if (_disposed) return;
      if (binding case DeviceSucceeded(value: final licenseStatus)) {
        if (licenseStatus.bindingStatus == DeviceBindingStatus.boundByMe) {
          _notify(_messages.deviceAlreadyInList);
          _requestPop();
          return;
        }
        if (licenseStatus.bindingStatus == DeviceBindingStatus.boundByOther) {
          _notify(_messages.deviceBoundByOther);
          return;
        }
        if (licenseStatus.bindingStatus ==
            DeviceBindingStatus.deviceNotRegistered) {
          _notify(_messages.deviceNotRegisteredPowerOn);
          return;
        }
      } else {
        _notify(_messages.deviceStatusQueryFailed);
        return;
      }
      final result = await _repository.getDeviceStatusByLicense(license);
      if (_disposed) return;
      if (result case DeviceSucceeded(value: DeviceOnlineStatus.online)) {
        _enterNaming();
        return;
      }
      if (result case DeviceFailed()) {
        _notify(_messages.deviceStatusQueryFailed);
        return;
      }
      _notify(_messages.deviceNotOnline);
      await _pollLicenseUntilOnline(license);
    } finally {
      if (!_disposed) state = state.copyWith(polling: false);
    }
  }

  Future<void> _pollLicenseUntilOnline(String license) async {
    final generation = ++_pollGeneration;
    // 广播里可能只有 16 字符身份短码，而云端状态接口只认完整 License：
    // 先用 BLE 读 0x2C12 补全，再轮询；窗口也从 15 秒放宽到 60 秒
    // （设备侧 WiFi 关联+地址发现+MQTT 登录实测 25~60 秒）。
    final resolvedLicense = await _resolveFullLicenseIfNeeded(license);
    if (_disposed || generation != _pollGeneration) return;
    for (var attempt = 0; attempt < 60; attempt++) {
      await Future<void>.delayed(const Duration(seconds: 1));
      if (_disposed || generation != _pollGeneration) return;
      final result = await _repository.getDeviceStatusByLicense(
        resolvedLicense,
      );
      if (_disposed || generation != _pollGeneration) return;
      if (result case DeviceSucceeded(value: DeviceOnlineStatus.online)) {
        _enterNaming();
        return;
      }
    }
    if (_disposed || generation != _pollGeneration) return;
    _notify(_messages.deviceProvisionFailed);
  }

  /// 把 16 字符身份短码补全为完整 License（云端/绑定接口只认完整 License）。
  Future<String> _resolveFullLicenseIfNeeded(String license) async {
    if (!_isBleShortCode(license)) return license;
    // 本流程没有 BLE 句柄，改成"按短码扫描找到设备再读 0x2C12"。
    final full = await readBleLicenseByShortCode(license);
    if (full != null && full.isNotEmpty) {
      appLog('[DEVICE_BLE] 短码已补全为完整 License len=${full.length}');
      state = state.copyWith(license: full);
      return full;
    }
    appLog('[DEVICE_BLE] 短码补全失败，仍使用短码');
    return license;
  }

  /// 判断是否为 License 后 8 字节的 16 个大写十六进制字符短码。
  static bool _isBleShortCode(String value) {
    if (value.length != 16) return false;
    return RegExp(r'^[0-9A-F]{16}$').hasMatch(value);
  }

  Future<void> confirmDeviceScanned() async {
    if (state.polling) return;
    final bindCode = state.bindCode;
    if (bindCode == null || state.bindCodeLoading) return;
    if (state.bindCodeExpired || !_now().isBefore(bindCode.expiresAt)) {
      _notify(_messages.qrExpiredRegenerate);
      return;
    }
    _cancelTimers();
    state = state.copyWith(
      polling: true,
      flow: DeviceSetupFlowStage.connecting,
    );
    final generation = ++_pollGeneration;
    for (var attempt = 0; attempt < 15; attempt++) {
      await Future<void>.delayed(const Duration(seconds: 1));
      if (_disposed || generation != _pollGeneration) return;
      final result = await _repository.getDeviceStatusByBindCode(
        bindCode.value,
      );
      if (_disposed || generation != _pollGeneration) return;
      if (result case DeviceSucceeded(value: final status)) {
        switch (status.bindingStatus) {
          case DeviceBindingStatus.boundByMe:
            state = state.copyWith(polling: false);
            _notify(_messages.deviceAlreadyInList);
            _requestPop();
            return;
          case DeviceBindingStatus.boundByOther:
            state = state.copyWith(
              polling: false,
              flow: DeviceSetupFlowStage.phoneQr,
            );
            _notify(_messages.deviceBoundByOther);
            return;
          case DeviceBindingStatus.deviceNotRegistered:
            state = state.copyWith(
              polling: false,
              flow: DeviceSetupFlowStage.phoneQr,
            );
            _notify(_messages.deviceNotRegisteredFinishSetup);
            return;
          case DeviceBindingStatus.unbound:
            if (status.onlineStatus == DeviceOnlineStatus.online) {
              state = state.copyWith(polling: false);
              if (state.license == null) {
                state = state.copyWith(flow: DeviceSetupFlowStage.scanHome);
                _notify(_messages.scanLicenseFirst);
                return;
              }
              _enterNaming();
              return;
            }
          case DeviceBindingStatus.unspecified:
          case DeviceBindingStatus.unknown:
            break;
        }
      }
    }
    if (_disposed || generation != _pollGeneration) return;
    state = state.copyWith(polling: false, flow: DeviceSetupFlowStage.phoneQr);
    _notify(
      state.bindCodeExpired
          ? _messages.qrExpiredRegenerate
          : _messages.deviceNotResponding,
    );
  }

  void _enterNaming() {
    _cancelTimers();
    state = state.copyWith(flow: DeviceSetupFlowStage.naming);
  }

  Future<void> allocateBindCode() async {
    _bindCodeCountdownTimer?.cancel();
    state = state.copyWith(
      bindCodeLoading: true,
      bindCodeExpired: false,
      bindCode: null,
      bindCodeRemainingSeconds: 0,
    );
    final result = await _repository.allocateBindCode();
    if (_disposed) return;
    switch (result) {
      case DeviceSucceeded<DeviceBindCode>(value: final bindCode):
        state = state.copyWith(bindCode: bindCode, bindCodeLoading: false);
        _startBindCodeCountdown(bindCode);
      case DeviceFailed<DeviceBindCode>():
        state = state.copyWith(bindCodeLoading: false);
        _notify(_messages.qrGenerateFailed);
    }
    // 二维码内容随绑定码变化（刷新 / 重新分配都要重建）。
    _refreshPhoneQrPayload();
  }

  void _startBindCodeCountdown(DeviceBindCode bindCode) {
    _bindCodeCountdownTimer?.cancel();
    void tick() {
      if (_disposed) return;
      final remaining = bindCode.expiresAt.difference(_now()).inSeconds;
      if (remaining <= 0) {
        _bindCodeCountdownTimer?.cancel();
        state = state.copyWith(
          bindCodeExpired: true,
          bindCodeRemainingSeconds: 0,
        );
        return;
      }
      if (state.bindCodeRemainingSeconds != remaining) {
        state = state.copyWith(bindCodeRemainingSeconds: remaining);
      }
    }

    tick();
    _bindCodeCountdownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => tick(),
    );
  }

  Future<void> submitBinding({
    required String license,
    required String name,
  }) async {
    if (state.namingSubmit == DeviceNamingSubmitState.loading) return;
    state = state.copyWith(namingSubmit: DeviceNamingSubmitState.loading);
    final result = await _repository.bindDevice(license: license, name: name);
    if (_disposed) return;
    switch (result) {
      case DeviceSucceeded<DeviceBindResult>():
        state = state.copyWith(namingSubmit: DeviceNamingSubmitState.success);
        _finishTimer?.cancel();
        _finishTimer = Timer(const Duration(milliseconds: 760), () {
          if (_disposed) return;
          _requestPop();
        });
      case DeviceFailed<DeviceBindResult>(failure: final failure):
        state = state.copyWith(namingSubmit: DeviceNamingSubmitState.idle);
        _notify(_bindingFailureMessage(failure));
    }
  }

  String _bindingFailureMessage(DeviceFailure failure) {
    final messages = _messages;
    return switch (failure.kind) {
      DeviceFailureKind.conflict => messages.deviceBoundByOtherOnBind,
      DeviceFailureKind.notFound => messages.deviceNotRegisteredFinishSetup,
      DeviceFailureKind.validation => messages.deviceNameInvalid,
      _ => messages.deviceBindFailed,
    };
  }

  void openPetPicker() {
    state = state.copyWith(petPickerOpen: true);
  }

  void closePetPicker() {
    state = state.copyWith(petPickerOpen: false);
  }

  void selectPet(String value) {
    state = state.copyWith(boundPet: value, petPickerOpen: false);
  }

  void openWifiPicker() {
    state = state.copyWith(wifiPickerOpen: true);
  }

  void closeWifiPicker() {
    state = state.copyWith(wifiPickerOpen: false);
  }

  void selectWifiNetwork() {
    state = state.copyWith(wifiPickerOpen: false);
  }

  void resetToScanHome() {
    _cancelTimers();
    state = state.copyWith(flow: DeviceSetupFlowStage.scanHome);
  }

  void openExitConfirmation() {
    if (state.flow != DeviceSetupFlowStage.connecting) {
      _cancelTimers();
      _finishTimer?.cancel();
    }
    state = state.copyWith(exitConfirmationOpen: true);
  }

  void dismissExitConfirmation() {
    state = state.copyWith(exitConfirmationOpen: false);
  }

  void cancelExitConfirmation() {
    state = state.copyWith(
      exitConfirmationOpen: false,
      namingSubmit: state.flow == DeviceSetupFlowStage.naming
          ? DeviceNamingSubmitState.idle
          : state.namingSubmit,
    );
  }

  void confirmExitConfirmation() {
    _cancelTimers();
    _finishTimer?.cancel();
    state = state.copyWith(
      exitConfirmationOpen: false,
      flow: DeviceSetupFlowStage.scanHome,
      namingSubmit: DeviceNamingSubmitState.idle,
    );
  }

  void close() {
    _cancelTimers();
    _finishTimer?.cancel();
    _pollGeneration += 1;
    _regionGeneration += 1;
  }

  void _cancelTimers() {
    // 离开扫描步骤（换添加方式 / 进配网 / 退出流程 / 页面销毁）一律停扫并释放扫描器。
    _stopBluetoothScan();
    _bindCodeCountdownTimer?.cancel();
  }

  void _notify(String message) {
    _noticeSequence += 1;
    state = state.copyWith(
      notice: DeviceSetupFlowNotice(message, _noticeSequence),
      noticeSequence: _noticeSequence,
    );
  }

  void _requestPop() {
    _popSequence += 1;
    state = state.copyWith(popSequence: _popSequence);
  }
}
