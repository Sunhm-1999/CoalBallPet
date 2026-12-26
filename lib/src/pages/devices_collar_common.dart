// ignore_for_file: unused_element, unused_field, unused_element_parameter, prefer_final_fields

import 'dart:math' as math;

import '../activity/activity_repository.dart';
import 'package:csp_amap_flutter_map/base/csp_amap_flutter_base.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../native_amap/native_amap_fallback.dart';
import '../native_amap/native_amap_config.dart';
import '../theme/pet_tokens.dart';
import 'devices_common.dart';
import '../widgets/profile_back_button.dart';

import '../theme/pet_typography.dart';

const collarCareMapColor = Color(0xFFDFE8DF);
const collarCareText = Color(0xFF111827);
const collarCareMuted = Color(0xFF4B5563);
const collarCarePrimary = Color(0xFF4397F7);

/// 项圈地图「安全围栏」功能按钮激活色：与围栏覆盖物绿色系一致。
///
/// 2026-12 起界面不再读取：围栏类图标（底部 tab / 地图按钮 / 围栏列表 / 预览）
/// 统一取 `PetColors.iconFaceGreen` 作渐变底板基色，四处的字形与色相才完全一致。
/// 常量保留（与下线素材同一处置口径：留给回滚）。
const collarFenceControl = Color(0xFF6FAF6F);

/// 项圈地图「运动轨迹」按钮激活色：与毛球运动健康页轨迹色一致。
const collarTrackControl = Color(0xFF4397F7);

/// 项圈关怀页（实时定位浮层 / 安全围栏列表）统一卡片：暖白→浅桃渐变、
/// 白色描边与暖棕柔影，替代纯白平面卡片。
const collarCardGradientStart = Color(0xFFFDFFFE);
const collarCardGradientEnd = Color(0xFFF3F7FF);
const collarCardBorder = Color(0xFFFFFFFF);
const collarCardShadow = Color(0x26564035);

/// 项圈关怀卡片内圆角图标底：激活态浅桃、禁用态浅灰棕，配同色系柔影。
///
/// 2026-12 图标口径起**界面不再读取**这三支：围栏列表那一格改成 44dp 的实色渐变
/// 扁平图标（冷暖两档底板由 `PetColors.iconFaceGreen` / `iconFaceStone` 给），
/// 不再铺一层浅桃瓦片。常量保留（与下线素材同一处置口径：留给回滚）。
const collarChipBackground = Color(0xFFEEF0F4);
const collarChipBackgroundMuted = Color(0xFFF0E6E1);
const collarChipShadow = Color(0x1A574338);

/// 项圈关怀卡片禁用态装饰（图标、状态点等）。
const collarDisabledMuted = Color(0xFFB7A69D);

/// 项圈详情共享顶栏背景：4 个 tab（地图/运动轨迹/安全围栏/功能）统一使用，
/// 避免顶栏透出各页面不同的内容底色。
const collarCareHeaderBackground = Color(0xFFFDFFFE);

/// 顶栏底部分隔线，与底部动作菜单的分隔线同一暖色系。
const collarAmapAndroidKey = nativeAmapAndroidKey;
const collarAmapIosKey = nativeAmapIosKey;
const collarAmapApiKey = nativeAmapApiKey;
const collarAmapPrivacyStatement = AMapPrivacyStatement(
  hasContains: true,
  hasShow: true,
  hasAgree: true,
);

/// 设备没有定位、手机定位也拿不到时的地图兜底视野（2026-12-02 用户口径）：
/// 落到北京城区（39.9042 / 116.4074）、城市级 zoom 12。
///
/// 旧口径在「无轨迹 + 无手机定位」时让高德停在 `(0,0)` + `zoom 3`，整张
/// 中国/亚洲地图铺满屏幕；这里换成固定城市的城市级视野：看起来是一张正常
/// 地图，不至于像「国际地图」。手机定位一旦可用，地图会把镜头接到手机
/// 当前位置（zoom 17），这个兜底只在未授权 / 室内无定位时露出。
///
/// 落点与缩放的唯一事实来源是 [mapFallbackCamera]（毛球运动健康地图也读同一
/// 份）；这里保留项圈侧的旧常量名，地图页、运动轨迹页、详情地图卡、首页设备
/// 卡小地图四处调用点无需改名。
const collarAmapFallbackTarget = mapFallbackTarget;
const collarAmapFallbackZoom = mapFallbackZoom;
const collarAmapFallbackCamera = mapFallbackCamera;

/// 无设备上报、手机定位也拿不到时的围栏地图中心：北京天安门
/// （39.9042 / 116.4074），与 [collarAmapFallbackTarget] 同一坐标。
///
/// 2026-12-10 用户口径：新增安全围栏的初始镜头依次取「宠物最后一次 GPS →
/// 手机位置 → 北京天安门兜底」，不再是原来的上海演示坐标。
const collarAmapFallbackLatLng = LatLng(39.9042, 116.4074);

