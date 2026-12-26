import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'common_messages.dart';
import 'dart:async';

import '../theme/pet_typography.dart';

const _routeControlSheetBg = Color(0xF7FFFCF9);
const _routeControlSheetBorder = Color(0xE6FFFFFF);
const _routeControlSheetShadow = Color(0x1F0F172A);
const _routeTimelineTrackColor = Color(0xFFD8CCC5);
const _routeTimelineMajorTickColor = Color(0xFFAD9B92);
const _routeTimelineLabelColor = Color(0xFF4B5563);
const _routeTimelineActivityColor = Color(0xFF4397F7);
const _routeTimelinePlayheadColor = Color(0xFF4397F7);
const _routeTimeLabelColor = Color(0xFF6B7280);
const _routeTimeValueColor = Color(0xFF514640);
const _routePlayButtonColor = Color(0xFF4397F7);
const _routePlayButtonDisabledColor = Color(0xFFD9D2CE);
const _routeSpeedMenuSelectedBg = Color(0xFFFFF0EB);
const _routeSpeedMenuSelectedText = Color(0xFFD45C41);
const _routePlaybackSpeeds = <double>[1, 2, 4, 8, 16];

/// 运动轨迹底部「时间轴 + 播放」卡片：
/// 米白大圆角容器，顶部紧凑折叠手柄（居中箭头 + 隐藏/展开文字，
/// 点击/上下拖动收起展开）、左侧当前时间（时:分:秒）、中部 CustomPainter
/// 刻度时间轴、底部重播（左）/播放（中）/倍速（右）控制行。
class RouteTimelinePlaybackCard extends StatefulWidget {
  const RouteTimelinePlaybackCard({
    required this.currentMinute,
    required this.activityRanges,
    required this.playing,
    required this.speed,
    required this.playEnabled,
    required this.onPlayToggle,
    required this.onSeekStart,
    required this.onTimeChanged,
    required this.onSpeedChanged,
    required this.onReplay,
    this.messages = const CommonMessageCatalog.chinese(),
    super.key,
  });

  final double? currentMinute;
  final List<({double start, double end})> activityRanges;
  final bool playing;
  final double speed;
  final bool playEnabled;
  final VoidCallback onPlayToggle;
  final VoidCallback onSeekStart;
  final ValueChanged<double> onTimeChanged;
  final ValueChanged<double> onSpeedChanged;
  final VoidCallback onReplay;

  /// 卡片文案来源；默认中文（既有调用方输出逐字不变）。
  final CommonMessageCatalog messages;

  @override
  State<RouteTimelinePlaybackCard> createState() =>
      _RouteTimelinePlaybackCardState();
}

class _RouteTimelinePlaybackCardState extends State<RouteTimelinePlaybackCard> {
  bool _collapsed = false;

  /// 系统当前时间（当天 00:00 起算的分钟数，含秒的小数部分）。
  ///
  /// 没有轨迹数据时页面拿不到播放进度（`currentMinute` 为 null），此时「当前
  /// 时间」一栏改为展示系统时间，而不是 `--:--`（用户口径 2026-11-19）。
  /// 每秒对齐刷新一次，保证带秒的读数跟着秒走。
  double _nowMinute = 0;
  Timer? _clockTimer;

  /// 卡片实际展示的分钟数：有轨迹用播放进度，没有轨迹用系统当前时间。
  double get _displayMinute => widget.currentMinute ?? _nowMinute;

