import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:video_player/video_player.dart';

import '../theme/pet_tokens.dart';
import '../app/providers/app_providers.dart';
import '../app/screen_orientation.dart';
import '../widgets/back_arrow.dart';
import '../widgets/comic_icon.dart';
import '../widgets/pet_media_tap_target.dart';
import '../widgets/pet_solid_action_face.dart';

import 'devices_common.dart';

import '../theme/pet_typography.dart';

class DeviceMessageBackButton extends StatelessWidget {
  const DeviceMessageBackButton({
    super.key,
    required this.onTap,
    required this.semanticLabel,
  });

  final VoidCallback onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    // 面片 / 白边 / 暖影由共享返回键整枚绘制（2026-10 全 App 统一口径）；
    // 本控件只保留 42dp 版位、点击与 key。
    return SizedBox.square(
      key: const ValueKey('devices-message-detail-back'),
      dimension: 42,
      child: DeviceTapTarget(
        onTap: onTap,
        semanticLabel: semanticLabel,
        child: const BackArrowIcon(),
      ),
    );
  }
}

class DeviceMessageMediaTabs extends ConsumerWidget {
  const DeviceMessageMediaTabs({
    super.key,
    required this.showVideo,
    required this.onSelected,
  });

  final bool showVideo;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    return Container(
      key: const ValueKey('devices-message-detail-tabs'),
      width: 142,
      height: 42,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xD1FFFCF8),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        borderRadius: BorderRadius.circular(13),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14743F2F),
            offset: Offset(0, 6),
            blurRadius: 16,
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _DeviceMessageMediaTab(
              key: const ValueKey('devices-message-tab-image'),
              label: messages.messageMediaImageTab,
              selected: !showVideo,
              onTap: () => onSelected(false),
            ),
          ),
          const SizedBox(width: 3),
          Expanded(
            child: _DeviceMessageMediaTab(
              key: const ValueKey('devices-message-tab-video'),
              label: messages.messageMediaVideoTab,
              selected: showVideo,
              onTap: () => onSelected(true),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeviceMessageMediaTab extends StatelessWidget {
  const _DeviceMessageMediaTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: DecoratedBox(
            // 选中 = 浅珊瑚水洗档（面 + 发丝描边 + 珊瑚字），未选中 = 透明；
            // 原来选中态的白色面 + 落影下线（扁平口径）。
            decoration: BoxDecoration(
              color: selected ? PetFlatButtons.washFace : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              border: selected
                  ? Border.all(
                      color: PetFlatButtons.washBorder,
                      width: PetFlatButtons.borderWidth,
                    )
                  : null,
            ),
            child: Center(
              child: Text(
                label,
                textScaler: deviceTextScaler,
                style: TextStyle(
                  color: selected
                      ? PetFlatButtons.washInk
                      : PetFlatButtons.softInk,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: -4,
          right: 0,
          bottom: -4,
          left: 0,
          child: Semantics(
            button: true,
            selected: selected,
            label: label,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
            ),
          ),
        ),
      ],
    );
  }
}

class DeviceMessageDetailInfo extends StatelessWidget {
  const DeviceMessageDetailInfo({
    super.key,
    required this.time,
    required this.title,
    required this.avatar,
    this.description,
  });

  final String time;
  final String title;
  final String? avatar;
  final String? description;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      key: const ValueKey('devices-message-detail-info'),
      constraints: const BoxConstraints(minHeight: 38),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (description case final description?) ...[
              Text(
                description,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.bodyLarge,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Text(
                  time,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.textWarmMuted,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const SizedBox(width: 10),
                _DeviceMessageDetailAvatar(type: avatar),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.cardTitle,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class DeviceMessageMediaImage extends StatelessWidget {
  const DeviceMessageMediaImage({super.key, required this.type});

  final DeviceKind type;

  @override
  Widget build(BuildContext context) {
    if (type != DeviceKind.camera) {
      return DeviceLiveImage(type: type, detail: true);
    }
    return Image.asset(
      deviceCameraEventAsset,
      fit: BoxFit.cover,
      alignment: Alignment.center,
      cacheWidth: 900,
    );
  }
}

class _DeviceMessageDetailAvatar extends StatelessWidget {
  const _DeviceMessageDetailAvatar({required this.type});

  final String? type;

  @override
  Widget build(BuildContext context) {
    final asset = type == 'cat'
        ? deviceLitterDetailAsset
        : deviceCameraEventAsset;
    return Container(
      width: 38,
      height: 38,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFEEF0F4),
        border: Border.all(color: PetColors.surface, width: 2),
        borderRadius: BorderRadius.circular(13),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F5C392B),
            offset: Offset(0, 3),
            blurRadius: 9,
          ),
        ],
      ),
      child: Transform.scale(
        scale: 1.45,
        child: Image.asset(
          asset,
          fit: BoxFit.cover,
          alignment: const Alignment(0.44, -0.52),
          cacheWidth: 120,
        ),
      ),
    );
  }
}

