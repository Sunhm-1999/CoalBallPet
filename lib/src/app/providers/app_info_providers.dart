import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_info/app_version_info.dart';

/// App 版本名来源：真机走 `package_info_plus`。
///
/// 测试 / 预览用 `overrideWithValue` 注入替身，不依赖平台通道。
final appVersionInfoSourceProvider = Provider<AppVersionInfoSource>(
  (ref) => const PackageInfoAppVersionInfoSource(),
);

/// 「关于」页展示的 App 版本名（如 `1.2.0`），取自真实包信息。
///
/// 未就绪 / 读不到包信息时回落 [kFallbackAppVersionName]（真机恒为真实版本），
/// 保证展示层任何时候都有可渲染的值，不出现空白。
final appVersionNameProvider = FutureProvider<String>((ref) async {
  final versionName = await ref
      .watch(appVersionInfoSourceProvider)
      .readVersionName();
  return versionName ?? kFallbackAppVersionName;
});
