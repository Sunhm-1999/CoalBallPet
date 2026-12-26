import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 固件升级页顶部状态徽章（原生绘制，不是一张静态贴纸）。
///
/// 用户口径 2026-11-11（逐字）：「发现新版本的图片不应该是一个黄色的对号。然后这个
/// 图片的 UI 效果过于静态了，我想让你帮我优化一下，检测到有新版本应该给人一种橙黄色
/// 然后有小感叹号之类的」。
///
/// * [FirmwareStatusBadgeTone.updateAvailable]：暖琥珀环 + 深橙感叹号，进场弹一下，
///   之后常驻**呼吸光晕 + 上下轻浮 + 每循环一次的斜扫高光**；
/// * [FirmwareStatusBadgeTone.upgrading]：同一枚琥珀环，表情换成旋转的进度弧；
/// * [FirmwareStatusBadgeTone.upToDate]：草绿环 + 对勾，进场弹一下并扫一道光即静止；
/// * [FirmwareStatusBadgeTone.failed]：珊瑚红环 + 感叹号，进场左右抖一下即静止。
///
/// 所有几何 / 配色 / 节拍都收在 `PetFirmwareBadgeStyle`（AGENTS §51），绘制侧不写
/// 裸色值与魔法数；系统「减少动态效果」开启时停在静止帧，不空跑 ticker（AGENTS §54）。
class PetFirmwareStatusBadge extends StatefulWidget {
  const PetFirmwareStatusBadge({
    super.key,
    required this.tone,
    this.size = PetFirmwareBadgeStyle.size,
  });

  /// 当前应展示的状态档位，由页面按 OTA 状态机映射。
  final FirmwareStatusBadgeTone tone;

  /// 徽章边长（旧贴纸同口径 110dp）。
  final double size;

  @override
  State<PetFirmwareStatusBadge> createState() => _PetFirmwareStatusBadgeState();
}

/// 固件升级页状态徽章的四档状态。
enum FirmwareStatusBadgeTone {
  /// 已是最新版本。
  upToDate,

  /// 查到新版本、尚未开始升级。
  updateAvailable,

  /// 下发中 / 升级中（定量进度在页面下方胶囊条里）。
  upgrading,

  /// 升级失败（设备失败 / 超时 / 状态不可用）。
  failed,
}

class _PetFirmwareStatusBadgeState extends State<PetFirmwareStatusBadge>
    with TickerProviderStateMixin {
  late final AnimationController _entry;
  late final AnimationController _idle;
  bool _reduceMotion = false;

  bool get _hasContinuousMotion =>
      widget.tone == FirmwareStatusBadgeTone.updateAvailable ||
      widget.tone == FirmwareStatusBadgeTone.upgrading;

  @override
  void initState() {
    super.initState();
    _entry = AnimationController(
      vsync: this,
      duration: PetFirmwareBadgeStyle.entryDuration,
      // 平台「关闭动画」开关不接管启停，由 [_reduceMotion] 统一负责
      //（与页面里那条进度条同一口径）。
      animationBehavior: AnimationBehavior.preserve,
    );
    _idle = AnimationController(
      vsync: this,
      duration: PetFirmwareBadgeStyle.idleCycle,
      animationBehavior: AnimationBehavior.preserve,
    );
    unawaited(_entry.forward());
    _syncIdle();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (disabled == _reduceMotion) {
      _syncIdle();
      return;
    }
    _reduceMotion = disabled;
    if (disabled) {
      // 静态帧：弹入按完成态画，常驻动效全停。
      _entry.value = 1;
      _syncIdle();
    } else {
      unawaited(_entry.forward(from: 0));
      _syncIdle();
    }
  }

  @override
  void didUpdateWidget(covariant PetFirmwareStatusBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tone == widget.tone) return;
    if (_reduceMotion) {
      _entry.value = 1;
    } else {
      unawaited(_entry.forward(from: 0));
    }
    _syncIdle();
  }

  void _syncIdle() {
    if (!_hasContinuousMotion || _reduceMotion) {
      if (_idle.isAnimating) _idle.stop();
      if (_idle.value != 0) _idle.value = 0;
      return;
    }
    if (!_idle.isAnimating) unawaited(_idle.repeat());
  }

  @override
  void dispose() {
    _entry.dispose();
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: ExcludeSemantics(
          child: CustomPaint(
            painter: _FirmwareBadgePainter(
              tone: widget.tone,
              entry: _entry,
              idle: _idle,
              reduceMotion: _reduceMotion,
            ),
          ),
        ),
      ),
    );
  }
}

