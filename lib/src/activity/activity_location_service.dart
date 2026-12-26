import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';

import 'app_settings_launcher.dart';

enum PhoneLocationStatus {
  ready,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  unavailable,
}

class PhoneLocationSnapshot {
  const PhoneLocationSnapshot({
    required this.latitude,
    required this.longitude,
    this.accuracyM = 0,
  });

  final double latitude;
  final double longitude;
  final double accuracyM;

  /// 值相等语义：定位 provider 的三个消费页面（定位 / 运动健康地图 / 演示地图）
  /// 都是整对象 watch，静止时每 10s 一拍若返回同一坐标就不应再通知（§4 P2-3）。
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PhoneLocationSnapshot &&
        other.latitude == latitude &&
        other.longitude == longitude &&
        other.accuracyM == accuracyM;
  }

  @override
  int get hashCode => Object.hash(latitude, longitude, accuracyM);
}

class ActivityLocationCheck {
  const ActivityLocationCheck._(this.status);

  final PhoneLocationStatus status;

  static const ready = ActivityLocationCheck._(PhoneLocationStatus.ready);
  static const serviceDisabled = ActivityLocationCheck._(
    PhoneLocationStatus.serviceDisabled,
  );
  static const permissionDenied = ActivityLocationCheck._(
    PhoneLocationStatus.permissionDenied,
  );
  static const permissionDeniedForever = ActivityLocationCheck._(
    PhoneLocationStatus.permissionDeniedForever,
  );
  static const unavailable = ActivityLocationCheck._(
    PhoneLocationStatus.unavailable,
  );

  bool get isReady => status == PhoneLocationStatus.ready;
  bool get needsLocationSettings =>
      status == PhoneLocationStatus.serviceDisabled;
  bool get needsPermissionSettings =>
      status == PhoneLocationStatus.permissionDenied ||
      status == PhoneLocationStatus.permissionDeniedForever;
  bool get isBlocked => needsLocationSettings || needsPermissionSettings;
}

class ActivityLocationService {
  const ActivityLocationService();

  bool get _isTestEnvironment {
    final binding = WidgetsBinding.instance;
    return binding.runtimeType.toString().contains('TestWidgetsFlutterBinding');
  }

  bool get shouldAttemptPhoneLocation {
    return !kIsWeb &&
        !_isTestEnvironment &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
  }

  /// 检查定位是否可用；[requestPermission] 为 true 时才可能拉起系统权限框。
  ///
  /// 2026-11-11 vivo 应用商店审核（场景 7「APP 首次打开或运行中，未见使用权限对应的
  /// 相关功能或服务时，提前向用户弹窗申请开启位置权限」）判定：**任何被动链路**
  /// （页面进入、Tab 切换、10s 定时刷新、地图初始视野兜底）都不得弹系统定位权限框；
  /// 只有用户亲自点了「我的定位 / 定位门店 / 重试 / 去开启」这类明确需要位置的动作，
  /// 才允许传 `requestPermission: true`。默认值因此是 false（只静默检查）。
  Future<ActivityLocationCheck> ensureLocationAccess({
    bool requestPermission = false,
  }) async {
    if (!shouldAttemptPhoneLocation) {
      return ActivityLocationCheck.ready;
    }

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return ActivityLocationCheck.serviceDisabled;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && requestPermission) {
      permission = await Geolocator.requestPermission();
    }

    return switch (permission) {
      LocationPermission.whileInUse ||
      LocationPermission.always => ActivityLocationCheck.ready,
      LocationPermission.deniedForever =>
        ActivityLocationCheck.permissionDeniedForever,
      LocationPermission.denied => ActivityLocationCheck.permissionDenied,
      LocationPermission.unableToDetermine => ActivityLocationCheck.unavailable,
    };
  }

  /// 缓存定位可用的新鲜度上限。
  ///
  /// 系统缓存的"最近位置"可能在**另一个城市**（换城市后没定过位），拿它搜附近门店
  /// 会搜出错的门店，所以只认 [lastKnownFreshness] 以内的缓存。
  static const Duration lastKnownFreshness = Duration(minutes: 10);

  /// 手机当前定位（WGS84）：先要一次实时定位，拿不到就回退系统缓存的最近位置。
  ///
  /// [requestPermission] 语义同 [ensureLocationAccess]：被动链路（页面进入 / 定时刷新）
  /// 一律 false，绝不在这里弹系统权限框。
  ///
  /// 精度取 `medium`：附近门店 / 地图只需要街区级精度，而 `high` 在 Android 上
  /// 只等 GPS 星，室内必然等满时限再失败 —— 2026-09-21 用户口径「日常护理点进去
  /// 附近门店一直取不到」就是这条链路：没有坐标 ⇒ 门店检索根本不发起。
  Future<PhoneLocationSnapshot?> getCurrentPhoneLocation({
    bool requestPermission = false,
  }) async {
    if (!shouldAttemptPhoneLocation) return null;
    final access = await ensureLocationAccess(
      requestPermission: requestPermission,
    );
    if (!access.isReady) return null;

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
      return _snapshotOf(position);
    } on TimeoutException {
      // 实时定位超时：继续走下面的缓存回退。
    } on LocationServiceDisabledException {
      return null;
    } on PermissionDeniedException {
      return null;
    }

    try {
      return freshLastKnown(
        await Geolocator.getLastKnownPosition(),
        DateTime.now(),
      );
    } on Object {
      return null;
    }
  }

  static PhoneLocationSnapshot _snapshotOf(Position position) =>
      PhoneLocationSnapshot(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyM: position.accuracy,
      );

  /// 缓存定位能不能用：有值、且相对 [now] 不超过 [freshness]；否则返回 null
  /// （宁可让用户点「查询附近」重试，也不拿过期坐标搜错店）。
  @visibleForTesting
  static PhoneLocationSnapshot? freshLastKnown(
    Position? last,
    DateTime now, {
    Duration freshness = lastKnownFreshness,
  }) {
    if (last == null) return null;
    if (now.difference(last.timestamp) > freshness) return null;
    return _snapshotOf(last);
  }

  Future<bool> openSettings(ActivityLocationCheck check) async {
    if (check.needsLocationSettings) {
      // 系统定位服务关着：`openLocationSettings()` 打开的是系统「位置信息」开关页，
      // 这正是要用户去开的那一页。
      return Geolocator.openLocationSettings();
    }
    if (check.needsPermissionSettings) {
      // 2026-11-10 用户口径（逐字）：「点击去设置应该到手机的合适的系统权限页呀」——
      // 原来直接 `Geolocator.openAppSettings()`，在华为等 ROM 上会拉起应用信息页后
      // 立刻被系统关掉（点了像没反应）；改用 intent 从 Activity 上下文打开应用信息页
      // （「定位权限」就在这一页的权限项里），见 `app_settings_launcher.dart`。
      return openAppPermissionSettings();
    }
    return false;
  }
}
