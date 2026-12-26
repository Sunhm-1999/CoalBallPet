import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'analytics_platform_info.dart';

/// 埋点上报时随事件一起上行的「App 属性」。
@immutable
final class AnalyticsAppContext {
  const AnalyticsAppContext({
    required this.platform,
    required this.versionName,
    required this.buildNumber,
    required this.packageName,
    required this.osVersion,
    required this.environment,
  });

  /// 采集失败时的兜底：属性缺失也要把事件本身送出去。
  static const empty = AnalyticsAppContext(
    platform: '',
    versionName: '',
    buildNumber: '',
    packageName: '',
    osVersion: '',
    environment: '',
  );

  /// 运行平台：`android` / `ios` / `web` / `macos` / `windows` / `linux`。
  final String platform;

  /// App 版本名（`pubspec.yaml` 里 version 的 `+` 前半段，如 `1.2.0`）。
  final String versionName;

  /// App 构建号（version 的 `+` 后半段，如 `10000093`）。
  final String buildNumber;

  /// 包名 / Bundle ID。
  final String packageName;

  /// 系统版本描述（Android / iOS 可读到时才有值，Web 为空串）。
  final String osVersion;

  /// 网关档位（`AppConfig.environment`）：用于区分测试与生产数据。
  final String environment;

  Map<String, Object?> toJson() => <String, Object?>{
    'platform': platform,
    'versionName': versionName,
    'buildNumber': buildNumber,
    'packageName': packageName,
    'osVersion': osVersion,
    'environment': environment,
  };
}

/// App 属性的来源（接口形式，便于测试注入替身）。
abstract interface class AnalyticsAppContextSource {
  Future<AnalyticsAppContext> read();
}

/// 用 `package_info_plus` + 平台能力采集真实属性。
///
/// 属性在一次进程生命周期内不会变，首次采集后缓存；采集失败时返回可用的
/// 部分（版本号留空），绝不因为拿不到版本/系统号而丢掉整条事件。
final class PackageInfoAnalyticsAppContextSource
    implements AnalyticsAppContextSource {
  PackageInfoAnalyticsAppContextSource({
    required this.environment,
    this.osVersionReader = readAnalyticsOsVersion,
  });

  /// 网关档位，取自 `AppConfig.environment`。
  final String environment;

  /// 系统版本读取器（默认走平台分支，测试可注入）。
  final String Function() osVersionReader;

  Future<AnalyticsAppContext>? _cached;

  @override
  Future<AnalyticsAppContext> read() => _cached ??= _read();

  Future<AnalyticsAppContext> _read() async {
    final platform = analyticsPlatformName();
    final osVersion = osVersionReader().trim();
    try {
      final info = await PackageInfo.fromPlatform();
      return AnalyticsAppContext(
        platform: platform,
        versionName: info.version.trim(),
        buildNumber: info.buildNumber.trim(),
        packageName: info.packageName.trim(),
        osVersion: osVersion,
        environment: environment.trim(),
      );
    } on Object {
      // package_info 在桌面/未注册插件的运行环境里可能不可用：属性降级，
      // 事件照常上行。
      return AnalyticsAppContext(
        platform: platform,
        versionName: '',
        buildNumber: '',
        packageName: '',
        osVersion: osVersion,
        environment: environment.trim(),
      );
    }
  }
}

/// 当前运行平台名（与后端字段口径一致的小写串）。
String analyticsPlatformName() {
  if (kIsWeb) return 'web';
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => 'android',
    TargetPlatform.iOS => 'ios',
    TargetPlatform.macOS => 'macos',
    TargetPlatform.windows => 'windows',
    TargetPlatform.linux => 'linux',
    TargetPlatform.fuchsia => 'fuchsia',
  };
}
