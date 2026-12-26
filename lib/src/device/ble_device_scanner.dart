import 'dart:async';
import 'dart:convert';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../config/app_log.dart';
import '../tracker/tracker_models.dart';
import 'ble_permissions.dart';

const _bleLogTag = 'BLE_PROVISION';

void _logBle(String message) => appLog('[$_bleLogTag] $message');

/// 毛球配网过滤标识：协议文档写的是 AD 原始字节 `03 02 01 0A`。
///
/// Android 的 `ScanRecord` 会把 16-bit UUID 按 **小端** 还原成 `0x0A01`，
/// 所以 FlutterBluePlus 在 Android 上给出的 key 是 `Guid('0A01')`；
/// 而 `Guid('010A')` 是按字符串字节顺序构造的，二者并不相等。
/// 这里两种写法都接受：兼容 Android 的实际值，也兼容按原始字节回传的平台。
final _provisionServiceUuids = <Guid>[Guid('0A01'), Guid('010A')];

bool _hasMokuProvisionId(AdvertisementData data) {
  for (final uuid in _provisionServiceUuids) {
    if (data.serviceUuids.contains(uuid) ||
        data.serviceData.containsKey(uuid)) {
      return true;
    }
  }
  return false;
}

List<int>? _provisionServiceData(AdvertisementData data) {
  for (final uuid in _provisionServiceUuids) {
    final value = data.serviceData[uuid];
    if (value != null && value.isNotEmpty) return value;
  }
  return null;
}

/// 扫到的候选是否交给界面展示。
///
/// **放开上屏（用户口径 2026-10-10 晚）**：「蓝牙搜索」**扫到设备就直接显示出来**，
/// 不再屏蔽——主链路按候选列表实时刷新，新人向导扫到第一台即定格到「发现附近设备」；
/// 两条入口一处生效。
///
/// 扫描本身与失败提示不受本开关影响（真实申请蓝牙权限、真实起扫描、失败照实提示）。
/// 若以后又要「只扫描、不上屏」，把这里改成 `false`：候选仍会真扫到并写
/// `[DEVICE_BLE]` / `[DEVICE_SETUP_BLE]` 日志里的「UI 收到设备 …」，只是不交给界面。
const kReportBleScanCandidates = true;

/// 广播原始字节的小写十六进制串（无分隔符）。
String _hexBytes(List<int> bytes) =>
    bytes.map((v) => v.toRadixString(16).padLeft(2, '0')).join();

/// Service Data 全量（`uuid=hex`），空时为 `[]`。
String _hexServiceData(Map<Guid, List<int>> data) {
  if (data.isEmpty) return '[]';
  return data.entries
      .map((e) => '${e.key.str}=${_hexBytes(e.value)}')
      .join('|');
}

/// Manufacturer Specific Data 全量（`companyId=hex`），空时为 `[]`。
String _hexManufacturerData(Map<int, List<int>> data) {
  if (data.isEmpty) return '[]';
  return data.entries
      .map((e) => '0x${e.key.toRadixString(16)}=${_hexBytes(e.value)}')
      .join('|');
}

/// 与 App 端 BLE 配网协议相关的最小设备信息。
///
/// 字段来源：
/// - [license]：广播中的 `0x16` 服务数据（`0x010A`）；
/// - [name]：扫描回应中的设备名（`0x09`），或平台返回的名称；
/// - [is4g]、[deviceTypeLabel]、[productId]：扫描回应中的自定义属性
///   （AD Type `0xFF`，Flag="ZS"）。
final class BleDeviceCandidate {
  const BleDeviceCandidate({
    required this.remoteId,
    required this.license,
    required this.name,
    required this.rssi,
    required this.is4g,
    required this.deviceTypeLabel,
    this.needsLicenseRead = false,
    this.productId,
  });

  final String remoteId;
  final String license;
  final String name;
  final int rssi;
  final bool is4g;
  final String deviceTypeLabel;

  /// true 表示广播里带的是 16 字符身份短码（传统广播放不下 32 字节 License），
  /// 需要连上 0x2010 后读 0x2C12 特征取完整 License。
  final bool needsLicenseRead;
  final String? productId;

