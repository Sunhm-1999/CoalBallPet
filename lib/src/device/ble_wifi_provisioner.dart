import 'dart:async';
import 'dart:convert';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../config/app_log.dart';

const _bleWifiLogTag = 'BLE_WIFI_PROVISION';

/// 请求设备返回其 WiFi 芯片可连接网络列表的 TLV 命令。
///
/// 协议约定：`01 01 03 00 01 09 01`，其中 `09 01` 表示“获取 WiFi 列表”。
const bleWifiListRequest = <int>[0x01, 0x01, 0x03, 0x00, 0x01, 0x09, 0x01];

/// 蓝牙配网服务 UUID：协议与固件均为 `0x2010`（`010A` 只是广播过滤标识，
/// 不是服务 UUID）。
final _wifiProvisionServiceUuid = Guid('2010');

/// 方案 A：完整 License 读特征（广播只带 16 字符短码，连上后读这里）。
const bleWifiLicenseCharacteristicUuid = '00002c12-0000-1000-8000-00805f9b34fb';

/// 方案 B：设备主动推送完整 License 的通知特征（`0x2C13`）。
/// 设备在配网被接受/上线时推送 32 字节完整 License，App 无需再连一次读特征。
const bleWifiLicenseNotifyCharacteristicUuid =
    '00002c13-0000-1000-8000-00805f9b34fb';

/// 配网命令特征值的完整 128-bit UUID（不得用短 UUID 自行拼接）。
const bleWifiCommandCharacteristicUuid = '00002c11-0000-1000-8000-00805f9b34fb';

/// 设备上线成功通知特征值的完整 128-bit UUID（仅做标准 GATT 通知订阅）。
const bleWifiOnlineCharacteristicUuid = '00002c10-0000-1000-8000-00805f9b34fb';

final _wifiProvisionCommandCharacteristicUuid = Guid(
  bleWifiCommandCharacteristicUuid,
);
final _wifiProvisionOnlineCharacteristicUuid = Guid(
  bleWifiOnlineCharacteristicUuid,
);

/// 0x2C10 配网状态回复：`02 01 03 00 01 06 00` = 连接成功。
const bleWifiProvisionSuccessReply = <int>[
  0x02,
  0x01,
  0x03,
  0x00,
  0x01,
  0x06,
  0x00,
];

/// 是否为 0x2C10 配网状态回复（`02 01 03 00 01 06 <status>`）。
bool isProvisionStatusReply(List<int> value) {
  return value.length >= bleWifiProvisionSuccessReply.length &&
      value[0] == 0x02 &&
      value[1] == 0x01 &&
      value[2] == 0x03 &&
      value[3] == 0x00 &&
      value[4] == 0x01 &&
      value[5] == 0x06;
}

/// 是否为"连接成功"状态（兼容状态包后面还拼了完整 License 的老固件）。
bool isProvisionSuccessStatus(List<int> value) {
  return isProvisionStatusReply(value) && value.length > 6 && value[6] == 0x00;
}

/// 设备状态查询命令：`01 01 03 00 01 0C 01`
/// （信封 + `[长度=1][类型=0x0C][值=1]`）。
///
/// 为什么需要它：产品 License 是 32 字节，传统广播放不下（协议要求用扩展广播
/// 承载 43 字节广播包，而 CB2S/BK7231N 不支持扩展广播），广播里只能带 License
/// 后 8 字节的 16 个十六进制字符短码；而连上之后新增的读/通知特征
/// （0x2C12/0x2C13）会被 Android 的 GATT 属性缓存挡住（手机仍用旧特征表，
/// 新特征不可见，清理缓存接口在 Android 12+ 已失效）。
///
/// 因此复用 App 一定能看到的 `0x2C10` 通知通道做一次请求/应答：设备回
/// `02 01 28 00 20 0C <32 字节 License> 01 0D <SDK 状态> 01 06 00`。
/// 请求/应答可重试，且不必等设备上线（上线前链路就会被 WiFi 抢射频断开）。
const bleWifiLicenseQuery = <int>[0x01, 0x01, 0x03, 0x00, 0x01, 0x0C, 0x01];

/// 应答里完整 License 的 TLV 类型。
const _bleWifiLicenseTlvType = 0x0C;

/// 应答里设备 SDK 状态的 TLV 类型（0x0D 起协议尚未占用）。
const _bleWifiDeviceStateTlvType = 0x0D;

/// 设备 SDK 状态：已登录上线（对应固件回调 `Pet_SdkState` 的 3）。
///
/// 这是"设备真的联网了"的唯一可信信号：云端 `/devices/status/license/{license}`
/// 的在线状态由 MQTT 会话推导，设备掉线后最长要 ~1.5 个 keepalive（约 90 秒）
/// 才翻成离线；重配网时上一段会话还在，接口会在设备根本没联网时就直接回 ONLINE。
const int bleDeviceStateOnline = 3;

