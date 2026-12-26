import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_client.dart';
import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../analytics/analytics_sampler.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../config/app_log.dart';
import '../home/home_models.dart';
import '../home/home_repository.dart';
import '../protocol/wifi_provision_qr.dart';
import '../tracker/tracker_models.dart';
import 'ble_device_scanner.dart';
import 'ble_permissions.dart';
import 'ble_wifi_provisioner.dart';
import 'device_messages.dart';
import 'device_models.dart';
import 'device_provision_region.dart';
import 'device_repository.dart';

const _unset = Object();

/// 手机扫码配网（`handleDeviceScanned`）的等待口径（用户口径 2026-10-10）：
///
/// - 进度条在等待期间**一直往前走**，爬到 [_connectionProgressCeiling]（99%）后停住，
///   最后 1 % 留给服务端确认设备已上线；
/// - 服务端 [_phoneQrPollAttempts] 秒都没确认，就在**连接页原地**给失败态 + 重试，
///   不再退出到二维码页、也不再只弹一条「设备未响应」的 toast。
///
/// 60 次 × 1 秒与蓝牙链路的 `_pollLicenseUntilOnline` 同口径（4G 设备扫码后自己
/// 联网上报通常要十几到几十秒）。
const _phoneQrPollAttempts = 60;

/// 连接页进度条的上限：99 % 之后停住，最后 1 % 由「服务端确认设备在线」这一刻补满
/// （用户口径 2026-10-12：「应该要加载到 100% 再跳转」）。
///
/// 两条进连接页的链路共用同一套节拍：手机扫码（`handleDeviceScanned`）与
/// 扫设备机身二维码 / 蓝牙添加（`continueFromLicense` → `_pollLicenseUntilOnline`）。
const _connectionProgressCeiling = 0.99;

/// 进度条推进节拍与"越接近 99% 走得越慢"的系数（渐近曲线 + 一点线性项，
/// 让开头明显在动、结尾自然放缓）：≈15 秒爬到 99%。
const _connectionProgressTick = Duration(milliseconds: 250);
const _connectionProgressEase = 0.04;
const _connectionProgressLinear = 0.0035;

/// 进度补满到 100% 之后至少停留这么久再进命名页，让用户看得见满格。
const _connectionProgressHoldAtFull = Duration(milliseconds: 320);

/// 「连接中」从进入连接页到跳走的保底停留（沿用改造前的 1100ms）。
const _connectionProgressMinimumStay = Duration(milliseconds: 1100);

enum DeviceAddStep {
  scanHome,
  bluetoothSearching,
  connectionType,
  wifiConfig,
  phoneQr,
  connecting,
  naming,
}

enum DeviceWifiPickerStatus {
  loading,
  success,
  empty,
  wifiDisabled,
  locationDisabled,
  permissionDenied,
  unavailable,
  error,
}

final class DeviceWifiNetwork {
  const DeviceWifiNetwork({
    required this.ssid,
    required this.signalLabel,
    required this.connected,
    required this.supported2g,
  });

  final String ssid;
  final String signalLabel;
  final bool connected;

  /// 平台侧给的频段事实：这条搜索结果是不是 2.4GHz（`WifiNetworkChannel`）。
  ///
  /// 只用于展示（5GHz 网络在信号描述后补一个中性的「· 5GHz」），**不再限制选择**：
  /// 2026-11-11 用户口径「选择 wifi 时 5G 的 wifi 被禁止了不能选择，把这个限制放开」。
  final bool supported2g;

  /// 展示用信号描述：5GHz 网络补频段提示；设备侧扫出来的列表不区分频段，保持原样。
  String get displaySignalLabel =>
      supported2g ? signalLabel : '$signalLabel · 5GHz';
}

final class DeviceWifiPickerData {
  const DeviceWifiPickerData({required this.status, this.networks = const []});

  const DeviceWifiPickerData.loading()
    : status = DeviceWifiPickerStatus.loading,
      networks = const [];

  final DeviceWifiPickerStatus status;
  final List<DeviceWifiNetwork> networks;
}