  /// 按文档解析一次扫描结果。无法确认是毛球设备时返回 null。
  static BleDeviceCandidate? fromScanResult(ScanResult result) {
    final data = result.advertisementData;
    if (!_hasMokuProvisionId(data)) {
      return null;
    }

    final license = _parseLicense(data);
    if (license == null || license.isEmpty) {
      return null;
    }

    final attributes = _parseManufacturerAttributes(data);
    final name = data.advName.isNotEmpty
        ? data.advName
        : result.device.platformName;

    return BleDeviceCandidate(
      remoteId: result.device.remoteId.toString(),
      license: license,
      name: name.trim().isEmpty ? '毛球设备' : name.trim(),
      rssi: result.rssi,
      is4g: attributes.is4g,
      deviceTypeLabel: attributes.deviceTypeLabel,
      needsLicenseRead: _isShortCode(license),
      productId: attributes.productId,
    );
  }

  /// 广播身份短码：License 后 8 字节的 16 个大写十六进制字符（方案 A 契约）。
  static bool _isShortCode(String value) {
    if (value.length != 16) return false;
    return RegExp(r'^[0-9A-F]{16}$').hasMatch(value);
  }

  static String? _parseLicense(AdvertisementData data) {
    final serviceData = _provisionServiceData(data);
    if (serviceData == null) {
      return null;
    }

    // 文档中的 AD 类型 0x16 服务数据为：
    // `0xHH, 0x16, 0x01, 0x0A, [LICENSE]`。
    // 不同平台解析器通常只把 UUID 后面的数据放进 serviceData，
    // 这里兼容“数据里也带 0x01 0x0A”的实现。
    final licenseBytes =
        serviceData.length >= 2 &&
            serviceData[0] == 0x01 &&
            serviceData[1] == 0x0A
        ? serviceData.sublist(2)
        : serviceData;
    if (licenseBytes.isEmpty) {
      return null;
    }

    try {
      final license = utf8.decode(licenseBytes, allowMalformed: false).trim();
      if (license.isEmpty) return null;
      if (license.codeUnits.any(
        (code) => code == 0 || code < 0x20 || code == 0x7F,
      )) {
        return null;
      }
      return license;
    } on FormatException {
      return null;
    }
  }

  static _ManufacturerAttributes _parseManufacturerAttributes(
    AdvertisementData data,
  ) {
    for (final raw in data.msd) {
      // AD Type 0xFF 的自定义属性由 `"ZS"` 开头。
      // FlutterBluePlus 的 msd 会把制造商 ID 的 low/high 两个字节重新拼回
      // 原始顺序，因此这里按原文判断 `'Z'(0x5A) + 'S'(0x53)`。
      if (raw.length < 2 || raw[0] != 0x5A || raw[1] != 0x53) {
        continue;
      }

      final version = raw.length > 2 ? raw[2] : null;
      final rawDeviceType = raw.length > 3 ? raw[3] : null;
      final productBytes = raw.length >= 8 ? raw.sublist(4, 8) : const <int>[];
      final is4g = rawDeviceType != null && (rawDeviceType & 0x80) != 0;
      final deviceTypeLabel = switch (rawDeviceType) {
        0x01 => 'Wi-Fi 设备',
        0x81 => '4G 设备',
        _ when is4g => '4G 设备',
        _ => '未知设备类型',
      };
      final productId = productBytes.isEmpty
          ? null
          : productBytes
                .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
                .join()
                .toUpperCase();

      return _ManufacturerAttributes(
        version: version,
        rawDeviceType: rawDeviceType,
        is4g: is4g,
        deviceTypeLabel: deviceTypeLabel,
        productId: productId,
      );
    }

    return const _ManufacturerAttributes.empty();
  }
}

final class _ManufacturerAttributes {
  const _ManufacturerAttributes({
    required this.version,
    required this.rawDeviceType,
    required this.is4g,
    required this.deviceTypeLabel,
    required this.productId,
  });

  const _ManufacturerAttributes.empty()
    : version = null,
      rawDeviceType = null,
      is4g = false,
      deviceTypeLabel = '未知设备类型',
      productId = null;

  final int? version;
  final int? rawDeviceType;
  final bool is4g;
  final String deviceTypeLabel;
  final String? productId;
}

enum BleScannerFailure {
  unsupported,
  bluetoothOff,
  permissionDenied,
  unavailable,
  unknown,
}

