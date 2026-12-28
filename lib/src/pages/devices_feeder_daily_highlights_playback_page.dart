// 每日精彩 · 竖屏视频播放页。
//
// 2026-11-16 用户口径（附参考图，逐字）：「摄像头喂食器，点击每日精彩的更多之后，
// 现在进入的页面不对，应该是如图所示的一个直接竖着播放的页面。」——不再跳卡回看
// （日历 / 云回看）页，而是进本页：黑底 / 左上返回 / 视频满宽 / 视频底缘压一层
// 暗色渐变标注「该视频录制时间：y/M/d」。
//
// 2026-11-17 起入口拆成两处：详情页「每日精彩」点卡片、以及「更多」进的视频列表页
// 点某一项（见 `devices_feeder_daily_highlights_list_page.dart`），都从选中那条
// 进本页。
//
// 2026-11-17 用户口径（逐字）：「今日精彩的视频，横向视频的播放的细节在优化一下，
// 进度条等」——摄像头录的是 16:9 横向片段，竖屏页里把播放器收成「画面 + 控制条」
// 一块、在页面内垂直居中：进度条不再单独甩在页面最底部（与画面隔着整屏黑，既够不
// 着、也看不出和画面是同一段视频），而是紧贴画面下缘；当前 / 总时长与进度条同一行，
// 拖动时圆点放大并在上方浮出目标时间气泡；播放 / 暂停、静音、分享收成画面下方的一行
// 控件。播放进度每 250ms 只重建控制条（[ValueNotifier]），画面与翻页容器不随 tick
// 重建，横向视频播放时不会每秒被整页重建 4 次。
//
// 当天的多条精彩视频在同一页里**上下滑动切换**（垂直 `PageView`）：只有当前页建
// 播放控制器，翻走的页面退回云抓图封面，避免同时拉起多路云回看视频。视频渲染与
// 网络视频加载复用 [PetVideoSurface]，不在这里再实现一套解码 / 重试链路。

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:video_player/video_player.dart' show VideoViewType;

import '../app/providers/app_providers.dart';
import '../device/camera_event_models.dart';
import '../device/device_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/back_arrow.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_media_tap_target.dart';
import '../widgets/pet_network_image.dart';
import '../widgets/pet_video_surface.dart';
import 'devices_common.dart';

import '../theme/pet_typography.dart';

/// 「每日精彩」的竖屏播放页：一条视频占一屏，上下滑动看下一条。
final class FeederDailyHighlightsPlaybackPage extends ConsumerStatefulWidget {
  const FeederDailyHighlightsPlaybackPage({
    super.key,
    required this.highlights,
    this.initialIndex = 0,
  });

  /// 当日精彩视频（顺序即「精彩度」排序，与详情页横滑卡片一致）。
  final List<CameraEvent> highlights;

  /// 起播位置：点卡片进来是那张卡的下标，「更多」进来是第一条。
  final int initialIndex;

  @override
  ConsumerState<FeederDailyHighlightsPlaybackPage> createState() =>
      _FeederDailyHighlightsPlaybackPageState();
}

