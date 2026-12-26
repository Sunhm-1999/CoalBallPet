import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../config/app_log.dart';
import '../happy_time/happy_time_video_controller.dart';

import '../theme/pet_tokens.dart';

/// 真实视频播放层：支持本地拼接视频与网络素材视频。
///
/// 放进可滚动容器的调用方记得传 [viewType] = [VideoViewType.textureView]。
class PetVideoSurface extends StatefulWidget {
  const PetVideoSurface({
    required this.url,
    required this.playing,
    required this.soundOn,
    required this.fallback,
    this.httpHeaders = const <String, String>{},
    this.onProgress,
    this.onCompleted,
    this.seekTarget,
    this.loading,
    this.loop = false,
    this.viewType = VideoViewType.platformView,
    super.key,
  });

  final VoidCallback? onCompleted;
  final Widget? loading;

  final String url;
  final bool playing;
  final bool soundOn;

  /// 播完是否自动从头再播（默认 false＝只播一遍，靠 [onCompleted] 收尾）。
  ///
  /// 商品详情里的「产品故事」这类**当背景循环**的短片用它：静音 + 自动循环，
  /// 页面停留期间一直有画面，不需要上层自己监听播放完成再 seek 回 0。
  final bool loop;

  /// 渲染方式，默认 [VideoViewType.platformView]（华为 / 荣耀要它，见
  /// `happy_time_video_controller.dart`）。**放进可滚动容器的视频必须传
  /// [VideoViewType.textureView]**：平台视图是 Android 视图树里独立的一层、永远盖在
  /// Flutter 画面之上，滚动时吃不到滚动视口的裁剪，会浮到页面标题栏上面把它盖住
  /// （2026-09-24 商品详情页顶部图廊踩到）；纹理视图由引擎合成进 Flutter 场景，
  /// 滚动 / 裁剪 / 圆角都正常。
  final VideoViewType viewType;

  /// 初始化失败时展示的兜底图（封面）。
  final Widget fallback;

  /// 网络视频请求头（受控媒体入口需要 Bearer 鉴权；公共地址会被忽略）。
  final Map<String, String> httpHeaders;

  final void Function(Duration position, Duration duration)? onProgress;

  /// 外部跳转请求：值一变就往下 seek 一次（独立播放页拖进度条用）。
  ///
  /// 用 `ValueNotifier` 而不是普通参数：拖到同一秒时参数相同、`didUpdateWidget`
  /// 不会触发，而用户期待「拖回去也要跳」。
  final ValueNotifier<Duration?>? seekTarget;

  @override
  State<PetVideoSurface> createState() => _PetVideoSurfaceState();
}

class _PetVideoSurfaceState extends State<PetVideoSurface> {
  VideoPlayerController? _controller;
  Duration? _lastReportedPosition;
  int _loadGeneration = 0;
  bool _loadFailed = false;
  bool _completionReported = false;

  /// 最近一次已下发给播放器的 `soundOn` 值；null 表示新控制器尚未下发。
  bool? _lastAppliedSoundOn;

  /// 最近一次已下发给播放器的 `loop` 值；null 表示新控制器尚未下发。
  bool? _lastAppliedLoop;

  /// 起播兜底重试（见 [_schedulePlaybackRetry]）。
  Timer? _playbackRetry;

  /// 重试次数：最多两拍，避免和上行重建互相打架。
  int _playbackRetries = 0;

  /// 是否已经打过一次「播放器状态」日志（只打一次，避免每次重建刷屏）。
  bool _stateLogged = false;

  @override
  void initState() {
    super.initState();
    widget.seekTarget?.addListener(_onSeekRequest);
    unawaited(_load());
  }

  /// 外部请求跳转：控制器就绪时 seek，并让进度回调立刻重报一次。
  void _onSeekRequest() {
    final target = widget.seekTarget?.value;
    if (target == null) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    _lastReportedPosition = null;
    unawaited(controller.seekTo(target));
  }