/// 「添加设备 · 蓝牙搜索」列表里的一行候选。
///
/// 一次扫描会同时产出两类设备，列表里混排、共用同一张卡片样式：
/// - 毛球自研设备：广播带服务 UUID `0x010A`（`BleDeviceCandidate`）；
/// - 几米宠物定位器：广播带服务 UUID `0xFEE9` / `0xFEE5`
///   （`TrackerScanCandidate`，A64A1/A64A2 平台）。
///
/// 用封闭联合而不是给 `BleDeviceCandidate` 加空字段：毛球设备那一套
/// license / is4g / needsLicenseRead 对定位器没有意义，混在一个类里会让
/// 下游到处判空。
sealed class DeviceAddBleCandidate {
  const DeviceAddBleCandidate();

  String get remoteId;
  int get rssi;

  /// 列表卡片标题。
  String get name;

  /// 列表卡片副标题（设备类型 + 身份码）；为空则卡片只显示设备名称。
  String? get summary;
}

final class MokuAddCandidate extends DeviceAddBleCandidate {
  const MokuAddCandidate(this.device);

  final BleDeviceCandidate device;

  @override
  String get remoteId => device.remoteId;

  @override
  int get rssi => device.rssi;

  @override
  String get name => device.name;

  @override
  String get summary => '${device.deviceTypeLabel} · 设备 ID：${device.license}';
}

final class TrackerAddCandidate extends DeviceAddBleCandidate {
  const TrackerAddCandidate(this.tracker);

  final TrackerScanCandidate tracker;

  @override
  String get remoteId => tracker.remoteId;

  @override
  int get rssi => tracker.rssi;

  @override
  String get name => tracker.name;

  @override
  // 几米设备卡片只显示设备名称（如 PET_62E922），不暴露品牌与 MAC。
  String? get summary => null;
}

final class BleScannerException implements Exception {
  const BleScannerException(this.failure, [this.message]);

  final BleScannerFailure failure;
  final String? message;

  @override
  String toString() => message ?? 'BLE 扫描失败（$failure）';
}

/// 蓝牙扫描抽象，便于在页面测试中注入假的扫描结果。
abstract interface class BleDeviceScanner {
  Stream<DeviceAddBleCandidate> get candidates;

  Future<void> start();

  Future<void> stop();

  Future<void> dispose();
}

/// 基于 flutter_blue_plus 的真实扫描器。
final class FlutterBluePlusBleDeviceScanner implements BleDeviceScanner {
  FlutterBluePlusBleDeviceScanner();

  final _candidates = StreamController<DeviceAddBleCandidate>.broadcast();
  StreamSubscription<List<ScanResult>>? _scanSubscription;
  bool _scanning = false;
  bool _stopRequested = false;

  @override
  Stream<DeviceAddBleCandidate> get candidates => _candidates.stream;

  @override
  Future<void> start() async {
    if (_scanning) return;
    _stopRequested = false;

    var supported = false;
    var adapterState = BluetoothAdapterState.unknown;
    _logBle('准备扫描：检查蓝牙支持与适配器状态');
    try {
      supported = await FlutterBluePlus.isSupported;
      if (supported) {
        adapterState = await FlutterBluePlus.adapterState.first;
      }
    } on Object catch (error) {
      _logBle('蓝牙支持检查失败：$error');
      throw BleScannerException(_failureFor(error), '$error');
    }

    _logBle('isSupported=$supported adapterState=$adapterState');
    if (!supported) {
      _logBle('当前设备不支持蓝牙');
      throw const BleScannerException(BleScannerFailure.unsupported);
    }
    if (adapterState != BluetoothAdapterState.on) {
      _logBle('蓝牙适配器未开启');
      throw const BleScannerException(BleScannerFailure.bluetoothOff);
    }

    try {
      // Android 12+ 的 BLE 扫描只依赖「附近设备」权限，定位不再是必需项；只有
      // Android 11 及以下才需要定位权限 + 定位服务总开关。这里按原生通道给的
      // `locationRequired` 决定是否让 flutter_blue_plus 连带申请 / 校验定位，
      // 避免 Dart 侧不申请、插件侧却报「缺定位权限」把扫描卡死。通道不可用时
      // 按 true 处理，保持旧行为。
      final permission = await const BlePermissionChannel().check();
      final requiresLocation = permission?.locationRequired ?? true;
      _scanSubscription = FlutterBluePlus.scanResults.listen(_handleResults);
      // 不用 `withServices` 做系统级过滤：Android 可能无法原样发送 AD Type 0x02
      // 的 Service UUID 列表，模拟器/部分固件会改用 0x03，或只发 0x16 身份数据。
      // 这里扫描全部广播，再由 [BleDeviceCandidate.fromScanResult] 统一过滤。
      _logBle('开始扫描：全量广播模式，Dart 层按 0x010A 过滤');
      await FlutterBluePlus.startScan(
        androidScanMode: AndroidScanMode.lowLatency,
        androidUsesFineLocation: requiresLocation,
        androidCheckLocationServices: requiresLocation,
      );
      if (_stopRequested) {
        await _scanSubscription?.cancel();
        _scanSubscription = null;
        try {
          if (FlutterBluePlus.isScanningNow) {
            await FlutterBluePlus.stopScan();
          }
        } on Object {
          // 启动过程中被停止，能停则停；失败也不影响页面退出。
        }
        return;
      }
      _scanning = true;
      _logBle('扫描已启动');
    } on Object catch (error) {
      _logBle('启动扫描失败：$error');
      await _scanSubscription?.cancel();
      _scanSubscription = null;
      throw BleScannerException(_failureFor(error), '$error');
    }
  }