class _FeederDailyHighlightsPlaybackPageState
    extends ConsumerState<FeederDailyHighlightsPlaybackPage> {
  late final PageController _pageController;
  late int _index;

  bool _playing = true;
  bool _soundOn = true;

  /// 当前这条的（播放位置, 总时长）。
  ///
  /// 只喂给画面下方的控制条：`PetVideoSurface` 每 250ms 上报一次进度，若像此前那样
  /// `setState`，整页（含 `PageView`、平台视频视图、录制时间渐变）每秒重建 4 次；
  /// 现在进度 tick 只重建进度条那一小块。
  final ValueNotifier<(Duration, Duration)> _progress =
      ValueNotifier<(Duration, Duration)>((Duration.zero, Duration.zero));

  /// 拖动进度条后交给播放器 seek。
  ///
  /// 用 `ValueNotifier` 而不是普通参数：拖到同一秒时参数相同、`PetVideoSurface` 的
  /// `didUpdateWidget` 不会触发，而用户期待「拖回去也要跳」。
  final ValueNotifier<Duration?> _seekTarget = ValueNotifier<Duration?>(null);

  /// 加载失败后点「重试」：换 key 让 [PetVideoSurface] 重新建控制器。
  int _reloadToken = 0;

  DeviceMessageCatalog get _messages => ref.read(deviceMessagesProvider);

  @override
  void initState() {
    super.initState();
    final last = widget.highlights.length - 1;
    final requested = widget.initialIndex;
    _index = last < 0
        ? 0
        : (requested < 0 ? 0 : (requested > last ? last : requested));
    _pageController = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _progress.dispose();
    _seekTarget.dispose();
    super.dispose();
  }

  void _onPageChanged(int index) {
    if (index == _index) return;
    setState(() {
      _index = index;
      // 新的一条视频从头自动播放；进度条 / 总时长跟着换到这条。
      _playing = true;
      _progress.value = (Duration.zero, Duration.zero);
      _seekTarget.value = null;
      _reloadToken++;
    });
  }

  void _togglePlaying() {
    final next = !_playing;
    final (position, duration) = _progress.value;
    // 播完后再点播放：先回到片头，否则播放器停在末尾不会重新出画。
    final restart = next && duration > Duration.zero && position >= duration;
    if (restart) {
      _progress.value = (Duration.zero, duration);
      _seekTarget.value = Duration.zero;
    }
    setState(() => _playing = next);
  }

  void _toggleSound() {
    setState(() => _soundOn = !_soundOn);
  }

  void _toggleShare() {
    showFurballToast(
      context,
      message: _messages.dailyHighlightsShareHint,
      variant: FurballToastVariant.normal,
    );
  }

  void _retry() {
    setState(() {
      _reloadToken++;
      _playing = true;
      _progress.value = (Duration.zero, Duration.zero);
      _seekTarget.value = null;
    });
  }

  /// 播放进度回写。[index] 是上报这条视频在列表里的下标：翻页后旧播放器可能还会
  /// 补报最后一帧，只认当前页，避免新一条的进度条被上一段的位置顶一下。
  void _onProgress(int index, Duration position, Duration duration) {
    if (!mounted || index != _index) return;
    final (lastPosition, lastDuration) = _progress.value;
    // 值没变就不通知：播放器初始化 / seek 都会立刻重报一次，避免无意义重建。
    if (lastPosition == position && lastDuration == duration) return;
    _progress.value = (position, duration);
  }

  void _seek(double fraction) {
    final (_, duration) = _progress.value;
    if (duration <= Duration.zero) return;
    final target = Duration(
      milliseconds: (duration.inMilliseconds * fraction).round(),
    );
    // 先乐观回写一次：松手瞬间进度条不会先弹回旧位置、再等播放器上报才跳到目标点。
    _progress.value = (target, duration);
    _seekTarget.value = target;
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    final highlights = widget.highlights;
    // 整页黑底：系统状态栏 / 导航栏图标切浅色，否则深色图标压在黑背景上看不见
    // （参考图里也是白图标）。
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.black,
        systemNavigationBarIconBrightness: Brightness.light,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        key: const ValueKey('feeder-highlights-playback-page'),
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              _buildTopBar(messages),
              Expanded(
                child: highlights.isEmpty
                    ? _buildEmpty(messages)
                    : PageView.builder(
                        key: const ValueKey('feeder-highlights-playback-pager'),
                        controller: _pageController,
                        scrollDirection: Axis.vertical,
                        itemCount: highlights.length,
                        onPageChanged: _onPageChanged,
                        itemBuilder: (context, index) =>
                            _buildHighlightPage(messages, index),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 顶部：返回 + 右侧序号（只有多条视频时才出现）。
  Widget _buildTopBar(DeviceMessageCatalog messages) {
    final total = widget.highlights.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        PetSpacing.s1,
        PetSpacing.s1,
        PetSpacing.s4,
        0,
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: messages.messageDetailBackSemantics,
            child: GestureDetector(
              key: const ValueKey('feeder-highlights-playback-back'),
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).maybePop(),
              child: const SizedBox.square(
                dimension: 44,
                child: BackArrowIcon(),
              ),
            ),
          ),
          const Spacer(),
          if (total > 1)
            Semantics(
              label: messages.dailyHighlightsPositionSemantics(
                _index + 1,
                total,
              ),
              child: Text(
                messages.dailyHighlightsPositionLabel(_index + 1, total),
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: Color(0xB3FFFFFF),
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.medium,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 一条视频一屏：16:9 画面 + 画面正下方的播放控制条，整块在页面内垂直居中。
  ///
  /// 摄像头录的是横向片段，满宽 16:9 就是它不变形时能占到的最大画面；页面其余部分
  /// 留黑，控制条紧贴画面下缘，视觉上是一台播放器而不是「上面一张图、下面一条线」。
  Widget _buildHighlightPage(DeviceMessageCatalog messages, int index) {
    final event = widget.highlights[index];
    final active = index == _index;
    final recordedAt = event.startUtc.toLocal();
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // `Flexible` 让画面在「矮屏 / 平板」这类高度不够的页里按高度收窄（16:9 不变形），
        // 不会和控制条一起顶出页面。
        Flexible(
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (active)
                  Semantics(
                    button: true,
                    label: _playing
                        ? messages.cloudPauseSemantics
                        : messages.cloudPlaySemantics,
                    child: GestureDetector(
                      key: const ValueKey('feeder-highlights-playback-stage'),
                      behavior: HitTestBehavior.opaque,
                      onTap: _togglePlaying,
                      child: PetVideoSurface(
                        key: ValueKey(
                          'feeder-highlights-playback-video-$index-$_reloadToken',
                        ),
                        url: event.videoUrl.trim(),
                        playing: _playing,
                        soundOn: _soundOn,
                        viewType: VideoViewType.textureView,
                        onProgress: (position, duration) =>
                            _onProgress(index, position, duration),
                        onCompleted: () {
                          if (!mounted || index != _index) return;
                          setState(() => _playing = false);
                        },
                        seekTarget: _seekTarget,
                        fallback: _buildLoadFailed(messages, event),
                      ),
                    ),
                  )
                else
                  _buildCover(event),
                // 底缘压暗一层，保证「录制时间」在亮画面上也读得清；渐变高度跟着
                // 一行字幕 + 内边距走，大字号的机型不会把字幕顶出渐变之外。
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(
                        PetSpacing.s4,
                        PetSpacing.s6,
                        PetSpacing.s4,
                        PetSpacing.s2,
                      ),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0, 1],
                          colors: [
                            Color(0x00000000),
                            PetColors.mediaCaptionScrim,
                          ],
                        ),
                      ),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          messages.dailyHighlightsPlaybackRecordedAt(
                            recordedAt,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: PetColors.onCoral,
                            fontSize: PetTextSize.caption,
                            height: PetTextHeight.title,
                            fontWeight: PetTextWeight.medium,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // 暂停时画面中央的播放角标。时长要等播放器初始化后才有值，所以再听
                // 一次 `_progress`：暂停着等加载完成时，角标不会因为本页没重建而缺席。
                if (active && !_playing)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ValueListenableBuilder<(Duration, Duration)>(
                        valueListenable: _progress,
                        builder: (context, value, _) {
                          if (value.$2 <= Duration.zero) {
                            return const SizedBox.shrink();
                          }
                          return Center(
                            child: Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: PetColors.mediaPlayBadgeScrim,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0x8CFFFFFF),
                                ),
                              ),
                              child: const Icon(
                                LucideIcons.play,
                                size: 32,
                                color: PetColors.onCoral,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: PetSpacing.s3),
        // 非当前页也保留控制条的位置（只做淡出），翻页落定时控制条不会把画面顶得
        // 上下跳一下；`IgnorePointer` 挡住非当前页的误触。
        IgnorePointer(
          ignoring: !active,
          child: ExcludeSemantics(
            excluding: !active,
            child: AnimatedOpacity(
              opacity: active ? 1 : 0,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 160),
              child: _HighlightPlaybackControls(
                progress: _progress,
                playing: _playing,
                soundOn: _soundOn,
                messages: messages,
                onSeek: _seek,
                onTogglePlay: _togglePlaying,
                onToggleSound: _toggleSound,
                onShare: _toggleShare,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 非当前页的静态封面：滑动过程中先出云抓图，落定后再换播放器。
  Widget _buildCover(CameraEvent event) {
    final imageUrl = event.imageUrl.trim();
    if (imageUrl.isEmpty) return const ColoredBox(color: Colors.black);
    return PetNetworkImage(
      url: imageUrl,
      decodeWidth: 1080,
      fallback: const ColoredBox(color: Colors.black),
    );
  }

  /// 视频加载失败：封面 + 「视频加载失败 / 点击重试」。
  Widget _buildLoadFailed(DeviceMessageCatalog messages, CameraEvent event) {
    final imageUrl = event.imageUrl.trim();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _retry,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (imageUrl.isNotEmpty)
            PetNetworkImage(
              url: imageUrl,
              decodeWidth: 1080,
              fallback: const ColoredBox(color: Colors.black),
            ),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: PetSpacing.s3,
                vertical: PetSpacing.s2,
              ),
              decoration: BoxDecoration(
                color: PetColors.mediaPlayBadgeScrim,
                borderRadius: BorderRadius.circular(PetRadius.sm),
                border: Border.all(color: const Color(0x8CFFFFFF)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    messages.messageVideoLoadFailed,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.onCoral,
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                  const SizedBox(height: PetSpacing.s1),
                  Text(
                    messages.tapToRetryLabel,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: Color(0xE6FFFFFF),
                      fontSize: PetTextSize.micro,
                      height: PetTextHeight.title,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 没有可播视频时的兜底（正常入口在详情页就拦住了，不会进到这一屏）。
  Widget _buildEmpty(DeviceMessageCatalog messages) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s6),
        child: Text(
          messages.dailyHighlightsEmptyTitle,
          textAlign: TextAlign.center,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: Color(0xB3FFFFFF),
            fontSize: PetTextSize.label,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.bold,
          ),
        ),
      ),
    );
  }
}

/// 画面正下方的播放控制条。
///
/// 第一行：当前时间 + 可拖动进度条 + 总时长（同一行，读数与轨道同高，拖动时左端
/// 实时跟着目标时间走）；第二行：播放 / 暂停、静音、分享。
///
/// 只有这一块订阅 [progress]（250ms 一次），画面 / 翻页容器不随播放进度重建。
class _HighlightPlaybackControls extends StatefulWidget {
  const _HighlightPlaybackControls({
    required this.progress,
    required this.playing,
    required this.soundOn,
    required this.messages,
    required this.onSeek,
    required this.onTogglePlay,
    required this.onToggleSound,
    required this.onShare,
  });

  final ValueListenable<(Duration, Duration)> progress;
  final bool playing;
  final bool soundOn;
  final DeviceMessageCatalog messages;
  final ValueChanged<double> onSeek;
  final VoidCallback onTogglePlay;
  final VoidCallback onToggleSound;
  final VoidCallback onShare;

  @override
  State<_HighlightPlaybackControls> createState() =>
      _HighlightPlaybackControlsState();
}

class _HighlightPlaybackControlsState
    extends State<_HighlightPlaybackControls> {
  /// 拖动期间按手指位置显示、松手才真正 seek；null＝没在拖。
  double? _dragFraction;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<(Duration, Duration)>(
      valueListenable: widget.progress,
      builder: (context, value, _) {
        final (position, duration) = value;
        final durationMs = duration.inMilliseconds;
        final drag = _dragFraction;
        final fraction =
            drag ??
            (durationMs <= 0
                ? 0.0
                : (position.inMilliseconds / durationMs).clamp(0.0, 1.0));
        final displayPosition = drag == null
            ? position
            : Duration(milliseconds: (durationMs * drag).round());
        final ended = duration > Duration.zero && position >= duration;
        final paused = !widget.playing;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  _PlaybackTimeLabel(position: displayPosition),
                  const SizedBox(width: PetSpacing.s2),
                  Expanded(
                    child: _HighlightProgressBar(
                      fraction: fraction,
                      dragTime: displayPosition,
                      dragging: drag != null,
                      label: widget.messages.cloudPlaybackProgressSemantics,
                      onTapFraction: (value) {
                        setState(() => _dragFraction = null);
                        widget.onSeek(value);
                      },
                      onDragFraction: (value) =>
                          setState(() => _dragFraction = value),
                      onDragEnd: () {
                        final target = _dragFraction;
                        setState(() => _dragFraction = null);
                        if (target != null) widget.onSeek(target);
                      },
                      onDragCancel: () => setState(() => _dragFraction = null),
                    ),
                  ),
                  const SizedBox(width: PetSpacing.s2),
                  _PlaybackTimeLabel(position: duration, dim: true),
                ],
              ),
              const SizedBox(height: PetSpacing.s1),
              Row(
                children: [
                  PetMediaTapTarget(
                    semanticsLabel: paused
                        ? widget.messages.cloudPlaySemantics
                        : widget.messages.cloudPauseSemantics,
                    onTap: widget.onTogglePlay,
                    child: Icon(
                      ended
                          ? LucideIcons.rotateCcw
                          : paused
                          ? LucideIcons.play
                          : LucideIcons.pause,
                      size: 24,
                      color: PetColors.onCoral,
                    ),
                  ),
                  PetMediaTapTarget(
                    semanticsLabel: widget.soundOn
                        ? widget.messages.cloudMuteSemantics
                        : widget.messages.cloudUnmuteSemantics,
                    onTap: widget.onToggleSound,
                    child: Icon(
                      widget.soundOn
                          ? LucideIcons.volume2
                          : LucideIcons.volumeX,
                      size: PetIconSize.small,
                      color: PetColors.onCoral,
                    ),
                  ),
                  const Spacer(),
                  _ShareAction(
                    label: widget.messages.shareLabel,
                    onTap: widget.onShare,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 进度条两端的时间读数：`tabularFigures` 让数字逐秒推进时不左右跳宽。
class _PlaybackTimeLabel extends StatelessWidget {
  const _PlaybackTimeLabel({required this.position, this.dim = false});

  final Duration position;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    return Text(
      _formatDuration(position),
      textScaler: deviceTextScaler,
      style: TextStyle(
        color: dim ? const Color(0xB3FFFFFF) : Colors.white,
        fontSize: PetTextSize.micro,
        height: PetTextHeight.body,
        fontWeight: dim ? PetTextWeight.medium : PetTextWeight.bold,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// 可拖动进度条。
///
/// * 轨道 4dp（拖动时 6dp）、圆点 12dp（拖动时 18dp）；
/// * 点击轨道按比例 seek；拖动只改本组件的显示，松手才交给播放器；
/// * 拖动时圆点上方浮出目标时间气泡，手指遮住圆点时也能看清要跳到哪一秒。
class _HighlightProgressBar extends StatelessWidget {
  const _HighlightProgressBar({
    required this.fraction,
    required this.dragTime,
    required this.dragging,
    required this.label,
    required this.onTapFraction,
    required this.onDragFraction,
    required this.onDragEnd,
    required this.onDragCancel,
  });

  final double fraction;
  final Duration dragTime;
  final bool dragging;
  final String label;
  final ValueChanged<double> onTapFraction;
  final ValueChanged<double> onDragFraction;
  final VoidCallback onDragEnd;
  final VoidCallback onDragCancel;

  /// 进度条整块（含 44dp 的横向手势热区）的高度。
  static const double _height = 34;

  static const double _trackHeight = 4;
  static const double _trackHeightActive = 6;
  static const double _thumbSize = 12;
  static const double _thumbSizeActive = 18;
  static const double _bubbleWidth = 46;
  static const double _bubbleHeight = 20;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('feeder-highlights-playback-progress'),
      height: _height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          if (width <= 0) return const SizedBox.shrink();
          final trackHeight = dragging ? _trackHeightActive : _trackHeight;
          final thumbSize = dragging ? _thumbSizeActive : _thumbSize;
          final playedWidth = width * fraction;
          final trackTop = (_height - trackHeight) / 2;
          final thumbLeft = (playedWidth - thumbSize / 2)
              .clamp(0.0, math.max(0.0, width - thumbSize))
              .toDouble();
          final bubbleLeft = (playedWidth - _bubbleWidth / 2)
              .clamp(0.0, math.max(0.0, width - _bubbleWidth))
              .toDouble();
          return Semantics(
            slider: true,
            label: label,
            value: '${(fraction * 100).round()}%',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) => onTapFraction(
                (details.localPosition.dx / width).clamp(0.0, 1.0),
              ),
              onHorizontalDragStart: (details) => onDragFraction(
                (details.localPosition.dx / width).clamp(0.0, 1.0),
              ),
              onHorizontalDragUpdate: (details) => onDragFraction(
                (details.localPosition.dx / width).clamp(0.0, 1.0),
              ),
              onHorizontalDragEnd: (_) => onDragEnd(),
              onHorizontalDragCancel: onDragCancel,
              child: Stack(
                // 拖动气泡画在轨道上方（在 12dp 的画面—控制条间距里），不能裁。
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: trackTop,
                    height: trackHeight,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0x5CFFFFFF),
                        borderRadius: BorderRadius.circular(PetRadius.round),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: trackTop,
                    width: playedWidth,
                    height: trackHeight,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: PetColors.surface,
                        borderRadius: BorderRadius.circular(PetRadius.round),
                      ),
                    ),
                  ),
                  Positioned(
                    left: thumbLeft,
                    top: (_height - thumbSize) / 2,
                    width: thumbSize,
                    height: thumbSize,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: PetColors.surface,
                        shape: BoxShape.circle,
                        boxShadow: [
                          const BoxShadow(
                            color: Color(0x66000000),
                            blurRadius: 6,
                            offset: Offset(0, 1),
                          ),
                          if (dragging)
                            const BoxShadow(
                              color: Color(0x40FFFFFF),
                              blurRadius: 8,
                              spreadRadius: 2,
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (dragging)
                    Positioned(
                      left: bubbleLeft,
                      top: 2 - _bubbleHeight,
                      width: _bubbleWidth,
                      height: _bubbleHeight,
                      // 气泡只是拖动中的视觉读数，读屏仍由外层 slider 的 value 播报。
                      child: ExcludeSemantics(
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xE6000000),
                            borderRadius: BorderRadius.circular(PetRadius.xs),
                            border: Border.all(color: const Color(0x3DFFFFFF)),
                          ),
                          child: Text(
                            _formatDuration(dragTime),
                            textScaler: deviceTextScaler,
                            style: const TextStyle(
                              color: PetColors.onCoral,
                              fontSize: PetTextSize.micro,
                              height: PetTextHeight.single,
                              fontWeight: PetTextWeight.bold,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 分享入口：图标 + 文案横排（分享能力未开放，点按只给提示）。
class _ShareAction extends StatelessWidget {
  const _ShareAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        key: const ValueKey('feeder-highlights-playback-share'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s1),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  LucideIcons.share,
                  size: PetIconSize.small,
                  color: PetColors.onCoral,
                ),
                const SizedBox(width: PetSpacing.s1),
                Text(
                  label,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.onCoral,
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// mm:ss（两位分钟/秒），与云回看播放器同一口径。
String _formatDuration(Duration value) {
  final minutes = value.inMinutes.clamp(0, 99).toString().padLeft(2, '0');
  final seconds = (value.inSeconds % 60)
      .clamp(0, 59)
      .toString()
      .padLeft(2, '0');
  return '$minutes:$seconds';
}
