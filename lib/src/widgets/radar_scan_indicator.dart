import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 徽标里的四枚小图形（用户效果图里「绕着盘转的目标标记」各自带的图案）。
enum RadarBadgeGlyph {
  /// 信号弧（网络）。
  wifi,

  /// 锁（加密）。
  lock,

  /// 三格信号条（强度）。
  bars,

  /// 勾（已确认可用）。
  check,
}

/// 「正在扫描」用的**雷达扫描盘**（用户口径 2026-10-13：先要「扫描」不要 loading，
/// 随后按用户给的效果图补齐内容并动起来）。
///
/// 效果图的构成全部落到盘上：
/// 1. **内盘柔光**：中心往外渐深的珊瑚光盘（效果图里那块发光底）；
/// 2. **三档光环**：内 / 中 / 外三圈，外圈再托一层柔光，越往外越淡；
/// 3. **刻度与准星**：环外 8 条短刻度 + 盘心四方准星（准星随扫描节拍轻微呼吸）；
/// 4. **目标徽标**：四枚小圆徽标钉在四个对角上（上两枚在中圈、下两枚在外圈），
///    各自带一枚小图形（信号弧 / 锁 / 信号条 / 勾）——**波束前缘扫过谁，谁就亮起并微微放大**，
///    随后慢慢回落，这是「扫到东西」的读感；
/// 5. **扫描波束**：一条约 1/5 圈的彗尾扫光（前缘最亮、往后淡到全透明，前缘压一根细亮线），
///    顺时针 1500ms 一圈匀速扫过。
///
/// 与 `DeviceButtonSpinner`（`device_button_spinner.dart`，按钮里的白色实心环）的分工：
/// 那支是按钮内的 loading；这支只表达「正在扫描」。本支上线时，原先只为这个弹层写的
/// 「渐变拖尾环」（`gradient_ring_spinner.dart`，900ms 转圈）已无使用方并随之退役。
///
/// 省电口径：整盘按 `progress` 逐帧重绘（与 `MaoqiuButlerOrb` 的 `AnimatedBuilder` +
/// `CustomPaint(progress:)` 同一套口径——徽标点亮、准星呼吸都是**相位相关**的绘制，
/// 没法只靠一次层变换表达），外面包 `RepaintBoundary` 把重绘范围锁在这一块方框内，
/// 且不逐帧重建任何 widget 树；`MediaQuery.disableAnimationsOf` 为真时停在相位 0。
///
/// 颜色只取现有 `PetColors.coral` 族的各档透明度：用户效果图是蓝色系，但这一屏
/// （「选择 Wi-Fi 网络」弹层）的品牌色是珊瑚，按 AGENTS §29「颜色只取现有 token」
/// 与上一轮同类改动确认过的口径沿用珊瑚，不改主题。
class RadarScanIndicator extends StatefulWidget {
  const RadarScanIndicator({super.key, this.dimension = 104});

  /// 可见外径（dp）：token 级取值，调用方给多少就是多少，不随屏宽缩放。
  ///
  /// 从 40dp 放大到 104dp：效果图这套「光盘 + 三档光环 + 准星 + 四枚徽标」是**主视觉级**
  /// 的构图，40dp 下徽标里的图形与刻度都会糊成噪点。调用方那个提示块高 160dp、
  /// 文案用 `TextScaler.noScaling`（见 `device_add_flow_types.dart`），
  /// 104 + 14 + 单行文案仍在块内居中、不溢出。
  final double dimension;

  @override
  State<RadarScanIndicator> createState() => _RadarScanIndicatorState();
}

class _RadarScanIndicatorState extends State<RadarScanIndicator>
    with SingleTickerProviderStateMixin {
  /// 一圈 1500ms：比原先那枚 loading 环（900ms）慢一档，扫过一整圈的「扫描」才看得清；
  /// 再慢会像卡住，再快又回到 loading 的读感。
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      // 系统「减少动效」：停在相位 0（波束前缘朝上、徽标停在静息态）不空转、不耗电。
      _controller
        ..stop()
        ..value = 0;
    } else if (!_controller.isAnimating) {
      unawaited(_controller.repeat());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.dimension,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            painter: RadarScanPainter(progress: _controller.value),
          ),
        ),
      ),
    );
  }
}

