import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'dart:async';

/// 自动炫光平行四边形长轴的半长（占卡面对角线长度比例），保证光带能完整
/// 横跨整张卡面，扫过时不漏角。
const double _autoSweepHalfLength = 0.5;

/// 光带沿行进方向的厚度（占卡面高度比例）；越厚流光越宽、越明显。
const double _autoSweepBandThickness = 0.34;

/// 自动炫光单周期中「从左上外侧斜扫到右下外侧」占用的比例；其余时间扫光完全
/// 停在卡外，视觉上就是两次扫光之间的停顿，回跳发生在卡外，卡面看不到突跳。
const double _autoSweepActiveFraction = 0.6;

/// **斜扫光图层**（全工程唯一一份扫光材质，AGENTS §58）。
///
/// 在内容上叠一条斜置的柔和银白平行四边形流光，沿卡面主对角线方向（左上 → 右下）
/// 自动斜扫，扫出卡外后停一段再重来（回跳发生在卡外，卡面看不到突跳）。
///
/// 两个使用方：
/// * 会员卡外壳 [PetShimmerCard]（默认周期、默认强度 0.7）；
/// * 专属形象生成过程页的主视觉卡（周期更慢，见 `PetMotion.generatingShimmer`——
///   那一页要停十分钟，扫光太密会一直把视线从进度上拉走）。
///
/// 本层只做绘制，**不响应任何指针手势**也不进语义树；调用方按需再包一层
/// `IgnorePointer` / `ExcludeSemantics`。启停由调用方通过 [strength] 控制：
/// 为 0 时整层不绘制、连 ticker 都不跑。
class PetShimmerSweepLayer extends StatefulWidget {
  const PetShimmerSweepLayer({
    super.key,
    this.borderRadius = 22,
    this.strength = 0.7,
    this.cycle,
  });

  /// 卡面圆角，用于把扫光裁剪到卡面形状内。
  final double borderRadius;

  /// 扫光强度（0-1）；≤0 时这一层完全不绘制（也停掉 ticker）。
  final double strength;

  /// 单周期时长（斜扫段 + 停留段）；为空时取 [PetShimmerCard] 的默认口径。
  final Duration? cycle;

  @override
  State<PetShimmerSweepLayer> createState() => _PetShimmerSweepLayerState();
}

