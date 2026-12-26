// 蓝牙扫描所需的两项系统权限状态（附近设备 / 位置信息）。
//
// 为什么需要它（用户口径 2026-11-20）：flutter_blue_plus 起扫描失败时只回一句
// `permission denied`，分不出缺「附近设备」还是「位置信息」；而产品上希望按缺哪项
// 给不同文案、「去开启」也落到对应入口。原生侧：
// - Android `device/BlePermissionChannel.kt`：BLUETOOTH_SCAN + BLUETOOTH_CONNECT
//   （12+）与 ACCESS_FINE_LOCATION（仅 11 及以下，系统规定 BLE 扫描在旧版本
//   需要定位权限；12+ 的「附近设备」权限已覆盖扫描，不再连带申请定位）；
// - iOS `AppDelegate.swift`：`CBCentralManager.authorization` +
//   `CLLocationManager.authorizationStatus`。iOS 的 CoreBluetooth 本身不需要定位，
//   `locationRequired` 固定 false，且进入附近设备页不再申请定位。

import 'package:flutter/services.dart';

/// 附近设备（蓝牙）与位置信息的授权状态。
final class BlePermissionStatus {
  const BlePermissionStatus({
    required this.bluetooth,
    required this.location,
    this.locationRequired = true,
  });

  /// 「附近设备」权限（Android 12+ 的 BLUETOOTH_SCAN / BLUETOOTH_CONNECT）。
  final bool bluetooth;

  /// 位置信息权限（Android 的 ACCESS_FINE_LOCATION；iOS 的使用期间/始终授权）。
  final bool location;

  /// 扫描是否**真的**还需要定位权限。
  ///
  /// 只有 Android 11 及以下为 true（系统要求 BLE 扫描具备定位权限）；
  /// Android 12+ 与 iOS 为 false。缺省 true 与旧协议（原生未下发该字段）行为一致。
  final bool locationRequired;

  /// 扫描所需的权限是否齐备：定位只在 [locationRequired] 时计入。
  bool get bothGranted => bluetooth && (location || !locationRequired);

  bool get noneGranted => !bluetooth && (!locationRequired || !location);
}

/// 查询上面两项权限；通道不可用（桌面 / 预览）时返回 null，调用方回退到通用文案。
final class BlePermissionChannel {
  const BlePermissionChannel({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'furball_home/ble_permission';

  /// 原生调用悬挂时的兜底：失败卡不能被一个平台调用永久卡在「查询中」。
  static const Duration _timeout = Duration(seconds: 3);

  final MethodChannel _channel;

  /// 缺哪项就申请哪项（系统弹窗），弹窗结束后返回最新状态。
  ///
  /// 用户口径 2026-11-20：「为啥现在进入发现附近设备页面没有获取权限呢」——进入扫描
  /// 前先 `request`，系统才会弹「附近设备」授权框；Android 11 及以下才会连带申请
  /// 定位（系统规定该版本 BLE 扫描需要定位），12+ 与 iOS 不再申请定位。
  /// 通道不可用时返回 null。
  Future<BlePermissionStatus?> request() async {
    try {
      final raw = await _channel
          .invokeMethod<Map<Object?, Object?>>('request')
          .timeout(const Duration(seconds: 60), onTimeout: () => null);
      if (raw == null) return null;
      return BlePermissionStatus(
        bluetooth: raw['bluetooth'] == true,
        location: raw['location'] == true,
        // 旧协议没有该字段时按 true 处理，保持「必须定位」的历史行为。
        locationRequired: raw['locationRequired'] != false,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } on Object {
      return null;
    }
  }

  Future<BlePermissionStatus?> check() async {
    try {
      final raw = await _channel
          .invokeMethod<Map<Object?, Object?>>('check')
          .timeout(_timeout, onTimeout: () => null);
      if (raw == null) return null;
      return BlePermissionStatus(
        bluetooth: raw['bluetooth'] == true,
        location: raw['location'] == true,
        // 旧协议没有该字段时按 true 处理，保持「必须定位」的历史行为。
        locationRequired: raw['locationRequired'] != false,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } on Object {
      return null;
    }
  }
}