/// 解析设备返回的 License；不是 License 载荷时返回 null。
///
/// 兼容三种载荷：
/// - 标准应答：信封 `02 01 <len-lo> <len-hi>` + TLV `20 0C <License>`；
/// - 老固件的裸 License（32 字节）读特征返回；
/// - 老固件的 `7 字节状态 + 32 字节 License`（39 字节）通知。
String? parseBleLicenseResponse(List<int> value) {
  final fromEnvelope = _parseLicenseFromEnvelope(value);
  if (fromEnvelope != null) return fromEnvelope;
  if (value.length <= bleWifiProvisionSuccessReply.length) return null;
  final tail = isProvisionStatusReply(value)
      ? value.sublist(bleWifiProvisionSuccessReply.length)
      : value;
  if (tail.length < 8) return null;
  final license = String.fromCharCodes(tail).trim();
  if (license.isEmpty) return null;
  // License 是可打印 ASCII；WiFi 列表等二进制载荷会落在范围外，直接判非 License。
  if (license.codeUnits.any((code) => code < 0x20 || code > 0x7E)) return null;
  return license;
}

/// 读设备上报的 SDK 状态（3 = 已上线）；不是状态应答时返回 null。
int? parseBleDeviceState(List<int> value) {
  final field = _findEnvelopeField(value, _bleWifiDeviceStateTlvType);
  if (field == null || field.isEmpty) return null;
  return field[0];
}

/// 从信封 `02 01 <len-lo> <len-hi>` 的 TLV 区里取指定类型字段的内容。
List<int>? _findEnvelopeField(List<int> value, int fieldType) {
  if (value.length < 6) return null;
  if (value[0] != 0x02 || value[1] != 0x01) return null;
  final tlvLength = value[2] | (value[3] << 8);
  if (tlvLength <= 0 || 4 + tlvLength > value.length) return null;
  final tlvEnd = 4 + tlvLength;
  var offset = 4;
  while (offset + 2 <= tlvEnd) {
    final fieldLength = value[offset];
    if (offset + 2 + fieldLength > tlvEnd) break;
    if (value[offset + 1] == fieldType && fieldLength > 0) {
      return value.sublist(offset + 2, offset + 2 + fieldLength);
    }
    offset += 2 + fieldLength;
  }
  return null;
}

/// 从信封里取完整 License（`0x0C` 字段）。
String? _parseLicenseFromEnvelope(List<int> value) {
  final field = _findEnvelopeField(value, _bleWifiLicenseTlvType);
  if (field == null) return null;
  final license = String.fromCharCodes(field).trim();
  return license.isEmpty ? null : license;
}

void _logBleWifi(String message) => appLog('[$_bleWifiLogTag] $message');

/// 设备返回的一条可连接 WiFi 网络。
final class BleWifiNetwork {
  const BleWifiNetwork({
    required this.ssid,
    required this.rssi,
    required this.security,
  });

  final String ssid;
  final int rssi;
  final int security;

  String get securityLabel => switch (security) {
    0x00 => '开放网络',
    0x01 => 'WEP',
    0x02 => 'WPA-PSK',
    0x03 => 'WPA2-PSK',
    0x04 => 'WPA/WPA2-PSK',
    0x05 => 'WPA3-SAE',
    _ => '未知加密方式',
  };
}

final class BleWifiProvisioningException implements Exception {
  const BleWifiProvisioningException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 通过 BLE 向设备请求 WiFi 列表。
///
/// 当前流程只负责“连接 -> 发现服务 -> 写 0x2C11 命令 -> 接收/解析 WiFi 列表”。
abstract interface class BleWifiProvisioner {
  Future<List<BleWifiNetwork>> requestWifiNetworks({
    required String remoteId,
    Duration timeout,
  });

  /// 通过 0x2C11 特征值写入 Wi-Fi 配网配置，并等待 0x2C10 的 Notify
  /// 状态回复 `02 01 03 00 01 06 00`（连接成功）后才返回。
  ///
  /// 等待窗口默认 15 秒（至少 10~15 秒），写入后保持连接不断开；写入类型
  /// 必须是 WriteWithoutResponse，载荷为字节数组（信封 + TLV）。
  /// 0x2C10 只做标准 GATT 通知订阅（CCCD 0x2902 写 01 00），不发应用层报文。
  /// [bindCode] 可选：蓝牙配网流程未分配绑定码时传 null。
  Future<void> provisionWifi({
    required String remoteId,
    required String ssid,
    required String password,
    String? bindCode,
    String countryCode,
    String timezone,
    Duration timeout,
    void Function(String license)? onLicenseResolved,

    /// 真实进度（0~1）：只在这几个里程碑回调，供配网页进度条使用。
    void Function(double progress)? onProgress,
  });

