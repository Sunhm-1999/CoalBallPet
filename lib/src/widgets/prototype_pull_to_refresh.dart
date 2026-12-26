import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'common_messages.dart';
import 'maoqiu_butler_orb.dart';

import '../theme/pet_typography.dart';

class PrototypeRefreshCopy {
  const PrototypeRefreshCopy({
    this.idle = '下拉让毛小球刷新',
    this.ready = '松开，毛小球来刷新',
    this.refreshing = '毛小球正在更新…',
    this.complete = '刷新完成啦',
  });

  /// 中文默认（与既有实现逐字一致）。
  const PrototypeRefreshCopy.chinese() : this();

  /// 英文并列构造：调用方按语言选用（与 [CommonMessageCatalog] 的通用刷新文案同译法）。
  const PrototypeRefreshCopy.english()
    : idle = 'Pull down and Maoqiu refreshes',
      ready = 'Release and Maoqiu refreshes',
      refreshing = 'Maoqiu is refreshing…',
      complete = 'All refreshed';

  final String idle;
  final String ready;
  final String refreshing;
  final String complete;
}

/// Signals that the refresh UI should collapse without showing success.
final class PrototypeRefreshFailure implements Exception {
  const PrototypeRefreshFailure();
}

class PrototypePullToRefresh extends StatefulWidget {
  const PrototypePullToRefresh({
    required this.keyPrefix,
    required this.child,
    this.onRefresh,
    this.copy,
    this.messages = const CommonMessageCatalog.chinese(),
    this.enabled = true,
    this.indicatorTopInset = 0,
    this.contentTopInset = 0,
    this.labelTextScaler = PetType.fixedTextScaler,
    super.key,
  });

  final String keyPrefix;
  final Widget child;
  final Future<void> Function()? onRefresh;

  /// 刷新四态文案；为空时按 [messages] 的语言取通用文案
  /// （中文默认与既有输出逐字一致）。
  final PrototypeRefreshCopy? copy;

  /// 通用文案来源；默认中文。
  final CommonMessageCatalog messages;

  /// 实际使用的刷新文案。
  PrototypeRefreshCopy get effectiveCopy =>
      copy ??
      (messages.isEnglish
          ? const PrototypeRefreshCopy.english()
          : const PrototypeRefreshCopy.chinese());
  final bool enabled;
  final double indicatorTopInset;

  /// 内容区顶边到**首卡顶边**的留白（dp，默认 0）。
  ///
  /// 指示器的定位基准是内容区顶边，而各页首卡上方可能还有自己的留白：毛球小屋与设备页
  /// 的列表顶距是 0，福利中心是 `welfareContentHeaderGap`（18）。不留白对齐时，下拉到位
  /// 那一刻「毛球底边 ↔ 卡片顶边」的距离会差出这一整段 —— 用户口径 2026-10-16：
  /// 「怎么感觉福利中心下拉的毛小球和下面卡片的距离和毛球小屋和设备页面不一样」。
  /// 把本值加进指示器的起点，三个页面的这段间距就同一档（毛球小屋 / 设备页不传，
  /// 走默认 0，行为与改动前逐像素一致）。
  final double contentTopInset;
  final TextScaler labelTextScaler;

  @override
  State<PrototypePullToRefresh> createState() => _PrototypePullToRefreshState();
}

enum _PrototypeRefreshPhase {
  idle,
  dragging,
  ready,
  refreshing,
  complete,
  collapsing,
}

class _PrototypePullToRefreshState extends State<PrototypePullToRefresh> {
  static const _threshold = 54.0;
  static const _maximumHeight = 76.0;
  static const _refreshHeight = 58.0;

  /// 毛球行的固定高度（＝`_RefreshMascot` 的边长，也是下面 `OverflowBox` 的
  /// min/max 高度）。窗口比它矮时用它换算"内容往上让出多少"。
  static const _mascotExtent = 44.0;
  static const _minimumRefreshDuration = Duration(milliseconds: 900);
  static const _completeDuration = Duration(milliseconds: 520);
  static const _collapseDuration = Duration(milliseconds: 320);