/// 画整张扫描盘：内盘柔光 → 三档光环 → 刻度 → 波束 → 准星 → 目标徽标。
///
/// 所有几何都按可见外径 `D` 的比例派生（外圈半径 `R = 0.42D`，外侧刻度与徽标最远到
/// ≈0.49D），所以换尺寸只换一个数，不会出现「大盘配细线」；[progress] 是 0~1 的一圈相位
/// （0 = 波束前缘在 12 点，顺时针递增），徽标点亮与准星呼吸都由它推出来。
class RadarScanPainter extends CustomPainter {
  const RadarScanPainter({required this.progress});

  /// 一圈相位：0 = 前缘在 12 点，0.5 = 前缘在 6 点。
  final double progress;

  // ---------------------------------------------------------------- 盘面几何

  /// 外圈半径，占可见外径 D（整盘直径 0.84D，四周留出刻度与徽标的余量）。
  static const double dialRadiusFactor = 0.42;

  /// 内盘（同时是最内圈）半径，占外圈半径 R。
  static const double innerRingFactor = 0.55;

  /// 中圈半径，占 R。
  static const double middleRingFactor = 0.78;

  /// 内 / 中 / 外三圈线宽，占 D。
  static const double innerRingWidthFactor = 0.018;
  static const double middleRingWidthFactor = 0.010;
  static const double outerRingWidthFactor = 0.014;

  /// 外圈柔光：线宽倍数与模糊半径（占 D）。
  static const double outerRingGlowWidthFactor = 2.6;
  static const double outerRingGlowSigmaFactor = 0.020;

  /// 三圈透明度：内圈是内盘的硬边（最重），中圈最淡，外圈中等。
  static const double innerRingAlpha = 0.22;
  static const double middleRingAlpha = 0.14;
  static const double outerRingAlpha = 0.16;

  /// 内盘柔光三档色标的透明度（中心最淡 → 近内盘边最深，和效果图同一走向）。
  static const double discCenterAlpha = 0.03;
  static const double discMidAlpha = 0.11;
  static const double discEdgeAlpha = 0.18;

  /// 内盘与准星随扫描节拍的呼吸幅度（0 = 不呼吸）。
  static const double discBreathAmount = 0.30;
  static const double reticleBreathScale = 0.06;
  static const double reticleBreathAlpha = 0.16;

  // ---------------------------------------------------------------- 刻度 / 准星

  /// 8 条短刻度的表盘角度（°）：避开四枚徽标所在的四条对角线。
  static const List<double> tickAngles = <double>[
    15,
    75,
    105,
    165,
    195,
    255,
    285,
    345,
  ];

  /// 刻度：偶数条落在中圈与外圈之间，奇数条落在外圈之外（与效果图的内外错落一致）。
  static const double tickInnerStartFactor = 0.87;
  static const double tickOuterStartFactor = 1.07;
  static const double tickLengthFactor = 0.085;
  static const double tickWidthFactor = 0.009;
  static const double tickAlpha = 0.16;

  /// 准星：方框半边长与臂长（占 R）、线宽（占 D）。
  static const double reticleHalfFactor = 0.34;
  static const double reticleArmFactor = 0.14;
  static const double reticleWidthFactor = 0.012;
  static const double reticleAlpha = 0.30;

  // ---------------------------------------------------------------- 目标徽标

  /// 徽标半径，占 R。
  static const double badgeRadiusFactor = 0.145;

  /// 四枚徽标：`(半径占 R, 表盘角度°, 图形)`——上两枚压在中圈、下两枚压在外圈。
  static const List<(double, double, RadarBadgeGlyph)> badges =
      <(double, double, RadarBadgeGlyph)>[
        (middleRingFactor, 315, RadarBadgeGlyph.wifi),
        (middleRingFactor, 45, RadarBadgeGlyph.lock),
        (1, 225, RadarBadgeGlyph.bars),
        (1, 135, RadarBadgeGlyph.check),
      ];

  /// 徽标透明度档位：静息 → 点亮。
  static const double badgeFillAlpha = 0.10;
  static const double badgeLitFillAlpha = 0.22;
  static const double badgeRingWidthFactor = 0.008;
  static const double badgeRingAlpha = 0.22;
  static const double badgeLitRingAlpha = 0.62;
  static const double badgeGlyphAlpha = 0.45;
  static const double badgeLitGlyphAlpha = 0.90;

  /// 点亮时徽标半径的放大比例、柔光的线宽与模糊半径（占 D）。
  static const double badgeLitScale = 0.20;
  static const double badgeGlowWidthFactor = 0.012;
  static const double badgeGlowSigmaFactor = 0.012;