  /// 「当前时间」读数：`HH:mm:ss`。
  ///
  /// 播放推进时 `currentMinute` 是带秒小数的分钟数（见各轨迹状态里的
  /// `currentPlaybackMinute`）。只显示到分钟的话，1× 真实时间播放时读数
  /// 一分钟才跳一次，看起来像没在动，所以补上秒（用户口径 2026-12-02）。
  String get _currentTimeLabel {
    final totalSeconds = (_displayMinute.clamp(0.0, 1440.0) * 60).round();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(totalSeconds ~/ 3600)}:'
        '${two(totalSeconds % 3600 ~/ 60)}:'
        '${two(totalSeconds % 60)}';
  }

  static double _clockMinuteOfDay() {
    final now = DateTime.now();
    return now.hour * 60 + now.minute + now.second / 60;
  }

  @override
  void initState() {
    super.initState();
    _nowMinute = _clockMinuteOfDay();
    _syncClockTimer();
  }

  @override
  void didUpdateWidget(covariant RouteTimelinePlaybackCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncClockTimer();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  /// 只有「没有播放进度」时才需要挂系统时钟，有轨迹时立刻停掉定时器。
  void _syncClockTimer() {
    if (widget.currentMinute != null) {
      _clockTimer?.cancel();
      _clockTimer = null;
      return;
    }
    if (_clockTimer?.isActive ?? false) return;
    // 从「有轨迹」切回「没有轨迹」（如切换日期）时，先对齐到此刻再挂表。
    _nowMinute = _clockMinuteOfDay();
    _scheduleClockTick();
  }

  /// 对齐到下一个整秒再刷新，避免秒数滞后。
  void _scheduleClockTick() {
    _clockTimer?.cancel();
    final now = DateTime.now();
    _clockTimer = Timer(Duration(milliseconds: 1000 - now.millisecond), () {
      if (!mounted) return;
      setState(() => _nowMinute = _clockMinuteOfDay());
      _scheduleClockTick();
    });
  }

  void _toggleCollapsed() {
    setState(() => _collapsed = !_collapsed);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('collar-movement-route-timeline-card'),
      padding: EdgeInsets.fromLTRB(16, 6, 16, _collapsed ? 8 : 16),
      decoration: BoxDecoration(
        color: _routeControlSheetBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _routeControlSheetBorder, width: 1),
        boxShadow: const [
          BoxShadow(
            color: _routeControlSheetShadow,
            blurRadius: 34,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _RouteCollapseHandle(
            expanded: !_collapsed,
            onToggle: _toggleCollapsed,
            messages: widget.messages,
          ),
          if (!_collapsed) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  widget.messages.playbackCurrentTimeLabel,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: _routeTimeLabelColor,
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  _currentTimeLabel,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: _routeTimeValueColor,
                    fontSize: PetTextSize.body,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.medium,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _RouteTimelineTrack(
              // 与「当前时间」一栏同一口径：没有轨迹时指到系统当前时间，
              // 让正中那条红线指着的时刻和文字对得上。
              currentMinute: _displayMinute,
              activityRanges: widget.activityRanges,
              onSeekStart: widget.playEnabled ? widget.onSeekStart : null,
              onTimeChanged: widget.playEnabled ? widget.onTimeChanged : null,
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 44,
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _ReplayButton(
                        enabled: widget.playEnabled,
                        onPressed: widget.onReplay,
                        messages: widget.messages,
                      ),
                    ),
                  ),
                  _PlayPauseButton(
                    playing: widget.playing,
                    enabled: widget.playEnabled,
                    onPressed: widget.onPlayToggle,
                    messages: widget.messages,
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _RouteSpeedSelector(
                        speed: widget.speed,
                        onChanged: widget.onSpeedChanged,
                        messages: widget.messages,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 卡片顶部折叠手柄：箭头 + 隐藏/展开文字整体居中，点击或上下拖动在
/// 「完整播放器」与「仅手柄条」之间切换。
class _RouteCollapseHandle extends StatelessWidget {
  const _RouteCollapseHandle({
    required this.expanded,
    required this.onToggle,
    required this.messages,
  });

  final bool expanded;
  final VoidCallback onToggle;
  final CommonMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: expanded
          ? messages.playbackCollapseSemantic
          : messages.playbackExpandSemantic,
      child: GestureDetector(
        key: const ValueKey('collar-movement-route-collapse'),
        behavior: HitTestBehavior.opaque,
        onTap: onToggle,
        onVerticalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity.abs() < 300) return;
          final wantCollapsed = velocity > 0;
          if (wantCollapsed == expanded) onToggle();
        },
        child: SizedBox(
          height: 30,
          width: double.infinity,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ComicIcon(
                  expanded ? LucideIcons.chevronDown : LucideIcons.chevronUp,
                  size: 18,
                  color: _routeTimeLabelColor,
                ),
                const SizedBox(width: 3),
                Text(
                  expanded
                      ? messages.playbackHideLabel
                      : messages.playbackExpandLabel,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: _routeTimeLabelColor,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.single,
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

/// 重播按钮：白色圆角描边，回到轨迹起点并从头播放。
class _ReplayButton extends StatelessWidget {
  const _ReplayButton({
    required this.enabled,
    required this.onPressed,
    required this.messages,
  });

  final bool enabled;
  final CommonMessageCatalog messages;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: messages.playbackReplaySemantic,
      child: GestureDetector(
        key: const ValueKey('collar-movement-route-replay'),
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onPressed : null,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                // 扁平口径（用户 2026-12）：白底 + 一条发丝暖描边（次行动档），
                // 不落影；44dp 触控区、36dp 可见方块与 12dp 圆角一行未动。
                color: PetFlatButtons.secondaryFace,
                border: Border.all(
                  color: enabled
                      ? PetFlatButtons.secondaryBorder
                      : _routePlayButtonDisabledColor,
                  width: PetFlatButtons.borderWidth,
                ),
                borderRadius: BorderRadius.circular(PetRadius.sm),
              ),
              child: ComicIcon(
                LucideIcons.rotateCcw,
                size: 18,
                color: enabled
                    ? PetFlatButtons.secondaryInk
                    : _routePlayButtonDisabledColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 中间播放/暂停按钮：播放中显示暂停图标，暂停/结束后显示播放图标。
class _PlayPauseButton extends StatelessWidget {
  const _PlayPauseButton({
    required this.playing,
    required this.enabled,
    required this.onPressed,
    required this.messages,
  });

  final bool playing;
  final bool enabled;
  final VoidCallback onPressed;
  final CommonMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: playing
          ? messages.playbackPauseSemantic
          : messages.playbackPlaySemantic,
      child: GestureDetector(
        key: const ValueKey('collar-movement-route-play'),
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onPressed : null,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Container(
              width: 40,
              height: 36,
              decoration: BoxDecoration(
                color: enabled
                    ? _routePlayButtonColor
                    : _routePlayButtonDisabledColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: ComicIcon(
                playing ? LucideIcons.pause : LucideIcons.play,
                color: PetColors.onCoral,
                size: 18,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 可横向滑动的时间轴：一屏（视口宽度）最多展示 1 小时数据，全天
/// 00:00-24:00 共 24 屏宽，每 10 分钟一个刻度与时间文字（00:00、00:10、
/// 00:20…）。播放指示线随当前时间在内容中移动，数据加载、日期切换、播放
/// 推进与点按跳转时自动滚动让播放线保持在视野内；进入页面默认定位到当天
/// 最早有 GPS 数据的开始时间，无数据时定位到当前时间（系统时间，无轨迹时
/// 由卡片按此刻兜底）。左右滑动仅浏览时间轴（拖动开始沿用原语义暂停自动
/// 播放），点按直接跳转到手指位置对应的时间。
class _RouteTimelineTrack extends StatefulWidget {
  const _RouteTimelineTrack({
    required this.currentMinute,
    required this.activityRanges,
    required this.onSeekStart,
    required this.onTimeChanged,
  });

  final double currentMinute;
  final List<({double start, double end})> activityRanges;
  final VoidCallback? onSeekStart;
  final ValueChanged<double>? onTimeChanged;

  static const _totalMinutes = 1440.0;
  static const _minutesPerViewport = 60.0;

  @override
  State<_RouteTimelineTrack> createState() => _RouteTimelineTrackState();
}

class _RouteTimelineTrackState extends State<_RouteTimelineTrack> {
  /// 播放推进时时间轴的滑动时长。
  ///
  /// 播放线固定在视口正中，前进的是它下面的时间轴；每拍硬跳会一卡一卡，
  /// 240ms 的补间让「时间轴从播放线下滑过去」是连续的（真实轨迹页每 50ms
  /// 推进一拍、演示页 450ms 一拍，都在这个时长的一拍之内）。
  static const _glideDuration = Duration(milliseconds: 240);

  final ScrollController _controller = ScrollController();
  bool _userScrolling = false;
  double _viewportWidth = 0;
  double _pixelsPerMinute = 0;

  /// 当天最早有 GPS 数据的开始时间（分钟）；无数据时用当前时间，让红线
  /// 指着的时刻就是「现在」。
  double get _anchorMinute {
    final ranges = widget.activityRanges;
    return ranges.isEmpty ? widget.currentMinute : ranges.first.start;
  }

  /// 视口正中（播放线所在处）对应的时刻。
  ///
  /// 时间轴两侧各垫了半个视口的留白（见 [build]），所以「偏移 0」时 00:00 正好
  /// 停在正中，正中对应的就是 `offset / pixelsPerMinute`。
  double get _centerMinute =>
      (_controller.hasClients ? _controller.offset : 0) / _pixelsPerMinute;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _centerOn(_anchorMinute),
    );
  }

  @override
  void didUpdateWidget(covariant _RouteTimelineTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.activityRanges, widget.activityRanges)) {
      // 轨迹数据（含日期切换）变化：默认定位到最早 GPS 开始时间，
      // 无数据时为 00:00。
      _centerOn(_anchorMinute);
      return;
    }
    if (oldWidget.currentMinute != widget.currentMinute) {
      // 播放推进、点按/滑动跳转：把该时刻滑到播放线下方。
      // 「当前时间」带上秒以后，播放中 `currentMinute` 每 50ms 变一次；时间轴
      // 仍按**整分钟**滑过去（既有观感），否则每拍都会重启一次补间动画。
      if (oldWidget.currentMinute.floor() != widget.currentMinute.floor()) {
        _centerOn(widget.currentMinute, animate: true);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 把 [minute] 滑到视口正中的播放线下方。
  void _centerOn(double minute, {bool animate = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients || _viewportWidth <= 0) return;
      if (_userScrolling) return;
      final contentWidth =
          _viewportWidth *
          (_RouteTimelineTrack._totalMinutes /
              _RouteTimelineTrack._minutesPerViewport);
      // 两侧各垫半个视口，可滚动范围恰好是 [0, contentWidth]：0 与 1440 分钟
      // 也能停在正中，不需要在两端夹取位置。
      final target = (minute * _pixelsPerMinute)
          .clamp(0.0, math.max(0.0, contentWidth))
          .toDouble();
      if (!animate || MediaQuery.disableAnimationsOf(context)) {
        _controller.jumpTo(target);
        return;
      }
      unawaited(
        _controller.animateTo(
          target,
          duration: _glideDuration,
          curve: Curves.easeOutCubic,
        ),
      );
    });
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _userScrolling = true;
      widget.onSeekStart?.call();
    } else if (notification is ScrollUpdateNotification && _userScrolling) {
      // 播放线钉在正中：用户拖时间轴时，正中对着的时刻就是新的当前时间，
      // 否则「红线指着的时刻」与「当前时间」会分叉。
      widget.onTimeChanged?.call(_centerMinute);
    } else if (notification is ScrollEndNotification) {
      final wasUserScrolling = _userScrolling;
      _userScrolling = false;
      if (wasUserScrolling) widget.onTimeChanged?.call(_centerMinute);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportWidth = constraints.maxWidth;
        _viewportWidth = viewportWidth;
        _pixelsPerMinute =
            viewportWidth / _RouteTimelineTrack._minutesPerViewport;
        final contentWidth =
            viewportWidth *
            (_RouteTimelineTrack._totalMinutes /
                _RouteTimelineTrack._minutesPerViewport);
        // 时间轴两侧各垫半个视口，所以「内容坐标 = 偏移 + 视口内位置 - 半个视口」。
        double minuteAt(double dx) =>
            ((dx + _controller.offset - viewportWidth / 2) / _pixelsPerMinute)
                .clamp(0.0, _RouteTimelineTrack._totalMinutes)
                .toDouble();
        return GestureDetector(
          key: const ValueKey('collar-movement-route-timeline-track'),
          behavior: HitTestBehavior.opaque,
          onTapDown: widget.onTimeChanged == null
              ? null
              : (details) =>
                    widget.onTimeChanged!(minuteAt(details.localPosition.dx)),
          child: NotificationListener<ScrollNotification>(
            onNotification: _handleScrollNotification,
            child: SizedBox(
              height: 60,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: SingleChildScrollView(
                      controller: _controller,
                      scrollDirection: Axis.horizontal,
                      physics: const ClampingScrollPhysics(),
                      child: Padding(
                        // 左右各垫半个视口：时间轴两端（00:00 / 24:00）也能停在
                        // 正中的播放线下方，不必在两端夹取位置。
                        padding: EdgeInsets.symmetric(
                          horizontal: viewportWidth / 2,
                        ),
                        child: SizedBox(
                          height: 60,
                          width: contentWidth,
                          child: CustomPaint(
                            painter: _RouteTimelinePainter(
                              activityRanges: widget.activityRanges,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // 播放线**固定在视口正中**：前进的是它下面的时间轴，红线不动。
                  Positioned(
                    top: 5,
                    bottom: 8,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Center(
                        child: SizedBox(
                          width: 2,
                          child: Container(
                            key: const ValueKey(
                              'collar-movement-route-playhead',
                            ),
                            decoration: BoxDecoration(
                              color: _routeTimelinePlayheadColor,
                              borderRadius: BorderRadius.circular(99),
                              boxShadow: const [
                                BoxShadow(
                                  color: PetColors.onCoral,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 倍速选择器：白色触发按钮显示当前倍速，点击后在按钮上方弹出一条
/// 横向速度条（x1/x2/x4/x8/x16）。5 档同屏、一次点到档，不再向下变长。
class _RouteSpeedSelector extends StatefulWidget {
  const _RouteSpeedSelector({
    required this.speed,
    required this.onChanged,
    required this.messages,
  });

  final double speed;
  final ValueChanged<double> onChanged;
  final CommonMessageCatalog messages;

  @override
  State<_RouteSpeedSelector> createState() => _RouteSpeedSelectorState();
}

class _RouteSpeedSelectorState extends State<_RouteSpeedSelector>
    with SingleTickerProviderStateMixin {
  /// 横向条：5 个 44×44 档位 + 4 条 2dp 间距 + 左右各 4dp 内衬 = 236×44。
  static const double _itemWidth = 44;
  static const double _itemGap = 2;
  static const double _stripPadding = 4;
  static const double _stripHeight = 44;
  static const double _gap = 8;

  static double get _stripWidth =>
      _stripPadding * 2 +
      _itemWidth * _routePlaybackSpeeds.length +
      _itemGap * (_routePlaybackSpeeds.length - 1);

  OverlayEntry? _entry;

  /// 收起动画期间保留的浮层：等动画走到 dismissed 再移除。
  OverlayEntry? _closingEntry;

  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      reverseDuration: const Duration(milliseconds: 120),
    );
    final curved = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _fade = curved;
    _scale = Tween<double>(begin: 0.94, end: 1).animate(curved);
    _controller.addStatusListener((status) {
      if (status != AnimationStatus.dismissed) return;
      _closingEntry?.remove();
      _closingEntry = null;
    });
  }

  @override
  void dispose() {
    _entry?.remove();
    _closingEntry?.remove();
    _controller.dispose();
    super.dispose();
  }

  void _toggleMenu() {
    if (_entry != null) {
      _closeMenu();
    } else {
      _openMenu();
    }
  }

  void _openMenu() {
    // 收起动画还没播完就再次打开：先撤掉上一份，避免两份浮层叠在一起。
    _closingEntry?.remove();
    _closingEntry = null;
    if (_entry != null) return;

    final overlay = Overlay.of(context);
    final renderBox = context.findRenderObject()! as RenderBox;
    final buttonRect = renderBox.localToGlobal(Offset.zero) & renderBox.size;
    final stripWidth = _stripWidth;
    final screenSize = MediaQuery.sizeOf(context);
    var left = buttonRect.right - stripWidth;
    left = math.min(
      math.max(8.0, left),
      math.max(8.0, screenSize.width - stripWidth - 8),
    );
    var top = buttonRect.top - _stripHeight - _gap;
    if (top < 0) top = buttonRect.bottom + _gap;
    if (top + _stripHeight > screenSize.height) {
      top = math.max(0.0, screenSize.height - _stripHeight);
    }

    final entry = OverlayEntry(
      builder: (context) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeMenu,
              ),
            ),
            Positioned(
              left: left,
              top: top,
              width: stripWidth,
              height: _stripHeight,
              child: FadeTransition(
                opacity: _fade,
                child: ScaleTransition(
                  scale: _scale,
                  alignment: Alignment.centerRight,
                  child: Material(
                    color: PetColors.onCoral,
                    elevation: 4,
                    shadowColor: const Color(0x1A000000),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(
                        color: PetFlatButtons.secondaryBorder,
                        width: PetFlatButtons.borderWidth,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: _stripPadding,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (
                            var index = 0;
                            index < _routePlaybackSpeeds.length;
                            index++
                          ) ...[
                            if (index > 0) const SizedBox(width: _itemGap),
                            _buildItem(_routePlaybackSpeeds[index]),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    _entry = entry;
    overlay.insert(entry);
    unawaited(_controller.forward(from: 0));
  }

  void _closeMenu() {
    final entry = _entry;
    if (entry == null) return;
    _entry = null;
    _closingEntry = entry;
    unawaited(_controller.reverse());
  }

  void _select(double value) {
    widget.onChanged(value);
    unawaited(HapticFeedback.selectionClick());
    _closeMenu();
  }

  Widget _buildItem(double value) {
    final selected = value == widget.speed;
    return Semantics(
      button: true,
      selected: selected,
      label: 'x${value.toInt()}',
      onTap: () => _select(value),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _select(value),
        child: SizedBox(
          width: _itemWidth,
          height: _stripHeight,
          child: Center(
            child: Container(
              width: _itemWidth - 4,
              height: _stripHeight - 8,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? _routeSpeedMenuSelectedBg
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'x${value.toInt()}',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  color: selected
                      ? _routeSpeedMenuSelectedText
                      : _routeTimeValueColor,
                  fontSize: PetTextSize.label,
                  fontWeight: selected
                      ? PetTextWeight.bold
                      : PetTextWeight.medium,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.messages.playbackSpeedSemantic,
      value: 'x${widget.speed.toInt()}',
      onTap: _toggleMenu,
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('collar-movement-route-speed'),
        behavior: HitTestBehavior.opaque,
        onTap: _toggleMenu,
        child: SizedBox(
          width: 56,
          height: 44,
          child: Center(
            child: Container(
              width: 56,
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                // 扁平口径（用户 2026-12）：白底 + 一条发丝暖描边（次行动档），
                // 不落影；56×36 触发面与 12dp 圆角一行未动。
                color: PetFlatButtons.secondaryFace,
                border: Border.all(
                  color: PetFlatButtons.secondaryBorder,
                  width: PetFlatButtons.borderWidth,
                ),
                borderRadius: BorderRadius.circular(PetRadius.sm),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'x${widget.speed.toInt()}',
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: PetFlatButtons.secondaryInk,
                      fontSize: PetTextSize.caption,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 全天（00:00-24:00）时间轴绘制：4px 轨道 + 珊瑚红活动区间，画布为
/// 24 屏宽（每屏 1 小时）的可滚动内容；每 10 分钟一个刻度并显示时间文字
/// （00:00、00:10、00:20…）。
class _RouteTimelinePainter extends CustomPainter {
  const _RouteTimelinePainter({required this.activityRanges});

  final List<({double start, double end})> activityRanges;

  static const _trackY = 17.0;
  static const _tickHeight = 8.0;
  static const _tickTop = 8.0;
  static const _tickBottom = 22.0;
  static const _labelTop = 31.0;
  static const _labelFontSize = 10.0;
  static const _tickMinutes = 10;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    canvas.drawLine(
      const Offset(0, _trackY),
      Offset(width, _trackY),
      Paint()
        ..color = _routeTimelineTrackColor
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );

    final activityPaint = Paint()
      ..color = _routeTimelineActivityColor
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final range in activityRanges) {
      final startX = width * range.start / 1440;
      final endX = width * range.end / 1440;
      if (endX <= startX) continue;
      canvas.drawLine(
        Offset(startX, _trackY),
        Offset(endX, _trackY),
        activityPaint,
      );
    }

    final tickPaint = Paint()..strokeCap = StrokeCap.round;
    for (var minute = 0; minute <= 1440; minute += _tickMinutes) {
      final x = width * minute / 1440;
      tickPaint
        ..color = _routeTimelineMajorTickColor
        ..strokeWidth = 2;
      canvas.drawLine(
        Offset(x, _tickTop),
        Offset(x, _tickTop + _tickHeight),
        tickPaint,
      );
      canvas.drawLine(
        Offset(x, _tickBottom),
        Offset(x, _tickBottom + _tickHeight),
        tickPaint,
      );
      final label = _formatMinute(minute);
      final textPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            fontSize: _labelFontSize,
            color: _routeTimelineLabelColor,
            fontWeight: PetTextWeight.medium,
            fontFamily: PetFonts.sans,
          ),
        ),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
      )..layout();
      final labelLeft = minute <= 0
          ? 0.0
          : minute >= 1440
          ? width - textPainter.width
          : x - textPainter.width / 2;
      textPainter.paint(canvas, Offset(labelLeft, _labelTop));
    }
  }

  String _formatMinute(int minute) {
    final hour = minute ~/ 60;
    final min = minute % 60;
    return '${hour.toString().padLeft(2, '0')}:'
        '${min.toString().padLeft(2, '0')}';
  }

  @override
  bool shouldRepaint(covariant _RouteTimelinePainter oldDelegate) {
    return !listEquals(oldDelegate.activityRanges, activityRanges);
  }
}