final class DeviceWifiNetworkScanner {
  const DeviceWifiNetworkScanner({
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  /// 展示文案目录：只影响系统未回传信号档位时的兜底文案。
  final DeviceMessageCatalog messages;

  static const _channel = MethodChannel('furball_home/wifi_networks');

  Future<DeviceWifiPickerData> scan() async {
    try {
      final response = await _channel.invokeMapMethod<String, Object?>(
        'scanWifiNetworks',
      );
      final status = response?['status'] as String?;
      final networks = (response?['networks'] as List<Object?>? ?? const [])
          .whereType<Map<Object?, Object?>>()
          .map((network) {
            final ssid = network['ssid'] as String?;
            if (ssid == null || ssid.trim().isEmpty) return null;
            return DeviceWifiNetwork(
              ssid: ssid,
              signalLabel:
                  network['signalLabel'] as String? ??
                  messages.wifiSignalUnknown,
              connected: network['connected'] as bool? ?? false,
              supported2g: network['supported2g'] as bool? ?? true,
            );
          })
          .whereType<DeviceWifiNetwork>()
          .toList(growable: false);
      return switch (status) {
        'success' => DeviceWifiPickerData(
          status: networks.isEmpty
              ? DeviceWifiPickerStatus.empty
              : DeviceWifiPickerStatus.success,
          networks: networks,
        ),
        'wifiDisabled' => const DeviceWifiPickerData(
          status: DeviceWifiPickerStatus.wifiDisabled,
        ),
        'locationDisabled' => const DeviceWifiPickerData(
          status: DeviceWifiPickerStatus.locationDisabled,
        ),
        'permissionDenied' => const DeviceWifiPickerData(
          status: DeviceWifiPickerStatus.permissionDenied,
        ),
        'unavailable' => const DeviceWifiPickerData(
          status: DeviceWifiPickerStatus.unavailable,
        ),
        _ => const DeviceWifiPickerData(status: DeviceWifiPickerStatus.error),
      };
    } on MissingPluginException {
      return const DeviceWifiPickerData(
        status: DeviceWifiPickerStatus.unavailable,
      );
    } on PlatformException {
      return const DeviceWifiPickerData(status: DeviceWifiPickerStatus.error);
    }
  }
}

final class DeviceAddFlowNotice {
  const DeviceAddFlowNotice(this.message, this.sequence);

  final String message;
  final int sequence;
}

final class DeviceAddFlowState {
  const DeviceAddFlowState({
    required this.step,
    required this.namingBackStep,
    required this.wifiConfigBackStep,
    required this.license,
    required this.deviceType,
    required this.pets,
    required this.petsLoading,
    required this.selectedPetId,
    required this.selectedBleRemoteId,
    required this.bindCode,
    required this.bindCodeRemainingSeconds,
    required this.bindCodeLoading,
    required this.bindCodeExpired,
    required this.provisionSsid,
    required this.provisionPassword,
    required this.provisionRegion,
    required this.phoneQrPayload,
    required this.bleScanning,
    required this.bleFailure,
    required this.bleCandidates,
    required this.deviceWifiLoading,
    required this.wifiConfigSending,
    required this.polling,
    required this.provisionProgress,
    required this.connectionFailed,
    required this.binding,
    required this.wifiNetworkPickerData,
    required this.scanHomeMethodsExpanded,
    required this.notice,
    required this.noticeSequence,
    required this.popSequence,
    this.petsLoaded = false,
  });

  final DeviceAddStep step;
  final DeviceAddStep namingBackStep;
  final DeviceAddStep wifiConfigBackStep;
  final String? license;
  final DeviceType deviceType;
  final List<HomePet> pets;
  final bool petsLoading;
  final String? selectedPetId;
  final String? selectedBleRemoteId;
  final DeviceBindCode? bindCode;
  final int bindCodeRemainingSeconds;
  final bool bindCodeLoading;
  final bool bindCodeExpired;

  /// 手机二维码配网用的 Wi-Fi 账号与口令（仅 Wi-Fi 设备由手机出码时有值）。
  ///
  /// 4G 设备从「选择联网方式」直接进二维码页，不需要 Wi-Fi 参数，两项都为
  /// `null`，此时二维码内容就是绑定码本身（见 [phoneQrPayload]）。
  final String? provisionSsid;
  final String? provisionPassword;

  /// 手机侧安装地区（国家码 + IANA 时区），Wi-Fi 二维码的 `c` / `z` 由此生成。
  final DeviceProvisionRegion? provisionRegion;

  /// 手机二维码的实际内容。
  ///
  /// Wi-Fi 设备是 `v=1&n=…&p=…&i=…&c=…&z=…` 协议串（见
  /// `protocol/wifi_provision_qr.dart`）；4G 设备是绑定码本身。由绑定码与安装地区两项
  /// 异步结果凑齐后计算（[DeviceAddFlowControllerNotifier._refreshPhoneQrPayload]），
  /// 页面只消费结果、不自行拼协议。
  final String? phoneQrPayload;

  /// 二维码内容是否还在等安装地区解析（只有 Wi-Fi 设备会等待）。
  bool get phoneQrRegionPending =>
      provisionSsid != null && provisionRegion == null;

  final bool bleScanning;
  final BleScannerFailure? bleFailure;
  final List<DeviceAddBleCandidate> bleCandidates;
  final bool deviceWifiLoading;
  final bool wifiConfigSending;
  final bool polling;

  /// 扫码首页底部「其他添加方式」面板是否处于**展开**态。
  ///
  /// 2026-10-27 用户口径：「从选择联网方式页面返回，应该是展开底部的弹窗的状态，
  /// 而不是自动关闭」——这个面板原来是 `DeviceAddOtherMethodsSheet` 里的局部
  /// `_expanded`，离开扫码首页（进蓝牙 / 联网方式等子步骤）时 widget 被销毁，返回时
  /// 又按默认收起重建。把展开态提到流程状态里，返回扫码首页即可原样展开。
  final bool scanHomeMethodsExpanded;

  /// 配网真实进度（0~1）：只在真实里程碑推进，设备 DeviceLogin 成功时为 1.0。
  final double provisionProgress;

  /// 连接页当前是不是**失败态**（手机扫码配网等服务端确认超时）。
  ///
  /// 为 true 时流程**停在** `DeviceAddStep.connecting`：连接页把标题换成失败提示、
  /// 进度停在 99%、底部出现「立即重试」（用户口径 2026-10-10）。文案不入状态，
  /// 由页面按当前语言从 `DeviceMessageCatalog` 取（AGENTS §27）。
  final bool connectionFailed;
  final bool binding;
  final DeviceWifiPickerData wifiNetworkPickerData;
  final DeviceAddFlowNotice? notice;
  final int noticeSequence;
  final int popSequence;

  /// 宠物列表是否已经**成功**加载过一次。
  ///
  /// 用来区分「账号真的没有宠物」与「列表还没拉到 / 拉失败」：只有前者才允许项圈
  /// 不选宠物直接绑定（先绑设备、之后在项圈设置里补绑）。
  final bool petsLoaded;

  static const initial = DeviceAddFlowState(
    step: DeviceAddStep.scanHome,
    namingBackStep: DeviceAddStep.scanHome,
    wifiConfigBackStep: DeviceAddStep.connectionType,
    license: null,
    deviceType: DeviceType.unknown,
    pets: <HomePet>[],
    petsLoading: false,
    selectedPetId: null,
    selectedBleRemoteId: null,
    bindCode: null,
    bindCodeRemainingSeconds: 0,
    bindCodeLoading: false,
    bindCodeExpired: false,
    provisionSsid: null,
    provisionPassword: null,
    provisionRegion: null,
    phoneQrPayload: null,
    bleScanning: false,
    bleFailure: null,
    bleCandidates: <DeviceAddBleCandidate>[],
    deviceWifiLoading: false,
    wifiConfigSending: false,
    polling: false,
    provisionProgress: 0,
    connectionFailed: false,
    binding: false,
    wifiNetworkPickerData: DeviceWifiPickerData.loading(),
    scanHomeMethodsExpanded: false,
    notice: null,
    noticeSequence: 0,
    popSequence: 0,
  );
}

final deviceAddBleWifiProvisionerFactoryProvider =
    Provider<BleWifiProvisioner Function()>(
      (ref) => FlutterBluePlusBleWifiProvisioner.new,
    );

final deviceAddFlowStateProvider =
    NotifierProvider.autoDispose<
      DeviceAddFlowControllerNotifier,
      DeviceAddFlowState
    >(DeviceAddFlowControllerNotifier.new);

final class DeviceAddFlowControllerNotifier
    extends Notifier<DeviceAddFlowState> {
  /// Wi-Fi 扫描通道（只读系统返回的 SSID / 信号档位，不参与匹配）。
  DeviceWifiNetworkScanner get _wifiScanner =>
      DeviceWifiNetworkScanner(messages: _messages);

  /// 当前语言目录：所有用户提示 / 信号档位文案统一从这里取。
  DeviceMessageCatalog get _messages => ref.read(deviceMessagesProvider);

  BleScanSession? _bleScanSession;
  BleWifiProvisioner? _bleWifiProvisioner;
  Timer? _bindCodeCountdownTimer;

  /// 手机扫码配网等待期间的进度条节拍器（见 [_startConnectionProgress]）。
  Timer? _connectionProgressTimer;
  int _pollGeneration = 0;
  int _wifiScanGeneration = 0;
  int _regionGeneration = 0;
  int _noticeSequence = 0;
  int _popSequence = 0;
  String? _selectedBleRemoteId;
  bool _disposed = false;

  /// 本次添加流程的进入时刻（`abandon` 要带整段耗时，04-A §14）。
  DateTime? _flowStartedAt;

  /// BLE 扫描 / 连接的计时起点（`ble_search_result`、`ble_connect_result` 的 `costMs`）。
  DateTime? _bleScanStartedAt;
  DateTime? _bleConnectStartedAt;

  /// 同一次扫描 / 连接只上报一条 result（扫描会被多个出口停下）。
  bool _bleScanResultReported = true;
  bool _bleConnectResultReported = true;

  AnalyticsClient get _analytics => ref.read(analyticsClientProvider);

  /// 添加流程的事件统一入口：页面与流程都固定，页面栈里没有路由名的子步骤也能归属。
  void _trackAdd(
    String eventKey, {
    required AnalyticsEtype etype,
    Map<String, Object?> params = const <String, Object?>{},
  }) => _analytics.track(
    eventKey,
    etype: etype,
    pageId: AnalyticsPageId.deviceAddFlow,
    flowId: AnalyticsFlowId.deviceAdd,
    params: params,
  );

  /// 设备类型上报值（04-A §0.3）。
  static String _deviceTypeKey(DeviceType type) => switch (type) {
    DeviceType.feeder => 'feeder',
    DeviceType.litterBox => 'litter',
    DeviceType.collar => 'collar',
    DeviceType.waterFountain => 'water',
    DeviceType.camera => 'camera',
    DeviceType.unknown => 'unknown',
  };

  /// 放弃时所在步骤的稳定标识（不传文案）。
  static String _stepKey(DeviceAddStep step) => switch (step) {
    DeviceAddStep.scanHome => 'scan_home',
    DeviceAddStep.bluetoothSearching => 'ble_search',
    DeviceAddStep.connectionType => 'connection_type',
    DeviceAddStep.wifiConfig => 'wifi_config',
    DeviceAddStep.phoneQr => 'phone_qr',
    DeviceAddStep.connecting => 'connecting',
    DeviceAddStep.naming => 'naming',
  };

  /// 预检四态（04-A §14：`UNBOUND`/`BOUND_BY_ME`/`BOUND_BY_OTHER`/`NOT_REGISTERED`）。
  static String _bindingStatusKey(DeviceBindingStatus status) =>
      switch (status) {
        DeviceBindingStatus.unbound => 'UNBOUND',
        DeviceBindingStatus.boundByMe => 'BOUND_BY_ME',
        DeviceBindingStatus.boundByOther => 'BOUND_BY_OTHER',
        DeviceBindingStatus.deviceNotRegistered => 'NOT_REGISTERED',
        DeviceBindingStatus.unspecified ||
        DeviceBindingStatus.unknown => 'UNKNOWN',
      };

  DeviceRepository get _repository =>
      ref.read(deviceRepositoryProvider) ?? const PreviewDeviceRepository();

  DateTime Function() get _now => ref.read(appClockProvider);

  DeviceAddStep? get previousStep => switch (state.step) {
    DeviceAddStep.scanHome => null,
    DeviceAddStep.bluetoothSearching => DeviceAddStep.scanHome,
    DeviceAddStep.connectionType => DeviceAddStep.scanHome,
    DeviceAddStep.wifiConfig => state.wifiConfigBackStep,
    DeviceAddStep.phoneQr => DeviceAddStep.connectionType,
    DeviceAddStep.connecting =>
      state.wifiConfigBackStep == DeviceAddStep.bluetoothSearching
          ? DeviceAddStep.wifiConfig
          : DeviceAddStep.phoneQr,
    DeviceAddStep.naming => state.namingBackStep,
  };

  DeviceAddStep get _licenseFlowNamingBackStep =>
      state.wifiConfigBackStep == DeviceAddStep.bluetoothSearching
      ? DeviceAddStep.wifiConfig
      : DeviceAddStep.scanHome;

  @override
  DeviceAddFlowState build() {
    _flowStartedAt = _now();
    _bleWifiProvisioner = ref.watch(
      deviceAddBleWifiProvisionerFactoryProvider,
    )();
    ref.watch(deviceAddBleDeviceScannerFactoryProvider);
    ref.onDispose(() {
      _disposed = true;
      _pollGeneration++;
      _regionGeneration++;
      _bindCodeCountdownTimer?.cancel();
      _stopConnectionProgress();
      _stopBluetoothScan();
      final remoteId = _selectedBleRemoteId;
      if (remoteId != null) {
        unawaited(_bleWifiProvisioner?.disconnect(remoteId: remoteId));
      }
    });
    return DeviceAddFlowState.initial;
  }

  void setLicense(String license) {
    state = _copy(license: license);
  }

  Future<void> startBluetoothScan() async {
    appLog('[DEVICE_BLE] 打开蓝牙搜索');
    _stopBluetoothScan();
    // 1) **先进入「发现附近设备」页面**，再要权限（用户口径 2026-11-20：「你应该先
    // 进入发现附近设备的页面，再获取权限」）。之前是先查/申请权限再切页，系统授权框
    // 会在扫码首页上方弹出来。
    state = _copy(
      step: DeviceAddStep.bluetoothSearching,
      bleCandidates: const <DeviceAddBleCandidate>[],
      bleFailure: null,
      bleScanning: true,
      // 从「其他添加方式」面板点进来的：返回到扫码首页时面板保持展开（用户口径
      // 2026-10-27）。
      scanHomeMethodsExpanded: true,
    );
    // 2) 等这一帧画完（页面已经可见）再要权限。
    await SchedulerBinding.instance.endOfFrame;
    if (_disposed) return;
    const channel = BlePermissionChannel();
    var permission = await channel.check();
    if (_disposed) return;
    if (permission != null && !permission.bothGranted) {
      permission = await channel.request();
      if (_disposed) return;
    }
    if (permission != null) {
      _trackAdd(
        AnalyticsEventKey.permissionResult,
        etype: AnalyticsEtype.result,
        params: <String, Object?>{
          'permission': 'bluetooth',
          'ok': permission.bothGranted,
        },
      );
    }
    if (permission != null && !permission.bothGranted) {
      // 拒绝授权：停在当前页显示失败卡（文案按缺哪一项分支）。
      state = _copy(
        bleScanning: false,
        bleFailure: BleScannerFailure.permissionDenied,
      );
      _bleScanResultReported = true;
      return;
    }
    if (_disposed || state.step != DeviceAddStep.bluetoothSearching) return;
    final session = BleScanSession(
      scanner: ref.read(deviceAddBleDeviceScannerFactoryProvider)(),
      onCandidate: _handleBleCandidate,
      onFailure: _handleBleScanFailure,
      logTag: 'DEVICE_BLE',
    );
    _bleScanSession = session;
    _bleScanStartedAt = _now();
    _bleScanResultReported = false;
    session.start();
  }

  void _handleBleScanFailure(BleScannerFailure failure) {
    if (_disposed || state.step != DeviceAddStep.bluetoothSearching) return;
    _reportBleSearchResult(ok: false, code: failure.name);
    state = _copy(bleScanning: false, bleFailure: failure);
  }

  /// 上报一次 BLE 扫描结果（同一次扫描只发一条：多个出口都会停扫描）。
  void _reportBleSearchResult({required bool ok, String? code}) {
    if (_bleScanResultReported) return;
    _bleScanResultReported = true;
    final DateTime? startedAt = _bleScanStartedAt;
    _bleScanStartedAt = null;
    final int count = state.bleCandidates.length;
    _trackAdd(
      AnalyticsEventKey.bleSearchResult,
      etype: AnalyticsEtype.result,
      params: <String, Object?>{
        'ok': ok,
        'found': count > 0,
        'count': count,
        'costMs': startedAt == null
            ? 0
            : _now().difference(startedAt).inMilliseconds,
        'code': ?code,
      },
    );
  }

  void _handleBleCandidate(DeviceAddBleCandidate candidate) {
    if (_disposed || state.step != DeviceAddStep.bluetoothSearching) return;
    appLog(
      '[DEVICE_BLE] UI 收到设备 ${candidate.remoteId} '
      'name=${candidate.name} rssi=${candidate.rssi} '
      'kind=${candidate.runtimeType}',
    );
    // 候选直接上屏、列表实时刷新（屏蔽开关仍在，见 kReportBleScanCandidates）。
    if (!kReportBleScanCandidates) return;
    final existing = state.bleCandidates.indexWhere(
      (item) => item.remoteId == candidate.remoteId,
    );
    final updated = List<DeviceAddBleCandidate>.from(state.bleCandidates);
    if (existing >= 0) {
      updated[existing] = candidate;
    } else {
      updated.add(candidate);
    }
    state = _copy(bleCandidates: updated);
  }

  void _stopBluetoothScan() {
    final session = _bleScanSession;
    _bleScanSession = null;
    if (session != null) {
      // provider 已销毁时 `ref` 不可再读：扫描结果只在流程还活着时补报。
      if (!_disposed) _reportBleSearchResult(ok: true);
      unawaited(session.stop());
    }
  }

  bool selectBleDevice(DeviceAddBleCandidate candidate) {
    // 几米定位器：蓝牙这条路不需要连设备取 IMEI —— 平台侧用 **MAC** 当设备号，
    // 而 MAC 在广播里就有。所以选中即用 MAC 当 license，直接走「预检 → 命名 →
    // 绑定」，与扫二维码那条路汇合到同一个 continueFromLicense。
    if (candidate case TrackerAddCandidate(:final tracker)) {
      _stopBluetoothScan();
      final license = trackerLicenseFromMac(tracker.remoteId);
      appLog('[DEVICE_BLE] 选择几米定位器 ${tracker.remoteId} → license=$license');
      state = _copy(
        license: license,
        selectedBleRemoteId: tracker.remoteId,
        deviceType: DeviceType.collar,
      );
      unawaited(continueFromLicense());
      return false;
    }
    final device = (candidate as MokuAddCandidate).device;
    appLog(
      '[DEVICE_BLE] 选择设备 ${device.remoteId} '
      'license=${device.license} type=${device.deviceTypeLabel}',
    );
    _stopBluetoothScan();
    state = _copy(
      license: device.license,
      selectedBleRemoteId: device.remoteId,
      step: device.is4g
          ? DeviceAddStep.connectionType
          : DeviceAddStep.wifiConfig,
      wifiConfigBackStep: device.is4g
          ? state.wifiConfigBackStep
          : DeviceAddStep.bluetoothSearching,
    );
    if (!device.is4g) {
      return requestDeviceWifiNetworks(device.remoteId);
    }
    return false;
  }

  bool requestDeviceWifiNetworks(String remoteId) {
    if (state.deviceWifiLoading) return false;
    final provisioner = _bleWifiProvisioner;
    if (provisioner == null) return false;
    state = _copy(
      deviceWifiLoading: true,
      wifiNetworkPickerData: const DeviceWifiPickerData.loading(),
    );
    _bleConnectStartedAt = _now();
    _bleConnectResultReported = false;
    unawaited(_fetchDeviceWifiNetworks(remoteId));
    return true;
  }

  /// 上报一次「连接设备 + 取 Wi-Fi 列表」的结果（04-A §14）。
  void _reportBleConnectResult({required bool ok, String? code}) {
    if (_bleConnectResultReported) return;
    _bleConnectResultReported = true;
    final DateTime? startedAt = _bleConnectStartedAt;
    _bleConnectStartedAt = null;
    _trackAdd(
      AnalyticsEventKey.bleConnectResult,
      etype: AnalyticsEtype.result,
      params: <String, Object?>{
        'ok': ok,
        'retryCount': 1,
        'costMs': startedAt == null
            ? 0
            : _now().difference(startedAt).inMilliseconds,
        'code': ?code,
      },
    );
  }

  Future<void> _fetchDeviceWifiNetworks(String remoteId) async {
    final provisioner = _bleWifiProvisioner;
    if (provisioner == null) return;
    try {
      final networks = await provisioner.requestWifiNetworks(
        remoteId: remoteId,
      );
      if (_disposed || remoteId != state.selectedBleRemoteId) return;
      _reportBleConnectResult(ok: true);
      state = _copy(
        deviceWifiLoading: false,
        wifiNetworkPickerData: DeviceWifiPickerData(
          status: networks.isEmpty
              ? DeviceWifiPickerStatus.empty
              : DeviceWifiPickerStatus.success,
          networks: networks
              .map(
                (network) => DeviceWifiNetwork(
                  ssid: network.ssid,
                  signalLabel: _deviceWifiSignalLabel(network),
                  connected: false,
                  supported2g: true,
                ),
              )
              .toList(growable: false),
        ),
      );
    } on Object catch (error) {
      appLog('[DEVICE_BLE] 获取设备 WiFi 列表失败：$error');
      if (_disposed || remoteId != state.selectedBleRemoteId) return;
      _reportBleConnectResult(ok: false, code: AnalyticsClientCodes.unknown);
      state = _copy(
        deviceWifiLoading: false,
        wifiNetworkPickerData: const DeviceWifiPickerData(
          status: DeviceWifiPickerStatus.error,
        ),
      );
    }
  }

  String _deviceWifiSignalLabel(BleWifiNetwork network) {
    final rssi = network.rssi;
    final strength = rssi >= -55
        ? _messages.wifiSignalGood
        : rssi >= -70
        ? _messages.wifiSignalFair
        : _messages.wifiSignalWeak;
    return '$strength · ${_messages.wifiSecurityLabel(network.securityLabel)}';
  }

  bool scanPhoneWifiNetworks() {
    if (state.deviceWifiLoading) return false;
    final generation = ++_wifiScanGeneration;
    state = _copy(
      deviceWifiLoading: true,
      wifiNetworkPickerData: const DeviceWifiPickerData.loading(),
    );
    unawaited(
      _wifiScanner.scan().then((data) {
        if (_disposed || generation != _wifiScanGeneration) return;
        state = _copy(deviceWifiLoading: false, wifiNetworkPickerData: data);
      }),
    );
    return true;
  }

  void cancelWifiScan() {
    _wifiScanGeneration++;
  }

  void handleWifiConfigComplete({
    required String ssid,
    required String password,
  }) {
    if (state.wifiConfigSending || state.polling) return;
    if (ssid.trim().isEmpty || password.trim().isEmpty) {
      _notify(_messages.addFlowWifiInfoRequiredNotice);
      return;
    }
    if (state.wifiConfigBackStep == DeviceAddStep.bluetoothSearching) {
      unawaited(_sendWifiConfigAndContinue(ssid: ssid, password: password));
      return;
    }
    // 没有蓝牙链路的 Wi-Fi 设备：由设备扫手机屏幕上的二维码配网。二维码必须带上
    // SSID / 密码 / 安装地区，否则设备只拿到绑定码、连不上 Wi-Fi（协议见
    // `protocol/wifi_provision_qr.dart`）。SSID / 密码原样保留，前后空格也可能是真实值。
    _preparePhoneQrProvision(ssid: ssid, password: password);
  }

  /// 准备「设备扫手机二维码」的 Wi-Fi 配网：记住 Wi-Fi 参数，分配绑定码并解析
  /// 手机侧安装地区，两者齐了才算得出二维码内容。
  void _preparePhoneQrProvision({
    required String ssid,
    required String password,
  }) {
    state = _copy(
      step: DeviceAddStep.phoneQr,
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
      appLog('[DEVICE_ADD] 解析安装地区失败，使用兜底地区：$error');
      region = DeviceProvisionRegion.fallback;
    }
    if (_disposed || generation != _regionGeneration) return;
    state = _copy(provisionRegion: region);
    _refreshPhoneQrPayload();
  }

  /// 按当前绑定码 / Wi-Fi 参数 / 安装地区重算二维码内容。
  void _refreshPhoneQrPayload() {
    final payload = _buildPhoneQrPayload();
    if (payload == state.phoneQrPayload) return;
    state = _copy(phoneQrPayload: payload);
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

  Future<void> _sendWifiConfigAndContinue({
    required String ssid,
    required String password,
  }) async {
    // 方案 A 契约：广播里是 License 后 8 字节的 16 个大写十六进制字符。
    return _sendWifiConfigAndContinueImpl(ssid: ssid, password: password);
  }

  /// 判断扫描到的 License 是否为"16 字符身份短码"（而非完整 32 字节 License）。
  static bool _isBleShortCode(String value) {
    if (value.length != 16) return false;
    return RegExp(r'^[0-9A-F]{16}$').hasMatch(value);
  }

  Future<void> _sendWifiConfigAndContinueImpl({
    required String ssid,
    required String password,
  }) async {
    final remoteId = state.selectedBleRemoteId;
    final provisioner = _bleWifiProvisioner;
    if (remoteId == null || provisioner == null) return;
    if (state.wifiConfigSending || state.polling) return;

    final generation = ++_pollGeneration;
    final connectedAt = _now();
    // 广播里只有 16 字符身份短码，而云端状态/绑定接口用的是完整 License：
    // 完整 License 由 provisionWifi 在写入 WiFi 参数前通过 0x2C10 的
    // 请求/应答取回（那时链路还健康），收到即通过 onLicenseResolved 回填。
    // 之前在这里先读 0x2C12 特征拿 License，会被 Android 的 GATT 属性缓存挡住
    // （旧特征表里没有这个特征），白等 10 多秒还拿不到。
    final shortCodeLicense = state.license;
    if (shortCodeLicense != null && _isBleShortCode(shortCodeLicense)) {
      appLog('[DEVICE_BLE] 广播短码 $shortCodeLicense，配网时向设备请求完整 License');
    }
    state = _copy(
      wifiConfigSending: true,
      polling: true,
      provisionProgress: 0,
      step: DeviceAddStep.connecting,
    );
    final provisionStartedAt = _now();

    try {
      // 蓝牙配网链路必须自己申请绑定码并随包下发（TLV 0x04）：
      // 设备 DeviceLogin 后会主动发 DeviceBind 建立绑定码↔license 映射，
      // App 才能用 status/bind_code 拿到「这台设备刚刚上线」的新鲜信号
      // （status/license 的 ONLINE 会被上一段 MQTT 会话残留，最长滞后 90 秒）。
      // 申请失败不阻断配网，退化为 license 在线轮询。
      final bindCode = await _allocateBindCodeForBle(generation);
      if (_disposed || generation != _pollGeneration) return;

      await provisioner.provisionWifi(
        remoteId: remoteId,
        ssid: ssid,
        password: password,
        bindCode: bindCode,
        // 方案 B：设备会通过 0x2C13 主动推送完整 License，收到即写回 state，
        // 后续云端查在线状态/绑定都用它（广播里只有 16 字符短码）。
        onLicenseResolved: (license) {
          if (_disposed || generation != _pollGeneration) return;
          appLog('[DEVICE_BLE] 收到设备推送的完整 License len=${license.length}');
          state = _copy(license: license);
        },
        // 进度条只跟真实里程碑走：设备真正 DeviceLogin 成功时才会到 100%。
        onProgress: (progress) {
          if (_disposed || generation != _pollGeneration) return;
          state = _copy(provisionProgress: progress.clamp(0.0, 1.0));
        },
      );
      if (_disposed || generation != _pollGeneration) return;
      _trackAdd(
        AnalyticsEventKey.wifiProvisionResult,
        etype: AnalyticsEtype.result,
        params: <String, Object?>{
          'ok': true,
          'costMs': _now().difference(provisionStartedAt).inMilliseconds,
        },
      );
      // 状态 0 只代表「设备已收到并接受参数」，不是已联网：单射频下设备会
      // 立刻 EN:0 退 BLE 把射频让给 WiFi，BLE 上不可能再收到 SDK 状态 3。
      // 因此不能等 BLE 在线，也不能拍脑袋 sleep 几秒——改为轮询云端的新鲜
      // 在线信号（优先绑定码），等设备真正 DeviceLogin 后再进命名页/绑定，
      // 否则云端下发 DeviceBindNotify 时设备还没 ONLINE，通知会被丢弃，
      // 平台显示已绑、设备侧永远没有 pet_bound。
      state = _copy(provisionProgress: 0.30);
      _startConnectionProgress(generation);
      final onlineLicense = await _waitDeviceOnlineAfterBle(
        bindCode: bindCode,
        fallbackLicense: state.license,
        generation: generation,
      );
      if (_disposed || generation != _pollGeneration) return;
      _stopConnectionProgress();
      if (onlineLicense == null) {
        appLog('[DEVICE_BLE] 等待设备上线超时（90s），留在连接页给失败态');
        _failWifiProvision(message: _messages.addFlowWifiConnectFailedNotice);
        return;
      }
      appLog('[DEVICE_BLE] 设备已上线，license=$onlineLicense');
      state = _copy(license: onlineLicense);
      await _finishConnectionProgress(connectedAt);
      if (_disposed || generation != _pollGeneration) return;
      await _continueBluetoothProvision(generation: generation);
    } on Object catch (error) {
      appLog('[DEVICE_BLE] 发送 Wi-Fi 配置失败：$error');
      if (_disposed || generation != _pollGeneration) return;
      _trackAdd(
        AnalyticsEventKey.wifiProvisionResult,
        etype: AnalyticsEtype.result,
        params: <String, Object?>{
          'ok': false,
          'code': AnalyticsClientCodes.unknown,
          'costMs': _now().difference(provisionStartedAt).inMilliseconds,
        },
      );
      _failWifiProvision(message: _messages.addFlowWifiSendFailedNotice);
    } finally {
      if (!_disposed && generation == _pollGeneration) {
        state = _copy(wifiConfigSending: false, polling: false);
      }
    }
  }

  /// 申请蓝牙配网用的绑定码：失败只记日志，退化为按 license 查在线状态。
  Future<String?> _allocateBindCodeForBle(int generation) async {
    final existing = state.bindCode?.value;
    if (existing != null) return existing;
    final startedAt = _now();
    final result = await _repository.allocateBindCode();
    if (_disposed || generation != _pollGeneration) return null;
    switch (result) {
      case DeviceSucceeded<DeviceBindCode>(value: final code):
        state = _copy(bindCode: code);
        _startBindCodeCountdown(code);
        _trackAdd(
          AnalyticsEventKey.bindCodeResult,
          etype: AnalyticsEtype.result,
          params: <String, Object?>{
            'ok': true,
            'costMs': _now().difference(startedAt).inMilliseconds,
          },
        );
        appLog('[DEVICE_BLE] 已申请绑定码，随配网包下发（TLV 0x04）');
        return code.value;
      case DeviceFailed<DeviceBindCode>(failure: final failure):
        _trackAdd(
          AnalyticsEventKey.bindCodeResult,
          etype: AnalyticsEtype.result,
          params: <String, Object?>{
            'ok': false,
            'code': failure.serverCode ?? failure.kind.name,
            'costMs': _now().difference(startedAt).inMilliseconds,
          },
        );
        appLog('[DEVICE_BLE] 申请绑定码失败，退化为 license 在线轮询');
        return null;
    }
  }

  /// 配网包写入后等待设备真正上线，返回可用的完整 license；超时返回 null。
  ///
  /// 优先 status/bind_code：设备 DeviceLogin 后主动上报 DeviceBind，平台按
  /// 绑定码回吐 license + ONLINE，这是「这台设备刚刚上线」的新鲜信号；
  /// 没有绑定码时退化为 status/license（会被上一段 MQTT 会话残留影响）。
  Future<String?> _waitDeviceOnlineAfterBle({
    required String? bindCode,
    required String? fallbackLicense,
    required int generation,
  }) async {
    final startedAt = _now();
    final fullLicense =
        (fallbackLicense != null && !_isBleShortCode(fallbackLicense))
        ? fallbackLicense
        : null;
    if (bindCode == null && fullLicense == null) {
      appLog('[DEVICE_BLE] 既无绑定码也无完整 license，无法确认设备上线');
      _reportOnlineWait(
        startedAt: startedAt,
        ok: false,
        timeoutMs: 90000,
        code: AnalyticsClientCodes.unsupported,
      );
      return null;
    }
    for (var attempt = 0; attempt < 90; attempt++) {
      if (_disposed || generation != _pollGeneration) return null;
      if (bindCode != null) {
        final result = await _repository.getDeviceStatusByBindCode(bindCode);
        if (_disposed || generation != _pollGeneration) return null;
        if (result case DeviceSucceeded(value: final status)) {
          if (status.onlineStatus == DeviceOnlineStatus.online) {
            final license = status.license.trim();
            final resolved = license.isNotEmpty ? license : fullLicense;
            _reportOnlineWait(
              startedAt: startedAt,
              ok: true,
              timeoutMs: 90000,
              licenseResolved: resolved != null && !_isBleShortCode(resolved),
            );
            return resolved;
          }
        }
      } else {
        final license = fullLicense;
        if (license == null) return null;
        final result = await _repository.getDeviceStatusByLicense(license);
        if (_disposed || generation != _pollGeneration) return null;
        if (result case DeviceSucceeded(value: DeviceOnlineStatus.online)) {
          _reportOnlineWait(
            startedAt: startedAt,
            ok: true,
            timeoutMs: 90000,
            licenseResolved: true,
          );
          return license;
        }
      }
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    _reportOnlineWait(startedAt: startedAt, ok: false, timeoutMs: 90000);
    return null;
  }

  /// 上报「等设备上线」结果（等待超时率是核心指标，04-A §14）。
  void _reportOnlineWait({
    required DateTime startedAt,
    required bool ok,
    required int timeoutMs,
    bool? licenseResolved,
    String? code,
  }) {
    _trackAdd(
      AnalyticsEventKey.onlineWaitResult,
      etype: AnalyticsEtype.result,
      params: <String, Object?>{
        'ok': ok,
        'waitedMs': _now().difference(startedAt).inMilliseconds,
        'timeoutMs': timeoutMs,
        'licenseResolved': ?licenseResolved,
        'code': ?code,
      },
    );
  }

  Future<void> _continueBluetoothProvision({required int generation}) async {
    final license = state.license;
    if (license == null || _isBleShortCode(license)) {
      // 云端状态/绑定接口只认完整 32 字符 license；拿短码查过去只会误报
      // 「设备未注册」。这里明确失败，让用户重试配网把完整 license 取回来。
      appLog('[DEVICE_BLE] 完整 license 缺失，无法继续绑定预检');
      _failWifiProvision(message: _messages.addFlowDeviceStatusFailedNotice);
      return;
    }

    // 设备上线已由 _waitDeviceOnlineAfterBle 确认，这里只查账号绑定关系；
    // 查询失败按网络抖动重试 3 次。
    for (var attempt = 0; attempt < 3; attempt++) {
      if (attempt > 0) {
        await Future<void>.delayed(const Duration(seconds: 1));
      }
      if (_disposed || generation != _pollGeneration) return;
      final binding = await _repository.getLicenseBindingStatus(license);
      if (_disposed || generation != _pollGeneration) return;
      if (binding case DeviceSucceeded(value: final status)) {
        state = _copy(deviceType: status.deviceType);
        if (status.deviceType == DeviceType.collar) {
          unawaited(loadPets());
        }
        switch (status.bindingStatus) {
          case DeviceBindingStatus.boundByMe:
            _notify(_messages.addFlowDeviceAlreadyAddedNotice);
            _requestPop();
            return;
          case DeviceBindingStatus.boundByOther:
            _failWifiProvision(
              message: _messages.addFlowDeviceBoundByOtherNotice,
            );
            return;
          case DeviceBindingStatus.deviceNotRegistered:
            _failWifiProvision(
              message: _messages.addFlowDeviceNotRegisteredNotice,
            );
            return;
          case DeviceBindingStatus.unbound:
          case DeviceBindingStatus.unspecified:
          case DeviceBindingStatus.unknown:
            break;
        }
        // 进度已由调用方补满 100%（_finishConnectionProgress），这里只跳命名页，
        // 三条链路口径一致（用户口径 2026-10-12）。
        _openNaming(backStep: DeviceAddStep.wifiConfig);
        return;
      }
      // 查询失败（网络抖动/服务端瞬时错误）：等 1 秒重试，最多 3 次。
      appLog('[DEVICE_BLE] 绑定状态查询失败，准备第 ${attempt + 2} 次重试');
    }
    _failWifiProvision(message: _messages.addFlowDeviceStatusFailedNotice);
  }

  void _failWifiProvision({required String message}) {
    if (_disposed) return;
    _pollGeneration++;
    state = _copy(
      polling: false,
      wifiConfigSending: false,
      step: DeviceAddStep.wifiConfig,
    );
    _notify(message);
  }

  Future<void> continueFromLicense() async {
    if (state.polling) return;
    final license = state.license;
    if (license == null) return;
    // 几条入口汇合到这里：
    // - 扫设备二维码 → license = 机身上的 15 位 IMEI；
    // - 蓝牙添加 → license = 设备 MAC（广播里就有，不用连设备）。
    // 两种都按几米 4G 项圈处理：不需要配网，直接绑定。
    final isTracker = isTrackerLicense(license);
    // 蓝牙链路的 MAC 不是平台 license：预检通过后要用服务端按 MAC 反查出的
    // 真实 license 续跑，否则在线状态查询与绑定都会 404/未注册。
    final isMacIdentifier = isTrackerMacIdentifier(license);
    var effectiveLicense = license;
    final connectedAt = _now();
    state = _copy(
      polling: true,
      step: DeviceAddStep.connecting,
      connectionFailed: false,
      provisionProgress: 0,
    );
    // 这条链路设备侧同样没有可读的配网里程碑：进度条跟「已等待时长」渐近到 99%，
    // 服务端确认在线时补满 100% 再进命名页（用户口径 2026-10-12）。
    _startConnectionProgress(_pollGeneration);
    final precheckStartedAt = _now();
    try {
      // 蓝牙添加链路手里只有广播 MAC（12 位十六进制），平台侧对这类标识另建
      // 索引：预检必须走 /devices/binding_status/mac，按 license 口径查会被
      // 判成「设备未注册」。
      final binding = isMacIdentifier
          ? await _repository.getMacBindingStatus(license)
          : await _repository.getLicenseBindingStatus(license);
      if (_disposed) return;
      if (binding case DeviceSucceeded(value: final status)) {
        _trackAdd(
          AnalyticsEventKey.precheckResult,
          etype: AnalyticsEtype.result,
          params: <String, Object?>{
            'ok': true,
            'status': _bindingStatusKey(status.bindingStatus),
            'costMs': _now().difference(precheckStartedAt).inMilliseconds,
          },
        );
        // 几米定位器固定按项圈处理：命名页要选宠物，绑定也要带 petId。
        state = _copy(
          deviceType: isTracker ? DeviceType.collar : status.deviceType,
        );
        if (state.deviceType == DeviceType.collar) {
          unawaited(loadPets());
        }
        if (status.bindingStatus == DeviceBindingStatus.boundByMe) {
          _notify(_messages.addFlowDeviceAlreadyAddedNotice);
          _requestPop();
          return;
        }
        if (status.bindingStatus == DeviceBindingStatus.boundByOther) {
          state = _copy(step: DeviceAddStep.scanHome);
          _notify(_messages.addFlowDeviceBoundByOtherNotice);
          return;
        }
        if (status.bindingStatus == DeviceBindingStatus.deviceNotRegistered) {
          // 平台查不到这台设备（未注册）：**不再弹一条 toast 就退回扫描页**，而是留在
          // 连接页走进度条 —— 进度条照常渐近到 99%，60 秒后停在连接页的失败态 + 「立即重试」
          // （用户口径 2026-10-14：「点进去还是应该能进下个页面，只是在连接设备进度条
          // 页面到不了 100%」；与下面「设备暂时不在线」那一档同一处理）。
          //
          // 未注册时服务端也不会回吐完整 license，手里只有广播 MAC，就用它继续轮询：
          // 未注册的设备永远查不到「在线」，所以进度条注定到不了 100%。
          appLog('[DEVICE_BLE] MAC 预检未注册，留在连接页等待：license=$effectiveLicense');
          await _pollLicenseUntilOnline(effectiveLicense);
          return;
        }
        if (isMacIdentifier) {
          // 未注册时服务端回吐空 license，这里必须判空后再决定能否继续。
          final resolvedLicense = status.license.trim();
          if (resolvedLicense.isEmpty) {
            appLog(
              '[DEVICE_BLE] MAC 预检未回吐 license，无法继续 '
              '（status=${status.bindingStatus.name}）',
            );
            state = _copy(step: DeviceAddStep.scanHome);
            _notify(_messages.addFlowDeviceStatusFailedNotice);
            return;
          }
          effectiveLicense = resolvedLicense;
          state = _copy(license: resolvedLicense);
        }
      } else if (binding case DeviceFailed<DeviceLicenseStatus>(
        :final failure,
      )) {
        _trackAdd(
          AnalyticsEventKey.precheckResult,
          etype: AnalyticsEtype.result,
          params: <String, Object?>{
            'ok': false,
            'status': 'UNKNOWN',
            'code': failure.serverCode ?? failure.kind.name,
            'costMs': _now().difference(precheckStartedAt).inMilliseconds,
          },
        );
        state = _copy(step: DeviceAddStep.scanHome);
        _notify(_messages.addFlowDeviceStatusFailedNotice);
        return;
      } else {
        state = _copy(step: DeviceAddStep.scanHome);
        _notify(_messages.addFlowDeviceStatusFailedNotice);
        return;
      }
      final result = await _repository.getDeviceStatusByLicense(
        effectiveLicense,
      );
      if (_disposed) return;
      if (result case DeviceSucceeded(value: DeviceOnlineStatus.online)) {
        await _finishConnectionProgress(connectedAt);
        if (_disposed) return;
        _openNaming(backStep: _licenseFlowNamingBackStep);
        return;
      }
      if (result case DeviceFailed()) {
        state = _copy(step: DeviceAddStep.scanHome);
        _notify(_messages.addFlowDeviceStatusFailedNotice);
        return;
      }
      // 设备暂时不在线（刚上电、还在自己联网上报）：**留在连接页**边等边走进度条。
      // 不再弹「设备未在线」退回扫码页——那样用户既看不到连接页与进度条，设备上线后
      // 又会从扫码页瞬间跳到命名页（用户口径 2026-10-12）。
      await _pollLicenseUntilOnline(effectiveLicense);
    } finally {
      _stopConnectionProgress();
      if (!_disposed) state = _copy(polling: false);
    }
  }

  /// 设备暂时不在线时的等待（扫机身二维码 / 蓝牙添加链路）：最长等 60 秒，
  /// 期间进度条渐近到 99%，设备上线就补满 100% 再进命名页；超时则留在连接页给失败态。
  Future<void> _pollLicenseUntilOnline(String license) async {
    final connectedAt = _now();
    final generation = ++_pollGeneration;
    // 换了 generation（上一条链路的进度表会因校验失败自行停掉）：这条最长等 60 秒，
    // 进度条要继续走。
    _startConnectionProgress(generation);
    // 广播里只有 16 字符短码，云端只认完整 License：先用 BLE 读 0x2C12 补全。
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
        _reportOnlineWait(
          startedAt: connectedAt,
          ok: true,
          timeoutMs: 60000,
          licenseResolved: !_isBleShortCode(resolvedLicense),
        );
        await _finishConnectionProgress(connectedAt);
        if (_disposed || generation != _pollGeneration) return;
        _openNaming(backStep: _licenseFlowNamingBackStep);
        return;
      }
    }
    _stopConnectionProgress();
    if (_disposed || generation != _pollGeneration) return;
    _reportOnlineWait(
      startedAt: connectedAt,
      ok: false,
      timeoutMs: 60000,
      licenseResolved: !_isBleShortCode(resolvedLicense),
    );
    // 60 秒还没等到设备上线：**留在连接页**给失败态（标题「设备连接失败」+ 说明行）
    // 与底部「立即重试」，与手机扫码配网链路同一口径（用户口径 2026-10-10 / 2026-10-12）；
    // 不再弹一条 toast 就停在扫码页。
    state = _copy(
      polling: false,
      provisionProgress: _connectionProgressCeiling,
      connectionFailed: true,
    );
  }

  /// 把广播身份短码补全为完整 License（云端/绑定接口只认完整 License）。
  Future<String> _resolveFullLicenseIfNeeded(String license) async {
    if (!_isBleShortCode(license)) return license;
    final remoteId = state.selectedBleRemoteId;
    if (remoteId == null) {
      appLog('[DEVICE_BLE] 无 BLE 设备句柄，无法补全短码');
      return license;
    }
    final full = await readBleDeviceLicense(remoteId, shortCode: license);
    if (full != null && full.isNotEmpty) {
      appLog('[DEVICE_BLE] 短码已补全为完整 License len=${full.length}');
      state = _copy(license: full);
      return full;
    }
    appLog('[DEVICE_BLE] 短码补全失败，仍使用短码');
    return license;
  }

  /// 连接等待的收尾：进度补满 100%，并保证「连接中」至少停留一段再进命名页
  /// （用户口径 2026-10-12：「应该要加载到 100% 再跳转」）。
  ///
  /// 两段停留是**各自独立**的：先补足「进入连接页起至少 1100ms」（沿用原
  /// `_ensureConnectingMinimum`），再让满格进度显示 [_connectionProgressHoldAtFull] ——
  /// 否则前面查询本身就很慢时，100% 会只闪一帧就跳走。
  Future<void> _finishConnectionProgress(DateTime startedAt) async {
    _stopConnectionProgress();
    if (_disposed) return;
    state = _copy(provisionProgress: 1);
    final elapsed = _now().difference(startedAt);
    if (elapsed < _connectionProgressMinimumStay) {
      await Future<void>.delayed(_connectionProgressMinimumStay - elapsed);
      if (_disposed) return;
    }
    await Future<void>.delayed(_connectionProgressHoldAtFull);
  }

  void _openNaming({required DeviceAddStep backStep}) {
    state = _copy(step: DeviceAddStep.naming, namingBackStep: backStep);
  }

  Future<void> loadPets() async {
    if (state.petsLoading) return;
    final repository = ref.read(homeRepositoryProvider);
    if (repository == null) {
      _notify(_messages.addFlowPetsUnavailableNotice);
      return;
    }
    state = _copy(petsLoading: true);
    final result = await repository.getPets();
    if (_disposed) return;
    switch (result) {
      case HomeSucceeded<List<HomePet>>(value: final pets):
        final selectedPetId = state.selectedPetId;
        state = _copy(
          petsLoading: false,
          petsLoaded: true,
          pets: List<HomePet>.unmodifiable(pets),
          selectedPetId:
              selectedPetId != null &&
                  !pets.any((pet) => pet.petId == selectedPetId)
              ? null
              : selectedPetId,
        );
      case HomeFailed<List<HomePet>>():
        state = _copy(petsLoading: false, pets: const <HomePet>[]);
        _notify(_messages.addFlowPetsLoadFailedNotice);
    }
  }

  /// 选中 / 取消选中绑定宠物；`null` 表示本次不绑定宠物。
  void selectPet(String? petId) {
    state = _copy(selectedPetId: petId);
  }

  Future<void> submitBinding({required String name}) async {
    final license = state.license;
    if (license == null || state.binding) return;
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      _notify(_messages.addFlowDeviceNameRequiredNotice);
      return;
    }
    if (trimmedName.length > 10) {
      _notify(_messages.addFlowDeviceNameLengthNotice);
      return;
    }
    final isCollar = state.deviceType == DeviceType.collar;
    if (isCollar) {
      final pets = state.pets;
      if (pets.isEmpty) {
        // 账号还没有宠物：允许先绑设备、之后再在项圈设置里补绑宠物
        // （2026-12-02 用户口径）。但「列表还没拉到 / 拉失败」不能当成「没有宠物」，
        // 否则有宠物的账号会被静默跳过选宠物。
        if (state.petsLoading) {
          _notify(_messages.linkedPetListLoadingNotice);
          return;
        }
        if (!state.petsLoaded) {
          _notify(_messages.linkedPetListLoadFailedNotice);
          return;
        }
      }
      // 有宠物时也可以不选：命名页再次点击已选中的宠物会取消选中
      // （2026-12-03 用户口径），取消后按「先绑设备、后绑宠物」提交，
      // `petId` 不传给服务端。
    }
    state = _copy(binding: true);
    final String deviceTypeKey = _deviceTypeKey(state.deviceType);
    _trackAdd(
      AnalyticsEventKey.namingSubmit,
      etype: AnalyticsEtype.submit,
      params: <String, Object?>{
        'deviceType': deviceTypeKey,
        'nameLength': trimmedName.length,
      },
    );
    final AnalyticsOperation op = _analytics.begin(
      AnalyticsEventKey.bindSubmit,
      etype: AnalyticsEtype.submit,
      pageId: AnalyticsPageId.deviceNaming,
      flowId: AnalyticsFlowId.deviceAdd,
      params: <String, Object?>{'deviceType': deviceTypeKey},
    );
    final result = await _repository.bindDevice(
      license: license,
      name: trimmedName,
      petId: isCollar ? state.selectedPetId : null,
    );
    if (_disposed) {
      op.cancel();
      return;
    }
    state = _copy(binding: false);
    switch (result) {
      case DeviceSucceeded<DeviceBindResult>():
        op.ok();
        _requestPop();
      case DeviceFailed<DeviceBindResult>(failure: final failure):
        op.fail(code: failure.serverCode ?? failure.kind.name);
        _notify(_bindingFailureMessage(failure));
    }
  }

  String _bindingFailureMessage(DeviceFailure failure) {
    return switch (failure.kind) {
      DeviceFailureKind.conflict => _messages.addFlowBindConflictNotice,
      DeviceFailureKind.notFound =>
        _messages.addFlowDeviceNotRegisteredSetupNotice,
      DeviceFailureKind.validation => _messages.addFlowDeviceNameInvalidNotice,
      _ => _messages.addFlowBindFailedNotice,
    };
  }

  void openPhoneQrNetworkChoice() {
    // 从「其他添加方式」面板点进来的：返回扫码首页时面板保持展开（用户口径 2026-10-27）。
    state = _copy(
      step: DeviceAddStep.connectionType,
      scanHomeMethodsExpanded: true,
    );
  }

  /// 扫码首页底部「其他添加方式」面板的展开 / 收起（状态提到流程里，见
  /// [DeviceAddFlowState.scanHomeMethodsExpanded]）。
  void toggleScanHomeMethods() {
    state = _copy(scanHomeMethodsExpanded: !state.scanHomeMethodsExpanded);
  }

  void selectWifiNetworkType() {
    state = _copy(
      wifiConfigBackStep: DeviceAddStep.connectionType,
      step: DeviceAddStep.wifiConfig,
    );
  }

  void select4gNetworkType() {
    state = _copy(
      step: DeviceAddStep.phoneQr,
      // 4G 设备不需要 Wi-Fi 参数：清掉上一次可能残留的 Wi-Fi 账号 / 地区，
      // 二维码回到「只放绑定码」的形态。
      provisionSsid: null,
      provisionPassword: null,
      provisionRegion: null,
      phoneQrPayload: null,
    );
    unawaited(allocateBindCode());
  }

  Future<void> allocateBindCode() async {
    _bindCodeCountdownTimer?.cancel();
    state = _copy(
      bindCodeLoading: true,
      bindCodeExpired: false,
      bindCode: null,
      bindCodeRemainingSeconds: 0,
    );
    final startedAt = _now();
    final result = await _repository.allocateBindCode();
    if (_disposed) return;
    switch (result) {
      case DeviceSucceeded<DeviceBindCode>(value: final bindCode):
        state = _copy(bindCode: bindCode, bindCodeLoading: false);
        _startBindCodeCountdown(bindCode);
        _trackAdd(
          AnalyticsEventKey.bindCodeResult,
          etype: AnalyticsEtype.result,
          params: <String, Object?>{
            'ok': true,
            'costMs': _now().difference(startedAt).inMilliseconds,
          },
        );
      case DeviceFailed<DeviceBindCode>(failure: final failure):
        state = _copy(bindCodeLoading: false);
        _trackAdd(
          AnalyticsEventKey.bindCodeResult,
          etype: AnalyticsEtype.result,
          params: <String, Object?>{
            'ok': false,
            'code': failure.serverCode ?? failure.kind.name,
            'costMs': _now().difference(startedAt).inMilliseconds,
          },
        );
        _notify(_messages.addFlowQrGenerateFailedNotice);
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
        state = _copy(bindCodeExpired: true, bindCodeRemainingSeconds: 0);
        return;
      }
      if (state.bindCodeRemainingSeconds != remaining) {
        state = _copy(bindCodeRemainingSeconds: remaining);
      }
    }

    tick();
    _bindCodeCountdownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => tick(),
    );
  }

  /// 「设备已扫码」：等设备自己联网上报，服务端确认设备上线后进命名页。
  ///
  /// 用户口径 2026-10-10（原实现：进度条一直停在 0%，15 秒后退回二维码页、只弹一条
  /// 「设备未响应」toast）：
  /// · 等待期间进度条**一直往前走**，渐近到 99% 后停住，最后 1% 留给服务端确认；
  /// · [_phoneQrPollAttempts] 秒服务端都没确认 → **留在连接页**给失败态（标题换成
  ///   「设备连接失败 / 请检查手机网络」）+ 底部「立即重试」，不再退出页面。
  Future<void> handleDeviceScanned() async {
    if (state.polling) return;
    final bindCode = state.bindCode;
    if (bindCode == null || state.bindCodeLoading) return;
    if (state.bindCodeExpired || !_now().isBefore(bindCode.expiresAt)) {
      // 从连接页失败态点重试时二维码可能已经过期：退回二维码页重新生成，
      // 不能把用户留在连接页干等。
      state = _copy(
        step: DeviceAddStep.phoneQr,
        polling: false,
        connectionFailed: false,
        provisionProgress: 0,
      );
      _notify(_messages.addFlowQrExpiredNotice);
      return;
    }
    final generation = ++_pollGeneration;
    state = _copy(
      polling: true,
      step: DeviceAddStep.connecting,
      connectionFailed: false,
      provisionProgress: 0,
    );
    // 手机扫码这条链路设备侧没有可读的配网里程碑，进度条只能跟「已等待时长」走。
    _startConnectionProgress(generation);
    final waitStartedAt = _now();
    try {
      for (var attempt = 0; attempt < _phoneQrPollAttempts; attempt++) {
        await Future<void>.delayed(const Duration(seconds: 1));
        if (_disposed || generation != _pollGeneration) return;
        final result = await _repository.getDeviceStatusByBindCode(
          bindCode.value,
        );
        if (_disposed || generation != _pollGeneration) return;
        if (result case DeviceSucceeded(value: final status)) {
          switch (status.bindingStatus) {
            case DeviceBindingStatus.boundByMe:
              state = _copy(polling: false, provisionProgress: 1);
              _reportOnlineWait(
                startedAt: waitStartedAt,
                ok: true,
                timeoutMs: _phoneQrPollAttempts * 1000,
                licenseResolved: status.license.trim().isNotEmpty,
              );
              _notify(_messages.addFlowDeviceAlreadyAddedNotice);
              _requestPop();
              return;
            case DeviceBindingStatus.boundByOther:
              state = _copy(
                polling: false,
                step: DeviceAddStep.phoneQr,
                provisionProgress: 0,
              );
              _notify(_messages.addFlowDeviceBoundByOtherNotice);
              return;
            case DeviceBindingStatus.deviceNotRegistered:
              state = _copy(
                polling: false,
                step: DeviceAddStep.phoneQr,
                provisionProgress: 0,
              );
              _notify(_messages.addFlowDeviceNotRegisteredSetupNotice);
              return;
            case DeviceBindingStatus.unbound:
              if (status.onlineStatus == DeviceOnlineStatus.online) {
                state = _copy(polling: false, provisionProgress: 1);
                // 服务端按绑定码回吐了设备 license（4G 设备扫手机后自己上报）：
                // 直接用它继续，不再要求用户先去扫机身二维码。
                final resolvedLicense = status.license.trim();
                if (resolvedLicense.isNotEmpty) {
                  appLog('[DEVICE_ADD] 绑定码已回吐 license=$resolvedLicense，直接进命名页');
                  state = _copy(license: status.license);
                  // best-effort 查一次绑定状态拿设备类型（项圈要在命名页选宠物）：
                  // 查询失败 / 未注册都不阻断，照常进命名页。
                  final binding = await _repository.getLicenseBindingStatus(
                    resolvedLicense,
                  );
                  if (_disposed || generation != _pollGeneration) return;
                  if (binding case DeviceSucceeded(
                    value: final licenseStatus,
                  )) {
                    state = _copy(deviceType: licenseStatus.deviceType);
                    if (licenseStatus.deviceType == DeviceType.collar) {
                      unawaited(loadPets());
                    }
                  }
                  _reportOnlineWait(
                    startedAt: waitStartedAt,
                    ok: true,
                    timeoutMs: _phoneQrPollAttempts * 1000,
                    licenseResolved: true,
                  );
                  _openNaming(backStep: DeviceAddStep.phoneQr);
                  return;
                }
                // 老版本服务端不带 license：保持原有兜底（扫机身二维码这条链路
                // 进连接页前已有 license，不受影响）。
                if (state.license == null) {
                  state = _copy(step: DeviceAddStep.scanHome);
                  _notify(_messages.addFlowScanQrFirstNotice);
                  return;
                }
                _reportOnlineWait(
                  startedAt: waitStartedAt,
                  ok: true,
                  timeoutMs: _phoneQrPollAttempts * 1000,
                  licenseResolved: false,
                );
                _openNaming(backStep: DeviceAddStep.phoneQr);
                return;
              }
            case DeviceBindingStatus.unspecified:
            case DeviceBindingStatus.unknown:
              break;
          }
        }
      }
      if (_disposed || generation != _pollGeneration) return;
      // 服务端一直没确认设备上线：留在连接页给失败态 + 重试（用户口径 2026-10-10）。
      _reportOnlineWait(
        startedAt: waitStartedAt,
        ok: false,
        timeoutMs: _phoneQrPollAttempts * 1000,
        licenseResolved: state.license != null,
      );
      state = _copy(
        polling: false,
        provisionProgress: _connectionProgressCeiling,
        connectionFailed: true,
      );
    } finally {
      _stopConnectionProgress();
    }
  }

  /// 连接页失败态的重试（`device-add-connection-retry`）：清失败态、进度归零后重来一次。
  ///
  /// 两条链路的「重来」不一样：
  /// - 手机扫码配网（手里有绑码）：重新等设备扫手机上的码上报（[handleDeviceScanned]）；
  ///   绑码已过期时它会自己退回二维码页并提示重新生成。
  /// - 扫机身二维码（没有绑码）：重查绑定 / 在线状态，再等一次设备上线
  ///   （[continueFromLicense]，用户口径 2026-10-12）。
  Future<void> retryDeviceConnection() async {
    if (state.polling) return;
    state = _copy(connectionFailed: false, provisionProgress: 0);
    if (state.bindCode == null) {
      await continueFromLicense();
      return;
    }
    await handleDeviceScanned();
  }

  /// 按节拍把进度推进到 [_connectionProgressCeiling]：越接近上限增量越小（渐近曲线），
  /// 到顶后停表等服务端确认。
  ///
  /// 两条进连接页的链路（手机扫码、扫机身二维码 / 蓝牙）都用它驱动进度条。
  void _startConnectionProgress(int generation) {
    _stopConnectionProgress();
    _connectionProgressTimer = Timer.periodic(_connectionProgressTick, (timer) {
      if (_disposed || generation != _pollGeneration) {
        timer.cancel();
        return;
      }
      final current = state.provisionProgress;
      final remaining = _connectionProgressCeiling - current;
      if (remaining <= 0.004) {
        timer.cancel();
        if (current < _connectionProgressCeiling) {
          state = _copy(provisionProgress: _connectionProgressCeiling);
        }
        return;
      }
      final next =
          current +
          remaining * _connectionProgressEase +
          _connectionProgressLinear;
      state = _copy(
        provisionProgress: next.clamp(0.0, _connectionProgressCeiling),
      );
    });
  }

  void _stopConnectionProgress() {
    _connectionProgressTimer?.cancel();
    _connectionProgressTimer = null;
  }

  void goBack() {
    final previous = previousStep;
    if (previous == null) return;
    if (state.step == DeviceAddStep.connecting) {
      _cancelPolling();
    }
    if (state.step == DeviceAddStep.bluetoothSearching) {
      _stopBluetoothScan();
    }
    state = _copy(step: previous);
  }

  /// 中途退出 / 返回扫码首页（04-A §14 `abandon`：退出时所在步 + 整段耗时）。
  ///
  /// 只统计真正走进子步骤之后放弃的用户：扫码首页本身退出不算「中途放弃」，
  /// 「选择联网方式」上的返回只是退一层，也不算。
  void cancelAddAndReturnToScanHome() {
    final abandonedStep = state.step;
    if (abandonedStep != DeviceAddStep.scanHome &&
        abandonedStep != DeviceAddStep.connectionType) {
      final startedAt = _flowStartedAt;
      _trackAdd(
        AnalyticsEventKey.abandon,
        etype: AnalyticsEtype.click,
        params: <String, Object?>{
          'stage': _stepKey(abandonedStep),
          'elapsedMs': startedAt == null
              ? 0
              : _now().difference(startedAt).inMilliseconds,
        },
      );
    }
    _pollGeneration++;
    _wifiScanGeneration++;
    _regionGeneration++;
    _bindCodeCountdownTimer?.cancel();
    _stopConnectionProgress();
    _stopBluetoothScan();
    final remoteId = _selectedBleRemoteId;
    if (remoteId != null) {
      unawaited(_bleWifiProvisioner?.disconnect(remoteId: remoteId));
    }
    _selectedBleRemoteId = null;
    // 「其他添加方式」面板的展开态跨子步骤保留：用户口径 2026-10-27「从选择联网方式
    // 页面返回，应该是展开底部的弹窗的状态，而不是自动关闭」——重置流程数据时不清它。
    final keepMethodsExpanded = state.scanHomeMethodsExpanded;
    state = DeviceAddFlowState.initial;
    if (keepMethodsExpanded) {
      state = _copy(scanHomeMethodsExpanded: true);
    }
  }

  void _cancelPolling() {
    _pollGeneration++;
    _stopConnectionProgress();
    // 从连接页返回（含失败态）时把失败态一起撤掉：下次进来是干净的等待态。
    state = _copy(polling: false, connectionFailed: false);
  }

  void _notify(String message) {
    _noticeSequence++;
    state = _copy(
      notice: DeviceAddFlowNotice(message, _noticeSequence),
      noticeSequence: _noticeSequence,
    );
  }

  void _requestPop() {
    _popSequence++;
    state = _copy(popSequence: _popSequence);
  }

  DeviceAddFlowState _copy({
    DeviceAddStep? step,
    DeviceAddStep? namingBackStep,
    DeviceAddStep? wifiConfigBackStep,
    Object? license = _unset,
    DeviceType? deviceType,
    List<HomePet>? pets,
    bool? petsLoading,
    Object? selectedPetId = _unset,
    Object? selectedBleRemoteId = _unset,
    Object? bindCode = _unset,
    int? bindCodeRemainingSeconds,
    bool? bindCodeLoading,
    bool? bindCodeExpired,
    Object? provisionSsid = _unset,
    Object? provisionPassword = _unset,
    Object? provisionRegion = _unset,
    Object? phoneQrPayload = _unset,
    bool? bleScanning,
    Object? bleFailure = _unset,
    List<DeviceAddBleCandidate>? bleCandidates,
    bool? deviceWifiLoading,
    bool? wifiConfigSending,
    bool? polling,
    double? provisionProgress,
    bool? connectionFailed,
    bool? binding,
    bool? petsLoaded,
    DeviceWifiPickerData? wifiNetworkPickerData,
    bool? scanHomeMethodsExpanded,
    Object? notice = _unset,
    int? noticeSequence,
    int? popSequence,
  }) {
    final resolvedSelectedBleRemoteId = identical(selectedBleRemoteId, _unset)
        ? state.selectedBleRemoteId
        : selectedBleRemoteId as String?;
    _selectedBleRemoteId = resolvedSelectedBleRemoteId;
    return DeviceAddFlowState(
      step: step ?? state.step,
      namingBackStep: namingBackStep ?? state.namingBackStep,
      wifiConfigBackStep: wifiConfigBackStep ?? state.wifiConfigBackStep,
      license: identical(license, _unset) ? state.license : license as String?,
      deviceType: deviceType ?? state.deviceType,
      pets: pets ?? state.pets,
      petsLoading: petsLoading ?? state.petsLoading,
      selectedPetId: identical(selectedPetId, _unset)
          ? state.selectedPetId
          : selectedPetId as String?,
      selectedBleRemoteId: resolvedSelectedBleRemoteId,
      bindCode: identical(bindCode, _unset)
          ? state.bindCode
          : bindCode as DeviceBindCode?,
      bindCodeRemainingSeconds:
          bindCodeRemainingSeconds ?? state.bindCodeRemainingSeconds,
      bindCodeLoading: bindCodeLoading ?? state.bindCodeLoading,
      bindCodeExpired: bindCodeExpired ?? state.bindCodeExpired,
      provisionSsid: identical(provisionSsid, _unset)
          ? state.provisionSsid
          : provisionSsid as String?,
      provisionPassword: identical(provisionPassword, _unset)
          ? state.provisionPassword
          : provisionPassword as String?,
      provisionRegion: identical(provisionRegion, _unset)
          ? state.provisionRegion
          : provisionRegion as DeviceProvisionRegion?,
      phoneQrPayload: identical(phoneQrPayload, _unset)
          ? state.phoneQrPayload
          : phoneQrPayload as String?,
      bleScanning: bleScanning ?? state.bleScanning,
      bleFailure: identical(bleFailure, _unset)
          ? state.bleFailure
          : bleFailure as BleScannerFailure?,
      bleCandidates: bleCandidates ?? state.bleCandidates,
      deviceWifiLoading: deviceWifiLoading ?? state.deviceWifiLoading,
      wifiConfigSending: wifiConfigSending ?? state.wifiConfigSending,
      polling: polling ?? state.polling,
      provisionProgress: provisionProgress ?? state.provisionProgress,
      connectionFailed: connectionFailed ?? state.connectionFailed,
      binding: binding ?? state.binding,
      petsLoaded: petsLoaded ?? state.petsLoaded,
      wifiNetworkPickerData:
          wifiNetworkPickerData ?? state.wifiNetworkPickerData,
      scanHomeMethodsExpanded:
          scanHomeMethodsExpanded ?? state.scanHomeMethodsExpanded,
      notice: identical(notice, _unset)
          ? state.notice
          : notice as DeviceAddFlowNotice?,
      noticeSequence: noticeSequence ?? state.noticeSequence,
      popSequence: popSequence ?? state.popSequence,
    );
  }
}
