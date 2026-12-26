import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/pet_tokens.dart';

/// 全 App 点击涟漪层（用户口径 2026-10-08）。
///
/// 挂在 `MaterialApp.builder` 里、**Navigator 之上**：任意位置「按下 → 抬起」都会在落点
/// 弹出一枚「很淡的圆环 + 光晕」，一边向外荡开一边淡掉，播完自动移除。放在 Navigator 之上
/// 是为了让点击触发跳转时涟漪不被路由切走——新页面顶上它继续播完，手感是连贯的一下。
///
/// 行为边界（都是刻意的）：
/// - [Listener] 只**观察**指针，不进手势竞技场、也不消费事件：按钮、卡片、滚动列表的
///   点击与滑动语义一点没变（涟漪自身包在 `IgnorePointer` 里，可见但不可摸）。
/// - 只有「按下 → 抬起」且位移 < [PetTapEffectSpec.moveSlop]、时长 ≤
///   [PetTapEffectSpec.maxTapDuration] 才算一次点击：滚动、拖动、长按、多指（双指缩放）
///   都不冒涟漪。
/// - 系统开启「减少动效」时整层不响应（§54：不为特效牺牲无障碍）。
class PetTapEffectLayer extends StatefulWidget {
  const PetTapEffectLayer({required this.child, super.key});

  final Widget child;

  @override
  State<PetTapEffectLayer> createState() => _PetTapEffectLayerState();
}

/// 一枚待播的涟漪：只记住落点，动画交给 [PetTapRipple] 自己带控制器。
class _TapRippleSeed {
  const _TapRippleSeed({required this.id, required this.origin});

  final int id;
  final Offset origin;
}

class _PetTapEffectLayerState extends State<PetTapEffectLayer> {
  final List<_TapRippleSeed> _ripples = <_TapRippleSeed>[];
  int _nextId = 0;

  /// 当前跟踪的指针；多指时立刻作废本次点击（双指缩放不该冒涟漪）。
  int? _pointer;
  Offset _downPosition = Offset.zero;
  Duration _downTimeStamp = Duration.zero;
  bool _disqualified = false;

  void _handlePointerDown(PointerDownEvent event) {
    if (_pointer != null) {
      // 第二根手指落下：本次交互不是点击（双指缩放 / 双指轻点）。
      _disqualified = true;
      return;
    }
    _pointer = event.pointer;
    _downPosition = event.position;
    _downTimeStamp = event.timeStamp;
    _disqualified = false;
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _pointer || _disqualified) return;
    if ((event.position - _downPosition).distance > PetTapEffectSpec.moveSlop) {
      _disqualified = true;
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    final origin = _downPosition;
    final elapsed = event.timeStamp - _downTimeStamp;
    final tapped = !_disqualified && elapsed <= PetTapEffectSpec.maxTapDuration;
    _resetPointer();
    if (tapped) _spawn(origin);
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer != _pointer) return;
    _resetPointer();
  }

  void _resetPointer() {
    _pointer = null;
    _disqualified = false;
  }

  void _spawn(Offset origin) {
    setState(() {
      _ripples.add(_TapRippleSeed(id: _nextId++, origin: origin));
      // 连点：超量时丢最早的一枚，同屏绘制量有上限。
      while (_ripples.length > PetTapEffectSpec.maxConcurrent) {
        _ripples.removeAt(0);
      }
    });
  }

  void _remove(int id) {
    if (!mounted) return;
    setState(() {
      _ripples.removeWhere((ripple) => ripple.id == id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Listener(
      // 只观察、不消费：`translucent` 让空白处的点击也能被看到；[Listener] 没有手势
      // 识别器，永远不会和按钮 / 列表抢事件。
      behavior: HitTestBehavior.translucent,
      onPointerDown: reduceMotion ? null : _handlePointerDown,
      onPointerMove: reduceMotion ? null : _handlePointerMove,
      onPointerUp: reduceMotion ? null : _handlePointerUp,
      onPointerCancel: reduceMotion ? null : _handlePointerCancel,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          widget.child,
          if (_ripples.isNotEmpty)
            Positioned.fill(
              // 特效只负责好看：不吃指针、不进读屏（纯装饰），并整层隔离重绘。
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: RepaintBoundary(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        for (final ripple in _ripples)
                          Positioned(
                            left:
                                ripple.origin.dx -
                                PetTapEffectSpec.canvasSize / 2,
                            top:
                                ripple.origin.dy -
                                PetTapEffectSpec.canvasSize / 2,
                            width: PetTapEffectSpec.canvasSize,
                            height: PetTapEffectSpec.canvasSize,
                            child: PetTapRipple(
                              key: ValueKey<int>(ripple.id),
                              onCompleted: () => _remove(ripple.id),
                            ),
                          ),
                      ],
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

/// 一枚点击涟漪：很淡的圆环 + 光晕「亮起 → 一边向外荡开一边淡掉」。
///
/// 播完回调 [onCompleted] 让外层把自己移除；系统开启「减少动效」时立刻收尾
/// （不拖着看不见的粒子占位）。
class PetTapRipple extends StatefulWidget {
  const PetTapRipple({this.onCompleted, super.key});

  final VoidCallback? onCompleted;

  @override
  State<PetTapRipple> createState() => _PetTapRippleState();
}

class _PetTapRippleState extends State<PetTapRipple>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: PetMotion.tapRipple,
    )..addStatusListener(_handleStatus);
    unawaited(_controller.forward());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 动画途中系统打开「减少动效」时立刻收尾，不留一枚看不见的粒子。
    if (MediaQuery.disableAnimationsOf(context)) _finish();
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _finish();
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    final onCompleted = widget.onCompleted;
    if (onCompleted == null) return;
    // 两条收尾路径的时机不同：
    // - 动画播完：状态回调发生在帧的 transientCallbacks 阶段，直接通知外层移除。
    // - 动画途中被「减少动效」叫停：走的是 `didChangeDependencies`，那会儿正处在
    //   **本组件自己的 build 里**，此时 `setState` 外层会被框架判定为「build 期间
    //   markNeedsBuild」而报错——所以这一路挪到本帧之后再通知。
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onCompleted());
    } else {
      onCompleted();
    }
  }

  @override
  void dispose() {
    _controller
      ..removeStatusListener(_handleStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            size: const Size.square(PetTapEffectSpec.canvasSize),
            painter: PetTapRipplePainter(progress: _controller.value),
          );
        },
      ),
    );
  }
}