  /// 「被扫到 → 亮起 → 回落」的节拍，占一圈的比例：先快速冲到最亮，再慢慢淡回静息。
  static const double badgeLitRise = 0.05;
  static const double badgeLitDecay = 0.34;

  // ---------------------------------------------------------------- 扫描波束

  /// 扫掠张角（°）。
  static const double sweepDegrees = 80;

  /// 前缘基准角（弧度）：-π/2 = 12 点。
  static const double leadingAngle = -math.pi / 2;

  /// 前缘在整圈里的位置（占一圈的比例）：-π/2 归一化后 = 0.75。
  ///
  /// 注意：`dart:ui` 会把 `[0, 2π]` 之外的角度**按模归一化**，所以波束的
  /// `SweepGradient` 必须走**默认整圈**（0 → 2π），起止角只能折算成 0~1 的色标；
  /// 写 `startAngle = 前缘`、`endAngle = 前缘 + 2π` 会被压成同一个角度，
  /// 整圈只剩 `TileMode.clamp` 的夹紧色（上一版转圈环的「渐变」正是这样丢掉的）。
  static const double leadingFraction = 0.75;

  /// 波束最亮处的透明度、尾巴中段系数与色标位置、拖尾落到全透明的宽度。
  ///
  /// 0.42 是「压得住盘面、又不把刻度与徽标糊掉」的那一档：盘面本身也是珊瑚色系，
  /// 波束再淡就看不出在扫了。
  static const double peakAlpha = 0.42;
  static const double tailAlphaFactor = 0.18;
  static const double tailAlphaStopFactor = 0.55;
  static const double leadingEdgeDropWidth = 0.0005;

  /// 波束的柔光模糊半径（占 D）、前缘亮线的线宽（占 D）与透明度。
  static const double beamBlurSigmaFactor = 0.010;
  static const double leadingLineWidthFactor = 0.012;
  static const double leadingLineAlpha = 0.85;

  /// 相位 `progress` 下某枚徽标被扫到之后的点亮程度（0 = 静息，1 = 刚扫到最亮）。
  static double badgeLit(double progress, double clockDegrees) {
    final age = (progress - clockDegrees / 360) % 1;
    if (age < badgeLitRise) return age / badgeLitRise;
    if (age > badgeLitRise + badgeLitDecay) return 0;
    final fade = 1 - (age - badgeLitRise) / badgeLitDecay;
    return fade * fade;
  }

  static double _mix(double from, double to, double t) =>
      from + (to - from) * t;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    if (size.isEmpty || side <= 0) return;
    final center = size.center(Offset.zero);
    final dial = side * dialRadiusFactor;

    // 一圈一呼一吸：相位 0 与 1 都回到静止，不会出现「跳一下」。
    final breath = 0.5 - 0.5 * math.cos(progress * 2 * math.pi);

