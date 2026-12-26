import 'dart:convert';

import 'package:http/http.dart' as http;

import 'happy_time_cover_models.dart';

/// 快乐时光品种封面公开接口。
///
/// 清单与图片都是公开只读，不需要 `Authorization`；不走
/// `AuthenticatedApiClient`，避免把登录态带进一个公开内容接口。
final class HappyTimeCoverApi {
  HappyTimeCoverApi(
    this._client, {
    required this.baseUrl,
    this.timeout = const Duration(seconds: 8),
  });

  /// 网关基址（`AppConfig.gatewayBaseUrl`）。
  final String baseUrl;

  final http.Client _client;
  final Duration timeout;

  Uri manifestUri(String species) {
    final base = baseUrl.replaceAll(RegExp(r'/+$'), '');
    return Uri.parse(
      '$base/furball_home/happy_time_covers/manifest',
    ).replace(queryParameters: <String, String>{'species': species});
  }

  /// 拉清单；`304` 返回 `null`（调用方继续用本地存档）。
  Future<HappyTimeCoverManifest?> fetchManifest({
    required String species,
    String? etag,
  }) async {
    final version = etag?.trim() ?? '';
    final response = await _client
        .get(
          manifestUri(species),
          headers: <String, String>{
            'Accept': 'application/json',
            if (version.isNotEmpty) 'If-None-Match': '"$version"',
          },
        )
        .timeout(timeout);
    if (response.statusCode == 304) return null;
    if (response.statusCode != 200) {
      throw HappyTimeCoverApiException('manifest ${response.statusCode}');
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map) {
      throw const HappyTimeCoverApiException('manifest is not an object');
    }
    final manifest = HappyTimeCoverManifest.fromJson(
      decoded.map((key, value) => MapEntry('$key', value)),
    );
    if (manifest == null) {
      throw const HappyTimeCoverApiException('manifest is invalid');
    }
    return manifest;
  }

  /// 下载一张公开封面。
  Future<List<int>> download(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') {
      throw const HappyTimeCoverApiException('cover url must be https');
    }
    final response = await _client.get(uri).timeout(timeout);
    if (response.statusCode != 200) {
      throw HappyTimeCoverApiException('cover ${response.statusCode}');
    }
    return response.bodyBytes;
  }
}

final class HappyTimeCoverApiException implements Exception {
  const HappyTimeCoverApiException(this.message);

  final String message;

  @override
  String toString() => 'HappyTimeCoverApiException: $message';
}
