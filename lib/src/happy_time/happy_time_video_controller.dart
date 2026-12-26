import 'package:video_player/video_player.dart';

import 'happy_time_video_controller_io.dart'
    if (dart.library.html) 'happy_time_video_controller_web.dart'
    as implementation;

/// 创建真实视频控制器；本地文件不存在或平台不支持时返回 null。
///
/// [url] 支持三种地址：`http(s)://…` 网络视频、`assets/…` 包内素材
/// （动作学习教学视频）、其余按本地文件路径处理。
///
/// [httpHeaders] 仅在网络地址上生效：服务端受控媒体入口需要 Bearer 鉴权，
/// 公共 COS 地址会忽略该头。
///
/// [viewType] 默认 [VideoViewType.platformView]（SurfaceView 平台视图，绕开华为 /
/// 荣耀 HiSilicon 上纹理与解码器协商失败的坑，见 `happy_time_video_controller_io.dart`）。
/// **放在可滚动容器里的视频必须传 [VideoViewType.textureView]**：平台视图是 Android
/// 视图树里独立的一层、永远盖在 Flutter 画面**之上**，随内容滚动时吃不到滚动视口的
/// 裁剪——表现就是「上滑时视频跑到标题栏上面、把标题盖住」（2026-09-24 商品详情页
/// 顶部图廊踩到）。纹理视图由引擎合成进 Flutter 场景，滚动 / 裁剪 / 圆角都正常。
Future<VideoPlayerController?> createHappyTimeVideoController(
  String url, {
  Map<String, String> httpHeaders = const <String, String>{},
  VideoViewType viewType = VideoViewType.platformView,
}) {
  return implementation.createHappyTimeVideoController(
    url,
    httpHeaders: httpHeaders,
    viewType: viewType,
  );
}
