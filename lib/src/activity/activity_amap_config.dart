import '../native_amap/native_amap_config.dart';

const activityAmapAndroidKey = nativeAmapAndroidKey;

const activityAmapApiKey = nativeAmapApiKey;

/// 高德 Web 服务 key：与 Android/iOS SDK key 相互独立，
/// 仅用于 `restapi.amap.com` 的 Web 服务接口（逆地理编码 / 周边检索 / 路径规划）。
/// 从本地 `.env` 的 `AMAP_WEB_SERVICE_KEY` 注入，不写进仓库。
const activityAmapWebServiceKey = String.fromEnvironment(
  'AMAP_WEB_SERVICE_KEY',
);

/// 是否配置了高德 Web 服务 Key。
bool get hasAmapWebServiceKey => activityAmapWebServiceKey.trim().isNotEmpty;