class _PetShimmerSweepLayerState extends State<PetShimmerSweepLayer>
    with SingleTickerProviderStateMixin {
  /// 默认自动炫光单周期时长（斜扫段 + 停留段）；会员卡那一档沿用。
  static const _defaultDuration = Duration(seconds: 4);

  late final AnimationController _shimmer;

  /// 停留段的定时器：停留期间不驱动 ticker（此前用 `repeat()` 跑满整周期，
  /// 其中 1.6s 值恒定仍逐帧 build/layout，`shouldRepaint` 短路只省下 paint）。
  Timer? _holdTimer;

  /// 当前周期的斜扫段时长（随 [PetShimmerSweepLayer.cycle] 走）。
  Duration get _sweepDuration {
    final cycle = widget.cycle ?? _defaultDuration;
    return Duration(
      milliseconds: (cycle.inMilliseconds * _autoSweepActiveFraction).round(),
    );
  }

  /// 当前周期的停留段时长。
  Duration get _holdDuration =>
      (widget.cycle ?? _defaultDuration) - _sweepDuration;

  // 初始置 true，保证首次 didChangeDependencies 一定进入启动/停止分支。
  bool _animationsDisabled = true;

  @override
  void initState() {
    super.initState();
    // `upperBound` 取斜扫段占比：控制器只覆盖「左外 → 右外」这一段，扫完即停；
    // 停留段改用 [_holdTimer]，这样停留期没有任何 ticker 回调。
    // `animationBehavior: preserve` 与 `repeat()` 语义一致（不受平台
    // 「关闭动画」无障碍开关影响），启停由本组件的判定统一负责。
    _shimmer = AnimationController(
      vsync: this,
      duration: _sweepDuration,
      upperBound: _autoSweepActiveFraction,
      animationBehavior: AnimationBehavior.preserve,
    )..addStatusListener(_handleShimmerStatus);
  }

  @override
  void didUpdateWidget(covariant PetShimmerSweepLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cycle != widget.cycle) {
      _shimmer.duration = _sweepDuration;
    }
    // 强度归零（调用方要求停）与恢复：立刻停 / 重新起扫。
    final wasOff = oldWidget.strength <= 0.001;
    final isOff = widget.strength <= 0.001;
    if (wasOff != isOff) {
      if (isOff) {
        _stopSweep();
      } else if (!_animationsDisabled) {
        _startSweep();
      }
    }
  }

  /// 斜扫结束（值到 `_autoSweepActiveFraction`）：停在卡外，等停留段结束后重新起扫。
  ///
  /// 停留与回跳都发生在卡外（`_autoSweepCenter` 在两端都是「光带完全在卡外」），
  /// 因此与「跑满整周期的插值 + 取值截断」在卡面上完全等价。
  void _handleShimmerStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _holdTimer?.cancel();
    _holdTimer = Timer(_holdDuration, _startSweep);
  }

  void _startSweep() {
    if (!mounted || _animationsDisabled || widget.strength <= 0.001) return;
    unawaited(_shimmer.forward(from: 0));
  }

  void _stopSweep() {
    _holdTimer?.cancel();
    _holdTimer = null;
    _shimmer
      ..stop()
      ..value = 0;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (_animationsDisabled == disabled) return;
    _animationsDisabled = disabled;
    if (disabled) {
      _stopSweep();
    } else {
      _startSweep();
    }
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _shimmer.dispose();
    super.dispose();
  }

  /// 自动炫光平行四边形扫光的中心沿行进路径的归一化进度（0=起点、1=终点，
  /// 对应光带完全处于卡外的一端）：周期开始时从卡外起点（左上外侧）沿卡面主
  /// 对角线匀速扫到卡外终点（右下外侧）后保持停在卡外，直到周期结束跳回起点。
  /// 光带完全在卡外时才发生停留与回跳，卡面上看不到中途熄灭或位置突跳。
  static double _autoSweepCenter(double t) {
    if (t < _autoSweepActiveFraction) {
      return t / _autoSweepActiveFraction;
    }
    return 1.0;
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final off = reduceMotion || widget.strength <= 0.001;
    return AnimatedBuilder(
      animation: _shimmer,
      builder: (context, _) {
        final t = off ? 0.0 : _shimmer.value;
        return ClipRRect(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          child: CustomPaint(
            painter: PetShimmerSweepPainter(
              sweep: _autoSweepCenter(t),
              strength: off ? 0 : widget.strength,
            ),
            child: const SizedBox.expand(),
          ),
        );
      },
    );
  }
}

/// 会员卡自动炫光外壳：把 [PetShimmerSweepLayer] 叠在卡面上。
///
/// 骨架与尺寸约束不改变，遵循 `MediaQuery.disableAnimationsOf`：系统关闭动画时
/// 扫光停止且不绘制。
class PetShimmerCard extends StatelessWidget {
  const PetShimmerCard({
    super.key,
    required this.child,
    this.borderRadius = 22,
    this.hologramStrength = 0.7,
  });

  /// 卡片内容；扫光只叠加在其上，不改变布局尺寸。
  final Widget child;

  /// 卡片圆角，用于把扫光裁剪到卡面形状内。
  final double borderRadius;

