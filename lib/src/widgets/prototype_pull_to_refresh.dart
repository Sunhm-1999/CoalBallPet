import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/pet_pull_refresh_tokens.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'common_messages.dart';

class PrototypeRefreshCopy {
  const PrototypeRefreshCopy({
    this.idle = '下拉让煤球刷新',
    this.ready = '松开，煤球来刷新',
    this.refreshing = '煤球正在更新…',
    this.complete = '刷新完成啦',
  });

  /// 中文默认。
  const PrototypeRefreshCopy.chinese() : this();

  /// 英文并列构造：调用方按语言选用（与 [CommonMessageCatalog] 的通用刷新文案同译法）。
  const PrototypeRefreshCopy.english()
    : idle = 'Pull down and Meiqiu refreshes',
      ready = 'Release and Meiqiu refreshes',
      refreshing = 'Meiqiu is refreshing…',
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

  /// 刷新四态文案；为空时按 [messages] 的语言取通用文案。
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
  /// 那一刻「插画底边 ↔ 卡片顶边」的距离会差出这一整段；把本值加进指示器的起点，
  /// 三个页面的这段间距就同一档（毛球小屋 / 设备页不传，走默认 0）。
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
  _PrototypeRefreshPhase _phase = _PrototypeRefreshPhase.idle;
  double _height = 0;
  double _opacity = 0;
  double _rawPullDistance = 0;
  Future<void>? _pendingRefresh;
  Timer? _pounceTimer;
  Timer? _completeTimer;
  Timer? _collapseTimer;
  bool _tracking = false;
  bool _collapseKeepsCompleteLabel = false;
  bool _animationsDisabled = false;
  bool _pounceSettled = false;

  /// 未到位就松手 / 拉回去时，窗口会收起，但插画不能在收起动画里突然换回第一帧。
  double _frozenPullProgress = 0;

  /// 收起时固定住的插画：完成态用闭眼静止帧，刷新失败用落地等待帧。
  String? _collapseIllustration;

  bool _pullFramesPrecached = false;

  bool get _isDragging =>
      _phase == _PrototypeRefreshPhase.dragging ||
      _phase == _PrototypeRefreshPhase.ready;

  Duration get _heightDuration =>
      _isDragging || _animationsDisabled ? Duration.zero : PetMotion.slow;

  Duration get _opacityDuration =>
      _isDragging || _animationsDisabled ? Duration.zero : PetMotion.normal;

  /// 当前下拉进度（0 = 刚露出，1 = 到位）。到位后继续拉不再推进姿势。
  double get _pullProgress {
    if (_phase == _PrototypeRefreshPhase.ready) return 1;
    return ((_height - PetPullRefreshStyle.minimumHeight) /
            (PetPullRefreshStyle.threshold - PetPullRefreshStyle.minimumHeight))
        .clamp(0.0, 1.0);
  }

  String get _illustrationAsset {
    if (_phase == _PrototypeRefreshPhase.refreshing) {
      return _animationsDisabled || _pounceSettled
          ? PetPullRefreshStyle.waiting
          : PetPullRefreshStyle.pounce;
    }
    if (_phase == _PrototypeRefreshPhase.complete) {
      return _animationsDisabled
          ? PetPullRefreshStyle.completeStill
          : PetPullRefreshStyle.complete;
    }
    if (_phase == _PrototypeRefreshPhase.collapsing) {
      final fixed = _collapseIllustration;
      if (fixed != null) return fixed;
      return _pullFrameFor(_frozenPullProgress);
    }
    return _pullFrameFor(_pullProgress);
  }