const collarAmapHomePosition = LatLng(31.2288, 121.4737);
const collarAmapPetPosition = LatLng(31.2320, 121.4750);
const collarFenceMinPolygonAreaMeters = math.pi * 100 * 100;

/// 自定义围栏多边形最多允许的顶点数（点地图加点的上限）。
const collarFenceMaxPolygonPoints = 8;

/// 半径围栏「安全半径」允许区间、默认值与滑块步长（米）。
///
/// 上限目前按用户口径收敛到 **2 公里**；默认 200m、步长 50m 是 2026-12-10
/// 用户口径（原 300m / 100m）。滑块区间、state 取值与服务端保存一律走这些
/// 常量，避免多处各写一份数字而漂移。
const collarFenceMinRadiusMeters = 100.0;
const collarFenceMaxRadiusMeters = 2000.0;
const collarFenceDefaultRadiusMeters = 200.0;
const collarFenceRadiusStepMeters = 50.0;

/// 半径收敛到允许区间：滑块 `min`/`max` 之外的历史数据（早期上限 5 公里时
/// 保存的围栏）进入编辑器时一并收敛，避免 `Slider` 的 `value <= max` 断言。
double clampCollarFenceRadius(double radius) =>
    radius.clamp(collarFenceMinRadiusMeters, collarFenceMaxRadiusMeters);

double collarPolygonAreaSquareMeters(List<GeoPoint> points) {
  if (points.length < 3) return 0;
  const metersPerDegreeLatitude = 111320.0;
  final meanLatitude =
      points.map((point) => point.latitude).reduce((a, b) => a + b) /
      points.length;
  final metersPerDegreeLongitude =
      metersPerDegreeLatitude * math.cos(meanLatitude * math.pi / 180);
  var areaDegrees = 0.0;
  for (var i = 0; i < points.length; i++) {
    final current = points[i];
    final next = points[(i + 1) % points.length];
    areaDegrees +=
        current.latitude * next.longitude - next.latitude * current.longitude;
  }
  final areaSquareDegrees = areaDegrees.abs() / 2;
  return areaSquareDegrees * metersPerDegreeLatitude * metersPerDegreeLongitude;
}

ActivityRepository collarActivityRepository(ActivityRepository? repository) {
  return repository ?? const PreviewActivityRepository();
}

DateTime collarActivityToday() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

GeofenceRepository collarGeofenceRepository(DeviceRepository repository) {
  if (repository is GeofenceRepository) {
    return repository as GeofenceRepository;
  }
  return const PreviewDeviceRepository();
}

bool get collarShouldUseAmap {
  if (WidgetsBinding.instance.runtimeType.toString().contains(
    'TestWidgetsFlutterBinding',
  )) {
    return false;
  }
  return !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
}

class CollarCareHeader extends StatelessWidget {
  const CollarCareHeader({
    super.key,
    required this.title,
    required this.onBack,
    this.trailing,
    this.topInset = 0,
    this.transparent = false,
  });

  final String title;
  final VoidCallback onBack;
  final Widget? trailing;
  final double topInset;

  /// 是否为透明顶栏。为 true 时顶栏不再绘制独立底色与底部分隔线，透出下方
  /// 页面背景，供「设备设置」等二级页使用；默认 false 保持各顶栏独立底色。
  final bool transparent;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('collar-care-header-$title'),
      height: topInset + PetSizes.pageHeaderHeight,
      // 2026-11-12：返回键左缘与设备族其它页头统一（12dp + 横屏左右安全区）。
      padding: EdgeInsets.fromLTRB(
        12 + MediaQuery.paddingOf(context).left,
        topInset,
        12 + MediaQuery.paddingOf(context).right,
        0,
      ),
      decoration: transparent
          ? null
          : const BoxDecoration(color: collarCareHeaderBackground),
      child: Row(
        children: [
          _LocationBackButton(onTap: onBack),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: collarCareText,
                fontSize: PetTextSize.pageTitle,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.bold,
                letterSpacing: 0,
                decoration: TextDecoration.none,
              ),
            ),
          ),
          SizedBox.square(dimension: 42, child: trailing),
        ],
      ),
    );
  }
}

class _LocationBackButton extends StatelessWidget {
  const _LocationBackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 与其它二级页统一使用标准返回键（2026-09-22 用户口径）。
    return ProfileBackButton(
      key: const ValueKey('devices-layer-back'),
      onPressed: onTap,
    );
  }
}

/// 项圈详情内卡片共用的暖白卡面：24dp 圆角 + 发丝边 + 极轻落影。
/// 运动卡、体表温度卡共用这一份，避免各卡各写一遍圆角/阴影。
final collarCardDecoration = BoxDecoration(
  color: const Color(0xFFFFFFFF),
  border: Border.all(color: const Color(0xFFE5E7EB)),
  borderRadius: BorderRadius.circular(18),
  boxShadow: const [
    BoxShadow(color: Color(0x0C0F172A), offset: Offset(0, 10), blurRadius: 24),
  ],
);