  /// 扫光强度（0-1）。
  final double hologramStrength;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: PetShimmerSweepLayer(
                borderRadius: borderRadius,
                strength: hologramStrength,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 自动炫光「沿对角线斜扫」扫光绘制：一条斜置的柔和银白平行四边形高光，沿卡面
/// 主对角线从左上外侧斜扫到右下外侧，扫出卡外后停在卡外等待下一轮。只做绘制、
/// 不参与命中与语义；单独公开供聚焦测试断言扫光位置与强度。
class PetShimmerSweepPainter extends CustomPainter {
  const PetShimmerSweepPainter({required this.sweep, required this.strength});

  /// 扫光中心沿行进路径的归一化进度（0=起点、1=终点，光带两端均可越界处于
  /// 卡外）；由 [paint] 映射到卡面对角线方向的实际位移。
  final double sweep;

  /// 扫光强度（0-1）；关闭系统动画时为 0，卡面静止无光。
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    if (strength <= 0.001 || size.isEmpty) return;
    final w = size.width;
    final h = size.height;
    final diagLen = math.sqrt(w * w + h * h);
    if (diagLen <= 0) return;

    // 行进方向：卡面主对角线方向（左上 → 右下）。
    final ux = w / diagLen;
    final uy = h / diagLen;
    final halfLen = diagLen * _autoSweepHalfLength;
    final halfThick = h * _autoSweepBandThickness * 0.5;

    // 光带静止时需完全停在卡外（两端），start 在左上外侧、end 在右下外侧。
    final outMargin = diagLen * 0.06 + halfThick;
    final travel = diagLen + 2 * outMargin;
    final c = -outMargin + travel * sweep.clamp(0.0, 1.0);
    final center = Offset(ux * c, uy * c);

    // 柔和银白扫光：一条斜置边缘（长轴垂直于行进方向）的柔和银白渐变光带，
    // 冷白→中性白→暖白低饱和渐变，中心提亮并做一小段亮区平台，两端透明收尾。
    _drawSoftGlowBand(
      canvas,
      center: center,
      axisAngle: math.atan2(ux, -uy),
      halfLen: halfLen,
      halfThick: halfThick,
      strength: strength,
      blurSigma: h * 0.03,
    );
  }

  /// 画一条斜置的柔和银白渐变光带：先平移到光带中心、旋转到光带长轴方向，
  /// 在局部坐标系里画一条细长矩形光带；颜色沿长轴由冷白过渡到中性白再到暖白
  /// （低饱和、低对比），两端透明收尾，再做高斯模糊柔化，整体是一条明显的斜扫
  /// 流光而不是高亮白条或彩色条纹。
  void _drawSoftGlowBand(
    Canvas canvas, {
    required Offset center,
    required double axisAngle,
    required double halfLen,
    required double halfThick,
    required double strength,
    required double blurSigma,
  }) {
    if (strength <= 0.001) return;
    final path = Path()
      ..moveTo(-halfLen, -halfThick)
      ..lineTo(halfLen, -halfThick)
      ..lineTo(halfLen, halfThick)
      ..lineTo(-halfLen, halfThick)
      ..close();
    // 亮度上调到明显但不过曝：中心带一小段高亮平台，两侧保持低彩度柔化。
    final edgeAlpha = (0.32 * strength).clamp(0.0, 1.0);
    final coreAlpha = (0.62 * strength).clamp(0.0, 1.0);
    final colors = <Color>[
      const Color(0x00FFFFFF),
      const Color(0xFFEAF6FF).withValues(alpha: edgeAlpha),
      const Color(0xFFFFFFFF).withValues(alpha: coreAlpha),
      const Color(0xFFFFFFFF).withValues(alpha: coreAlpha),
      const Color(0xFFFFF4E4).withValues(alpha: edgeAlpha),
      const Color(0x00FFFFFF),
    ];
    const stops = <double>[0, 0.27, 0.44, 0.56, 0.73, 1];
    final shader = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: colors,
      stops: stops,
    ).createShader(Rect.fromLTRB(-halfLen, -halfThick, halfLen, halfThick));

    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(axisAngle)
      ..drawPath(
        path,
        Paint()
          ..shader = shader
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurSigma),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(covariant PetShimmerSweepPainter oldDelegate) =>
      oldDelegate.sweep != sweep || oldDelegate.strength != strength;
}