  String _pullFrameFor(double progress) {
    final index =
        (progress.clamp(0.0, 1.0) * (PetPullRefreshStyle.pullFrames.length - 1))
            .round();
    return PetPullRefreshStyle.pullFrames[index];
  }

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
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animationsDisabled = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    _pounceTimer?.cancel();
    _completeTimer?.cancel();
    _collapseTimer?.cancel();
    super.dispose();
  }

  void _precachePullFrames() {
    if (_pullFramesPrecached || !mounted) return;
    _pullFramesPrecached = true;
    for (final asset in <String>[
      ...PetPullRefreshStyle.pullFrames,
      PetPullRefreshStyle.waiting,
      PetPullRefreshStyle.completeStill,
    ]) {
      unawaited(precacheImage(AssetImage(asset), context));
    }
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
      _pounceTimer?.cancel();
      _pounceSettled = false;
      _frozenPullProgress = 0;
      _collapseIllustration = null;
      _precachePullFrames();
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
      if (_height >= PetPullRefreshStyle.threshold) {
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
      PetPullRefreshStyle.maximumHeight,
      math.max(PetPullRefreshStyle.minimumHeight, _rawPullDistance * 0.48),
    );
    final ready = height >= PetPullRefreshStyle.threshold;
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
    _pounceTimer?.cancel();
    _completeTimer?.cancel();
    setState(() {
      _phase = _PrototypeRefreshPhase.refreshing;
      _height = PetPullRefreshStyle.refreshHeight;
      _opacity = 1;
      _pounceSettled = false;
      _collapseIllustration = null;
    });
    _pounceTimer = Timer(PetPullRefreshStyle.pounceSettleDelay, () {
      if (!mounted || _phase != _PrototypeRefreshPhase.refreshing) return;
      setState(() => _pounceSettled = true);
    });
    _pendingRefresh = _runRefresh();
    unawaited(_pendingRefresh);
  }

  Future<void> _runRefresh() async {
    final minimumDelay = Future<void>.delayed(
      PetPullRefreshStyle.minimumRefreshDuration,
    );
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
    _pounceTimer?.cancel();
    setState(() {
      _phase = _PrototypeRefreshPhase.complete;
      _height = PetPullRefreshStyle.refreshHeight;
      _opacity = 1;
      _pounceSettled = true;
    });
    _completeTimer?.cancel();
    _completeTimer = Timer(
      _animationsDisabled
          ? PetPullRefreshStyle.reducedMotionCompletionDuration
          : PetPullRefreshStyle.completionDuration,
      _collapse,
    );
  }

  void _collapse() {
    if (!mounted) return;
    final keepCompleteLabel =
        _phase == _PrototypeRefreshPhase.complete ||
        (_phase == _PrototypeRefreshPhase.collapsing &&
            _collapseKeepsCompleteLabel);
    final frozenProgress = _pullProgress;
    final collapseIllustration = switch (_phase) {
      _PrototypeRefreshPhase.complete => PetPullRefreshStyle.completeStill,
      _PrototypeRefreshPhase.refreshing => PetPullRefreshStyle.waiting,
      _ => null,
    };
    _pounceTimer?.cancel();
    setState(() {
      _phase = _PrototypeRefreshPhase.collapsing;
      _collapseKeepsCompleteLabel = keepCompleteLabel;
      _height = 0;
      // 刚刷新完那一档**不淡出**：消失交给「被卡片顶边推着滑出屏幕顶」这个位移本身。
      // 普通下拉没到阈值就松手的回弹仍照旧淡出。
      _opacity = keepCompleteLabel ? 1 : 0;
      _rawPullDistance = 0;
      _frozenPullProgress = frozenProgress;
      _collapseIllustration = collapseIllustration;
    });
    _collapseTimer?.cancel();
    _collapseTimer = Timer(PetMotion.slow, () {
      if (!mounted) return;
      setState(() {
        _phase = _PrototypeRefreshPhase.idle;
        _collapseKeepsCompleteLabel = false;
        _collapseIllustration = null;
        _pounceSettled = false;
        // 高度已经收干净（看不见了）之后才把不透明度归零，下一次下拉从 0 起算。
        _opacity = 0;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    // 收起**刚刷新完**那一档时把 [reveal] 冻结在 1：插画被卡片顶边推着从屏幕顶滑出，
    // 不再同时缩小 + 下移 7dp，否则会读成「原地缩没」。
    final collapsingWithCompleteLabel =
        _phase == _PrototypeRefreshPhase.collapsing &&
        _collapseKeepsCompleteLabel;
    final reveal = collapsingWithCompleteLabel
        ? 1.0
        : (_height / PetPullRefreshStyle.threshold).clamp(0.0, 1.0);
    // 插画行在窗口（＝卡片顶边以上那块区域）里的纵向位置：
    //  · `_height ≥ 72`：取 `(_height - 72) / 2`，插画在窗口里居中，与卡片顶边留出间隙；
    //  · `_height < 72`：取 `_height - 72`（负值），插画整体让到窗口顶之上，只露下半截，
    //    也就是被卡片顶边推着从屏幕顶滑出去。两段在 `_height == 72` 处连续。
    final mascotOffset = _height >= PetPullRefreshStyle.illustrationHeight
        ? (_height - PetPullRefreshStyle.illustrationHeight) / 2
        : _height - PetPullRefreshStyle.illustrationHeight;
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
            // 起点同时让开「指示器自己的上边距」与「内容区顶到首卡顶边的留白」。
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
                  child: AnimatedContainer(
                    duration: _heightDuration,
                    curve: const Cubic(0.2, 0.8, 0.2, 1),
                    transform: Matrix4.translationValues(0, mascotOffset, 0),
                    child: OverflowBox(
                      minHeight: PetPullRefreshStyle.illustrationHeight,
                      maxHeight: PetPullRefreshStyle.illustrationHeight,
                      alignment: Alignment.topCenter,
                      child: ExcludeSemantics(
                        excluding: _phase == _PrototypeRefreshPhase.idle,
                        child: Semantics(
                          liveRegion: true,
                          label: _label,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _MeiqiuRefreshIllustration(
                                key: ValueKey('${widget.keyPrefix}-mascot'),
                                asset: _illustrationAsset,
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

class _MeiqiuRefreshIllustration extends StatelessWidget {
  const _MeiqiuRefreshIllustration({
    required this.asset,
    required this.reveal,
    super.key,
  });

  final String asset;
  final double reveal;

  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      offset: Offset(0, (1 - reveal) * 7),
      child: Transform.scale(
        scale: 0.9 + reveal * 0.1,
        alignment: Alignment.bottomCenter,
        child: SizedBox(
          width: PetPullRefreshStyle.illustrationWidth,
          height: PetPullRefreshStyle.illustrationHeight,
          child: Image.asset(
            asset,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            excludeFromSemantics: true,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    );
  }
}