  Future<void> disconnect({required String remoteId});
}

/// 组装配网写入载荷（信封 + TLV）。
///
/// 信封为 `01 01 <len-lo> <len-hi>`，长度字段回填 TLV 区字节数（小端 16-bit，
/// 即整包长度 - 4）；TLV 布局为 `[长度][类型][值]`：
/// 版本=01、SSID=02、密码=03、绑定码=04、时区=07、国家码=08。
final class BleWifiConfigPayloadBuilder {
  const BleWifiConfigPayloadBuilder._();

  static const _versionTlv = <int>[0x01, 0x01, 0x01];

  static List<int> build({
    required String ssid,
    required String password,
    String? bindCode,
    String countryCode = 'CN',
    String timezone = 'Asia/Shanghai',
  }) {
    final ssidBytes = utf8.encode(ssid);
    final passwordBytes = utf8.encode(password);
    final countryBytes = utf8.encode(countryCode);
    final timezoneBytes = utf8.encode(timezone);
    if (ssidBytes.isEmpty || ssidBytes.length > 32) {
      throw ArgumentError.value(ssid, 'ssid', 'SSID 长度必须为 1-32 字节');
    }
    if (passwordBytes.isEmpty || passwordBytes.length > 64) {
      throw ArgumentError.value(password, 'password', '密码长度必须为 1-64 字节');
    }
    if (countryBytes.length != 2) {
      throw ArgumentError.value(countryCode, 'countryCode', '国家码必须为 2 字节');
    }
    if (timezoneBytes.isEmpty || timezoneBytes.length > 64) {
      throw ArgumentError.value(timezone, 'timezone', '时区长度必须为 1-64 字节');
    }

    final bindCodeBytes = bindCode == null ? null : utf8.encode(bindCode);
    if (bindCodeBytes != null &&
        (bindCodeBytes.isEmpty || bindCodeBytes.length > 64)) {
      throw ArgumentError.value(bindCode, 'bindCode', '绑定码长度必须为 1-64 字节');
    }

    final tlvs = <int>[
      ..._versionTlv,
      ..._tlv(0x02, ssidBytes),
      ..._tlv(0x03, passwordBytes),
      ..._tlv(0x08, countryBytes),
      ..._tlv(0x07, timezoneBytes),
      if (bindCodeBytes != null) ..._tlv(0x04, bindCodeBytes),
    ];
    final tlvLength = tlvs.length;
    return <int>[
      0x01,
      0x01,
      tlvLength & 0xFF,
      (tlvLength >> 8) & 0xFF,
      ...tlvs,
    ];
  }

  static List<int> _tlv(int type, List<int> value) => <int>[
    value.length,
    type,
    ...value,
  ];
}

/// 基于 flutter_blue_plus 的真实 BLE WiFi 配网客户端。
final class FlutterBluePlusBleWifiProvisioner implements BleWifiProvisioner {
  FlutterBluePlusBleWifiProvisioner();

