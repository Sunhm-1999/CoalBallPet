import '../device/ble_device_scanner.dart';
import '../device/device_models.dart';
import '../device/device_provision_region.dart';

enum DeviceSetupFlowStage {
  scanHome,
  bluetoothSearching,
  bluetoothFound,
  connectionType,
  wifiConfig,
  phoneQr,
  connecting,
  naming,
}

enum DeviceNamingSubmitState { idle, loading, success }

typedef DeviceSetupFlowArgs = ({String primaryPet});

/// `deviceSetupFlowStateProvider` 的 family 键（作用域对象 + 参数）。
typedef DeviceSetupFlowScope = (Object, DeviceSetupFlowArgs);

const Object _unset = Object();

final class DeviceSetupFlowNotice {
  const DeviceSetupFlowNotice(this.message, this.sequence);

  final String message;
  final int sequence;
}

/// 「绑定向导外壳」订阅口径：向导页面骨架真正消费的字段。
///
/// **刻意不含 [DeviceSetupFlowState.bindCodeRemainingSeconds]**：绑定码有效期
/// （默认 10 分钟）内该字段每秒写入一次（上界 600 次），把它留在口径里会让
/// 3316 行的向导树按 1Hz 全量重建（二维码卡/吉祥物/步骤条/WiFi 选择器全部重跑
/// build）。倒计时改由二维码卡内的局部 Consumer 单独 select 订阅。
///
/// 记录字段名与状态字段名一一对应（与 `profileShellStateOf` 同款口径）：
/// 页面骨架漏订阅某字段会变成**编译期错误**。
typedef DeviceSetupFlowShellState = ({
  DeviceSetupFlowStage flow,
  DeviceNamingSubmitState namingSubmit,
  String boundPet,
  DeviceBindCode? bindCode,
  bool bindCodeLoading,
  bool bindCodeExpired,
  String? phoneQrPayload,
  bool phoneQrRegionPending,
  bool petPickerOpen,
  bool wifiPickerOpen,
  bool exitConfirmationOpen,
  DeviceAddBleCandidate? bleCandidate,
  BleScannerFailure? bleFailure,
});

DeviceSetupFlowShellState deviceSetupFlowShellOf(DeviceSetupFlowState state) =>
    (
      flow: state.flow,
      namingSubmit: state.namingSubmit,
      boundPet: state.boundPet,
      bindCode: state.bindCode,
      bindCodeLoading: state.bindCodeLoading,
      bindCodeExpired: state.bindCodeExpired,
      phoneQrPayload: state.phoneQrPayload,
      phoneQrRegionPending: state.phoneQrRegionPending,
      petPickerOpen: state.petPickerOpen,
      wifiPickerOpen: state.wifiPickerOpen,
      exitConfirmationOpen: state.exitConfirmationOpen,
      bleCandidate: state.bleCandidate,
      bleFailure: state.bleFailure,
    );

/// 绑定码倒计时订阅口径：只取每秒写入的剩余秒数。
int deviceSetupBindCodeRemainingOf(DeviceSetupFlowState state) =>
    state.bindCodeRemainingSeconds;

final class DeviceSetupFlowState {
  const DeviceSetupFlowState({
    required this.flow,
    required this.namingSubmit,
    required this.boundPet,
    required this.license,
    required this.bindCode,
    required this.bindCodeRemainingSeconds,
    required this.bindCodeLoading,
    required this.bindCodeExpired,
    required this.phoneQrPayload,
    required this.polling,
    required this.petPickerOpen,
    required this.wifiPickerOpen,
    required this.exitConfirmationOpen,
    required this.notice,
    required this.noticeSequence,
    required this.popSequence,
    this.provisionSsid,
    this.provisionPassword,
    this.provisionRegion,
    this.bleCandidate,
    this.bleFailure,
  });

  final DeviceSetupFlowStage flow;
  final DeviceNamingSubmitState namingSubmit;
  final String boundPet;
  final String? license;
  final DeviceBindCode? bindCode;
  final int bindCodeRemainingSeconds;
  final bool bindCodeLoading;
  final bool bindCodeExpired;

  /// 手机二维码配网用的 Wi-Fi 账号与口令（仅 Wi-Fi 设备由手机出码时有值）。
  final String? provisionSsid;
  final String? provisionPassword;

  /// 手机侧安装地区（国家码 + IANA 时区），Wi-Fi 二维码的 `c` / `z` 由此生成。
  final DeviceProvisionRegion? provisionRegion;

  /// 手机二维码的实际内容：Wi-Fi 设备是配网协议串，4G 设备是绑定码本身。
  final String? phoneQrPayload;

