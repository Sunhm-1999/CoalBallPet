import 'package:flutter_blue_plus/flutter_blue_plus.dart';

/// 定位器连接阶段（与原生桥下发的事件一一对应）。
enum TrackerConnectionPhase {
  idle,
  connecting,
  connected,
  authenticating,
  ready,
  disconnected,
  failed,
}

/// 几米（A64）定位器在运营平台上的归属。
///
/// 平台口径（2026-09-18 确认）：**几米设备的设备号直接用 IMEI**，不走毛球
/// 自研设备那套 32 位 license。这两个 ID 是几米设备归属的企业/产品，添加设备
/// 接口需要带上。
///
/// 注意：只有几米设备是这样，毛球自研设备仍按各自的 license 走。
const trackerCompanyId = 'CV30j1p2Gf4BAFli';
const trackerProductId = 'PV3Pe9jBuCEPnEYs';

/// 把蓝牙扫到的设备地址转成平台用的几米设备号。
///
/// 平台口径：几米定位器用 **MAC**（不是 IMEI）。设备广播里的地址在 Android 上
/// 是 `D8:27:4D:62:E9:22` 这种带分隔符的写法，而设备手册里 `CHECK#` 回复的
/// `MAC:` 字段是 `C3A2B5021F3C` 这种大写无分隔符写法，这里统一成后者。
String trackerLicenseFromMac(String? mac) =>
    (mac ?? '').trim().replaceAll(':', '').replaceAll('-', '').toUpperCase();

/// 判断一个标识是不是蓝牙广播 MAC 形态（12 位十六进制，`D8274D62E922`）。
///
/// 蓝牙添加链路手里只有广播地址，没有机身 IMEI；平台侧对这类设备单独按 MAC
/// 建索引，所以预检要落到 MAC 口径的接口上，不能按 license 口径查。
bool isTrackerMacIdentifier(String? value) {
  final normalized = (value ?? '').trim();
  return normalized.length == 12 &&
      RegExp(r'^[0-9A-Fa-f]{12}$').hasMatch(normalized);
}

/// 判断一个 license 是不是几米（A64）定位器。
///
/// 两条添加路径给出的形态不同，都要认：
/// - 扫设备二维码：内容是 15 位 IMEI（`868672080002808`）；
/// - 蓝牙添加：用设备 MAC 当设备号（`D8274D62E922`，12 位十六进制）。
///
/// 毛球自研设备的 license 是 16 位或 32 位十六进制，都不会命中这两个形态。
bool isTrackerLicense(String? license) {
  final value = (license ?? '').trim();
  if (value.length == 15 && RegExp(r'^[0-9]{15}$').hasMatch(value)) {
    return true;
  }
  return isTrackerMacIdentifier(value);
}

/// 几米宠物定位器（A64A1 / A64A2）扫描候选。
///
/// 方案 A：扫描统一由 flutter_blue_plus 负责，这里只做「是不是几米设备」的
/// 广播判定；连接与指令交互全部交给原生桥中的几米 SDK。
final class TrackerScanCandidate {
  const TrackerScanCandidate({
    required this.remoteId,
    required this.name,
    required this.rssi,
    required this.matchedUuid,
  });

  final String remoteId;
  final String name;
  final int rssi;

  /// 命中的服务 UUID（用于区分不同产品线）。
  final String matchedUuid;

  /// TagProtocol（宠物定位器）服务 UUID `0000FEE9-...`；官方 demo 扫描过滤
  /// 还用过 `0000FEE5-...`，两个都兼容。
  static const jimiServiceUuids = <String>[
    '0000fee9-0000-1000-8000-00805f9b34fb',
    '0000fee5-0000-1000-8000-00805f9b34fb',
  ];

  /// 归一化广播里的服务 UUID，用于比较。
  ///
  /// 同一颗广播，不同平台给出的写法并不一致：
  /// - Android（flutter_blue_plus）对 16/32 位 UUID 给**短写**：`fee9`、
  ///   `624d27d8`；实测几米定位器就是这一种。
  /// - 文档、iOS、以及电脑端扫描给的是**128 位全写**：
  ///   `0000fee9-0000-1000-8000-00805f9b34fb`。
  ///
  /// 所以比较前统一压成「去掉蓝牙 base UUID 后的短十六进制」，否则短写永远
  /// 匹配不上全写（曾经导致定位器在蓝牙搜索列表里扫不出来）。
  static String _canonicalUuid(String raw) {
    final hex = raw.toLowerCase().replaceAll('-', '');
    const baseUuidSuffix = '00001000800000805f9b34fb';
    if (hex.length == 32 && hex.endsWith(baseUuidSuffix)) {
      return hex.substring(0, 8).replaceFirst(RegExp(r'^0{4}'), '');
    }
    return hex;
  }