  @override
  Future<List<BleWifiNetwork>> requestWifiNetworks({
    required String remoteId,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final device = BluetoothDevice.fromId(remoteId);
    final responseController = StreamController<List<int>>();
    final responseSubscriptions = <StreamSubscription<List<int>>>[];

    try {
      _logBleWifi('连接设备 remoteId=$remoteId');
      if (!device.isConnected) {
        // TODO(haiming): FlutterBluePlus 2.x 要求传入 License。当前项目未配置
        // 商业 License，先使用 nonprofit；正式商业发布前需替换为 License.commercial。
        await device.connect(license: License.nonprofit, timeout: timeout);
      }
      _logBleWifi('设备已连接 remoteId=$remoteId');

      final services = await device.discoverServices(
        subscribeToServicesChanged: true,
        timeout: 15,
      );
      final command = _findCharacteristic(services);
      if (command == null) {
        _logDiscoveredServices(services);
        throw BleWifiProvisioningException(
          '未找到 WiFi 配网特征值 ${_wifiProvisionCommandCharacteristicUuid.str}',
        );
      }

      _logBleWifi(
        '找到配网特征值 service=${command.serviceUuid.str} '
        'characteristic=${command.characteristicUuid.str}',
      );

      // 只订阅 0x2C10 通知特征：WiFi 列表响应与配网状态都走 0x2C10。
      // 不能全量订阅所有通知特征，否则会碰到小米互联(fcc0)等需要配对/加密的
      // 系统特征，OPPO/其它厂商手机会弹系统蓝牙配对框，导致列表请求失败。
      final online = _findOnlineCharacteristic(services);
      if (online == null) {
        throw BleWifiProvisioningException(
          '未找到 0x2C10 配网状态特征值 '
          '${_wifiProvisionOnlineCharacteristicUuid.str}，无法接收 WiFi 列表响应',
        );
      }
      await online.setNotifyValue(true);
      responseSubscriptions.add(
        online.onValueReceived.listen(
          responseController.add,
          onError: responseController.addError,
        ),
      );
      _logBleWifi('已订阅 0x2C10 通知特征值，等待 WiFi 列表响应');
      const subscribedResponseCharacteristicCount = 1;

      _logBleWifi('写入 WiFi 列表请求 ${_formatHex(bleWifiListRequest)}');
      await command.write(
        bleWifiListRequest,
        withoutResponse: true,
        timeout: 10,
      );

      final List<int> response;
      if (subscribedResponseCharacteristicCount > 0) {
        // 跳开设备在订阅瞬间可能推来的完整 License（老固件会在写 CCCD 时补
        // 推一次），只取真正的 WiFi 列表回复，避免把 License 当列表解析。
        response = await responseController.stream
            .firstWhere((value) => parseBleLicenseResponse(value) == null)
            .timeout(timeout);
      } else if (command.properties.read) {
        _logBleWifi('设备没有通知特征值，回退为读取配网特征值');
        response = await command.read(timeout: 10);
      } else {
        throw const BleWifiProvisioningException('设备未提供可接收 WiFi 列表响应的通知或读取特征值');
      }

      _logBleWifi('收到 WiFi 列表响应 ${_formatHex(response)}');
      return BleWifiNetworkParser.parse(response);
    } on BleWifiProvisioningException {
      rethrow;
    } on Object catch (error) {
      _logBleWifi('获取 WiFi 列表失败：$error');
      throw BleWifiProvisioningException('获取设备 WiFi 列表失败：$error');
    } finally {
      for (final subscription in responseSubscriptions) {
        await subscription.cancel();
      }
      await responseController.close();
    }
  }

  @override
  Future<void> provisionWifi({
    required String remoteId,
    required String ssid,
    required String password,
    String? bindCode,
    String countryCode = 'CN',
    String timezone = 'Asia/Shanghai',
    // 设备侧要经历：WiFi 关联（可能重试）+ HTTPS 地址发现 + MQTT TLS 连接
    // + DeviceLogin，实测 30~60 秒；这里给 90 秒窗口，避免正常联网被判超时。
    Duration timeout = const Duration(seconds: 90),
    void Function(String license)? onLicenseResolved,
    void Function(double progress)? onProgress,
  }) async {
    final payload = BleWifiConfigPayloadBuilder.build(
      ssid: ssid,
      password: password,
      bindCode: bindCode,
      countryCode: countryCode,
      timezone: timezone,
    );
    final device = BluetoothDevice.fromId(remoteId);
    StreamSubscription<List<int>>? onlineSubscription;
    // 进度里程碑（与设备侧真实阶段一一对应，避免"进度条跑完还在等"）：
    // 0.06 开始建立链路 → 0.10 找到配网特征 → 0.18 拿到完整 License →
    // 0.22 已下发 Wi-Fi 参数 → 0.28 设备已接受参数（开始连 Wi-Fi）。
    onProgress?.call(0.06);
    try {
      _logBleWifi(
        '写入 Wi-Fi 配置 remoteId=$remoteId connected=${device.isConnected}',
      );
      if (!device.isConnected) {
        await device.connect(license: License.nonprofit, timeout: timeout);
      }
      // 固件 GATT 表已经固定，不再每次 clearGattCache：Android 13 上
      // BluetoothGatt.refresh() 会触发一次断链/重连，紧接着的首次 write
      // 很容易落在重连窗口里，App 表现为 6%「Wi-Fi 配置发送失败」。
      _logBleWifi('跳过 GATT 缓存清理（固件表已固定，避免 refresh 断链）');
      final services = await device.discoverServices(
        subscribeToServicesChanged: true,
        timeout: 15,
      );
      final command = _findCharacteristic(services);
      if (command == null) {
        throw BleWifiProvisioningException(
          '未找到 WiFi 配网特征值 ${_wifiProvisionCommandCharacteristicUuid.str}',
        );
      }

      // 订阅 0x2C10 上线成功通知：先监听再开启通知，避免设备立即上报时漏收。
      // setNotifyValue(true) 会向 CCCD 描述符 0x2902 写 01 00。
      final online = _findOnlineCharacteristic(services);
      if (online == null) {
        throw BleWifiProvisioningException(
          '未找到 0x2C10 配网状态特征值 '
          '${_wifiProvisionOnlineCharacteristicUuid.str}，无法确认配网结果',
        );
      }
      onProgress?.call(0.10);
      // 状态回复与"上线时补发的完整 License"用同一个 Completer/回调承接：
      // 监听必须在 setNotifyValue(true) 之前挂好，否则设备在订阅那一刻推来的
      // 那一帧会被丢掉（广播流不缓存，之前 75 秒等不到 License 的根因之一）。
      final statusCompleter = Completer<List<int>>();
      var licenseResolved = false;
      onlineSubscription = online.onValueReceived.listen((value) {
        if (!statusCompleter.isCompleted && isProvisionStatusReply(value)) {
          statusCompleter.complete(value);
        }
        if (licenseResolved || onLicenseResolved == null) return;
        final license = parseBleLicenseResponse(value);
        if (license == null) return;
        licenseResolved = true;
        _logBleWifi('收到 0x2C10 完整 License len=${license.length}');
        onLicenseResolved(license);
      });
      await online.setNotifyValue(true);

      // 先要完整 License，再下发 WiFi 参数：设备一接受参数就会停广播、把射频让给
      // WiFi，链路常在几秒内被监督超时断开（固件日志 reason=8），那时再要就晚了。
      // 上层拿到完整 License 才能用云端状态接口查在线（广播里只有 16 字符短码）。
      if (onLicenseResolved != null && !licenseResolved) {
        var license = await requestBleDeviceLicense(
          command: command,
          online: online,
        );
        // 兜底：直接读 0x2C10（固件同时开放了 Read），老固件靠读这一路返回 License。
        if (license == null) {
          try {
            final licenseValue = await online.read(timeout: 5);
            _logBleWifi('读取 0x2C10 返回 ${licenseValue.length} 字节');
            license = parseBleLicenseResponse(licenseValue);
          } on Object catch (error) {
            _logBleWifi('读取 0x2C10 完整 License 失败：$error');
          }
        }
        if (license != null) {
          licenseResolved = true;
          onLicenseResolved(license);
          onProgress?.call(0.18);
        } else {
          _logBleWifi('未取得完整 License，先继续下发 WiFi 参数');
        }
      }

      _logBleWifi('写入 Wi-Fi 配置载荷 ${_formatHex(payload)}');
      onProgress?.call(0.22);
      // Android/FlutterBluePlus 对超过 20 字节的 withoutResponse 写并不总是
      // 拆包；整包 40~50 字节会被控制器静默丢掉，设备侧连 ATT write 都收不到，
      // App 就永远停在 22%。按 20 字节 AT 单包上限主动分片，固件已有重组。
      const chunkSize = 20;
      for (var offset = 0; offset < payload.length; offset += chunkSize) {
        final end = (offset + chunkSize < payload.length)
            ? offset + chunkSize
            : payload.length;
        await command.write(
          payload.sublist(offset, end),
          withoutResponse: true,
          timeout: timeout.inSeconds,
        );
        if (end < payload.length) {
          await Future<void>.delayed(const Duration(milliseconds: 30));
        }
      }

      _logBleWifi(
        '等待 0x2C10 配网状态回复 '
        '${_formatHex(bleWifiProvisionSuccessReply)}（保持连接，'
        '最长 ${timeout.inSeconds} 秒；期间设备在连 WiFi/上线，属正常等待）…',
      );
      final List<int> value;
      try {
        // 监听已挂在写入之前，这里不会漏掉设备在写入瞬间回的包。
        value = await statusCompleter.future.timeout(timeout);
      } on TimeoutException {
        throw BleWifiProvisioningException(
          '等待 0x2C10 配网状态回复超时（${timeout.inSeconds} 秒）',
        );
      }
      if (!isProvisionSuccessStatus(value)) {
        final status = value.length > 6 ? value[6] : 0xFF;
        throw BleWifiProvisioningException(
          '设备返回配网状态 0x${status.toRadixString(16).padLeft(2, '0')}，'
          '期望 ${_formatHex(bleWifiProvisionSuccessReply)}（连接成功）',
        );
      }
      _logBleWifi('收到 0x2C10 连接成功回复 ${_formatHex(value)}');
      onProgress?.call(0.28);
      _logBleWifi('Wi-Fi 配置写入完成，保持连接不断开');
    } on BleWifiProvisioningException {
      rethrow;
    } on Object catch (error) {
      _logBleWifi('写入 Wi-Fi 配置失败：$error');
      throw BleWifiProvisioningException('写入 Wi-Fi 配置失败：$error');
    } finally {
      await onlineSubscription?.cancel();
    }
  }

  @override
  Future<void> disconnect({required String remoteId}) async {
    final device = BluetoothDevice.fromId(remoteId);
    if (device.isConnected) {
      await device.disconnect();
    }
  }

  BluetoothCharacteristic? _findCharacteristic(
    List<BluetoothService> services,
  ) => _findProvisionCommandCharacteristic(services);

  BluetoothCharacteristic? _findOnlineCharacteristic(
    List<BluetoothService> services,
  ) => _findProvisionOnlineCharacteristic(services);
}

/// 在已发现的服务里找配网命令特征（`0x2C11`）。
BluetoothCharacteristic? _findProvisionCommandCharacteristic(
  List<BluetoothService> services,
) {
  // 优先按服务 + 特征值精确匹配；再退化为全局查找 0x2C11，方便固件把
  // 配网命令放在其他服务里时仍能工作。
  for (final service in services) {
    if (service.uuid == _wifiProvisionServiceUuid) {
      for (final characteristic in service.characteristics) {
        if (characteristic.uuid == _wifiProvisionCommandCharacteristicUuid) {
          return characteristic;
        }
      }
    }
  }
  for (final service in services) {
    for (final characteristic in service.characteristics) {
      if (characteristic.uuid == _wifiProvisionCommandCharacteristicUuid) {
        return characteristic;
      }
    }
  }
  return null;
}

/// 在已发现的服务里找配网状态/通知特征（`0x2C10`）。
BluetoothCharacteristic? _findProvisionOnlineCharacteristic(
  List<BluetoothService> services,
) {
  for (final service in services) {
    for (final characteristic in service.characteristics) {
      if (characteristic.uuid == _wifiProvisionOnlineCharacteristicUuid) {
        return characteristic;
      }
    }
  }
  return null;
}

/// 打印一次发现到的服务与特征，便于定位 GATT 缓存/特征缺失问题。
void _logDiscoveredServices(List<BluetoothService> services) {
  for (final service in services) {
    _logBleWifi(
      '已发现服务 ${service.uuid.str}，特征值：'
      '${service.characteristics.map((c) => c.uuid.str).join(', ')}',
    );
  }
}

/// 解析设备返回的 WiFi 列表。
///
/// 每条记录以 `0x0A` 开始，后面依次为 `ssid_len`、SSID、`security`、`rssi`。
/// 如果列表为空，则响应可能只有状态字段、不包含 `0x0A`，此时返回空列表。
final class BleWifiNetworkParser {
  const BleWifiNetworkParser._();

