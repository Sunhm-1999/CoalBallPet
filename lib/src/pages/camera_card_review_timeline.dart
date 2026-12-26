import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../device/camera_record_models.dart';
import '../theme/pet_tokens.dart';
import 'camera_card_review_models.dart';
import 'dart:async';

import '../theme/pet_typography.dart';

/// 卡回看时间轴。
///
/// 固定高 132、游标居中固定、24 小时画布可左右拖动与双指缩放。
/// 默认缩放下单屏约展示 5 分钟数据（[PlaybackTimeline] 的 `_defaultPpm`），
/// 避免一次渲染/拉取过多录像片段；需要看更大范围可双指缩小。
/// 交互遵循标准回看时间轴：任意时刻可左右拖动（拖动中不跟随设备位置）；
/// 松手/点击时按游标（或点击位置）所在时刻提交选中时间并 seek；
/// 播放中无操作时跟随设备上报的播放位置平滑移动。
/// 手动提交后，在设备确认新位置（上报位置接近手动目标）之前，时间轴保持
/// 在用户选中的时刻，不被 seek 前的旧位置事件拽回。
/// 色块数据来自设备直查 `QueryRecordSegments`（[RecordSegment]，
/// UTC 毫秒按设备时区转本地刻度）；事件圆点来自 `QueryDeviceEvents`。
/// 片段分页未加载完时**不再**在未加载区域叠加任何提示（改版见下）。
class PlaybackTimeline extends StatefulWidget {
  const PlaybackTimeline({
    super.key,
    required this.day,
    this.cursorPetImage,
    this.cursorPetIdleImage,
    this.onCursorImageError,
    this.cursorRunning = false,
    required this.segments,
    required this.events,
    required this.selectedTime,
    required this.onCommitTime,
    this.onVisibleRangeChanged,
    this.onDragChanged,
  });

  final DateTime day;

  /// 时间轴游标上方「跑动宠物」的素材（云端下载并校验后的本地文件）；播放/拖动游标
  /// 移动时叠加弹跳动画形成跑动效果。
  ///
  /// 为 null = 云端素材还没下好 / 这个品种没有云端素材：本帧不画游标宠物
  /// （包内素材已不进包，不做兜底）。
  final ImageProvider? cursorPetImage;

  /// 游标宠物**静止**时换用的素材（拖动/缩放手势期间）：动画 WebP 在 Flutter
  /// 侧没有暂停入口，只能整张换掉，所以每组走姿素材都配一张同尺寸的静止帧。
  final ImageProvider? cursorPetIdleImage;

  /// 游标素材**解码失败**（本地文件坏了）时回调：页面据此删掉坏文件、下次重下。
  /// 这里本帧不画任何东西，不弹窗、不白屏。
  final VoidCallback? onCursorImageError;

  /// 游标是否处于移动中（播放/缓冲/拖动时间轴）：为 true 时宠物播放跑动弹跳。
  final bool cursorRunning;

  final List<RecordSegment> segments;

  /// 事件录像列表（device_events 接口）：事件片段接口未返回事件类型时，
  /// 用事件列表的起止时间兜底渲染主题色事件色块与爪印水印。
  final List<DeviceEventItem> events;

  final DateTime selectedTime;
  final ValueChanged<DateTime> onCommitTime;

  /// 手势开始/结束回调（true=拖动/缩放中）。页面据此在手势期间暂停自动
  /// 切换，避免「播放结束自动切下一条」与手势松手提交的 seek 竞争。
  final ValueChanged<bool>? onDragChanged;

  /// 可视窗口变化回调（UTC 毫秒），供控制器按窗口懒加载录像片段。
  final void Function(DateTime startUtc, DateTime endUtc)?
  onVisibleRangeChanged;

  @override
  State<PlaybackTimeline> createState() => _PlaybackTimelineState();
}