  _PrototypeRefreshPhase _phase = _PrototypeRefreshPhase.idle;
  double _height = 0;
  double _opacity = 0;
  double _rawPullDistance = 0;
  Future<void>? _pendingRefresh;
  Timer? _completeTimer;
  Timer? _collapseTimer;
  bool _tracking = false;
  bool _collapseKeepsCompleteLabel = false;

  bool get _isDragging =>
      _phase == _PrototypeRefreshPhase.dragging ||
      _phase == _PrototypeRefreshPhase.ready;

  Duration get _heightDuration =>
      _isDragging || MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 300);

  Duration get _opacityDuration =>
      _isDragging || MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 220);

  String get _label => switch (_phase) {
    _PrototypeRefreshPhase.ready => widget.effectiveCopy.ready,
    _PrototypeRefreshPhase.refreshing => widget.effectiveCopy.refreshing,
    _PrototypeRefreshPhase.complete => widget.effectiveCopy.complete,
    _PrototypeRefreshPhase.collapsing =>
      _collapseKeepsCompleteLabel
          ? widget.effectiveCopy.complete
          : widget.effectiveCopy.idle,
    _PrototypeRefreshPhase.idle ||
    _PrototypeRefreshPhase.dragging => widget.effectiveCopy.idle,
  };

  @override
  void dispose() {
    _completeTimer?.cancel();
    _collapseTimer?.cancel();
    super.dispose();
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (!widget.enabled || notification.depth != 0) return false;

    if (notification is ScrollStartNotification &&
        notification.dragDetails != null &&
        notification.metrics.extentBefore <= 1 &&
        _pendingRefresh == null &&
        _phase != _PrototypeRefreshPhase.complete &&
        !(_phase == _PrototypeRefreshPhase.collapsing &&
            _collapseKeepsCompleteLabel)) {
      _tracking = true;
      _rawPullDistance = 0;
      _completeTimer?.cancel();
      _collapseTimer?.cancel();
      setState(() => _phase = _PrototypeRefreshPhase.dragging);
    } else if (notification is OverscrollNotification &&
        notification.dragDetails != null &&
        notification.metrics.extentBefore <= 1 &&
        _tracking) {
      final delta = notification.dragDetails?.primaryDelta;
      _updateDragDistance(delta ?? -notification.overscroll);
    } else if (notification is ScrollUpdateNotification &&
        notification.dragDetails != null &&
        _tracking) {
      if (notification.metrics.extentBefore > 1) {
        _tracking = false;
        _collapse();
      } else {
        final delta = notification.dragDetails?.primaryDelta;
        if (delta != null) _updateDragDistance(delta);
      }
    } else if (notification is ScrollEndNotification && _tracking) {
      _tracking = false;
      if (_height >= _threshold) {
        _beginRefresh();
      } else {
        _collapse();
      }
    }
    return false;
  }

  void _updateDragDistance(double delta) {
    _rawPullDistance = math.max(0, _rawPullDistance + delta);
    if (_rawPullDistance == 0) {
      setState(() {
        _height = 0;
        _opacity = 0;
        _phase = _PrototypeRefreshPhase.dragging;
      });
      return;
    }
    final height = math.min(
      _maximumHeight,
      math.max(14.0, _rawPullDistance * 0.48),
    );
    final ready = height >= _threshold;
    setState(() {
      _height = height;
      _opacity = math.min(1, 0.42 + height / 30);
      _phase = ready
          ? _PrototypeRefreshPhase.ready
          : _PrototypeRefreshPhase.dragging;
    });
  }

  void _beginRefresh() {
    if (_pendingRefresh != null) return;
    setState(() {
      _phase = _PrototypeRefreshPhase.refreshing;
      _height = _refreshHeight;
      _opacity = 1;
    });
    _pendingRefresh = _runRefresh();
    unawaited(_pendingRefresh);
  }

  Future<void> _runRefresh() async {
    final minimumDelay = Future<void>.delayed(_minimumRefreshDuration);
    final refresh = widget.onRefresh?.call() ?? Future<void>.value();
    try {
      await Future.wait<void>([minimumDelay, refresh]);
    } on PrototypeRefreshFailure {
      _pendingRefresh = null;
      _collapse();
      return;
    }
    _pendingRefresh = null;
    _showComplete();
  }

  void _showComplete() {
    if (!mounted ||
        (_phase == _PrototypeRefreshPhase.complete &&
            (_completeTimer?.isActive ?? false))) {
      return;
    }
    setState(() {
      _phase = _PrototypeRefreshPhase.complete;
      _height = _refreshHeight;
      _opacity = 1;
    });
    _completeTimer?.cancel();
    _completeTimer = Timer(_completeDuration, _collapse);
  }

  void _collapse() {
    if (!mounted) return;
    final keepCompleteLabel =
        _phase == _PrototypeRefreshPhase.complete ||
        (_phase == _PrototypeRefreshPhase.collapsing &&
            _collapseKeepsCompleteLabel);
    setState(() {
      _phase = _PrototypeRefreshPhase.collapsing;
      _collapseKeepsCompleteLabel = keepCompleteLabel;
      _height = 0;
      // 刚刷新完那一档**不淡出**：消失交给"被卡片顶边推着滑出屏幕顶"这个位移本身
      //（用户口径 2026-10-16，见 [build] 的 `collapsingWithCompleteLabel`）。
      // 普通下拉没到阈值就松手的回弹仍照旧淡出，与改动前一致。
      _opacity = keepCompleteLabel ? 1 : 0;
      _rawPullDistance = 0;
    });
    _collapseTimer?.cancel();
    _collapseTimer = Timer(_collapseDuration, () {
      if (!mounted) return;
      setState(() {
        _phase = _PrototypeRefreshPhase.idle;
        _collapseKeepsCompleteLabel = false;
        // 高度已经收干净（看不见了）之后才把不透明度归零，下一次下拉从 0 起算。
        _opacity = 0;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    // 收起**刚刷新完**那一档时把 [reveal] 冻结在 1：消失交给外层的高度裁切
    // （毛球被卡片顶边推着从屏幕顶滑出去），不能再让它同时缩小 + 下移 7dp，
    // 否则又读成"原地缩没"（[reveal] 在 `_RefreshMascot` 里驱动 translate 与 scale）。
    //
    // 用户口径 2026-10-16：「毛球小屋、设备、福利中心下滑刷新的那个毛小球，结束后，
    // 应该跟回去一样，往上面消失呀，现在是在原来的位置消失，导致卡片回去的时候
    // 和毛小球重叠了」。
    final collapsingWithCompleteLabel =
        _phase == _PrototypeRefreshPhase.collapsing &&
        _collapseKeepsCompleteLabel;
    final reveal = collapsingWithCompleteLabel
        ? 1.0
        : (_height / _threshold).clamp(0.0, 1.0);
    // 毛球行**在窗口（＝卡片顶边以上那块区域）里的纵向位置**：
    //  · `_height ≥ 44`：取 `(_height - 44) / 2` —— 内容在窗口里**居中**，与卡片顶边
    //    留出 `(高度 − 44) / 2` 的间隙（用户口径 2026-10-16 第二轮：「下拉下来的时候，
    //    毛小球太靠下面了，都在卡片上面了」——上一版用 `bottomCenter` 会贴着卡片，
    //    这一档必须回到"浮在空档中央"的原观感）；
    //  · `_height < 44`：取 `_height - 44`（负值）—— 内容整体让到窗口顶之上，只露下半截，
    //    也就是**被卡片顶边推着从屏幕顶滑出去**（用户口径 2026-10-16 第一轮要的收起效果）。
    // 两段都是 `_height` 的线性式子、在 `_height == 44` 处连续（都等于 0），所以收起时
    // 不会在 44 那一档跳一下；再把它交给下面同一条 duration/curve 的 `AnimatedContainer`，
    // 位置就与窗口高度的收缩动画逐帧同步。
    final mascotOffset = _height >= _mascotExtent
        ? (_height - _mascotExtent) / 2
        : _height - _mascotExtent;
    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            key: ValueKey('${widget.keyPrefix}-content'),
            duration: _heightDuration,
            curve: const Cubic(0.2, 0.8, 0.2, 1),
            transform: Matrix4.translationValues(0, _height, 0),
            child: widget.child,
          ),
          Positioned(
            // 起点同时让开"指示器自己的上边距"与"内容区顶到首卡顶边的留白"
            // （见 [PrototypePullToRefresh.contentTopInset]）：窗口底边因此始终落在
            // **卡片顶边之上同一段距离**，三个页面下拉时"毛球 ↔ 卡片"的间距一致。
            top: widget.indicatorTopInset + widget.contentTopInset,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: AnimatedContainer(
                key: ValueKey('${widget.keyPrefix}-indicator'),
                duration: _heightDuration,
                curve: const Cubic(0.2, 0.8, 0.2, 1),
                height: _height,
                clipBehavior: Clip.hardEdge,
                decoration: const BoxDecoration(),
                child: AnimatedOpacity(
                  duration: _opacityDuration,
                  opacity: _opacity,
                  // 只负责把毛球行挪到 [mascotOffset]（与窗口高度同一条 curve/duration，
                  // 逐帧同步；`dragging` 时两者都是 `Duration.zero`，纯跟手）。
                  child: AnimatedContainer(
                    duration: _heightDuration,
                    curve: const Cubic(0.2, 0.8, 0.2, 1),
                    transform: Matrix4.translationValues(0, mascotOffset, 0),
                    child: OverflowBox(
                      minHeight: _mascotExtent,
                      maxHeight: _mascotExtent,
                      // 从窗口顶部起算，纵向位置全部交给上面那层 `transform`；窗口比
                      // 44 矮时，超出窗口顶的部分被 `Clip.hardEdge` 裁掉（＝滑出去）。
                      alignment: Alignment.topCenter,
                      child: ExcludeSemantics(
                        excluding: _phase == _PrototypeRefreshPhase.idle,
                        child: Semantics(
                          liveRegion: true,
                          label: _label,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _RefreshMascot(
                                key: ValueKey('${widget.keyPrefix}-mascot'),
                                visible: _phase != _PrototypeRefreshPhase.idle,
                                complete:
                                    _phase == _PrototypeRefreshPhase.complete,
                                reveal: reveal,
                              ),
                              const SizedBox(width: 9),
                              Text(
                                _label,
                                key: ValueKey('${widget.keyPrefix}-label'),
                                textScaler: widget.labelTextScaler,
                                style: const TextStyle(
                                  color: Color(0xFF976857),
                                  fontSize: PetTextSize.caption,
                                  fontWeight: PetTextWeight.heavy,
                                  height: PetTextHeight.fixed,
                                ),
                              ),
                            ],
                          ),
                        ),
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

class _RefreshMascot extends StatefulWidget {
  const _RefreshMascot({
    required this.visible,
    required this.complete,
    required this.reveal,
    super.key,
  });

  final bool visible;
  final bool complete;
  final double reveal;

  @override
  State<_RefreshMascot> createState() => _RefreshMascotState();
}

class _RefreshMascotState extends State<_RefreshMascot>
    with TickerProviderStateMixin {
  /// 下拉指示器这枚毛球的节拍——**单列一档**，不引用 `MaoqiuButlerOrb.cycle`。
  ///
  /// 形象与全 App 同一枚（[ButlerPainter]，毛球只此一份），但节奏按用户口径单独给：
  /// 2026-10-16「我只要加快这些下拉加载的」。它只在 1~2s 的下拉 / 刷新窗口里露面，
  /// 套常驻那档 4s 会"看不出在动"，而原来的 1150ms 又太急——同一个 painter 的关键帧
  /// 是按**一整轮**定死的（眨眼 23%~29%、项圈与铃铛摆动 42%~70%），周期一短就是把这些
  /// 动作整段加速，用户当时反馈的「下拉加载的时候，那个毛小球的动画是加速的」正是这里。
  ///
  /// 3s 下：眨眼 0.69~0.87s、项圈与铃铛摆动 1.26~2.10s，正好覆盖"下拉到位 + 刷新中"
  /// 这段窗口；指示器每次露面都从 `value = 0` 起步（见 [_syncAnimations]）。
  static const _mascotCycle = Duration(seconds: 3);

  late final AnimationController _blinkController;
  late final AnimationController _completeController;
  bool? _animationsDisabled;

  @override
  void initState() {
    super.initState();
    // 节拍的取值依据见 [_mascotCycle]。
    _blinkController = AnimationController(vsync: this, duration: _mascotCycle);
    _completeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 430),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animationsDisabled = MediaQuery.disableAnimationsOf(context);
    _syncAnimations();
  }

  @override
  void didUpdateWidget(covariant _RefreshMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimations();
  }

  void _syncAnimations() {
    final disabled = _animationsDisabled ?? false;
    if (disabled || !widget.visible || widget.complete) {
      _blinkController.stop();
      if (disabled || !widget.visible) {
        _blinkController.value = 0;
      }
    } else {
      if (!_blinkController.isAnimating) unawaited(_blinkController.repeat());
    }

    if (widget.complete && !disabled) {
      unawaited(_completeController.forward(from: 0));
    } else if (!widget.complete) {
      _completeController.value = 0;
    }
  }

  @override
  void dispose() {
    _blinkController.dispose();
    _completeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_blinkController, _completeController]),
      builder: (context, _) {
        final completeProgress = _completeController.value;
        final popScale = completeProgress <= 0.5
            ? 1 + 0.13 * (completeProgress / 0.5)
            : 1.13 - 0.13 * ((completeProgress - 0.5) / 0.5);
        return Transform.translate(
          offset: Offset(0, (1 - widget.reveal) * 7),
          child: Transform.scale(
            scale: (0.9 + widget.reveal * 0.1) * popScale,
            alignment: Alignment.bottomCenter,
            child: SizedBox.square(
              dimension: 44,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    // 下拉指示器用**同一枚**毛球画法（`ButlerPainter`，毛球形象只此一份），
                    // 节拍单列一档——依据见 [_mascotCycle]。
                    child: CustomPaint(
                      painter: ButlerPainter(progress: _blinkController.value),
                    ),
                  ),
                  Positioned(
                    top: -2,
                    right: -3,
                    child: AnimatedOpacity(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      opacity: widget.complete ? 1 : 0,
                      child: AnimatedScale(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 280),
                        curve: const Cubic(0.2, 0.9, 0.25, 1),
                        scale: widget.complete ? 1 : 0.45,
                        child: const SizedBox.square(
                          dimension: 15,
                          child: CustomPaint(painter: _RefreshHeartPainter()),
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

class _RefreshHeartPainter extends CustomPainter {
  const _RefreshHeartPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      size.center(Offset.zero) + const Offset(0, 1),
      size.shortestSide / 2,
      Paint()
        ..color = const Color(0x33495350)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawCircle(
      size.center(Offset.zero),
      size.shortestSide / 2,
      Paint()..color = const Color(0xFFFA7D65),
    );
    final heart = Path()
      ..moveTo(7.5, 11)
      ..cubicTo(6.7, 10.2, 3.8, 8.1, 3.8, 5.9)
      ..cubicTo(3.8, 3.9, 6.2, 3.2, 7.5, 5)
      ..cubicTo(8.8, 3.2, 11.2, 3.9, 11.2, 5.9)
      ..cubicTo(11.2, 8.1, 8.3, 10.2, 7.5, 11)
      ..close();
    canvas.drawPath(heart, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