/// 点击涟漪的绘制：给定 [progress] 画出该帧，不依赖控制器（出图与测试直接用它）。
///
/// 形状是**一圈很淡的圆环 + 贴着它的一层光晕**（用户口径 2026-10-08 第二次改版：
/// 「太丑了，我觉得是一个圆圈，很淡的圆圈，然后有光晕」）。前两版的元素——珊瑚亮核、
/// 粉橘实心光团、两圈暖金扩散环——**全部去掉**：现在圆心是空的，整枚涟漪只有两层同心的
/// 描边圆（宽而糊的光晕打底 + 细而清一点的圆环压在上面），画在同一半径上一起向外荡开。
///
/// - 亮度包络：很快亮起（0 → 0.12）→ 稳住 → 后半程淡出（0.30 → 1），峰值透明度很低
///   （圆环 [PetTapEffectSpec.circleAlpha]、光晕 [PetTapEffectSpec.haloAlpha]），
///   落在奶白底上只是一点暖、落在深色照片底上只是一点柔光，都不抢内容。
/// - 半径：从落点紧邻的一小圈一路缓出荡到 [PetTapEffectSpec.circleEndFactor]，
///   **不弹、不回缩**——只有「荡开」这一个动作，所以不读成「点了某个东西」。
class PetTapRipplePainter extends CustomPainter {
  const PetTapRipplePainter({required this.progress});

  /// 0 → 1 的播放进度。
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.clamp(0.0, 1.0);
    final center = Offset(size.width / 2, size.height / 2);

    // 亮度包络：亮起 → 稳住 → 淡出（整段就是「一圈淡淡的线荡开、然后就没了」）。
    final appear = Curves.easeOut.transform(_span(p, 0, 0.12));
    final fade = 1 - Curves.easeInQuad.transform(_span(p, 0.30, 1));
    final envelope = appear * fade;
    if (envelope <= 0) return;

    // 半径：缓出荡开（先快后慢），圆环与光晕共用同一个半径、同心向外。
    final drift = Curves.easeOutCubic.transform(p);
    final radius =
        PetTapEffectSpec.glowSize *
        (PetTapEffectSpec.circleStartFactor +
            (PetTapEffectSpec.circleEndFactor -
                    PetTapEffectSpec.circleStartFactor) *
                drift);

    // 先铺光晕（宽而糊），再压上圆环本体（细而清）：两层同心叠出来就是
    // 「一个很淡的圆圈，然后有光晕」，圆心始终是空的，没有实心亮点。
    _paintRing(
      canvas,
      center,
      radius: radius,
      color: PetColors.tapRippleHalo,
      alpha: PetTapEffectSpec.haloAlpha * envelope,
      stroke: PetTapEffectSpec.haloStroke,
      softness: PetTapEffectSpec.haloSoftness,
    );
    _paintRing(
      canvas,
      center,
      radius: radius,
      color: PetColors.tapRippleCircle,
      alpha: PetTapEffectSpec.circleAlpha * envelope,
      stroke: PetTapEffectSpec.circleStroke,
      softness: PetTapEffectSpec.circleSoftness,
    );
  }

  /// 一层同心描边圆：[center] 为心、[radius] 为半径、[stroke] 为线宽，按 [softness]
  /// 糊开（sigma），透明度取 [alpha]。
  ///
  /// 圆环与光晕共用这一个实现：换线宽 / 模糊 / 颜色 / 透明度就能得到「清一点的线」与
  /// 「糊一点的柔光」两种手感，不各写一份画法（AGENTS §56）。
  void _paintRing(
    Canvas canvas,
    Offset center, {
    required double radius,
    required Color color,
    required double alpha,
    required double stroke,
    required double softness,
  }) {
    if (alpha <= 0 || radius <= 0 || stroke <= 0) return;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withValues(alpha: alpha.clamp(0.0, 1.0))
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, softness),
    );
  }

  @override
  bool shouldRepaint(covariant PetTapRipplePainter oldDelegate) {
    return progress != oldDelegate.progress;
  }
}

/// 把全局进度 [p] 映射到 `[start, end]` 区间内的 0 → 1（区间外夹住）。
double _span(double p, double start, double end) {
  return ((p - start) / (end - start)).clamp(0.0, 1.0);
}
