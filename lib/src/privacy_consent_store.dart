import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 启动时「同意用户协议 / 隐私政策」标记的读写。
abstract interface class PrivacyConsentStore {
  Future<bool> hasAccepted();

  Future<void> accept();
}

/// 协议同意标记的存储键（`shared_preferences`，随 App 卸载一起清除）。
const privacyConsentAcceptedPrefsKey = 'privacy_consent_accepted_v1';

/// Android：**原生 SharedPreferences**（`MainActivity` 里的 MethodChannel）。
///
/// 2026-10-20：`shared_preferences` 2.5.x 的 Pigeon 生成类在 release 包里缺方法：
///   `NoSuchMethodError: SharedPreferencesApiRegistrar.getAll(...)`
/// 读取失败被兜底成 false，于是登录态还在、协议标记却永远读不到，**每次冷启动都重弹
/// 协议**（覆盖安装后尤其明显）。这里绕开插件 Pigeon，直接走原生私有偏好文件，
/// 覆盖安装时随 `/data` 目录保留。
final class AndroidPrivacyConsentStore implements PrivacyConsentStore {
  const AndroidPrivacyConsentStore();

  static const MethodChannel _channel = MethodChannel(
    'com.haimingsun.meiqiu/consent',
  );

  @override
  Future<bool> hasAccepted() async {
    try {
      return await _channel.invokeMethod<bool>('hasAccepted') ?? false;
    } on Object catch (error) {
      debugPrint('privacy_consent: hasAccepted failed: $error');
      return false;
    }
  }

  @override
  Future<void> accept() async {
    try {
      await _channel.invokeMethod<void>('accept');
    } on Object catch (error) {
      // 写入失败不阻断启动：本次会话内用户已经点过同意。
      debugPrint('privacy_consent: accept failed: $error');
    }
  }
}

/// 其他平台（iOS / 桌面）：`SharedPreferencesAsync`（这些平台的插件实现正常）。
///
/// 读不到 / 读失败一律当作**没有同意**：宁可多弹一次，也不能默认替用户同意。
final class PreferencesPrivacyConsentStore implements PrivacyConsentStore {
  PreferencesPrivacyConsentStore();

  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  @override
  Future<bool> hasAccepted() async {
    try {
      return await _preferences.getBool(privacyConsentAcceptedPrefsKey) ??
          false;
    } on Object catch (error) {
      debugPrint('privacy_consent: hasAccepted failed: $error');
      return false;
    }
  }

  @override
  Future<void> accept() async {
    try {
      await _preferences.setBool(privacyConsentAcceptedPrefsKey, true);
    } on Object catch (error) {
      debugPrint('privacy_consent: accept failed: $error');
    }
  }
}

/// 按平台选实现：Android 走原生通道，其余走 `shared_preferences`。
PrivacyConsentStore createPrivacyConsentStore() {
  if (defaultTargetPlatform == TargetPlatform.android) {
    return const AndroidPrivacyConsentStore();
  }
  return PreferencesPrivacyConsentStore();
}

/// 内存态替身（测试 / 预览用；`app_providers.dart` 里的默认值）。
final class MemoryPrivacyConsentStore implements PrivacyConsentStore {
  MemoryPrivacyConsentStore({bool accepted = false}) : this._(accepted);

  MemoryPrivacyConsentStore._(this._accepted);

  bool _accepted;

  @override
  Future<bool> hasAccepted() async => _accepted;

  @override
  Future<void> accept() async {
    _accepted = true;
  }
}
