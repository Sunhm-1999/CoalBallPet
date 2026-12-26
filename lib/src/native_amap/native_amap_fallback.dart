import 'native_amap_models.dart';

/// 全 App 地图入口统一的「设备定位、手机定位都拿不到」兜底视野：北京城区
/// （39.9042 / 116.4074）、城市级 zoom 12。
///
/// 2026-12-02 用户口径：没有任何定位锚点时不要让高德停在 `(0,0)` + `zoom 3`
/// 的世界视图，也不要停在 `(0,0)` + `zoom 17` 的海面；统一落到一张正常的
/// 城市地图。手机定位一旦可用，地图镜头仍会接到手机当前位置。
///
/// 项圈地图 / 运动轨迹 / 详情地图卡 / 首页设备卡小地图（项圈侧沿用
/// `collarAmapFallback*` 旧名）与毛球运动健康地图页签都读这一份常量，避免
/// 各入口各写一组坐标而漂移。
const mapFallbackTarget = NativeLatLng(39.9042, 116.4074);
const mapFallbackZoom = 12.0;
const mapFallbackCamera = NativeCameraPosition(
  target: mapFallbackTarget,
  zoom: mapFallbackZoom,
);