  @override
  Future<void> stop() async {
    final wasActive = _scanning || _scanSubscription != null;
    if (!wasActive) return;
    _stopRequested = true;
    _logBle('停止扫描');
    final subscription = _scanSubscription;
    _scanSubscription = null;
    await subscription?.cancel();
    _scanning = false;
    try {
      if (FlutterBluePlus.isScanningNow) {
        await FlutterBluePlus.stopScan();
      }
    } on Object {
      _logBle('停止扫描失败，忽略');
      // 页面退出时停止失败不应影响主流程。
    }
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _candidates.close();
  }

  void _handleResults(List<ScanResult> results) {
    if (results.isNotEmpty) {
      _logBle('收到扫描结果，本批数量=${results.length}');
    }
    for (final result in results) {
      // 诊断：把强信号设备（近场，20cm 内必然 ≥ -45dBm）以及名字像几米定位器的
      // 设备（PET_xxxxxx / JIMI）的名称与 AD 结构全量打印，用于判断"设备是否
      // 在空口上出现、AD 里到底带了哪些字段"，不受任何候选过滤影响。
      final advName = result.advertisementData.advName;
      final platformName = result.device.platformName;
      final upperName = '$advName $platformName'.toUpperCase();
      final looksLikeTracker =
          upperName.contains('PET') || upperName.contains('JIMI');
      if (result.rssi >= -45 || looksLikeTracker) {
        final data = result.advertisementData;
        _logBle(
          '诊断设备 rssi=${result.rssi} remoteId=${result.device.remoteId} '
          'name="${data.advName}" platformName="$platformName" '
          'uuids=[${data.serviceUuids.map((u) => u.str).join(',')}] '
          'dataKeys=[${data.serviceData.keys.map((u) => u.str).join(',')}] '
          'mfgCount=${data.manufacturerData.length} '
          'serviceData=${_hexServiceData(data.serviceData)} '
          'manufacturerData=${_hexManufacturerData(data.manufacturerData)}',
        );
      }
      final moku = BleDeviceCandidate.fromScanResult(result);
      if (moku != null) {
        _logBle(
          '匹配到毛球设备 remoteId=${moku.remoteId} '
          'name=${moku.name} license=${moku.license} '
          'type=${moku.deviceTypeLabel} rssi=${moku.rssi} '
          'productId=${moku.productId ?? '-'}',
        );
        if (!_candidates.isClosed) _candidates.add(MokuAddCandidate(moku));
        continue;
      }
      // 几米宠物定位器（TagProtocol）：广播带 0xFEE9 / 0xFEE5，与毛球设备
      // 混排在同一个列表里。
      final tracker = TrackerScanCandidate.fromScanResult(result);
      if (tracker != null) {
        _logBle(
          '匹配到几米定位器 remoteId=${tracker.remoteId} '
          'name=${tracker.name} uuid=${tracker.matchedUuid} '
          'rssi=${tracker.rssi}',
        );
        if (!_candidates.isClosed) {
          _candidates.add(TrackerAddCandidate(tracker));
        }
        continue;
      }
      if (_hasProvisionFilterId(result.advertisementData)) {
        _logScanIgnored(result);
      }
    }
  }