  @override
  void didUpdateWidget(covariant PetVideoSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seekTarget != widget.seekTarget) {
      oldWidget.seekTarget?.removeListener(_onSeekRequest);
      widget.seekTarget?.addListener(_onSeekRequest);
    }
    // 渲染方式换了也必须重建控制器（`viewType` 只在创建时生效）。
    if (oldWidget.url != widget.url || oldWidget.viewType != widget.viewType) {
      setState(() {});
      unawaited(_load());
    } else {
      _syncVolume();
      _syncLooping();
      _syncPlayback();
    }
  }

  Future<void> _load() async {
    final generation = ++_loadGeneration;
    final old = _controller;
    _controller = null;
    _lastReportedPosition = null;
    // 新控制器需要重新下发一次音量（旧控制器的下发记录作废）。
    _lastAppliedSoundOn = null;
    _lastAppliedLoop = null;
    _loadFailed = false;
    _completionReported = false;
    // 新控制器：重试计数与状态日志一并复位。
    _playbackRetry?.cancel();
    _playbackRetries = 0;
    _stateLogged = false;
    old?.removeListener(_onControllerChanged);
    old?.dispose();
    final controller = await createHappyTimeVideoController(
      widget.url,
      httpHeaders: widget.httpHeaders,
      viewType: widget.viewType,
    );
    if (!mounted || generation != _loadGeneration) {
      controller?.dispose();
      return;
    }
    if (controller == null) {
      _loadFailed = true;
      setState(() {});
      return;
    }
    controller.addListener(_onControllerChanged);
    _controller = controller;
    try {
      await controller.initialize();
      if (!mounted ||
          generation != _loadGeneration ||
          _controller != controller) {
        controller.removeListener(_onControllerChanged);
        controller.dispose();
        return;
      }
      _syncVolume();
      _syncLooping();
      _syncPlayback();
      _logPlaybackState(controller, 'initialized');
      setState(() {});
      _reportProgress();
    } on Object catch (error, stackTrace) {
      if (!mounted || generation != _loadGeneration) return;
      controller.removeListener(_onControllerChanged);
      controller.dispose();
      if (_controller == controller) _controller = null;
      _loadFailed = true;
      appLog(
        'Happy time video load failed: ${widget.url}\n'
        '$error\n$stackTrace',
      );
      setState(() {});
    }
  }

  void _onControllerChanged() {
    if (!mounted) return;
    final value = _controller?.value;
    if (value?.hasError == true && !_loadFailed) {
      setState(() => _loadFailed = true);
      return;
    }
    if (value?.isCompleted == true && !_completionReported) {
      _completionReported = true;
      // 循环档兜底：部分平台 `setLooping(true)` 不生效，短片（如项圈故事 6s）
      // 播完就停在末帧，看起来正是「暂停」。这里主动复位重播。
      if (widget.loop && widget.playing) {
        unawaited(_replayForLoop());
      } else {
        widget.onCompleted?.call();
      }
    } else if (value?.isPlaying == true) {
      _completionReported = false;
    }
    _reportProgress();
  }

  void _reportProgress() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final position = controller.value.position;
    final last = _lastReportedPosition;
    if (last != null &&
        (position - last).abs() < const Duration(milliseconds: 250)) {
      return;
    }
    _lastReportedPosition = position;
    widget.onProgress?.call(position, controller.value.duration);
  }

  void _syncVolume() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    // 只在开关真正变化时下发：`setVolume` 是一次平台通道往返，而本组件会被上层
    // 重建（例如播放进度 tick），原先每次 didUpdateWidget 都调一次，属白调。
    if (_lastAppliedSoundOn == widget.soundOn) return;
    _lastAppliedSoundOn = widget.soundOn;
    unawaited(controller.setVolume(widget.soundOn ? 1 : 0));
  }

  void _syncLooping() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    // 同 `_syncVolume`：只在开关真正变化时下发，避免每次重建都过一次平台通道。
    if (_lastAppliedLoop == widget.loop) return;
    _lastAppliedLoop = widget.loop;
    unawaited(controller.setLooping(widget.loop));
  }

  void _syncPlayback() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (widget.playing && !controller.value.isPlaying) {
      unawaited(controller.play());
      _schedulePlaybackRetry();
    } else if (!widget.playing && controller.value.isPlaying) {
      unawaited(controller.pause());
      _playbackRetry?.cancel();
    }
  }

  /// 起播兜底：某些机型在纹理视图下 `play()` 会「调用成功但不出画面」，
  /// 表现为定格在封面帧（用户口径 2026-11-24：「第一个视频还是暂停的」）。
  /// 这里在起播后隔一拍复查状态，没在播就再打一次 `play()`，并把播放器状态打进日志。
  void _schedulePlaybackRetry() {
    _playbackRetry?.cancel();
    if (_playbackRetries >= 2) return;
    _playbackRetry = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      final controller = _controller;
      if (controller == null || !controller.value.isInitialized) return;
      _playbackRetries++;
      _logPlaybackState(controller, 'retry #$_playbackRetries');
      if (widget.playing && !controller.value.isPlaying) {
        unawaited(controller.play());
        _schedulePlaybackRetry();
      }
    });
  }

  void _logPlaybackState(VideoPlayerController controller, String tag) {
    if (_stateLogged) return;
    _stateLogged = true;
    final value = controller.value;
    appLog(
      'PetVideoSurface[$tag] url=${widget.url} '
      'initialized=${value.isInitialized} playing=${value.isPlaying} '
      'looping=${value.isLooping} completed=${value.isCompleted} '
      'hasError=${value.hasError} error=${value.errorDescription} '
      'size=${value.size}',
    );
  }

  Future<void> _replayForLoop() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      await controller.seekTo(Duration.zero);
      if (!mounted || !widget.playing) return;
      await controller.play();
    } on Object catch (error) {
      appLog('PetVideoSurface loop replay failed: ${widget.url}\n$error');
    }
  }

  @override
  void dispose() {
    widget.seekTarget?.removeListener(_onSeekRequest);
    _playbackRetry?.cancel();
    _loadGeneration++;
    _controller?.removeListener(_onControllerChanged);
    unawaited(_controller?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_loadFailed) return widget.fallback;
    if (controller == null || !controller.value.isInitialized) {
      if (widget.loading != null) return widget.loading!;
      // 加载中：黑底 + 加载动画，不显示封面占位图。
      return const ColoredBox(
        color: Colors.black,
        child: Center(
          child: SizedBox.square(
            dimension: 34,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: PetColors.onCoral,
            ),
          ),
        ),
      );
    }
    final size = controller.value.size;
    final aspectRatio = size.width > 0 && size.height > 0
        ? size.width / size.height
        : 16 / 9;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: AspectRatio(
          aspectRatio: aspectRatio,
          child: VideoPlayer(controller),
        ),
      ),
    );
  }
}
