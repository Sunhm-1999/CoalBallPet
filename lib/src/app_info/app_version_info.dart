import 'package:package_info_plus/package_info_plus.dart';

/// 读不到真实版本名时的兜底展示值（「关于」页的 `版本 x.y.z`）。
///
/// 只在 `package_info` 不可用的环境出现：桌面调试、widget 测试、预览 harness。
/// 真机（Android / iOS / macOS）始终走 [PackageInfoAppVersionInfoSource] 的**真实
/// 版本名**（`pubspec.yaml` 的 `version:` 前缀），不再依赖人工同步这一行。
///
/// 防漂移：`test/app_info/app_version_info_test.dart` 会读 `pubspec.yaml`，
/// 断言本常量与 `version:` 的 `+` 前半段逐字一致——版本号一升，测试即红。
const String kFallbackAppVersionName = '1.3.7';

/// App 版本名来源（接口形式，便于测试 / 预览注入替身）。
abstract interface class AppVersionInfoSource {
  /// 返回真实版本名（如 `1.2.0`）；读不到时返回 `null`，由展示层兜底。
  Future<String?> readVersionName();
}

/// 用 `package_info_plus` 读真实版本名。
///
/// 与 `analytics/analytics_app_context.dart` 的采集口径同源（都取
/// `PackageInfo.version`），但职责不同：这里只要版本名，且失败时返回 `null`
/// 交给展示层，不牵入埋点属性（平台 / 包名 / 系统版本 / 网关档位）。
final class PackageInfoAppVersionInfoSource implements AppVersionInfoSource {
  const PackageInfoAppVersionInfoSource();

  @override
  Future<String?> readVersionName() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final version = info.version.trim();
      return version.isEmpty ? null : version;
    } on Object {
      // 桌面 / 未注册插件的运行环境读不到版本：降级返回 null，绝不抛给页面。
      return null;
    }
  }
}
