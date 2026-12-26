import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// 外部地图导航 App 选项（用于「选择导航地图」底部弹层）。
class MapNavigationOption {
  const MapNavigationOption({
    required this.id,
    required this.name,
    required this.color,
    required this.shortName,
    required this.uri,
    this.iconAsset,
  });

  final String id;
  final String name;
  final Color color;

  /// 图标占位字符（无三方图标资源时用首字彩色圆点）。
  final String shortName;

  /// 官方地图 App 图标资源；为空时页面用 [shortName] 占位。
  final String? iconAsset;
  final Uri uri;
}

/// 地图导航跳转服务。
///
/// 跳转走系统 URL scheme（高德/百度/腾讯/苹果地图），因此不需要自建原生
/// MethodChannel；但依赖两个原生声明：
/// - Android 11+ 包可见性：AndroidManifest `<queries>` 声明对应 scheme；
/// - iOS `canOpenURL`：Info.plist `LSApplicationQueriesSchemes` 声明对应 scheme。
class MapNavigationService {
  const MapNavigationService();

  /// 返回当前设备上已安装、可唤起导航的地图 App，按高德优先排序。
  Future<List<MapNavigationOption>> availableOptions({
    required double latitude,
    required double longitude,
    required String destinationName,
  }) async {
    final candidates = <MapNavigationOption>[
      MapNavigationOption(
        id: 'amap',
        name: '高德地图',
        color: const Color(0xFF2B6CB0),
        shortName: '高',
        iconAsset: 'assets/pet_app/map-amap.png',
        uri: amapNavigationUri(
          latitude: latitude,
          longitude: longitude,
          destinationName: destinationName,
          ios: Platform.isIOS,
        ),
      ),
      MapNavigationOption(
        id: 'baidu',
        name: '百度地图',
        color: const Color(0xFF2932E1),
        shortName: '百',
        iconAsset: 'assets/pet_app/map-baidu.png',
        uri: baiduNavigationUri(
          latitude: latitude,
          longitude: longitude,
          destinationName: destinationName,
        ),
      ),
      MapNavigationOption(
        id: 'tencent',
        name: '腾讯地图',
        color: const Color(0xFF00A6FF),
        shortName: '腾',
        iconAsset: 'assets/pet_app/map-tencent.png',
        uri: tencentNavigationUri(
          latitude: latitude,
          longitude: longitude,
          destinationName: destinationName,
        ),
      ),
      if (Platform.isIOS)
        MapNavigationOption(
          id: 'apple',
          name: '苹果地图',
          color: const Color(0xFF111111),
          shortName: '苹',
          uri: appleMapsNavigationUri(
            latitude: latitude,
            longitude: longitude,
            destinationName: destinationName,
          ),
        ),
    ];

    final available = <MapNavigationOption>[];
    for (final option in candidates) {
      if (await canLaunchUrl(option.uri)) {
        available.add(option);
      }
    }
    return available;
  }

  Future<bool> open(MapNavigationOption option) {
    return launchUrl(option.uri, mode: LaunchMode.externalApplication);
  }
}

/// 高德路径规划。
///
/// 打开的是「路线规划」界面而不是直接开始的导航：
/// - 不传 `slat/slon`，高德会自动把“我的位置”作为起点；
/// - 传入 `dlat/dlon/dname` 自动填充目的位置并展示路线；
/// - `t=2` 为步行，路线确认后可点击开始步行导航；
/// - `dev=0` 表示 GCJ-02 坐标，与地图数据一致。
Uri amapNavigationUri({
  required double latitude,
  required double longitude,
  String destinationName = '毛球当前位置',
  bool ios = false,
}) {
  return Uri(
    scheme: ios ? 'iosamap' : 'amapuri',
    host: ios ? 'path' : 'route',
    path: ios ? null : '/plan/',
    queryParameters: {
      'sourceApplication': '煤球宠物',
      'dlat': '$latitude',
      'dlon': '$longitude',
      'dname': destinationName,
      'dev': '0',
      't': '2',
    },
  );
}

/// 百度地图驾车导航。
Uri baiduNavigationUri({
  required double latitude,
  required double longitude,
  required String destinationName,
}) {
  return Uri(
    scheme: 'baidumap',
    host: 'map',
    path: '/direction',
    queryParameters: {
      'destination': '$destinationName|$latitude,$longitude',
      'mode': 'driving',
      'coord_type': 'gcj02',
      'src': '煤球宠物',
    },
  );
}

/// 腾讯地图驾车导航。
Uri tencentNavigationUri({
  required double latitude,
  required double longitude,
  required String destinationName,
}) {
  return Uri(
    scheme: 'qqmap',
    host: 'map',
    path: '/routeplan',
    queryParameters: {
      'type': 'drive',
      'to': destinationName,
      'tocoord': '$latitude,$longitude',
      'referer': '煤球宠物',
    },
  );
}

/// 苹果地图导航（仅 iOS）。
Uri appleMapsNavigationUri({
  required double latitude,
  required double longitude,
  required String destinationName,
}) {
  return Uri(
    scheme: 'maps',
    host: '',
    queryParameters: {'daddr': '$latitude,$longitude', 'q': destinationName},
  );
}