    _paintDisc(canvas, center, dial, breath);
    _paintRings(canvas, center, side, dial);
    _paintTicks(canvas, center, side, dial);
    _paintBeam(canvas, center, side, dial);
    _paintReticle(canvas, center, side, dial, breath);
    _paintBadges(canvas, center, side, dial);
  }

  /// 内盘：中心几乎透明、向外渐深的一团柔光（效果图里那块发光底）。
  void _paintDisc(Canvas canvas, Offset center, double dial, double breath) {
    final radius = dial * innerRingFactor;
    final pulse = 1 + discBreathAmount * breath;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            PetColors.coral.withValues(alpha: discCenterAlpha * pulse),
            PetColors.coral.withValues(alpha: discMidAlpha * pulse),
            PetColors.coral.withValues(alpha: discEdgeAlpha * pulse),
          ],
          stops: const <double>[0, 0.62, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  /// 三档光环：内圈压在内盘边上，中圈最细最淡，外圈托一层柔光。
  void _paintRings(Canvas canvas, Offset center, double side, double dial) {
    _paintRing(
      canvas,
      center,
      dial * innerRingFactor,
      side * innerRingWidthFactor,
      innerRingAlpha,
      0,
    );
    _paintRing(
      canvas,
      center,
      dial * middleRingFactor,
      side * middleRingWidthFactor,
      middleRingAlpha,
      0,
    );
    // 外圈：先柔光再实线，效果图里最外那圈是「宽而淡」的。
    _paintRing(
      canvas,
      center,
      dial,
      side * outerRingWidthFactor * outerRingGlowWidthFactor,
      outerRingAlpha * 0.75,
      side * outerRingGlowSigmaFactor,
    );
    _paintRing(
      canvas,
      center,
      dial,
      side * outerRingWidthFactor,
      outerRingAlpha,
      0,
    );
  }

  void _paintRing(
    Canvas canvas,
    Offset center,
    double radius,
    double width,
    double alpha,
    double blurSigma,
  ) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = PetColors.coral.withValues(alpha: alpha);
    if (blurSigma > 0) {
      paint.maskFilter = MaskFilter.blur(BlurStyle.normal, blurSigma);
    }
    canvas.drawCircle(center, radius, paint);
  }

  /// 8 条短刻度：越过外圈、压在中外圈之间各半。
  void _paintTicks(Canvas canvas, Offset center, double side, double dial) {
    final paint = Paint()
      ..color = PetColors.coral.withValues(alpha: tickAlpha)
      ..strokeWidth = side * tickWidthFactor
      ..strokeCap = StrokeCap.round;
    for (var index = 0; index < tickAngles.length; index++) {
      final radians = tickAngles[index] * math.pi / 180;
      final direction = Offset(math.sin(radians), -math.cos(radians));
      final start =
          dial * (index.isEven ? tickInnerStartFactor : tickOuterStartFactor);
      canvas.drawLine(
        center + direction * start,
        center + direction * (start + dial * tickLengthFactor),
        paint,
      );
    }
  }

  /// 扫描波束：整圈渐变里只有「前缘往后 80°」有色，且只落在**内盘以外、外圈以内**的环带里。
  ///
  /// 不铺满整个盘：效果图的核心是一块完整的光盘 + 准星，被扇形切一刀就不像了。
  /// 环带用一条「线宽 = 环带宽」的圆弧描边画（比逐帧 `Path.combine` 裁剪便宜，
  /// 边界也正好与内圈、外圈对齐）。
  void _paintBeam(Canvas canvas, Offset center, double side, double dial) {
    const sweepRadians = sweepDegrees * math.pi / 180;
    const sweepFraction = sweepDegrees / 360;
    const tailFraction = leadingFraction - sweepFraction;
    const midFraction = tailFraction + sweepFraction * tailAlphaStopFactor;

    final innerRadius = dial * innerRingFactor;
    final bandRadius = (dial + innerRadius) / 2;
    final bandWidth = dial - innerRadius;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(progress * 2 * math.pi);
    canvas.translate(-center.dx, -center.dy);

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: bandRadius),
      leadingAngle - sweepRadians,
      sweepRadians,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = bandWidth
        ..shader = SweepGradient(
          colors: <Color>[
            PetColors.coral.withValues(alpha: 0),
            PetColors.coral.withValues(alpha: 0),
            PetColors.coral.withValues(alpha: peakAlpha * tailAlphaFactor),
            PetColors.coral.withValues(alpha: peakAlpha),
            PetColors.coral.withValues(alpha: 0),
            PetColors.coral.withValues(alpha: 0),
          ],
          stops: const <double>[
            0,
            tailFraction,
            midFraction,
            leadingFraction,
            leadingFraction + leadingEdgeDropWidth,
            1,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: bandRadius))
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          side * beamBlurSigmaFactor,
        ),
    );

    // 前缘亮线：从内盘边拉到外沿，末端的圆头正好落在盘的外沿上（不探出盘外）。
    final lineWidth = side * leadingLineWidthFactor;
    final direction = Offset(math.cos(leadingAngle), math.sin(leadingAngle));
    canvas.drawLine(
      center + direction * innerRadius,
      center + direction * (dial - lineWidth / 2),
      Paint()
        ..color = PetColors.coral.withValues(alpha: leadingLineAlpha)
        ..strokeWidth = lineWidth
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  /// 中心四方准星：四个角括号朝内，随节拍轻微放大 / 加深。
  void _paintReticle(
    Canvas canvas,
    Offset center,
    double side,
    double dial,
    double breath,
  ) {
    final half = dial * reticleHalfFactor * (1 + reticleBreathScale * breath);
    final arm = dial * reticleArmFactor;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = side * reticleWidthFactor
      ..strokeCap = StrokeCap.round
      ..color = PetColors.coral.withValues(
        alpha: reticleAlpha + reticleBreathAlpha * breath,
      );
    for (final (sx, sy) in const <(double, double)>[
      (-1, -1),
      (1, -1),
      (-1, 1),
      (1, 1),
    ]) {
      final corner = center + Offset(sx * half, sy * half);
      canvas.drawLine(corner, corner - Offset(sx * arm, 0), paint);
      canvas.drawLine(corner, corner - Offset(0, sy * arm), paint);
    }
  }

  /// 四枚目标徽标：底盘 + 边环 + 小图形，被波束扫到时整体亮起、放大一点、带一圈柔光。
  void _paintBadges(Canvas canvas, Offset center, double side, double dial) {
    for (final (radiusFactor, degrees, glyph) in badges) {
      final radians = degrees * math.pi / 180;
      final position =
          center +
          Offset(math.sin(radians), -math.cos(radians)) * (dial * radiusFactor);
      final lit = badgeLit(progress, degrees);
      final radius = dial * badgeRadiusFactor * (1 + badgeLitScale * lit);

      canvas.drawCircle(
        position,
        radius,
        Paint()
          ..color = PetColors.coral.withValues(
            alpha: _mix(badgeFillAlpha, badgeLitFillAlpha, lit),
          ),
      );

      if (lit > 0.01) {
        canvas.drawCircle(
          position,
          radius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = side * badgeGlowWidthFactor * (0.6 + 0.4 * lit)
            ..color = PetColors.coral.withValues(alpha: 0.55 * lit)
            ..maskFilter = MaskFilter.blur(
              BlurStyle.normal,
              side * badgeGlowSigmaFactor,
            ),
        );
      }

      canvas.drawCircle(
        position,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = side * badgeRingWidthFactor
          ..color = PetColors.coral.withValues(
            alpha: _mix(badgeRingAlpha, badgeLitRingAlpha, lit),
          ),
      );

      _paintBadgeGlyph(
        canvas,
        position,
        radius,
        glyph,
        PetColors.coral.withValues(
          alpha: _mix(badgeGlyphAlpha, badgeLitGlyphAlpha, lit),
        ),
      );
    }
  }

  /// 徽标里的小图形：全部用圆弧 / 圆角矩形 / 折线画，尺寸按徽标半径派生
  /// （小到 6~7dp 时，「两道弧 = 信号」「半圆 + 方块 = 锁」「三根条 = 强度」「一勾 = 可用」
  /// 仍认得出来，比塞字体图标更稳、也不受字体度量影响）。
  void _paintBadgeGlyph(
    Canvas canvas,
    Offset center,
    double badgeRadius,
    RadarBadgeGlyph glyph,
    Color color,
  ) {
    final s = badgeRadius * 0.62;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.30
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final fill = Paint()..color = color;

    switch (glyph) {
      case RadarBadgeGlyph.wifi:
        // 两道同心弧 + 底部圆点。
        for (final factor in const <double>[1, 0.6]) {
          canvas.drawArc(
            Rect.fromCircle(
              center: center + Offset(0, s * 0.55),
              radius: s * factor,
            ),
            -math.pi * 0.80,
            math.pi * 0.60,
            false,
            stroke,
          );
        }
        canvas.drawCircle(center + Offset(0, s * 0.72), s * 0.17, fill);
      case RadarBadgeGlyph.lock:
        // 上面半圆锁梁 + 下面实心锁体。
        canvas.drawArc(
          Rect.fromCircle(
            center: center + Offset(0, -s * 0.10),
            radius: s * 0.44,
          ),
          math.pi,
          math.pi,
          false,
          stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: center + Offset(0, s * 0.48),
              width: s * 1.15,
              height: s * 0.80,
            ),
            Radius.circular(s * 0.16),
          ),
          fill,
        );
      case RadarBadgeGlyph.bars:
        // 三格信号条：越往右越高。
        for (final (index, factor) in const <(int, double)>[
          (0, 0.45),
          (1, 0.72),
          (2, 1),
        ]) {
          final height = s * 1.15 * factor;
          final x = center.dx + (index - 1) * s * 0.58;
          final bottom = center.dy + s * 0.55;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(
                x - s * 0.17,
                bottom - height,
                x + s * 0.17,
                bottom,
              ),
              Radius.circular(s * 0.17),
            ),
            fill,
          );
        }
      case RadarBadgeGlyph.check:
        // 一勾：两笔折线，小尺寸下最实。
        canvas.drawPath(
          Path()
            ..moveTo(center.dx - s * 0.62, center.dy + s * 0.08)
            ..lineTo(center.dx - s * 0.12, center.dy + s * 0.55)
            ..lineTo(center.dx + s * 0.64, center.dy - s * 0.52),
          stroke,
        );
    }
  }

  @override
  bool shouldRepaint(covariant RadarScanPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
