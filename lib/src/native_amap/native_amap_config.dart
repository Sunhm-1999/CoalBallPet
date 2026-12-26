import 'package:csp_amap_flutter_map/base/csp_amap_flutter_base.dart';
import 'package:flutter/foundation.dart';

/// 高德地图应用级配置。
///
/// Key 从本地 `.env`（`--dart-define-from-file=.env`）注入，不写进仓库。
/// Android 侧同一份值还会由 Gradle 填入 `AndroidManifest.xml` 的
/// `com.amap.api.v2.apikey` 占位符。
const nativeAmapAndroidKey = String.fromEnvironment('AMAP_ANDROID_API_KEY');

const nativeAmapIosKey = String.fromEnvironment('AMAP_IOS_API_KEY');

const nativeAmapApiKey = AMapApiKey(
  androidKey: nativeAmapAndroidKey,
  iosKey: nativeAmapIosKey,
);

/// 当前平台是否配置了原生高德地图 SDK 所需的 Key。
bool get hasNativeAmapSdkKeyForCurrentPlatform {
  if (kIsWeb) return false;
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => nativeAmapAndroidKey.trim().isNotEmpty,
    TargetPlatform.iOS => nativeAmapIosKey.trim().isNotEmpty,
    _ => false,
  };
}