  /// 按广播判定是否为几米定位器；不是则返回 null。
  static TrackerScanCandidate? fromScanResult(ScanResult result) {
    final data = result.advertisementData;
    final advertised = <String>{
      for (final uuid in data.serviceUuids) uuid.str,
      for (final uuid in data.serviceData.keys) uuid.str,
    };
    if (advertised.isEmpty) return null;

    String? matched;
    for (final uuid in advertised) {
      final normalized = _canonicalUuid(uuid);
      for (final candidate in jimiServiceUuids) {
        if (normalized == _canonicalUuid(candidate)) {
          matched = candidate;
          break;
        }
      }
      if (matched != null) break;
    }
    if (matched == null) return null;

    final name = data.advName.isNotEmpty
        ? data.advName
        : result.device.platformName;
    return TrackerScanCandidate(
      remoteId: result.device.remoteId.toString(),
      name: name.trim().isEmpty ? '几米定位器' : name.trim(),
      rssi: result.rssi,
      matchedUuid: matched,
    );
  }
}

/// 设备信息上报（电量 / 信号 / 步数 / 运动状态）。
final class TrackerDeviceInfo {
  const TrackerDeviceInfo({
    this.battery,
    this.simSignal,
    this.bleSignal,
    this.stepCount,
    this.moveState,
    this.deviceUtcMs,
    this.tagOnly,
  });

  final int? battery;
  final int? simSignal;
  final int? bleSignal;
  final int? stepCount;

  /// 0：静止，1：运动。
  final int? moveState;
  final int? deviceUtcMs;
  final int? tagOnly;

  factory TrackerDeviceInfo.fromEvent(Map<String, Object?> event) {
    return TrackerDeviceInfo(
      battery: _intOf(event['battery']),
      simSignal: _intOf(event['simSignal']),
      bleSignal: _intOf(event['bleSignal']),
      stepCount: _intOf(event['stepCount']),
      moveState: _intOf(event['moveState']),
      deviceUtcMs: _intOf(event['utcTimestamp']),
      tagOnly: _intOf(event['tagOnly']),
    );
  }
}

/// 自检上报（TAG 合法性 / GPS 锁定 / 网络与软卡状态）。
final class TrackerSelfCheck {
  const TrackerSelfCheck({
    this.tagValid,
    this.gpsLocked,
    this.networkStatus,
    this.simStatus,
    this.simActivationProgress,
    this.simErrorCode,
  });

  final int? tagValid;
  final int? gpsLocked;
  final int? networkStatus;
  final int? simStatus;
  final int? simActivationProgress;
  final int? simErrorCode;

  factory TrackerSelfCheck.fromEvent(Map<String, Object?> event) {
    return TrackerSelfCheck(
      tagValid: _intOf(event['tagValid']),
      gpsLocked: _intOf(event['gpsLocked']),
      networkStatus: _intOf(event['networkStatus']),
      simStatus: _intOf(event['simStatus']),
      simActivationProgress: _intOf(event['simActivationProgress']),
      simErrorCode: _intOf(event['simErrorCode']),
    );
  }
}

/// 固件/系统信息上报（SN / IMEI / CSQ / 电压 / 平台域名）。
final class TrackerSysInfo {
  const TrackerSysInfo({
    this.sn,
    this.address,
    this.imei,
    this.csq,
    this.batteryVoltage,
    this.networkStatus,
    this.domainAndPort,
  });

  final String? sn;
  final String? address;
  final String? imei;
  final int? csq;
  final int? batteryVoltage;
  final int? networkStatus;
  final String? domainAndPort;

  factory TrackerSysInfo.fromEvent(Map<String, Object?> event) {
    return TrackerSysInfo(
      sn: _stringOf(event['sn']),
      address: _stringOf(event['address']),
      imei: _stringOf(event['imei']),
      csq: _intOf(event['csq']),
      batteryVoltage: _intOf(event['batteryVoltage']),
      networkStatus: _intOf(event['networkStatus']),
      domainAndPort: _stringOf(event['domainAndPort']),
    );
  }
}

/// 版本上报（蓝牙模块 / 通讯模块）。
final class TrackerVersionInfo {
  const TrackerVersionInfo({this.bluetoothVersion, this.communicationVersion});

  final String? bluetoothVersion;
  final String? communicationVersion;

  factory TrackerVersionInfo.fromEvent(Map<String, Object?> event) {
    return TrackerVersionInfo(
      bluetoothVersion: _stringOf(event['bluetoothVersion']),
      communicationVersion: _stringOf(event['communicationVersion']),
    );
  }
}

/// 告警上报。
final class TrackerAlarm {
  const TrackerAlarm({required this.alarmId, required this.utcTimeMillis});

  final int alarmId;
  final int utcTimeMillis;

  factory TrackerAlarm.fromMap(Map<Object?, Object?> map) {
    return TrackerAlarm(
      alarmId: _intOf(map['alarmId']) ?? 0,
      utcTimeMillis: _intOf(map['utcTimeMillis']) ?? 0,
    );
  }
}

int? _intOf(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

String? _stringOf(Object? value) {
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}
