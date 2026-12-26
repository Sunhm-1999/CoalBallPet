import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'activity_amap_config.dart';

/// 高德逆地理编码的解析结果。
final class ActivityReverseGeocode {
  const ActivityReverseGeocode({
    this.city,
    this.district,
    this.formattedAddress,
  });

  /// 城市/区县名称；无法解析时为 `null`。
  ///
  /// 直辖市通常给「北京市 / 上海市」；地级市给「杭州市」。区县无法解析时
  /// （部分直辖市的 `city` 为空）回落为 [district]。
  final String? city;

  /// 区县名称（如「余杭区」「浦东新区」）；无法解析时为 `null`。
  ///
  /// 「养宠政策」页顶栏按定位展示到区（用户参考图里的「余杭区」），
  /// 政策正文仍按 [city] 匹配城市数据。
  final String? district;

  /// 结构化街道地址（如“上海市徐汇区龙华中路 759 号”）；无法解析时为 `null`。
  final String? formattedAddress;
}

class ActivityReverseGeocoder {
  const ActivityReverseGeocoder({
    this.client,
    this.timeout = const Duration(seconds: 6),
    this.enabled = true,
  });

  /// 注入的 HTTP client；测试传入 [MockClient] 时复用，为空时每次调用创建并关闭。
  ///
  /// 生产装配（`activityReverseGeocoderProvider`）注入共享 client，避免每次
  /// 逆地理都新建 + 关闭连接（零连接复用、每次新 TLS，§7.4）。
  final http.Client? client;

  /// 单次逆地理编码超时（默认 6s，与分层前一致）。
  final Duration timeout;

  /// 地图能力开关关闭时传 `false`：所有方法直接返回空结果，绝不发请求。
  ///
  /// 由 `activityReverseGeocoderProvider` 统一装配，调用点不需要各自判断。
  final bool enabled;

  Future<String?> cityNameFor({
    required double latitude,
    required double longitude,
  }) async {
    final result = await geocode(latitude: latitude, longitude: longitude);
    return result.city;
  }

  Future<ActivityReverseGeocode> geocode({
    required double latitude,
    required double longitude,
  }) async {
    // 地图能力关闭（默认关、失败关）时直接返回空结果：不构造 URI、不发请求。
    if (!enabled || kIsWeb) return const ActivityReverseGeocode();

    final uri = Uri.https('restapi.amap.com', '/v3/geocode/regeo', {
      'location':
          '${longitude.toStringAsFixed(6)},${latitude.toStringAsFixed(6)}',
      'key': activityAmapWebServiceKey,
      'extensions': 'base',
      'output': 'JSON',
    });

    final requestClient = client ?? http.Client();
    try {
      final response = await requestClient.get(uri).timeout(timeout);
      if (response.statusCode != 200) {
        return const ActivityReverseGeocode();
      }

      final body = jsonDecode(response.body) as Map<String, dynamic>?;
      if (body == null || body['status'] != '1') {
        return const ActivityReverseGeocode();
      }
      final regeo = body['regeocode'] as Map<String, dynamic>?;
      final addressComponent =
          regeo?['addressComponent'] as Map<String, dynamic>?;
      final city = addressComponent?['city'] as String?;
      final district = addressComponent?['district'] as String?;
      final formattedAddress = regeo?['formatted_address'] as String?;

      final resolvedDistrict =
          district != null && district.trim().isNotEmpty && district != '[]'
          ? district.trim()
          : null;
      final resolvedCity =
          city != null && city.trim().isNotEmpty && city != '[]'
          ? city
          : resolvedDistrict;
      final resolvedAddress =
          formattedAddress != null && formattedAddress.trim().isNotEmpty
          ? formattedAddress.trim()
          : null;
      return ActivityReverseGeocode(
        city: resolvedCity,
        district: resolvedDistrict,
        formattedAddress: resolvedAddress,
      );
    } on TimeoutException {
      return const ActivityReverseGeocode();
    } on FormatException {
      return const ActivityReverseGeocode();
    } on Object {
      return const ActivityReverseGeocode();
    } finally {
      if (client == null) requestClient.close();
    }
  }
}
