import 'dart:io';

import 'package:video_player/video_player.dart';

/// 创建真实视频控制器（网络地址 / 本地文件 / 包内 assets 三选一）；
/// 本地文件不存在或平台不支持时返回 null。
///
/// [viewType] 默认 [VideoViewType.platformView]（Android SurfaceView 平台视图）：
/// 华为/荣耀 HiSilicon 芯片上 Flutter 纹理（ImageReader/SurfaceProducer）与
/// 解码器协商缓冲区数量会失败（`native_window_set_buffer_count failed:
/// Invalid argument`），导致 ExoPlayer 解码初始化失败无法播放；SurfaceView
/// 走独立 Surface/BufferQueue，可绕开该问题（flutter/flutter#177912 同类）。
/// **但要放进可滚动容器里的视频得传 [VideoViewType.textureView]**——平台视图是
/// Android 视图树里独立的一层，永远盖在 Flutter 画面之上，滚动时不会被滚动视口的
/// 裁剪切掉（会浮到标题栏上面），纹理视图则由引擎合成进 Flutter 场景。
Future<VideoPlayerController?> createHappyTimeVideoController(
  String url, {
  Map<String, String> httpHeaders = const <String, String>{},
  VideoViewType viewType = VideoViewType.platformView,
}) async {
  if (url.startsWith('http://') || url.startsWith('https://')) {
    return VideoPlayerController.networkUrl(
      Uri.parse(url),
      httpHeaders: httpHeaders,
      viewType: viewType,
    );
  }
  // 包内素材（动作学习教学视频）：`assets/...` 前缀交给 video_player 的 asset
  // 数据源（Android 侧解析成 `asset:///flutter_assets/<path>`），不落文件系统，
  // 所以这里不需要（也不该）做存在性探测。
  if (url.startsWith('assets/')) {
    return VideoPlayerController.asset(url, viewType: viewType);
  }
  final file = File(url);
  // avoid_slow_async_io：dart:io 的异步 exists() 同样是「同步 stat + 线程切换」，
  // 这里只做一次本地文件探测，用同步版本可少一次线程往返。
  if (!file.existsSync()) return null;
  return VideoPlayerController.file(file, viewType: viewType);
}