class _PlaybackTimelineState extends State<PlaybackTimeline>
    with TickerProviderStateMixin {
  static const _minPpm = 0.5;
  static const _maxPpm = 96.0;

  /// 默认缩放：整个时间轴宽度覆盖约 5 分钟（390px 视口 ≈ ppm 78），
  /// 让单个手机屏幕只聚焦一小段时间，避免一次渲染/拉取过多录像数据。
  static const _defaultPpm = 78.0;

  /// 点击判定阈值：起落手位移小于该值视为「点击时间轴节点」而非拖动。
  static const _tapSlop = 8.0;

  /// 连续播放「窗口跟随游标」的直接落位阈值（像素）。游标/狗随时间推进
  /// 的单帧增量远小于该值（@ppm78 每 200ms 约 0.26px），此时窗口直接跟随、
  /// 内容平滑滚动；切事件/选日等大跳变超过该值，则用滚动动画让时间轴平滑
  /// 滑到该时刻——游标始终钉在中心，只有时间轴的时间在动。
  static const _followSnapPx = 4.0;

  /// seek 确认容差：手动提交后，设备上报位置与手动目标相差超过该值视为
  /// 「仍是 seek 前的旧位置」，时间轴保持用户选中位置不被拽回。
  static const _seekConfirmToleranceMs = 15000;

  double _ppm = _defaultPpm;
  double _scroll = 0;
  bool _dragging = false;

  /// 时间轴滚动动画控制器：切换事件等「大跳变」时让窗口平滑滑到目标时刻。
  /// 游标/狗始终钉在屏幕中心，只有时间轴的时间随之滚动。
  late final AnimationController _scrollController;
  double _scrollBegin = 0;
  double _scrollEnd = 0;

  late double _gestureScroll;
  late double _gesturePpm;

  /// 手势起点/最近触点横坐标（用于区分点击与拖动）。
  late double _gestureStartDx;
  late double _gestureLastDx;

  /// 手势期间同时触控的最大指头数（1 = 单指点击/拖动；2+ = 双指缩放）。
  int _gesturePointerCount = 1;

  /// 最近一次手动提交（拖动松手/点击）的 UTC 毫秒；在设备确认新位置前，
  /// 忽略与其相差超过 [_seekConfirmToleranceMs] 的播放位置事件。
  int? _lastCommitUtcMs;

  double get _minutesPerPixel => 1 / _ppm;

  /// 预计算的色块（录像轨道 + 事件色块），供 painter 直接使用；
  /// 只在 [PlaybackTimeline.segments] / [PlaybackTimeline.events] 变化时重算。
  List<TimelineBlock> _recordingBlocks = const <TimelineBlock>[];
  List<TimelineBlock> _eventBlocks = const <TimelineBlock>[];

  void _rebuildTimelineBlocks() {
    _recordingBlocks = playbackRecordingBlocks(widget.segments);
    _eventBlocks = playbackEventBlocks(widget.segments, widget.events);
  }

  double _minutesAtCenter() => (_scroll * _minutesPerPixel).clamp(0, 1440);

  void _resetForDay(DateTime day) {
    _scrollController.stop();
    _scrollBegin = _scroll;
    _scrollEnd = _scroll;
    _ppm = _defaultPpm;
    _scroll = _minutesOf(widget.selectedTime) * _ppm;
    _lastCommitUtcMs = null;
  }

  void _onScrollTick() {
    if (!mounted) return;
    final eased = Curves.easeOut.transform(_scrollController.value);
    setState(
      () => _scroll = _scrollBegin + (_scrollEnd - _scrollBegin) * eased,
    );
  }

  /// 把时间轴窗口平滑滚动到 [target]（像素）：时间轴内容滑向目标时刻，
  /// 游标/狗始终钉在屏幕中心。遵循系统「减弱动态效果」：关闭时直接落位。
  void _animateScrollTo(double target) {
    final clamped = target.clamp(0.0, 1440 * _ppm);
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _scroll = clamped);
      return;
    }
    if ((clamped - _scroll).abs() < 0.001) return;
    _scrollBegin = _scroll;
    _scrollEnd = clamped;
    unawaited(_scrollController.forward(from: 0));
  }

  /// 一天内的分钟数（含秒与毫秒的小数部分），保证事件与播放位置按毫秒精确定位；
  /// 播放时位置逐秒/逐毫秒推进，游标才能平滑右移而不是整秒跳步。
  double _minutesOf(DateTime time) =>
      time.hour * 60 +
      time.minute +
      time.second / 60 +
      time.millisecond / 60000;

  /// 游标显示时刻（本地分钟）：手动 seek 未确认前冻结在提交位置，避免被
  /// 设备旧位置拽回；确认后跟随播放位置。
  double _displayCursorMinutes() {
    final commit = _lastCommitUtcMs;
    if (commit == null) return _minutesOf(widget.selectedTime);
    return _minutesOf(
      DateTime.fromMillisecondsSinceEpoch(commit, isUtc: true).toLocal(),
    );
  }

  void _clampScroll() {
    final maxScroll = 1440 * _ppm;
    if (_scroll < 0) {
      _scroll = 0;
    } else if (_scroll > maxScroll) {
      _scroll = maxScroll;
    }
  }

  DateTime _committedTime() {
    final minutes = _minutesAtCenter().round();
    return DateTime(
      widget.day.year,
      widget.day.month,
      widget.day.day,
      minutes ~/ 60,
      minutes % 60,
    );
  }

  void _commitTime(DateTime time) {
    widget.onCommitTime(time);
  }

  /// 点击时间轴某处：把该处时刻移动到游标（中心）并返回该时刻。
  /// 调用方随后会 setState 触发重建（_onScaleEnd 内）。
  DateTime _tapTimeAndCenter(double dx) {
    final width = context.size?.width ?? 0;
    final minutes = width <= 0
        ? _minutesAtCenter()
        : ((dx - width / 2 + _scroll) / _ppm).clamp(0.0, 1440.0);
    _scroll = (minutes * _ppm).clamp(0.0, 1440 * _ppm);
    final m = minutes.round();
    return DateTime(
      widget.day.year,
      widget.day.month,
      widget.day.day,
      m ~/ 60,
      m % 60,
    );
  }

  /// 把当前可视窗口（本地分钟 -> UTC）上报给控制器。
  void _notifyVisibleRange(double width) {
    final callback = widget.onVisibleRangeChanged;
    if (callback == null || width <= 0) return;
    final visibleStart = ((_scroll - width / 2) / _ppm).clamp(0.0, 1440.0);
    final visibleEnd = ((_scroll + width / 2) / _ppm).clamp(0.0, 1440.0);
    DateTime localMinutesToUtc(double minutes) {
      final m = minutes.round().clamp(0, 1440);
      return DateTime(
        widget.day.year,
        widget.day.month,
        widget.day.day,
        m ~/ 60,
        m % 60,
      ).toUtc();
    }

    final startUtc = localMinutesToUtc(visibleStart);
    final endUtc = localMinutesToUtc(visibleEnd);
    if (startUtc.isBefore(endUtc)) callback(startUtc, endUtc);
  }

  @override
  void initState() {
    super.initState();
    _scrollController = AnimationController(
      vsync: this,
      duration: PetMotion.normal,
    )..addListener(_onScrollTick);
    _resetForDay(widget.day);
    _rebuildTimelineBlocks();
  }

  @override
  void didUpdateWidget(covariant PlaybackTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    // §5 P2-5：色块的「合并 / 排序 / 本地时间换算」只在片段或事件列表真的变化时
    // 重算一次；此前这些计算在 `paint()` 内逐帧执行（滚动 setState 每帧一次）。
    if (!identical(oldWidget.segments, widget.segments) ||
        !identical(oldWidget.events, widget.events)) {
      _rebuildTimelineBlocks();
    }
    if (!isSameDay(oldWidget.day, widget.day)) {
      _resetForDay(widget.day);
      return;
    }
    if (_dragging) return;
    final commit = _lastCommitUtcMs;
    if (commit != null) {
      final newMs = widget.selectedTime.toUtc().millisecondsSinceEpoch;
      if ((newMs - commit).abs() > _seekConfirmToleranceMs) {
        // 设备位置仍停留在手动 seek 前的旧位置（或明显偏离目标）：
        // 保持用户拖到/点到的位置，不被拽回，直到设备确认。
        return;
      }
      // 设备上报位置已接近手动目标：恢复正常跟随播放位置。
      _lastCommitUtcMs = null;
    }
    final oldMinutes = _minutesOf(oldWidget.selectedTime);
    final newMinutes = _minutesOf(widget.selectedTime);
    if (oldMinutes == newMinutes) return;
    // 游标/狗始终居中：把窗口中心滑到（或跟随）游标时刻，时间轴
    // 在游标下方滚动。
    // 连续播放逐帧推进（@ppm78 每 200ms 约 0.26px）用小阈值直接跟随，保证
    // 内容平滑滚动；切事件/选日等大跳变超过阈值，用滚动动画让时间轴平滑
    // 滑到该时刻——游标始终钉在中心，只有时间轴的时间在动。
    final targetPx = (_displayCursorMinutes() * _ppm).clamp(0.0, 1440 * _ppm);
    final delta = (targetPx - _scroll).abs();
    if (delta <= _followSnapPx) {
      setState(() => _scroll = targetPx);
    } else {
      _animateScrollTo(targetPx);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScaleStart(ScaleStartDetails details) {
    // 手势开始：中止未完成的滚动动画，直接进入拖动（避免动画与拖动竞争）。
    _scrollController.stop();
    _gestureScroll = _scroll;
    _gesturePpm = _ppm;
    _gestureStartDx = details.localFocalPoint.dx;
    _gestureLastDx = _gestureStartDx;
    _gesturePointerCount = 1;
    setState(() => _dragging = true);
    widget.onDragChanged?.call(true);
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    _gestureLastDx = details.localFocalPoint.dx;
    if (details.pointerCount > _gesturePointerCount) {
      _gesturePointerCount = details.pointerCount;
    }
    final width = context.size?.width ?? 0;
    if (width <= 0) return;
    if (details.scale != 1 && details.pointerCount >= 2) {
      // 2026-11-25 用户口径（逐字）：「怎么感觉双指放大缩小刻度的效果有点问题，
      // 检查优化下」——原实现围绕**双指焦点**缩放：手指按在屏幕偏心位置放大时，
      // 中心（游标）指向的时刻也跟着漂，松手还会因此提交一次 seek，整块画面像被
      // 拽了一下。现在改成围绕**屏幕中心（游标）**缩放：中心时刻保持不变，
      // `scroll = 中心时刻 × ppm`，放缩只改刻度密度、不改变当前选中的时间。
      final nextPpm = (_gesturePpm * details.scale).clamp(_minPpm, _maxPpm);
      final centerMinutes = _gesturePpm <= 0
          ? 0.0
          : _gestureScroll / _gesturePpm;
      setState(() {
        _ppm = nextPpm;
        _scroll = centerMinutes * nextPpm;
        _clampScroll();
      });
      return;
    }
    setState(() {
      // 用「自手势起点的总位移」而不是每帧增量：真实手指是逐帧小增量，
      // 若按增量写会每一帧都被重置回起点附近，时间轴表现为拖不动/固定死。
      _scroll = _gestureScroll - (details.localFocalPoint.dx - _gestureStartDx);
      _clampScroll();
    });
  }

  void _onScaleEnd(ScaleEndDetails details) {
    final moved = (_gestureLastDx - _gestureStartDx).abs() >= _tapSlop;
    setState(() => _dragging = false);
    widget.onDragChanged?.call(false);
    // 2026-11-25：纯双指缩放（几乎没有横向位移）只改刻度，**不提交时间**——
    // 缩放围绕中心进行，游标指向的时刻本就没变，没必要给设备发一次 seek
    // （原来每次缩放松手都会 seek 一次，表现为画面被轻轻拽一下）。
    if (_gesturePointerCount >= 2 && !moved) return;
    // 单指、起落手位移极小 = 点击时间轴某处（事件节点/任意位置），
    // 直接播放该时刻；否则按拖动提交游标所在时刻。
    final isTap = _gesturePointerCount <= 1 && !moved;
    final time = isTap ? _tapTimeAndCenter(_gestureStartDx) : _committedTime();
    // 记录手动 seek 目标：设备确认新位置前不被旧位置事件拽回。
    _lastCommitUtcMs = time.toUtc().millisecondsSinceEpoch;
    _commitTime(time);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('camera-card-review-timeline'),
      color: PetColors.onCoral,
      height: 126,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          // 每次布局/拖动/动画后上报一次可视窗口；控制器侧已去重与合并，
          // 相同窗口不会重复发请求。
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _notifyVisibleRange(width);
          });
          final centerMinutes = _minutesAtCenter();
          // 游标/狗始终居中：显示时刻即窗口中心时刻，时间轴在其下滚动。
          final displayMinutes = centerMinutes;
          final cursorOffsetPx = (displayMinutes - centerMinutes) * _ppm;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: _onScaleStart,
            onScaleUpdate: _onScaleUpdate,
            onScaleEnd: _onScaleEnd,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    size: Size(width, 160),
                    painter: _PlaybackTimelinePainter(
                      ppm: _ppm,
                      scroll: _scroll,
                      width: width,
                      day: widget.day,
                      recordingBlocks: _recordingBlocks,
                      eventBlocks: _eventBlocks,
                    ),
                  ),
                ),
                // 游标：完整宠物走动动画（不做圆形裁剪，整只狗可见）+ 下方短竖线。
                Positioned(
                  left: width / 2 + cursorOffsetPx - 20,
                  top: 1,
                  child: IgnorePointer(
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: _CursorRunningPet(
                        image: widget.cursorPetImage,
                        idleImage: widget.cursorPetIdleImage,
                        running: widget.cursorRunning,
                        onError: widget.onCursorImageError,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: width / 2 + cursorOffsetPx - 0.75,
                  top: 36,
                  height: 47,
                  child: IgnorePointer(
                    child: Container(
                      key: const ValueKey(
                        'camera-card-review-timeline-cursor-line',
                      ),
                      width: 1.5,
                      color: PetColors.playbackAccent,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PlaybackTimelinePainter extends CustomPainter {
  const _PlaybackTimelinePainter({
    required this.ppm,
    required this.scroll,
    required this.width,
    required this.day,
    required this.recordingBlocks,
    required this.eventBlocks,
  });

  final double ppm;
  final double scroll;
  final double width;
  final DateTime day;

  /// 预计算的色块（合并 / 排序 / 本地时间换算已在 State 侧完成，见 §5 P2-5）。
  final List<TimelineBlock> recordingBlocks;
  final List<TimelineBlock> eventBlocks;

  /// 轨道顶边。2026-11-25 用户口径（逐字）：「把那个滚动条在白色卡片上下居中」
  /// →「还是太靠下了」→「还要上移」：这一组内容（游标宠物、游标线、轨道、刻度、
  /// 时间文案）总共上移了 10dp，白卡高度同步从 132 收到 126dp，轨道 43~83dp 的
  /// 中线仍压在卡片中线上（126 / 2 = 63）。现在内容占 1~120dp，顶边留 1dp、
  /// 底部留约 6dp。
  static const _trackTop = 43.0;
  static const _trackHeight = 40.0;

  double _xForMinutes(num minutes) => minutes * ppm - scroll + width / 2;

  bool _visible(num startMinutes, num endMinutes) {
    final visibleStart = (scroll - width / 2) / ppm;
    final visibleEnd = (scroll + width / 2) / ppm;
    return endMinutes >= visibleStart && startMinutes <= visibleEnd;
  }

  /// 把预计算色块裁剪到选中当天并画成实心矩形（占满轨道高度）。
  void _drawBlock(Canvas canvas, TimelineBlock block, Paint paint) {
    final s = block.startMinutes;
    final e = block.endMinutes;
    if (e <= 0 || s >= 1440 || !_visible(s, e)) return;
    final left = _xForMinutes(s);
    // 小于 1px 的块至少画 1px，保证可点击/可见。
    final right = math.max(_xForMinutes(e), left + 1);
    canvas.drawRect(
      Rect.fromLTRB(left, _trackTop, right, _trackTop + _trackHeight),
      paint,
    );
  }

  /// 在事件录像色块正中画一枚白色淡水印爪印（无描边）；色块太窄时按宽度
  /// 缩小，过窄则跳过，避免水印溢出色块。
  void _drawEventBlockPaw(Canvas canvas, TimelineBlock block) {
    final s = block.startMinutes;
    final e = block.endMinutes;
    if (e <= 0 || s >= 1440 || !_visible(s, e)) return;
    final left = _xForMinutes(s);
    final right = math.max(_xForMinutes(e), left + 1);
    final width = right - left;
    if (width < 14) return;
    final pawSize = math.min(18.0, width - 4);
    _drawPaw(
      canvas,
      Offset((left + right) / 2, _trackTop + _trackHeight / 2),
      pawSize,
      Colors.white.withValues(alpha: 0.85),
      outlined: false,
    );
  }

  /// 爪印（掌心 + 四趾），几何复用 PawMark 的 23x22 单位网格，按 [size] 缩放；
  /// [outlined] 为 false 时只画淡色填充（用于色块内水印）。
  void _drawPaw(
    Canvas canvas,
    Offset center,
    double size,
    Color color, {
    bool outlined = true,
  }) {
    final scale = size / 23;
    final fill = Paint()..color = color;
    final outline = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    Rect scaledRect(double left, double top, double width, double height) {
      return Rect.fromLTWH(
        center.dx + (left - 11.5) * scale,
        center.dy + (top - 11) * scale,
        width * scale,
        height * scale,
      );
    }

    for (final toe in <Rect>[
      scaledRect(0, 7, 6, 7),
      scaledRect(5, 1, 6, 7),
      scaledRect(12, 1, 6, 7),
      scaledRect(17, 7, 6, 7),
    ]) {
      canvas.drawOval(toe, fill);
      if (outlined) canvas.drawOval(toe, outline);
    }

    final pad = RRect.fromRectAndCorners(
      scaledRect(6, 12, 12, 10),
      topLeft: Radius.elliptical(6.6 * scale, 5.5 * scale),
      topRight: Radius.elliptical(6.6 * scale, 5.5 * scale),
      bottomLeft: Radius.elliptical(5.4 * scale, 4.5 * scale),
      bottomRight: Radius.elliptical(5.4 * scale, 4.5 * scale),
    );
    canvas.drawRRect(pad, fill);
    if (outlined) canvas.drawRRect(pad, outline);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // 录像轨道。
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, _trackTop, width, _trackHeight),
      const Radius.circular(3),
    );
    canvas.drawRRect(trackRect, Paint()..color = PetColors.playbackTrack);
    canvas.drawRRect(
      trackRect,
      Paint()
        ..color = PetColors.playbackTrackBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    canvas.save();
    canvas.clipRRect(trackRect);

    // 时间轴高亮：用录像列表（records/segments 返回的所有录像片段，含事件
    // 录像）的起止时间把轨道铺满高亮——实心矩形、占满轨道高度，相邻间隔
    // ≤10s 合并成整块；统一用暖陶土沙色（与卡回看页暖色系搭配）。
    // 色块的合并/换算已由 State 侧预计算（§5 P2-5），这里只做滚动相关的映射。
    final recordingPaint = Paint()..color = PetColors.playbackSegment;
    for (final block in recordingBlocks) {
      _drawBlock(canvas, block, recordingPaint);
    }

    // 事件录像主题色块 + 居中白色淡水印爪印：优先用片段接口返回的事件片段
    // （精确起止），事件列表接口的起止时间为兜底（估算值）；合并后统一按
    // 主题色渲染色块，再在色块正中叠加一枚白色淡水印爪印（替换原先轨道
    // 上方的爪印）。
    final eventPaint = Paint()..color = PetColors.playbackEvent;
    for (final block in eventBlocks) {
      _drawBlock(canvas, block, eventPaint);
    }
    for (final block in eventBlocks) {
      _drawEventBlockPaw(canvas, block);
    }

    canvas.restore();

    _paintTicks(canvas, size);
  }

  void _paintTicks(Canvas canvas, Size size) {
    final visibleStart = (scroll - width / 2) / ppm;
    final visibleEnd = (scroll + width / 2) / ppm;
    // 刻度/标签密度随缩放变化（参考老回看时间轴）：缩放越近刻度越细。
    // 默认缩放（_defaultPpm≈78，约 5 分钟视口）落在「5 分钟一段」档。
    final labelInterval = ppm >= 40
        ? 5
        : ppm >= 3.5
        ? 10
        : ppm >= 1.5
        ? 30
        : ppm >= 0.75
        ? 60
        : 120;
    final minorInterval = ppm >= 40
        ? 1
        : ppm >= 3.5
        ? 5
        : ppm >= 1.5
        ? 15
        : ppm >= 0.75
        ? 30
        : 60;

    final tickPaint = Paint()
      ..color = PetColors.playbackTick
      ..strokeWidth = 1;
    const labelStyle = TextStyle(
      color: PetColors.textSecondary,
      fontSize: PetTextSize.micro,
      height: PetTextHeight.fixed,
    );

    final firstMinor = (visibleStart ~/ minorInterval) * minorInterval;
    for (
      var minutes = firstMinor;
      minutes <= visibleEnd;
      minutes += minorInterval
    ) {
      if (minutes < 0 || minutes > 1440) continue;
      final isMajor = minutes % labelInterval == 0;
      final x = _xForMinutes(minutes);
      canvas.drawLine(Offset(x, 89), Offset(x, isMajor ? 101 : 95), tickPaint);
      if (isMajor) {
        final label = '${twoDigits(minutes ~/ 60)}:${twoDigits(minutes % 60)}';
        final textPainter = TextPainter(
          text: TextSpan(text: label, style: labelStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        textPainter.paint(canvas, Offset(x - textPainter.width / 2, 107));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PlaybackTimelinePainter oldDelegate) =>
      oldDelegate.ppm != ppm ||
      oldDelegate.scroll != scroll ||
      oldDelegate.width != width ||
      oldDelegate.day != day ||
      oldDelegate.recordingBlocks != recordingBlocks ||
      oldDelegate.eventBlocks != eventBlocks;
}

/// 时间轴色块：本地分钟（含秒的小数），已按「相邻间隔 ≤10 秒合并」规则合并、
/// 并裁剪到选中当天（跨午夜片段结束时间落在次日时裁剪到 24:00，避免因
/// 「结束早于开始」被误判为不可见）。
typedef TimelineBlock = ({double startMinutes, double endMinutes});

const _timelineMergeGapMs = 10 * 1000;

/// 本地时刻（含秒的小数部分），供色块精细定位到秒。
double _timelineLocalMinutes(DateTime utc) {
  final local = utc.toLocal();
  return local.hour * 60 + local.minute + local.second / 60;
}

/// 把一组时间段（UTC 毫秒）按「相邻间隔 ≤10 秒合并」规则合并成色块，
/// 返回按 startUtc 升序、互不重叠的合并块。
List<({int startUtcMs, int endUtcMs})> _mergeTimelineSpans(
  Iterable<({int startUtcMs, int endUtcMs})> spans,
) {
  final blocks = <({int startUtcMs, int endUtcMs})>[];
  ({int startUtcMs, int endUtcMs})? current;
  for (final span in spans) {
    final prev = current;
    if (prev == null) {
      current = span;
      continue;
    }
    if (span.startUtcMs - prev.endUtcMs <= _timelineMergeGapMs) {
      current = (
        startUtcMs: prev.startUtcMs,
        endUtcMs: math.max(prev.endUtcMs, span.endUtcMs),
      );
      continue;
    }
    blocks.add(prev);
    current = span;
  }
  if (current != null) blocks.add(current);
  return blocks;
}

/// 合并块 → 展示用色块（本地分钟 + 当天裁剪）。
List<TimelineBlock> _timelineBlocksOf(
  List<({int startUtcMs, int endUtcMs})> merged,
) {
  return <TimelineBlock>[
    for (final block in merged)
      () {
        final start = _timelineLocalMinutes(
          DateTime.fromMillisecondsSinceEpoch(block.startUtcMs, isUtc: true),
        );
        final end = _timelineLocalMinutes(
          DateTime.fromMillisecondsSinceEpoch(block.endUtcMs, isUtc: true),
        );
        return (
          startMinutes: start.clamp(0.0, 1440.0),
          endMinutes: end < start ? 1440.0 : end.clamp(0.0, 1440.0),
        );
      }(),
  ];
}

/// 全天录像色块（连续录像；事件片段结束时间可能明显偏大，不混入全天层）。
List<TimelineBlock> playbackRecordingBlocks(List<RecordSegment> segments) {
  return _timelineBlocksOf(
    _mergeTimelineSpans([
      for (final s in segments)
        if (s.type != RecordSegmentType.event)
          (
            startUtcMs: s.startUtc.millisecondsSinceEpoch,
            endUtcMs: s.endUtc.millisecondsSinceEpoch,
          ),
    ]),
  );
}

/// 事件色块：事件片段（精确起止）+ 事件列表兜底（估算值）。
///
/// 事件列表接口按时间倒序返回；先按开始时间升序再合并，避免倒序输入把全天
/// 事件坍缩成一个退化色块。事件录像按设计约 30 秒，设备返回的结束时间
/// （估算值）可能明显偏大（如跨 10 分钟），这里把展示跨度限制在 30 秒内
/// （至少 10 秒保证可见），事件色块不会异常拉长。
List<TimelineBlock> playbackEventBlocks(
  List<RecordSegment> segments,
  List<DeviceEventItem> events,
) {
  int clampEventEnd(int startMs, int endMs) =>
      math.max(math.min(endMs, startMs + 30 * 1000), startMs + 10 * 1000);
  final spans = <({int startUtcMs, int endUtcMs})>[
    for (final s in segments)
      if (s.type == RecordSegmentType.event)
        (
          startUtcMs: s.startUtc.millisecondsSinceEpoch,
          endUtcMs: clampEventEnd(
            s.startUtc.millisecondsSinceEpoch,
            s.endUtc.millisecondsSinceEpoch,
          ),
        ),
    for (final e in events)
      (
        startUtcMs: e.startUtc.millisecondsSinceEpoch,
        endUtcMs: clampEventEnd(
          e.startUtc.millisecondsSinceEpoch,
          e.endUtc.millisecondsSinceEpoch,
        ),
      ),
  ]..sort((a, b) => a.startUtcMs.compareTo(b.startUtcMs));
  return _timelineBlocksOf(_mergeTimelineSpans(spans));
}

/// 时间轴游标上方的「跑动宠物」：整段 4 秒的走动动画（无限循环，狗头朝右）。
///
/// **只有时间轴真的在动的时候才播**（播放中 / 拖动中）：时间轴静止时换同一
/// 站位的静止帧，否则狗会站在原地一直走——用户口径 2026-11-13「时间轴没动的
/// 时候狗的形象也不要动，时间轴动起来了狗再动」。系统「减少动效」时同样只给
/// 静止帧（动画 WebP 没有暂停入口，只能整张换掉）。
///
/// 素材来自云端（本地文件），**包内素材已不进包**：还没下好时什么都不画；
/// 文件解码失败时同样不画，并回调页面删掉坏文件、下次进页重下。
class _CursorRunningPet extends StatefulWidget {
  const _CursorRunningPet({
    required this.image,
    required this.idleImage,
    required this.running,
    this.onError,
  });

  /// 动画素材（null = 还没下好 / 没有云端素材）。
  final ImageProvider? image;

  /// 时间轴静止时换用的静止帧（与 [image] 同尺寸、同站位）。
  final ImageProvider? idleImage;

  /// 时间轴是否正在移动（播放 / 拖动）；为 false 时显示 [idleImage]。
  final bool running;

  /// 解码失败回调（页面据此删掉坏文件、下次重下）。
  final VoidCallback? onError;

  @override
  State<_CursorRunningPet> createState() => _CursorRunningPetState();
}

class _CursorRunningPetState extends State<_CursorRunningPet> {
  /// 已经排过一拍解码失败回调：同一份坏文件重复报错时只处理一次，避免
  /// 「删文件 → 重下 → 还是坏 → 再删」打转。
  bool _errorReported = false;

  void _reportError() {
    if (_errorReported) return;
    final onError = widget.onError;
    if (onError == null) return;
    _errorReported = true;
    // errorBuilder 处在构建 / 布局阶段：推迟到本帧结束再删文件 / 失效 Provider，
    // 否则会在 build 期间改状态。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      onError();
    });
  }

  @override
  Widget build(BuildContext context) {
    // 不裁剪：完整显示整只狗；时间轴不动（或系统关掉动效）时只给静止帧。
    final animate = widget.running && !MediaQuery.disableAnimationsOf(context);
    final image = animate
        ? (widget.image ?? widget.idleImage)
        : (widget.idleImage ?? widget.image);
    if (image == null) return const SizedBox.shrink();
    return Image(
      image: image,
      width: 40,
      height: 40,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) {
        _reportError();
        return const SizedBox.shrink();
      },
    );
  }
}