  /// 二维码内容是否还在等安装地区解析（只有 Wi-Fi 设备会等待）。
  bool get phoneQrRegionPending =>
      provisionSsid != null && provisionRegion == null;

  final bool polling;
  final bool petPickerOpen;
  final bool wifiPickerOpen;
  final bool exitConfirmationOpen;
  final DeviceSetupFlowNotice? notice;
  final int noticeSequence;
  final int popSequence;

  /// 「蓝牙添加」真扫到的设备：扫到第一台就写进这里并停在「发现附近设备」。
  ///
  /// 用真实扫描器（`FlutterBluePlusBleDeviceScanner`）产出的候选，而不是早期
  /// 那条 1.5 秒定时器造的假设备；为空表示还没扫到（此时一直停在扫描中）。
  final DeviceAddBleCandidate? bleCandidate;

  /// 「蓝牙添加」扫描起不来的原因（蓝牙未开 / 无权限 / 不支持等）。
  ///
  /// 与主链路同一口径：真实扫描失败要如实告诉用户并可重试，不装作在扫描。
  final BleScannerFailure? bleFailure;

  factory DeviceSetupFlowState.initial(String primaryPet) {
    return DeviceSetupFlowState(
      flow: DeviceSetupFlowStage.scanHome,
      namingSubmit: DeviceNamingSubmitState.idle,
      boundPet: primaryPet,
      license: null,
      bindCode: null,
      bindCodeRemainingSeconds: 0,
      bindCodeLoading: false,
      bindCodeExpired: false,
      phoneQrPayload: null,
      polling: false,
      petPickerOpen: false,
      wifiPickerOpen: false,
      exitConfirmationOpen: false,
      notice: null,
      noticeSequence: 0,
      popSequence: 0,
    );
  }

  DeviceSetupFlowState copyWith({
    DeviceSetupFlowStage? flow,
    DeviceNamingSubmitState? namingSubmit,
    String? boundPet,
    Object? license = _unset,
    Object? bindCode = _unset,
    int? bindCodeRemainingSeconds,
    bool? bindCodeLoading,
    bool? bindCodeExpired,
    Object? provisionSsid = _unset,
    Object? provisionPassword = _unset,
    Object? provisionRegion = _unset,
    Object? phoneQrPayload = _unset,
    bool? polling,
    bool? petPickerOpen,
    bool? wifiPickerOpen,
    bool? exitConfirmationOpen,
    Object? notice = _unset,
    int? noticeSequence,
    int? popSequence,
    Object? bleCandidate = _unset,
    Object? bleFailure = _unset,
  }) {
    return DeviceSetupFlowState(
      flow: flow ?? this.flow,
      namingSubmit: namingSubmit ?? this.namingSubmit,
      boundPet: boundPet ?? this.boundPet,
      license: identical(license, _unset) ? this.license : license as String?,
      bindCode: identical(bindCode, _unset)
          ? this.bindCode
          : bindCode as DeviceBindCode?,
      bindCodeRemainingSeconds:
          bindCodeRemainingSeconds ?? this.bindCodeRemainingSeconds,
      bindCodeLoading: bindCodeLoading ?? this.bindCodeLoading,
      bindCodeExpired: bindCodeExpired ?? this.bindCodeExpired,
      provisionSsid: identical(provisionSsid, _unset)
          ? this.provisionSsid
          : provisionSsid as String?,
      provisionPassword: identical(provisionPassword, _unset)
          ? this.provisionPassword
          : provisionPassword as String?,
      provisionRegion: identical(provisionRegion, _unset)
          ? this.provisionRegion
          : provisionRegion as DeviceProvisionRegion?,
      phoneQrPayload: identical(phoneQrPayload, _unset)
          ? this.phoneQrPayload
          : phoneQrPayload as String?,
      polling: polling ?? this.polling,
      petPickerOpen: petPickerOpen ?? this.petPickerOpen,
      wifiPickerOpen: wifiPickerOpen ?? this.wifiPickerOpen,
      exitConfirmationOpen: exitConfirmationOpen ?? this.exitConfirmationOpen,
      notice: identical(notice, _unset)
          ? this.notice
          : notice as DeviceSetupFlowNotice?,
      noticeSequence: noticeSequence ?? this.noticeSequence,
      popSequence: popSequence ?? this.popSequence,
      bleCandidate: identical(bleCandidate, _unset)
          ? this.bleCandidate
          : bleCandidate as DeviceAddBleCandidate?,
      bleFailure: identical(bleFailure, _unset)
          ? this.bleFailure
          : bleFailure as BleScannerFailure?,
    );
  }
}
