import 'package:video_player/video_player.dart';

Future<VideoPlayerController?> createHappyTimeVideoController(
  String url, {
  Map<String, String> httpHeaders = const <String, String>{},
  // Web 侧没有平台视图 / 纹理视图之分（video_player_web 用 <video> 元素），
  // 这里只为与 io 版保持同一签名而接收，忽略即可。
  VideoViewType viewType = VideoViewType.platformView,
}) async {
  if (url.startsWith('http://') || url.startsWith('https://')) {
    return VideoPlayerController.networkUrl(
      Uri.parse(url),
      httpHeaders: httpHeaders,
    );
  }
  // 包内素材：Web 上由 video_player_web 拼成 assets 的 URL 播放（无 platformView）。
  if (url.startsWith('assets/')) {
    return VideoPlayerController.asset(url);
  }
  return null;
}