class DeviceMessageVideoPreview extends ConsumerWidget {
  const DeviceMessageVideoPreview({
    super.key,
    required this.type,
    required this.playing,
    required this.onToggle,
  });

  final DeviceKind type;
  final bool playing;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          DeviceMessageMediaImage(type: type),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.48, 1],
                colors: [
                  Color(0x0D000000),
                  Color(0x00000000),
                  Color(0x94000000),
                ],
              ),
            ),
          ),
          Center(
            child: Semantics(
              button: true,
              label: playing
                  ? messages.messageVideoPauseSemantics
                  : messages.messageVideoPlaySemantics,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onToggle,
                child: Container(
                  key: const ValueKey('devices-message-video-play'),
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: playing
                        ? const Color(0x94000000)
                        : const Color(0x85000000),
                    border: Border.all(color: const Color(0x8CFFFFFF)),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: SizedBox.square(
                      dimension: 23,
                      child: CustomPaint(
                        painter: _DeviceVideoControlPainter(playing),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: 11,
            left: 12,
            child: Row(
              children: [
                const Text(
                  '00:00',
                  textScaler: deviceTextScaler,
                  style: TextStyle(
                    color: PetColors.onCoral,
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.body,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                      height: 3,
                      child: ColoredBox(
                        color: const Color(0x5CFFFFFF),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(end: playing ? 0.78 : 0),
                            duration: reduceMotion || !playing
                                ? Duration.zero
                                : const Duration(milliseconds: 2200),
                            builder: (context, value, _) =>
                                FractionallySizedBox(
                                  widthFactor: value,
                                  heightFactor: 1,
                                  child: const ColoredBox(
                                    color: PetColors.onCoral,
                                  ),
                                ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  '00:15',
                  textScaler: deviceTextScaler,
                  style: TextStyle(
                    color: PetColors.onCoral,
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.body,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 摄像头「云回看」视频播放器。
///
/// 摄像头「云回看」视频播放器。
///
/// 有 `videoUrl` 时直接用该地址初始化播放器；初始化中/失败时展示抓图
/// 占位并支持重试。当前通过 Flutter `video_player` 播放网络地址，
/// 后续接入真实码流时再替换为原生桥实现。
///
/// 控件交互对齐主流视频播放器（B 站/YouTube 等）：控件默认隐藏，点击画面
/// 切换显示/隐藏，播放中显示后 2.5s 自动隐藏；底部控制栏从左到右依次为
/// 播放/暂停、当前/总时长、可拖动进度条、音量、横竖屏切换。
class DeviceMessageCloudVideoPreview extends ConsumerStatefulWidget {
  const DeviceMessageCloudVideoPreview({
    super.key,
    required this.type,
    required this.videoUrl,
    required this.imageUrl,
    required this.playing,
    required this.onToggle,
  });

  final DeviceKind type;
  final String videoUrl;
  final String? imageUrl;
  final bool playing;
  final VoidCallback onToggle;

  @override
  ConsumerState<DeviceMessageCloudVideoPreview> createState() =>
      _DeviceMessageCloudVideoPreviewState();
}

class _DeviceMessageCloudVideoPreviewState
    extends ConsumerState<DeviceMessageCloudVideoPreview> {
  VideoPlayerController? _controller;
  bool _loadFailed = false;
  bool _initializing = false;
  bool _controlsVisible = false;
  Timer? _controlsTimer;

  static const _controlsAutoHideDelay = Duration(milliseconds: 2500);

  @override
  void initState() {
    super.initState();
    unawaited(_initPlayer());
  }

  @override
  void didUpdateWidget(covariant DeviceMessageCloudVideoPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl) {
      _controlsTimer?.cancel();
      unawaited(_controller?.dispose());
      _controller = null;
      _loadFailed = false;
      unawaited(_initPlayer());
    } else if (oldWidget.playing != widget.playing) {
      unawaited(_syncPlayback());
      if (widget.playing && _controlsVisible) {
        _restartAutoHideTimer();
      } else if (!widget.playing) {
        _controlsTimer?.cancel();
      }
    }
  }

  @override
  void dispose() {
    _controlsTimer?.cancel();
    unawaited(_controller?.dispose());
    super.dispose();
  }

  Future<void> _initPlayer() async {
    final videoUrl = widget.videoUrl.trim();
    if (videoUrl.isEmpty) {
      setState(() => _loadFailed = true);
      return;
    }
    setState(() {
      _initializing = true;
      _loadFailed = false;
    });
    final controller = VideoPlayerController.networkUrl(Uri.parse(videoUrl));
    _controller = controller;
    try {
      await controller.initialize();
      if (!mounted || _controller != controller) {
        controller.dispose();
        return;
      }
      controller.setLooping(true);
      if (widget.playing) await controller.play();
      setState(() {
        _initializing = false;
        _loadFailed = false;
      });
    } catch (_) {
      if (!mounted || _controller != controller) {
        controller.dispose();
        return;
      }
      setState(() {
        _initializing = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _retry() => _initPlayer();

  Future<void> _syncPlayback() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (widget.playing) {
      await controller.play();
    } else {
      await controller.pause();
    }
  }

  /// 点击画面：加载失败点击重试，否则切换控件显隐。
  void _handleTap() {
    if (_loadFailed) {
      unawaited(_retry());
      return;
    }
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (_controlsVisible) {
      _controlsTimer?.cancel();
      setState(() => _controlsVisible = false);
    } else {
      _showControls();
    }
  }

  void _showControls() {
    _controlsTimer?.cancel();
    setState(() => _controlsVisible = true);
    _restartAutoHideTimer();
  }

  /// 播放中显示控件后定时隐藏；暂停时控件常驻，等待用户操作。
  void _restartAutoHideTimer() {
    _controlsTimer?.cancel();
    final controller = _controller;
    if (!(controller?.value.isPlaying ?? widget.playing)) return;
    _controlsTimer = Timer(_controlsAutoHideDelay, () {
      if (!mounted) return;
      setState(() => _controlsVisible = false);
    });
  }

  Future<void> _openFullscreen() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    _controlsTimer?.cancel();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 260);
    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: duration,
        reverseTransitionDuration: duration,
        pageBuilder: (_, _, _) => _CloudVideoFullscreenPage(
          controller: controller,
          onToggle: widget.onToggle,
        ),
        transitionsBuilder: (context, animation, _, child) {
          if (reduceMotion) return child;
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
    if (mounted) _showControls();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final ready = controller != null && controller.value.isInitialized;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(child: _poster(context)),
          if (ready) Positioned.fill(child: VideoPlayer(controller)),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.48, 1],
                colors: [
                  Color(0x0D000000),
                  Color(0x00000000),
                  Color(0x94000000),
                ],
              ),
            ),
          ),
          Positioned(
            top: 12,
            left: 12,
            child: Container(
              key: const ValueKey('devices-message-cloud-badge'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0x66000000),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0x59FFFFFF)),
              ),
              child: Text(
                ref.watch(deviceMessagesProvider).cloudPlaybackLabel,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.onCoral,
                  fontSize: PetTextSize.micro,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ),
          ),
          // 整块点击层：点击画面切换控件显隐；控件自身手势优先消费。
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _handleTap,
            ),
          ),
          if (_loadFailed)
            Center(child: _retryBadge())
          else if (_initializing)
            const Center(
              child: SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: PetColors.onCoral,
                ),
              ),
            ),
          if (ready)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                ignoring: !_controlsVisible,
                child: ExcludeSemantics(
                  excluding: !_controlsVisible,
                  child: AnimatedOpacity(
                    key: const ValueKey('devices-message-cloud-controls'),
                    opacity: _controlsVisible ? 1 : 0,
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                      child: _CloudVideoControls(
                        controller: controller,
                        onTogglePlaying: widget.onToggle,
                        onToggleFullscreen: _openFullscreen,
                        fullscreen: false,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _poster(BuildContext context) {
    final url = widget.imageUrl?.trim();
    if (url != null && url.isNotEmpty) {
      // 云视频 poster 显示于播放区（约屏宽、可横屏），解码宽度封顶 1080。
      return Image.network(
        url,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        cacheWidth: 1080,
      );
    }
    return DeviceMessageMediaImage(type: widget.type);
  }

  Widget _retryBadge() {
    return Container(
      key: const ValueKey('devices-message-cloud-retry'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0x85000000),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x8CFFFFFF)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            ref.watch(deviceMessagesProvider).messageVideoLoadFailed,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.onCoral,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            ref.watch(deviceMessagesProvider).tapToRetryLabel,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xE6FFFFFF),
              fontSize: PetTextSize.micro,
              height: PetTextHeight.body,
            ),
          ),
        ],
      ),
    );
  }
}

/// 播放器底部控制栏：播放/暂停、当前/总时长、可拖动进度条、音量、横竖屏。
///
/// 播放/暂停图标固定在进度条左侧、音量图标固定在进度条右侧，对齐 B 站等
/// 主流播放器的底部控件布局。音量状态从 controller 的 volume 派生，播放/暂停
/// 状态从 isPlaying 派生，保证竖屏预览与横屏全屏页始终同步。
class _CloudVideoControls extends ConsumerStatefulWidget {
  const _CloudVideoControls({
    required this.controller,
    required this.onTogglePlaying,
    required this.onToggleFullscreen,
    required this.fullscreen,
  });

  final VideoPlayerController controller;
  final VoidCallback onTogglePlaying;
  final VoidCallback onToggleFullscreen;

  /// 当前是否处于横屏全屏态；决定全屏按钮的图标与语义。
  final bool fullscreen;

  @override
  ConsumerState<_CloudVideoControls> createState() =>
      _CloudVideoControlsState();
}

class _CloudVideoControlsState extends ConsumerState<_CloudVideoControls> {
  double? _dragFraction;

  void _seek(double fraction) {
    final duration = widget.controller.value.duration;
    setState(() => _dragFraction = null);
    unawaited(
      widget.controller.seekTo(
        Duration(milliseconds: (duration.inMilliseconds * fraction).round()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: widget.controller,
      builder: (context, value, _) {
        final duration = value.duration;
        final dragFraction = _dragFraction;
        final fraction =
            dragFraction ??
            (duration == Duration.zero
                ? 0.0
                : (value.position.inMilliseconds / duration.inMilliseconds)
                      .clamp(0.0, 1.0));
        final displayPosition = dragFraction == null
            ? value.position
            : Duration(
                milliseconds: (duration.inMilliseconds * dragFraction).round(),
              );
        final muted = value.volume == 0;
        return Row(
          children: [
            _CloudControlButton(
              key: const ValueKey('devices-message-cloud-play'),
              semanticLabel: value.isPlaying
                  ? ref.watch(deviceMessagesProvider).cloudPauseSemantics
                  : ref.watch(deviceMessagesProvider).cloudPlaySemantics,
              icon: value.isPlaying ? LucideIcons.pause : LucideIcons.play,
              onTap: widget.onTogglePlaying,
            ),
            const SizedBox(width: 2),
            Text(
              '${_formatVideoTime(displayPosition)} / ${_formatVideoTime(duration)}',
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.onCoral,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.medium,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: _buildProgressBar(fraction)),
            const SizedBox(width: 4),
            _CloudControlButton(
              key: const ValueKey('devices-message-cloud-volume'),
              semanticLabel: muted
                  ? ref.watch(deviceMessagesProvider).cloudUnmuteSemantics
                  : ref.watch(deviceMessagesProvider).cloudMuteSemantics,
              icon: muted ? LucideIcons.volumeX : LucideIcons.volume2,
              onTap: () {
                unawaited(widget.controller.setVolume(muted ? 1 : 0));
              },
            ),
            _CloudControlButton(
              key: const ValueKey('devices-message-cloud-fullscreen'),
              semanticLabel: widget.fullscreen
                  ? ref
                        .watch(deviceMessagesProvider)
                        .cloudExitFullscreenSemantics
                  : ref
                        .watch(deviceMessagesProvider)
                        .cloudEnterFullscreenSemantics,
              icon: widget.fullscreen
                  ? LucideIcons.minimize
                  : LucideIcons.maximize,
              onTap: widget.onToggleFullscreen,
            ),
          ],
        );
      },
    );
  }

  Widget _buildProgressBar(double fraction) {
    return Semantics(
      slider: true,
      label: ref.watch(deviceMessagesProvider).cloudPlaybackProgressSemantics,
      value: '${(fraction * 100).round()}%',
      child: SizedBox(
        key: const ValueKey('devices-message-cloud-progress'),
        height: 44,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) =>
                  _seek((details.localPosition.dx / width).clamp(0.0, 1.0)),
              onHorizontalDragStart: (details) => setState(
                () => _dragFraction = (details.localPosition.dx / width).clamp(
                  0.0,
                  1.0,
                ),
              ),
              onHorizontalDragUpdate: (details) => setState(
                () => _dragFraction = (details.localPosition.dx / width).clamp(
                  0.0,
                  1.0,
                ),
              ),
              onHorizontalDragEnd: (_) => _seek(_dragFraction ?? 0),
              onHorizontalDragCancel: () =>
                  setState(() => _dragFraction = null),
              child: Center(
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Container(
                      height: 3,
                      decoration: BoxDecoration(
                        color: const Color(0x5CFFFFFF),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    FractionallySizedBox(
                      widthFactor: fraction,
                      child: Container(
                        height: 3,
                        decoration: BoxDecoration(
                          color: PetColors.surface,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    Positioned(
                      left: (width * fraction - 5).clamp(0.0, width - 10),
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: PetColors.surface,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 控制栏图标按钮：固定 44×44 触控区，可见图标不被默认最小尺寸撑开。
///
/// 图标二选一：[icon] 走 Material 字形（播放 / 音量 / 全屏），[iconWidget] 走
/// 自绘控件（返回键用全 App 统一的 [BackArrowIcon]，见 `widgets/back_arrow.dart`）。
class _CloudControlButton extends StatelessWidget {
  const _CloudControlButton({
    super.key,
    required this.semanticLabel,
    this.icon,
    this.iconWidget,
    required this.onTap,
  }) : assert((icon == null) != (iconWidget == null), 'icon 与 iconWidget 二选一');

  final String semanticLabel;
  final IconData? icon;
  final Widget? iconWidget;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetMediaTapTarget(
      semanticsLabel: semanticLabel,
      onTap: onTap,
      // Material 字形那几枚固定 22dp（原先唯一的 20dp 例外是返回键，它已改走
      // [iconWidget] 的共享字形）。
      child: iconWidget ?? ComicIcon(icon, size: 22, color: PetColors.onCoral),
    );
  }
}

/// 云回看视频横屏全屏页：进入时锁定横屏并沉浸式全屏，退出时恢复系统设置。
class _CloudVideoFullscreenPage extends ConsumerStatefulWidget {
  const _CloudVideoFullscreenPage({
    required this.controller,
    required this.onToggle,
  });

  final VideoPlayerController controller;
  final VoidCallback onToggle;

  @override
  ConsumerState<_CloudVideoFullscreenPage> createState() =>
      _CloudVideoFullscreenPageState();
}

class _CloudVideoFullscreenPageState
    extends ConsumerState<_CloudVideoFullscreenPage> {
  bool _controlsVisible = true;
  Timer? _controlsTimer;
  bool _wasPlaying = false;

  @override
  void initState() {
    super.initState();
    _wasPlaying = widget.controller.value.isPlaying;
    widget.controller.addListener(_onControllerChanged);
    unawaited(
      SystemChrome.setPreferredOrientations(appFullscreenLandscapeOrientations),
    );
    unawaited(
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
    );
    _showControls();
  }

  @override
  void dispose() {
    _controlsTimer?.cancel();
    widget.controller.removeListener(_onControllerChanged);
    unawaited(SystemChrome.setPreferredOrientations(appPortraitOrientations));
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    super.dispose();
  }

  /// 暂停中点播放后重新进入自动隐藏计时（对齐主流播放器行为）。
  void _onControllerChanged() {
    final playing = widget.controller.value.isPlaying;
    if (playing && !_wasPlaying && _controlsVisible) {
      _controlsTimer?.cancel();
      _controlsTimer = Timer(const Duration(milliseconds: 2500), () {
        if (!mounted) return;
        setState(() => _controlsVisible = false);
      });
    }
    _wasPlaying = playing;
  }

  void _showControls() {
    _controlsTimer?.cancel();
    if (!mounted) return;
    setState(() => _controlsVisible = true);
    if (widget.controller.value.isPlaying) {
      _controlsTimer = Timer(const Duration(milliseconds: 2500), () {
        if (!mounted) return;
        setState(() => _controlsVisible = false);
      });
    }
  }

  void _handleTap() {
    if (_controlsVisible) {
      _controlsTimer?.cancel();
      setState(() => _controlsVisible = false);
    } else {
      _showControls();
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final overlayDuration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 200);
    return Scaffold(
      key: const ValueKey('cloud-video-fullscreen-page'),
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          ValueListenableBuilder<VideoPlayerValue>(
            valueListenable: widget.controller,
            builder: (context, value, _) {
              return Center(
                child: AspectRatio(
                  aspectRatio: value.aspectRatio,
                  child: VideoPlayer(widget.controller),
                ),
              );
            },
          ),
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _handleTap,
            ),
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 6,
            left: 4,
            right: 12,
            child: IgnorePointer(
              ignoring: !_controlsVisible,
              child: ExcludeSemantics(
                excluding: !_controlsVisible,
                child: AnimatedOpacity(
                  opacity: _controlsVisible ? 1 : 0,
                  duration: overlayDuration,
                  child: Row(
                    children: [
                      _CloudControlButton(
                        key: const ValueKey('cloud-video-fullscreen-back'),
                        semanticLabel: ref
                            .watch(deviceMessagesProvider)
                            .cloudExitFullscreenSemantics,
                        iconWidget: const BackArrowIcon(),
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x66000000),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0x59FFFFFF)),
                        ),
                        child: Text(
                          ref.watch(deviceMessagesProvider).cloudPlaybackLabel,
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: PetColors.onCoral,
                            fontSize: PetTextSize.micro,
                            height: PetTextHeight.title,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: IgnorePointer(
                ignoring: !_controlsVisible,
                child: ExcludeSemantics(
                  excluding: !_controlsVisible,
                  child: AnimatedOpacity(
                    opacity: _controlsVisible ? 1 : 0,
                    duration: overlayDuration,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                      child: _CloudVideoControls(
                        controller: widget.controller,
                        onTogglePlaying: widget.onToggle,
                        onToggleFullscreen: () => Navigator.of(context).pop(),
                        fullscreen: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// mm:ss（两位分钟/秒），与播放器进度展示一致。
String _formatVideoTime(Duration value) {
  final minutes = value.inMinutes.clamp(0, 99).toString().padLeft(2, '0');
  final seconds = (value.inSeconds % 60)
      .clamp(0, 59)
      .toString()
      .padLeft(2, '0');
  return '$minutes:$seconds';
}

class DeviceMessageCloudPreview extends ConsumerWidget {
  const DeviceMessageCloudPreview({
    super.key,
    required this.type,
    required this.onActivate,
    this.showInlineCta = true,
  });

  final DeviceKind type;
  final VoidCallback onActivate;
  final bool showInlineCta;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Transform.scale(
            scale: 1.03,
            child: ColorFiltered(
              colorFilter: const ColorFilter.matrix(<double>[
                0.34,
                0,
                0,
                0,
                0,
                0,
                0.34,
                0,
                0,
                0,
                0,
                0,
                0.34,
                0,
                0,
                0,
                0,
                0,
                1,
                0,
              ]),
              child: DeviceMessageMediaImage(type: type),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x2E181412), Color(0x9E181412)],
              ),
            ),
          ),
          if (showInlineCta)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(0x26FFFFFF),
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                      border: Border.fromBorderSide(
                        BorderSide(color: Color(0x4DFFFFFF)),
                      ),
                    ),
                    child: SizedBox.square(
                      dimension: 42,
                      child: Center(
                        child: SizedBox.square(
                          dimension: 23,
                          child: CustomPaint(
                            painter: _MessageCloudUploadPainter(),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    messages.cloudPlaybackNeededTitle,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.onCoral,
                      fontSize: PetTextSize.bodyLarge,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    messages.cloudPlaybackNeededDetail,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: Color(0xC2FFFFFF),
                      fontSize: PetTextSize.micro,
                      height: PetTextHeight.body,
                    ),
                  ),
                  const SizedBox(height: 11),
                  Semantics(
                    button: true,
                    label: messages.activateNowLabel,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onActivate,
                      // 主行动档：一条品牌珊瑚渐变 + 那一层柔影（原来的珊瑚实底
                      // + 单层落影换成共享面片）。88 × 38、12 圆角、12 号 w800 未动。
                      // 2026-10-28 用户口径「所有红色按钮改 3D」：这枚「立即开通」
                      // 也是珊瑚主行动，换成实体按键（**总高仍 38**：主面 35 + 底座 3，
                      // 88 的宽度与 12 的圆角不动）。
                      child: SizedBox(
                        width: 88,
                        child: PetSolidActionFace(
                          faceKey: const ValueKey(
                            'devices-message-cloud-activate',
                          ),
                          height: 38,
                          depth: 3,
                          radius: 12,
                          child: Text(
                            messages.activateNowLabel,
                            textScaler: deviceTextScaler,
                            style: const TextStyle(
                              color: PetFlatButtons.primaryInk,
                              fontSize: PetTextSize.caption,
                              height: PetTextHeight.body,
                              fontWeight: PetTextWeight.heavy,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            const Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0x7A000000),
                  shape: BoxShape.circle,
                  border: Border.fromBorderSide(
                    BorderSide(color: Color(0x8CFFFFFF)),
                  ),
                ),
                child: SizedBox.square(
                  dimension: 56,
                  child: ComicIcon(
                    LucideIcons.lock,
                    color: PetColors.onCoral,
                    size: 24,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 摄像机动态详情的云存储营销卡片：未开通时提示完整视频需开通云存储。
class DeviceMessageCloudUpsell extends ConsumerWidget {
  const DeviceMessageCloudUpsell({super.key, required this.onActivate});

  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    return Container(
      key: const ValueKey('devices-message-cloud-upsell'),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F6F8),
        border: Border.all(color: const Color(0xFFF2DCD0)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const ComicIcon(LucideIcons.lock, color: Color(0xFF1978E4), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              messages.cloudStorageNeededHint,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF374151),
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 8),
          DevicePrototypePillButton(
            key: const ValueKey('devices-message-cloud-upsell-activate'),
            label: messages.subscribeNowLabel,
            selected: true,
            onTap: onActivate,
          ),
        ],
      ),
    );
  }
}

/// 云存储开通后的状态行，保持动态详情底部区域不因开通而消失。
class DeviceMessageCloudActiveNote extends ConsumerWidget {
  const DeviceMessageCloudActiveNote({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      key: const ValueKey('devices-message-cloud-active'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F6F8),
        border: Border.all(color: const Color(0xFFF2DCD0)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const ComicIcon(
            LucideIcons.circleCheck,
            color: Color(0xFF1978E4),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              ref.watch(deviceMessagesProvider).cloudStorageActiveHint,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF374151),
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeviceVideoControlPainter extends CustomPainter {
  const _DeviceVideoControlPainter(this.playing);

  final bool playing;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = size.width * 0.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (playing) {
      paint.style = PaintingStyle.stroke;
      canvas.drawLine(
        Offset(size.width * 0.33, size.height * 0.25),
        Offset(size.width * 0.33, size.height * 0.75),
        paint,
      );
      canvas.drawLine(
        Offset(size.width * 0.67, size.height * 0.25),
        Offset(size.width * 0.67, size.height * 0.75),
        paint,
      );
      return;
    }
    paint.style = PaintingStyle.fill;
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.38, size.height * 0.25)
        ..lineTo(size.width * 0.78, size.height * 0.5)
        ..lineTo(size.width * 0.38, size.height * 0.75)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _DeviceVideoControlPainter oldDelegate) =>
      oldDelegate.playing != playing;
}

class _MessageCloudUploadPainter extends CustomPainter {
  const _MessageCloudUploadPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.083
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final cloud = Path()
      ..moveTo(size.width * 0.29, size.height * 0.75)
      ..lineTo(size.width * 0.71, size.height * 0.75)
      ..cubicTo(
        size.width * 0.95,
        size.height * 0.75,
        size.width * 0.95,
        size.height * 0.45,
        size.width * 0.74,
        size.height * 0.41,
      )
      ..cubicTo(
        size.width * 0.65,
        size.height * 0.12,
        size.width * 0.25,
        size.height * 0.11,
        size.width * 0.17,
        size.height * 0.43,
      )
      ..cubicTo(
        -size.width * 0.02,
        size.height * 0.52,
        size.width * 0.07,
        size.height * 0.75,
        size.width * 0.29,
        size.height * 0.75,
      );
    canvas.drawPath(cloud, paint);
    canvas.drawLine(
      Offset(size.width * 0.5, size.height * 0.45),
      Offset(size.width * 0.5, size.height * 0.68),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.39, size.height * 0.55)
        ..lineTo(size.width * 0.5, size.height * 0.45)
        ..lineTo(size.width * 0.61, size.height * 0.55),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