  bool _hasProvisionFilterId(AdvertisementData data) {
    for (final uuid in _provisionServiceUuids) {
      if (data.serviceUuids.contains(uuid) ||
          data.serviceData.containsKey(uuid)) {
        return true;
      }
    }
    return false;
  }

  void _logScanIgnored(ScanResult result) {
    final data = result.advertisementData;
    final hasFilterId = _hasProvisionFilterId(data);
    final serviceUuids = data.serviceUuids.map((uuid) => uuid.str).join(',');
    final serviceDataKeys = data.serviceData.keys
        .map((uuid) => uuid.str)
        .join(',');
    _logBle(
      '忽略扫描结果 remoteId=${result.device.remoteId} '
      'name=${data.advName.isNotEmpty ? data.advName : result.device.platformName} '
      'rssi=${result.rssi} has010A=$hasFilterId '
      'serviceUuids=[$serviceUuids] serviceDataKeys=[$serviceDataKeys] '
      'manufacturerCount=${data.manufacturerData.length}',
    );
  }

  static BleScannerFailure _failureFor(Object error) {
    if (error is BleScannerException) {
      return error.failure;
    }
    final text = error.toString().toLowerCase();
    if (text.contains('permission') || text.contains('denied')) {
      return BleScannerFailure.permissionDenied;
    }
    if (text.contains('unsupported') ||
        text.contains('not supported') ||
        text.contains('missing plugin')) {
      return BleScannerFailure.unsupported;
    }
    if (text.contains('off') ||
        text.contains('disabled') ||
        text.contains('adapter')) {
      return BleScannerFailure.bluetoothOff;
    }
    return BleScannerFailure.unknown;
  }
}

/// 一次 BLE 扫描会话：起扫描 → 回吐候选 → 停止并释放。
///
/// 「添加设备」主链路与新人绑定向导要做的其实是同一件事——起扫描、按候选回吐、
/// 离开扫描步骤时停掉并释放，差别只在候选怎么用（一个是可点选的列表，一个是
/// 扫到第一台就停在「发现设备」）、失败往哪写。扫描器生命周期与失败映射收敛在
/// 这里，两处共用同一份实现，避免各写一份 start/subscribe/stop/dispose 再次漂移。
///
/// 用法：`BleScanSession(...)..start()`，离开时 `unawaited(session.stop())`。
final class BleScanSession {
  BleScanSession({
    required this.scanner,
    required this.onCandidate,
    required this.onFailure,
    required this.logTag,
  });

  /// 本次会话独占的扫描器：由调用方按入口（生产 / 测试替身）创建。
  final BleDeviceScanner scanner;

  /// 每扫到一台符合协议的设备（毛球设备 / 几米定位器）回调一次。
  final void Function(DeviceAddBleCandidate candidate) onCandidate;

  /// 扫描起不来时回调一次（蓝牙未开 / 无权限 / 不支持等），同一会话不重复回调。
  final void Function(BleScannerFailure failure) onFailure;

  /// 日志标签：两套入口各自的打点前缀，便于现场按入口区分。
  final String logTag;

  // ignore: cancel_subscriptions — 订阅在 stop() 里先取本地副本再 cancel（防重入），lint 只认字段直接调用
  StreamSubscription<DeviceAddBleCandidate>? _subscription;
  bool _closed = false;

  /// 开始扫描：先挂候选订阅再启动，避免启动期间到达的候选丢事件。
  void start() {
    if (_closed) return;
    _subscription ??= scanner.candidates.listen(onCandidate);
    unawaited(_run());
  }

  Future<void> _run() async {
    try {
      await scanner.start();
    } on BleScannerException catch (error) {
      appLog('[$logTag] 扫描失败 ${error.failure}: $error');
      if (!_closed) onFailure(error.failure);
    } on Object {
      appLog('[$logTag] 扫描发生未知错误');
      if (!_closed) onFailure(BleScannerFailure.unknown);
    }
  }

  /// 停止扫描并释放扫描器：重复调用是安全的空操作。
  Future<void> stop() async {
    if (_closed) return;
    _closed = true;
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) {
      appLog('[$logTag] 停止蓝牙搜索');
      await subscription.cancel();
    }
    await scanner.stop();
    await scanner.dispose();
  }
}