typedef _BadgePalette = ({
  Color ringLight,
  Color ringMid,
  Color ringDeep,
  Color shadow,
  Color glyphTop,
  Color glyphBottom,
  Color glyphShadow,
  Color glyphHighlight,
  Color? halo,
});

/// 徽章的绘制与动效几何：环 / 奶油底 / 表情全部按边长比例算，读 [entry] 与
/// [idle] 两个控制器取相位，不依赖重建（`repaint` 直接驱动重绘）。
class _FirmwareBadgePainter extends CustomPainter {
  _FirmwareBadgePainter({
    required this.tone,
    required this.entry,
    required this.idle,
    required this.reduceMotion,
  }) : super(repaint: Listenable.merge(<Listenable?>[entry, idle]));

  final FirmwareStatusBadgeTone tone;
  final Animation<double> entry;
  final Animation<double> idle;
  final bool reduceMotion;

  static const _twoPi = math.pi * 2;

  /// 四档配色：环、表情、落影与光晕。只有需要呼吸光晕的两档给 [halo]。
  _BadgePalette get _palette => switch (tone) {
    FirmwareStatusBadgeTone.updateAvailable ||
    FirmwareStatusBadgeTone.upgrading => (
      ringLight: PetFirmwareBadgeStyle.updateRingLight,
      ringMid: PetFirmwareBadgeStyle.updateRingMid,
      ringDeep: PetFirmwareBadgeStyle.updateRingDeep,
      shadow: PetFirmwareBadgeStyle.updateShadow,
      glyphTop: PetFirmwareBadgeStyle.updateGlyphTop,
      glyphBottom: PetFirmwareBadgeStyle.updateGlyphBottom,
      glyphShadow: PetFirmwareBadgeStyle.updateGlyphShadow,
      glyphHighlight: PetFirmwareBadgeStyle.updateGlyphHighlight,
      halo: PetFirmwareBadgeStyle.updateHalo,
    ),
    FirmwareStatusBadgeTone.upToDate => (
      ringLight: PetFirmwareBadgeStyle.latestRingLight,
      ringMid: PetFirmwareBadgeStyle.latestRingMid,
      ringDeep: PetFirmwareBadgeStyle.latestRingDeep,
      shadow: PetFirmwareBadgeStyle.latestShadow,
      glyphTop: PetFirmwareBadgeStyle.latestGlyphTop,
      glyphBottom: PetFirmwareBadgeStyle.latestGlyphBottom,
      glyphShadow: PetFirmwareBadgeStyle.latestGlyphShadow,
      glyphHighlight: PetFirmwareBadgeStyle.latestGlyphHighlight,
      halo: null,
    ),
    FirmwareStatusBadgeTone.failed => (
      ringLight: PetFirmwareBadgeStyle.failedRingLight,
      ringMid: PetFirmwareBadgeStyle.failedRingMid,
      ringDeep: PetFirmwareBadgeStyle.failedRingDeep,
      shadow: PetFirmwareBadgeStyle.failedShadow,
      glyphTop: PetFirmwareBadgeStyle.failedGlyphTop,
      glyphBottom: PetFirmwareBadgeStyle.failedGlyphBottom,
      glyphShadow: PetFirmwareBadgeStyle.failedGlyphShadow,
      glyphHighlight: PetFirmwareBadgeStyle.failedGlyphHighlight,
      halo: null,
    ),
  };

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final s = size.shortestSide;
    final center = size.center(Offset.zero);
    final outerRadius = s * PetFirmwareBadgeStyle.ringOuterRadiusFactor;

    final entryValue = reduceMotion ? 1.0 : entry.value.clamp(0.0, 1.0);
    final entryCurve = reduceMotion
        ? 1.0
        : Curves.easeOutBack.transform(entryValue);
    final idleValue = reduceMotion ? 0.0 : idle.value;
    final phase = idleValue * _twoPi;
    final isUpdate = tone == FirmwareStatusBadgeTone.updateAvailable;
    final floatY = isUpdate
        ? math.sin(phase) * PetFirmwareBadgeStyle.floatAmplitude
        : 0.0;
    final rock = isUpdate
        ? math.sin(phase + math.pi / 3) * PetFirmwareBadgeStyle.rockAmplitude
        : 0.0;
    final shakeX = tone == FirmwareStatusBadgeTone.failed && !reduceMotion
        ? math.sin(
                entryValue * _twoPi * PetFirmwareBadgeStyle.failedShakeCycles,
              ) *
              (1 - entryValue) *
              PetFirmwareBadgeStyle.failedShakeAmplitude
        : 0.0;
    final scale =
        PetFirmwareBadgeStyle.entryStartScale +
        (1 - PetFirmwareBadgeStyle.entryStartScale) * entryCurve;

