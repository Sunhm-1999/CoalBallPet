import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// 打开本 App 的系统「应用信息 / 权限」页。
///
/// 2026-11-10 用户口径（逐字）：「点击去设置应该到手机的合适的系统权限页呀」——
/// `Geolocator.openAppSettings()` 在 Android 上同样发
/// `android.settings.APPLICATION_DETAILS_SETTINGS`，但实测部分 ROM（华为）会立刻把
/// 刚拉起的设置页关掉，用户看到的就是"点了没反应"；这里改用
/// `android_intent_plus` 从 **Activity** 上下文直接发 intent（`launch()` 走当前
/// Activity，不受后台启动限制），稳定落到应用信息页。
///
/// Android 没有公开的"直达某一个权限"入口，「定位权限」就在应用信息页的「权限」项里
/// ——这是系统允许到达的最接近页面。iOS 上没有对应 intent，继续走
/// `Geolocator.openAppSettings()`（App 设置页）。
///
/// 返回 true = 已成功发出跳转。
Future<bool> openAppPermissionSettings() async {
  if (defaultTargetPlatform == TargetPlatform.android) {
    try {
      final info = await PackageInfo.fromPlatform();
      final intent = AndroidIntent(
        action: 'android.settings.APPLICATION_DETAILS_SETTINGS',
        data: 'package:${info.packageName}',
        // FLAG_ACTIVITY_NEW_TASK = 0x10000000：不带这枚 flag 时，从非 Activity 的
        // 上下文启动会被系统拒绝（Android 10+ 的后台启动限制）。`android_intent_plus`
        // 6.x 不再提供具名常量，这里按平台值直接给。
        flags: const <int>[0x10000000],
      );
      await intent.launch();
      return true;
    } on Object {
      // intent 不可用时退回 geolocator 的通用入口。
    }
  }
  try {
    return await Geolocator.openAppSettings();
  } on Object {
    return false;
  }
}
