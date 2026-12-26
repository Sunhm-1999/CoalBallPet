/// 直播 / 点播分享链接的数据模型。
///
/// 分享内容只封装**设备身份**（`CompanyId/ProductId/License/CamID/StreamID`），
/// 绝不携带房主的 `SessionID/AccessToken`；观众用**自己的账号**调
/// StartWebRTC / StartRecord，`Mode="relay"`，服务端复用同一路发布会话。
/// 分享鉴权方式由后端确认（当前预留 `shareToken` 可选字段透传）。
library;

/// 分享链接 scheme 与主机名。
const String webRtcShareScheme = 'furball-home';
const String webRtcShareLiveHost = 'live-share';
const String webRtcSharePlaybackHost = 'playback-share';

/// 分享链接版本号（当前 v1）。
const int webRtcShareVersion = 1;

/// 分享内容里的设备身份。
final class WebRtcShareDeviceIdentity {
  const WebRtcShareDeviceIdentity({
    required this.companyId,
    required this.productId,
    required this.license,
    this.camId = 0,
    this.streamId = 0,
  });

  final String companyId;
  final String productId;
  final String license;
  final int camId;
  final int streamId;

  Map<String, String> get _query => <String, String>{
    'v': '$webRtcShareVersion',
    'companyId': companyId,
    'productId': productId,
    'license': license,
    'camId': '$camId',
    'streamId': '$streamId',
  };
}

/// 一条直播分享链接；[shareToken] 为后端确认分享鉴权方式后预留的可选授权标识。
final class WebRtcLiveSharePayload {
  const WebRtcLiveSharePayload({required this.device, this.shareToken});

  final WebRtcShareDeviceIdentity device;
  final String? shareToken;

  Uri get uri => Uri(
    scheme: webRtcShareScheme,
    host: webRtcShareLiveHost,
    queryParameters: <String, String>{
      ...device._query,
      if (shareToken != null && shareToken!.isNotEmpty)
        'shareToken': shareToken!,
    },
  );

  String get link => uri.toString();

  /// 从深链解析直播分享；非直播分享链接或字段缺失返回 null。
  static WebRtcLiveSharePayload? tryParse(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null ||
        uri.scheme != webRtcShareScheme ||
        uri.host != webRtcShareLiveHost) {
      return null;
    }
    final device = _parseDevice(uri);
    if (device == null) return null;
    final token = uri.queryParameters['shareToken']?.trim();
    return WebRtcLiveSharePayload(
      device: device,
      shareToken: (token == null || token.isEmpty) ? null : token,
    );
  }
}

/// 一条点播分享链接；[startUtcMs] 为房主分享时的起播时刻（UTC 毫秒），
/// 观众用自己的会话下发起播（控制权默认仅房主可控，观众只读跟随）。
final class WebRtcPlaybackSharePayload {
  const WebRtcPlaybackSharePayload({
    required this.device,
    this.startUtcMs,
    this.shareToken,
  });

  final WebRtcShareDeviceIdentity device;
  final int? startUtcMs;
  final String? shareToken;

  Uri get uri => Uri(
    scheme: webRtcShareScheme,
    host: webRtcSharePlaybackHost,
    queryParameters: <String, String>{
      ...device._query,
      if (startUtcMs != null) 'startUtcMs': '$startUtcMs',
      if (shareToken != null && shareToken!.isNotEmpty)
        'shareToken': shareToken!,
    },
  );

  String get link => uri.toString();

  /// 从深链解析点播分享；非点播分享链接或字段缺失返回 null。
  static WebRtcPlaybackSharePayload? tryParse(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null ||
        uri.scheme != webRtcShareScheme ||
        uri.host != webRtcSharePlaybackHost) {
      return null;
    }
    final device = _parseDevice(uri);
    if (device == null) return null;
    final startUtcMs = int.tryParse(
      uri.queryParameters['startUtcMs']?.trim() ?? '',
    );
    final token = uri.queryParameters['shareToken']?.trim();
    return WebRtcPlaybackSharePayload(
      device: device,
      startUtcMs: startUtcMs,
      shareToken: (token == null || token.isEmpty) ? null : token,
    );
  }
}

WebRtcShareDeviceIdentity? _parseDevice(Uri uri) {
  final version = int.tryParse(uri.queryParameters['v']?.trim() ?? '');
  if (version != webRtcShareVersion) return null;
  final companyId = uri.queryParameters['companyId']?.trim() ?? '';
  final productId = uri.queryParameters['productId']?.trim() ?? '';
  final license = uri.queryParameters['license']?.trim() ?? '';
  final camId = int.tryParse(uri.queryParameters['camId']?.trim() ?? '') ?? 0;
  final streamId =
      int.tryParse(uri.queryParameters['streamId']?.trim() ?? '') ?? 0;
  if (companyId.isEmpty || productId.isEmpty || license.isEmpty) return null;
  return WebRtcShareDeviceIdentity(
    companyId: companyId,
    productId: productId,
    license: license,
    camId: camId,
    streamId: streamId,
  );
}

/// 待打开的分享内容（深链暂存，供路由消费）。
sealed class PendingWebRtcShare {
  const PendingWebRtcShare();
}

/// 待打开的直播分享。
final class PendingWebRtcLiveShare extends PendingWebRtcShare {
  const PendingWebRtcLiveShare(this.payload);

  final WebRtcLiveSharePayload payload;
}

/// 待打开的点播分享。
final class PendingWebRtcPlaybackShare extends PendingWebRtcShare {
  const PendingWebRtcPlaybackShare(this.payload);

  final WebRtcPlaybackSharePayload payload;
}