  static List<BleWifiNetwork> parse(List<int> bytes) {
    final networks = <BleWifiNetwork>[];
    for (var index = 0; index < bytes.length; index++) {
      if (bytes[index] != 0x0A) {
        continue;
      }

      final ssidLengthOffset = index + 1;
      if (ssidLengthOffset >= bytes.length) {
        continue;
      }
      final ssidLength = bytes[ssidLengthOffset];
      if (ssidLength <= 0 || ssidLength > 32) {
        continue;
      }

      final ssidStart = ssidLengthOffset + 1;
      final securityOffset = ssidStart + ssidLength;
      final rssiOffset = securityOffset + 1;
      if (rssiOffset >= bytes.length) {
        continue;
      }

      final ssid = utf8
          .decode(
            bytes.sublist(ssidStart, securityOffset),
            allowMalformed: true,
          )
          .trim();
      if (ssid.isEmpty) {
        continue;
      }

      final security = bytes[securityOffset];
      final rawRssi = bytes[rssiOffset];
      final rssi = rawRssi > 0x7F ? rawRssi - 0x100 : rawRssi;
      networks.add(BleWifiNetwork(ssid: ssid, rssi: rssi, security: security));

      // 跳过 SSID，后续字节（security/rssi/状态等）继续由外层扫描，以便
      // 能识别下一条 `0x0A` 记录。
      index += ssidLength;
    }
    return networks;
  }
}

String _formatHex(List<int> bytes) {
  return bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0').toUpperCase())
      .join(' ');
}

/// 通过 `0x2C10` 通知通道向设备要一次状态应答：把 [bleWifiLicenseQuery]
/// 写到 `0x2C11`，设备回一条含 License 与 SDK 状态的应答，返回原始载荷。
///
/// 请求/应答可重试，且只用到 App 一定能看到的 `0x2C10`/`0x2C11`，不受
/// Android GATT 属性缓存影响（新增特征 `0x2C12`/`0x2C13` 会被旧缓存挡住）。
/// 设备不支持该命令（老固件）或链路已断时返回 null。
Future<List<int>?> requestBleDeviceStatus({
  required BluetoothCharacteristic command,
  required BluetoothCharacteristic online,
  Duration perAttempt = const Duration(seconds: 3),
  int attempts = 3,
}) async {
  final completer = Completer<List<int>>();
  final subscription = online.onValueReceived.listen((value) {
    if (completer.isCompleted) return;
    if (parseBleLicenseResponse(value) == null &&
        parseBleDeviceState(value) == null) {
      return;
    }
    completer.complete(value);
  });
  try {
    for (var attempt = 0; attempt < attempts; attempt++) {
      try {
        await command.write(
          bleWifiLicenseQuery,
          withoutResponse: true,
          timeout: 10,
        );
      } on Object catch (error) {
        _logBleWifi('请求设备状态写入失败（第 ${attempt + 1} 次）：$error');
        continue;
      }
      try {
        return await completer.future.timeout(perAttempt);
      } on TimeoutException {
        _logBleWifi('等待设备状态应答超时（第 ${attempt + 1} 次）');
      }
    }
    return null;
  } finally {
    await subscription.cancel();
  }
}

/// 向设备要一次完整 License（身份短码 → 完整 License）。失败返回 null。
Future<String?> requestBleDeviceLicense({
  required BluetoothCharacteristic command,
  required BluetoothCharacteristic online,
  Duration perAttempt = const Duration(seconds: 3),
  int attempts = 3,
}) async {
  final response = await requestBleDeviceStatus(
    command: command,
    online: online,
    perAttempt: perAttempt,
    attempts: attempts,
  );
  if (response == null) return null;
  final license = parseBleLicenseResponse(response);
  if (license != null) {
    _logBleWifi('已取得设备完整 License len=${license.length}');
  }
  return license;
}

/// 等设备自己确认“已联网上线”（SDK 状态 3）。
///
/// 为什么不看云端：`/devices/status/license/{license}` 的在线状态由 MQTT 会话
/// 推导，设备掉线后最长要 ~1.5 个 keepalive（约 90 秒）才翻成离线。重配网时
/// 上一段会话还在，接口会在设备根本还没连上 WiFi 时就回 ONLINE，App 于是提前
/// 跳到命名页，甚至给一个从没联网的设备建绑定。
///
/// 这里改成直接问设备：先用还活着的链路轮询；链路被 WiFi 抢射频断开
/// （固件日志常见 `reason=8`）时，按原地址重连再问——固件上线后会重新开广播，
/// 所以能重新连上。[remoteId] 是配网时用的 BLE 地址。
Future<bool> waitBleDeviceOnline({
  required String remoteId,
  Duration timeout = const Duration(seconds: 75),
  Duration pollInterval = const Duration(milliseconds: 1200),

  /// 真实进度（0~1）：按设备上报的 SDK 状态推进，3（已登录上线）即 100%。
  void Function(double progress)? onProgress,
}) async {
  final device = BluetoothDevice.fromId(remoteId);
  List<BluetoothService>? services;
  BluetoothCharacteristic? command;
  BluetoothCharacteristic? online;
  final deadline = DateTime.now().add(timeout);
  var subscribed = false;
  var lastState = -1;
  DateTime? lastFailureLoggedAt;

  // 轮询开始 = 设备已经在连 Wi-Fi/接入云端：0.30 起步。
  onProgress?.call(0.30);
  while (DateTime.now().isBefore(deadline)) {
    try {
      if (!device.isConnected) {
        await device.connect(
          license: License.nonprofit,
          // 设备上线后会重新开广播；失败通常只是它还在连 WiFi，很快重试。
          timeout: const Duration(seconds: 3),
        );
        // 重连后 CCCD 订阅失效，特征句柄本身仍然有效（同一设备的 ATT 表不变），
        // 所以复用已发现的服务、只补一次订阅，省掉每次约 2 秒的服务发现。
        subscribed = false;
      }
      if (command == null || online == null) {
        services ??= await device.discoverServices(
          subscribeToServicesChanged: true,
          timeout: 10,
        );
        command = _findProvisionCommandCharacteristic(services);
        online = _findProvisionOnlineCharacteristic(services);
      }
      if (command != null && online != null) {
        if (!subscribed) {
          await online.setNotifyValue(true);
          subscribed = true;
        }
        final response = await requestBleDeviceStatus(
          command: command,
          online: online,
          perAttempt: const Duration(seconds: 3),
          attempts: 1,
        );
        final state = response == null ? null : parseBleDeviceState(response);
        if (state != null) {
          if (state != lastState) {
            lastState = state;
            _logBleWifi('设备上报 SDK 状态=$state（$bleDeviceStateOnline=已上线）');
            // 设备侧状态：0 刚启动 → 1 连 MQTT 中 → 2 MQTT 已连 → 3 已登录上线。
            onProgress?.call(switch (state) {
              <= 0 => 0.35,
              1 => 0.50,
              2 => 0.75,
              _ => 1.0,
            });
          }
          if (state >= bleDeviceStateOnline) {
            _logBleWifi('设备已确认上线（SDK 状态=$state）');
            onProgress?.call(1.0);
            return true;
          }
        }
      }
    } on Object catch (error) {
      // 链路被 WiFi 抢射频断开、设备还没重新开广播都属于正常等待，继续重试。
      subscribed = false;
      final now = DateTime.now();
      if (lastFailureLoggedAt == null ||
          now.difference(lastFailureLoggedAt) > const Duration(seconds: 15)) {
        lastFailureLoggedAt = now;
        _logBleWifi('等待设备上线时连接/查询失败（继续重试）：$error');
      }
    }
    await Future<void>.delayed(pollInterval);
  }
  _logBleWifi('等待设备上线超时（${timeout.inSeconds} 秒）');
  return false;
}

/// 读取设备完整 License（供"只有广播短码"的流程补全身份）。
///
/// 传统广播放不下 32 字节 License，广播里只有 16 字符短码。优先走
/// `0x2C10` 通知通道的请求/应答（[requestBleDeviceLicense]），再退化为读
/// `0x2C12` 特征；两条路都拿不到时返回 null。拿到后校验 License 后 8 字节
/// 十六进制与广播短码一致，避免拿到别的设备。
Future<String?> readBleDeviceLicense(
  String remoteId, {
  Duration timeout = const Duration(seconds: 15),
  String? shortCode,
}) async {
  final device = BluetoothDevice.fromId(remoteId);
  final bool wasConnected = device.isConnected;
  try {
    if (!wasConnected) {
      await device.connect(license: License.nonprofit, timeout: timeout);
    }
    final services = await device.discoverServices(
      subscribeToServicesChanged: true,
      timeout: 15,
    );
    String? license;
    final command = _findProvisionCommandCharacteristic(services);
    final online = _findProvisionOnlineCharacteristic(services);
    if (command != null && online != null) {
      await online.setNotifyValue(true);
      license = await requestBleDeviceLicense(command: command, online: online);
    }
    license ??= await _readLicenseCharacteristic(services);
    if (license == null) return null;
    if (shortCode != null && shortCode.isNotEmpty) {
      final suffix = license.length >= 8
          ? license.substring(license.length - 8)
          : license;
      final expected = shortCode.toUpperCase();
      final actual = suffix.codeUnits
          .map((c) => c.toRadixString(16).padLeft(2, '0'))
          .join()
          .toUpperCase();
      if (actual != expected) {
        _logBleWifi('License 短码校验失败 expected=$expected actual=$actual');
        return null;
      }
    }
    _logBleWifi('读取完整 License 成功 len=${license.length}');
    return license;
  } on Object catch (error) {
    _logBleWifi('读取完整 License 失败：$error');
    return null;
  } finally {
    if (!wasConnected) {
      await device.disconnect();
    }
  }
}

/// 退化路径：读 `0x2C12` 完整 License 特征（手机新装/缓存新鲜时可用）。
Future<String?> _readLicenseCharacteristic(
  List<BluetoothService> services,
) async {
  for (final service in services) {
    for (final characteristic in service.characteristics) {
      if (characteristic.characteristicUuid.str.toLowerCase() !=
          bleWifiLicenseCharacteristicUuid) {
        continue;
      }
      final value = await characteristic.read(timeout: 10);
      if (value.isEmpty) return null;
      final license = String.fromCharCodes(value).trim();
      if (license.isEmpty) return null;
      return license;
    }
  }
  _logBleWifi('未找到 $bleWifiLicenseCharacteristicUuid 特征值');
  return null;
}

/// 按广播短码扫描找到设备并读取完整 License（方案 A 的收尾步骤）。
///
/// 适用于拿不到 BLE remoteId 的流程：先扫广播，找到 0x010A 服务数据里
/// 短码匹配的设备，连上后读 0x2C12 返回完整 License；失败返回 null。
Future<String?> readBleLicenseByShortCode(
  String shortCode, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final target = shortCode.trim().toUpperCase();
  if (target.isEmpty) return null;
  final completer = Completer<String?>();
  final subscription = FlutterBluePlus.scanResults.listen((results) {
    for (final result in results) {
      if (completer.isCompleted) return;
      final serviceData = result.advertisementData.serviceData[Guid('010A')];
      if (serviceData == null || serviceData.isEmpty) continue;
      final bytes =
          serviceData.length >= 2 &&
              serviceData[0] == 0x01 &&
              serviceData[1] == 0x0A
          ? serviceData.sublist(2)
          : serviceData;
      if (String.fromCharCodes(bytes).trim().toUpperCase() != target) continue;
      final remoteId = result.device.remoteId.toString();
      _logBleWifi('按短码 $target 找到设备 $remoteId，开始读完整 License');
      unawaited(
        readBleDeviceLicense(remoteId, shortCode: target).then((license) {
          if (!completer.isCompleted) completer.complete(license);
        }),
      );
    }
  });
  try {
    await FlutterBluePlus.startScan(timeout: timeout);
    return await completer.future.timeout(timeout, onTimeout: () => null);
  } on Object catch (error) {
    _logBleWifi('按短码读取完整 License 失败：$error');
    return null;
  } finally {
    await subscription.cancel();
    try {
      if (FlutterBluePlus.isScanningNow) {
        await FlutterBluePlus.stopScan();
      }
    } on Object {
      // 停止扫描失败不影响结果。
    }
  }
}