    canvas.save();
    canvas.translate(center.dx + shakeX, center.dy);
    canvas.scale(scale);
    canvas.rotate(rock);
    canvas.translate(0, floatY);
    canvas.translate(-center.dx, -center.dy);

    _drawHalo(canvas, center, outerRadius, s, idleValue);
    _drawBadgeBody(canvas, center, outerRadius, s);
    _drawGlyph(canvas, center, s, idleValue);
    _drawGlint(canvas, center, outerRadius, s, entryValue, idleValue);

    canvas.restore();
  }

  /// 呼吸光晕：两圈错半拍向外荡开，越往外越淡、线越细。
  void _drawHalo(
    Canvas canvas,
    Offset center,
    double outerRadius,
    double s,
    double idleValue,
  ) {
    if (reduceMotion) return;
    final halo = _palette.halo;
    if (halo == null) return;
    for (var i = 0; i < PetFirmwareBadgeStyle.haloRingCount; i++) {
      final progress =
          (idleValue + i / PetFirmwareBadgeStyle.haloRingCount) % 1.0;
      final eased = Curves.easeOutCubic.transform(progress);
      final radius =
          outerRadius *
          (PetFirmwareBadgeStyle.haloStartRadiusFactor +
              (PetFirmwareBadgeStyle.haloEndRadiusFactor -
                      PetFirmwareBadgeStyle.haloStartRadiusFactor) *
                  eased);
      final width =
          s *
          (PetFirmwareBadgeStyle.haloStartWidthFactor +
              (PetFirmwareBadgeStyle.haloEndWidthFactor -
                      PetFirmwareBadgeStyle.haloStartWidthFactor) *
                  eased);
      final opacity =
          PetFirmwareBadgeStyle.haloOpacity *
          math.pow(1 - progress, 1.6).toDouble();
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = halo.withValues(alpha: opacity),
      );
    }
  }

  /// 贴纸本体：落影 → 渐变圆环 → 环上缘高光 / 下缘暗边 → 奶油底 → 内缘阴影 → 柔光。
  void _drawBadgeBody(
    Canvas canvas,
    Offset center,
    double outerRadius,
    double s,
  ) {
    final palette = _palette;
    final faceRadius = outerRadius - s * PetFirmwareBadgeStyle.ringWidthFactor;

    canvas.drawCircle(
      center.translate(0, s * PetFirmwareBadgeStyle.shadowOffsetYFactor),
      outerRadius,
      Paint()
        ..color = palette.shadow
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          s * PetFirmwareBadgeStyle.shadowBlurFactor,
        ),
    );

    canvas.drawCircle(
      center,
      outerRadius,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.ringLight, palette.ringMid, palette.ringDeep],
          stops: const [0.0, 0.46, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: outerRadius)),
    );

    final rimRect = Rect.fromCircle(
      center: center,
      radius:
          outerRadius - s * PetFirmwareBadgeStyle.rimHighlightWidthFactor * 0.5,
    );
    canvas.drawArc(
      rimRect,
      math.pi * 1.03,
      math.pi * 0.52,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * PetFirmwareBadgeStyle.rimHighlightWidthFactor
        ..strokeCap = StrokeCap.round
        ..color = PetFirmwareBadgeStyle.rimHighlight
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          s * PetFirmwareBadgeStyle.rimBlurFactor,
        ),
    );
    canvas.drawArc(
      rimRect,
      math.pi * 0.06,
      math.pi * 0.5,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * PetFirmwareBadgeStyle.rimShadowWidthFactor
        ..strokeCap = StrokeCap.round
        ..color = PetFirmwareBadgeStyle.rimShadow
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          s * PetFirmwareBadgeStyle.rimBlurFactor,
        ),
    );

    final faceRect = Rect.fromCircle(center: center, radius: faceRadius);
    canvas.drawCircle(
      center,
      faceRadius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.32, -0.42),
          radius: 1.15,
          colors: [
            PetFirmwareBadgeStyle.faceLight,
            PetFirmwareBadgeStyle.faceMid,
            PetFirmwareBadgeStyle.faceDeep,
          ],
          stops: [0.0, 0.58, 1.0],
        ).createShader(faceRect),
    );

    canvas.save();
    canvas.clipPath(Path()..addOval(faceRect));
    canvas.drawArc(
      Rect.fromCircle(
        center: center,
        radius: faceRadius - s * PetFirmwareBadgeStyle.faceRimWidthFactor * 0.4,
      ),
      math.pi * 1.03,
      math.pi * 0.94,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * PetFirmwareBadgeStyle.faceRimWidthFactor
        ..color = PetFirmwareBadgeStyle.faceRimShadow
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          s * PetFirmwareBadgeStyle.faceRimBlurFactor,
        ),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center:
            center +
            Offset(
              faceRadius * PetFirmwareBadgeStyle.faceGlossOffsetXFactor,
              faceRadius * PetFirmwareBadgeStyle.faceGlossOffsetYFactor,
            ),
        width: faceRadius * PetFirmwareBadgeStyle.faceGlossWidthFactor,
        height: faceRadius * PetFirmwareBadgeStyle.faceGlossHeightFactor,
      ),
      Paint()
        ..color = PetFirmwareBadgeStyle.faceGloss
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          s * PetFirmwareBadgeStyle.faceGlossBlurFactor,
        ),
    );
    canvas.restore();
  }

  void _drawGlyph(Canvas canvas, Offset center, double s, double idleValue) {
    final palette = _palette;
    switch (tone) {
      case FirmwareStatusBadgeTone.updateAvailable:
        // 感叹号自己跟着同一拍轻轻呼吸（±2%），与整枚徽章的轻浮错开相位。
        final breath =
            1 +
            math.sin(idleValue * _twoPi) *
                PetFirmwareBadgeStyle.glyphBreathAmplitude;
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.scale(breath);
        canvas.translate(-center.dx, -center.dy);
        _drawExclamation(canvas, center, s, palette);
        canvas.restore();
      case FirmwareStatusBadgeTone.failed:
        _drawExclamation(canvas, center, s, palette);
      case FirmwareStatusBadgeTone.upToDate:
        _drawCheck(canvas, center, s, palette);
      case FirmwareStatusBadgeTone.upgrading:
        _drawSpinner(canvas, center, s, idleValue, palette);
    }
  }

  /// 感叹号：圆头竖条 + 圆点，带下投影与左上高光（与旧贴纸同一种 3D 读法）。
  void _drawExclamation(
    Canvas canvas,
    Offset center,
    double s,
    _BadgePalette palette,
  ) {
    final barWidth = s * PetFirmwareBadgeStyle.glyphBarWidthFactor;
    final top = center.dy + (PetFirmwareBadgeStyle.glyphBarTopFactor - 0.5) * s;
    final bottom =
        center.dy + (PetFirmwareBadgeStyle.glyphBarBottomFactor - 0.5) * s;
    final dotRadius = s * PetFirmwareBadgeStyle.glyphDotRadiusFactor;
    final dotCenter = Offset(
      center.dx,
      center.dy + (PetFirmwareBadgeStyle.glyphDotCenterFactor - 0.5) * s,
    );
    final barRect = Rect.fromLTRB(
      center.dx - barWidth / 2,
      top,
      center.dx + barWidth / 2,
      bottom,
    );
    final glyph = Path()
      ..addRRect(
        RRect.fromRectAndRadius(barRect, Radius.circular(barWidth / 2)),
      )
      ..addOval(Rect.fromCircle(center: dotCenter, radius: dotRadius));

    canvas.drawPath(
      glyph.shift(
        Offset(0, s * PetFirmwareBadgeStyle.glyphShadowOffsetYFactor),
      ),
      Paint()
        ..color = palette.glyphShadow
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          s * PetFirmwareBadgeStyle.glyphShadowBlurFactor,
        ),
    );
    canvas.drawPath(
      glyph,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.glyphTop, palette.glyphBottom],
        ).createShader(glyph.getBounds()),
    );

    final inset = barWidth * 0.22;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          barRect.left + inset,
          top + barWidth * 0.12,
          barRect.left + inset * 1.8,
          bottom - barWidth * 0.18,
        ),
        Radius.circular(barWidth * 0.12),
      ),
      Paint()
        ..color = palette.glyphHighlight
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.004),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: dotCenter.translate(-dotRadius * 0.28, -dotRadius * 0.28),
        width: dotRadius * 1.05,
        height: dotRadius * 1.05,
      ),
      Paint()
        ..color = palette.glyphHighlight.withValues(alpha: 0.45)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.004),
    );
  }

  /// 对勾：圆头圆角折线 + 下投影 + 细高光。
  void _drawCheck(
    Canvas canvas,
    Offset center,
    double s,
    _BadgePalette palette,
  ) {
    final path = Path()
      ..moveTo(
        center.dx + s * PetFirmwareBadgeStyle.checkStartXFactor,
        center.dy + s * PetFirmwareBadgeStyle.checkStartYFactor,
      )
      ..lineTo(
        center.dx + s * PetFirmwareBadgeStyle.checkElbowXFactor,
        center.dy + s * PetFirmwareBadgeStyle.checkElbowYFactor,
      )
      ..lineTo(
        center.dx + s * PetFirmwareBadgeStyle.checkEndXFactor,
        center.dy + s * PetFirmwareBadgeStyle.checkEndYFactor,
      );
    final strokeWidth = s * PetFirmwareBadgeStyle.checkStrokeWidthFactor;

    canvas.drawPath(
      path.shift(Offset(s * 0.012, s * 0.018)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = palette.glyphShadow
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.012),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.glyphTop, palette.glyphBottom],
        ).createShader(path.getBounds()),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * PetFirmwareBadgeStyle.checkHighlightWidthFactor
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = palette.glyphHighlight.withValues(alpha: 0.45)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.004),
    );
  }

  /// 升级中：一圈淡轨道 + 一段旋转的圆头进度弧（一个循环转两圈，循环点无跳变）。
  void _drawSpinner(
    Canvas canvas,
    Offset center,
    double s,
    double idleValue,
    _BadgePalette palette,
  ) {
    final radius = s * PetFirmwareBadgeStyle.spinnerRadiusFactor;
    final strokeWidth = s * PetFirmwareBadgeStyle.spinnerStrokeWidthFactor;
    final arcRect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..color = PetFirmwareBadgeStyle.updateSpinnerTrack,
    );

    final rotation =
        idleValue * _twoPi * PetFirmwareBadgeStyle.spinnerTurnsPerCycle;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.translate(-center.dx, -center.dy);
    canvas.drawArc(
      arcRect,
      PetFirmwareBadgeStyle.spinnerStartDegrees * math.pi / 180,
      PetFirmwareBadgeStyle.spinnerSweepDegrees * math.pi / 180,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.glyphTop, palette.glyphBottom],
        ).createShader(arcRect),
    );
    canvas.restore();
  }

  /// 斜扫高光：发现新版本时每个循环扫一次；已是最新只在进场那一下扫一次。
  void _drawGlint(
    Canvas canvas,
    Offset center,
    double outerRadius,
    double s,
    double entryValue,
    double idleValue,
  ) {
    final double progress;
    if (tone == FirmwareStatusBadgeTone.updateAvailable) {
      if (reduceMotion) return;
      if (idleValue < PetFirmwareBadgeStyle.glintWindowStart ||
          idleValue > PetFirmwareBadgeStyle.glintWindowEnd) {
        return;
      }
      progress =
          (idleValue - PetFirmwareBadgeStyle.glintWindowStart) /
          (PetFirmwareBadgeStyle.glintWindowEnd -
              PetFirmwareBadgeStyle.glintWindowStart);
    } else if (tone == FirmwareStatusBadgeTone.upToDate) {
      final raw = (entryValue - 0.12) / 0.55;
      if (raw <= 0 || raw >= 1) return;
      progress = raw;
    } else {
      return;
    }

    final travel = s * PetFirmwareBadgeStyle.glintTravelFactor;
    final band = Rect.fromCenter(
      center: Offset(center.dx - travel / 2 + travel * progress, center.dy),
      width: s * PetFirmwareBadgeStyle.glintBandWidthFactor,
      height: s * PetFirmwareBadgeStyle.glintBandHeightFactor,
    );

    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: outerRadius)),
    );
    canvas.translate(center.dx, center.dy);
    canvas.rotate(PetFirmwareBadgeStyle.glintAngle);
    canvas.translate(-center.dx, -center.dy);
    canvas.drawRect(
      band,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            PetFirmwareBadgeStyle.glintEdge,
            PetFirmwareBadgeStyle.glintHighlight,
            PetFirmwareBadgeStyle.glintEdge,
          ],
        ).createShader(band),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FirmwareBadgePainter oldDelegate) =>
      oldDelegate.tone != tone ||
      oldDelegate.reduceMotion != reduceMotion ||
      oldDelegate.entry != entry ||
      oldDelegate.idle != idle;
}
