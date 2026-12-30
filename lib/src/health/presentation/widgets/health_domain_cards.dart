import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../theme/health_dashboard_tokens.dart';
import '../../../theme/pet_tokens.dart';
import '../../../theme/pet_typography.dart';
import '../../domain/health_models.dart';
import '../health_messages.dart';
import 'health_common.dart';

/// 一张领域卡：有对应设备显示数据，没有对应设备显示该设备的推荐占位。
final class HealthDomainCard extends StatefulWidget {
  const HealthDomainCard({
    required this.domain,
    required this.overview,
    required this.messages,
    required this.onAddDevice,
    required this.onOpenDetails,
    super.key,
  });

  final HealthDomain domain;
  final HealthOverview overview;
  final HealthMessages messages;
  final VoidCallback onAddDevice;
  final VoidCallback onOpenDetails;

  @override
  State<HealthDomainCard> createState() => _HealthDomainCardState();
}

final class _HealthDomainCardState extends State<HealthDomainCard>
    with AutomaticKeepAliveClientMixin {
  /// 卡片区一共八张，保留在树上后，顶部“查看”和摘要“查看详情”都能可靠
  /// 用 GlobalKey 把对应卡片滚进视口，不会因 Sliver 回收而丢失定位目标。
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (widget.overview.showsPromoFor(widget.domain)) {
      return _DevicePromoCard(
        domain: widget.domain,
        messages: widget.messages,
        onTap: widget.onAddDevice,
      );
    }
    return _DomainDataCard(
      domain: widget.domain,
      overview: widget.overview,
      messages: widget.messages,
      onTap: widget.onOpenDetails,
    );
  }
}

final class _DomainDataCard extends StatelessWidget {
  const _DomainDataCard({
    required this.domain,
    required this.overview,
    required this.messages,
    required this.onTap,
  });

  final HealthDomain domain;
  final HealthOverview overview;
  final HealthMessages messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = healthDomainAccent(domain);
    final title = messages.domainTitle(domain);
    final primaryLabel = messages.domainPrimaryLabel(domain);
    final main = _mainValue(domain, overview, messages);
    final stats = _secondaryStats(domain, overview, messages);
    final lastLabel = messages.lastReportLabel(
      _lastReportedAt(domain, overview),
    );
    final semantic = <String>[
      title,
      '$primaryLabel ${main.value}${main.unit}',
      ...stats,
      if (lastLabel.isNotEmpty) lastLabel,
    ].join('，');

    return Semantics(
      container: true,
      button: true,
      excludeSemantics: true,
      label: semantic,
      onTap: onTap,
      child: _HoverLift(
        decoration: BoxDecoration(
          color: HealthDashboardColors.surface,
          borderRadius: BorderRadius.circular(
            HealthDashboardSpacing.domainCardRadius,
          ),
          border: Border.all(
            color: HealthDashboardColors.border.withValues(alpha: 0.7),
          ),
          boxShadow: HealthDashboardColors.homeCardShadowSoft,
        ),
        child: Material(
          color: PetColors.surface.withValues(alpha: 0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PetRadius.card),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(PetRadius.card),
            child: Padding(
              padding: const EdgeInsets.all(
                HealthDashboardSpacing.domainCardPadding,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      HealthDomainBadge(domain: domain),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: PetTypography.cardTitle,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: HealthUnitValue(
                      value: main.value,
                      unit: main.unit,
                      valueStyle: PetTypography.number,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SizedBox(
                          width: HealthDashboardSpacing.domainCardVisualWidth,
                          height: HealthDashboardSpacing.domainCardVisualHeight,
                          child: Center(
                            child: _DomainVisual(
                              domain: domain,
                              overview: overview,
                              color: accent,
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
        ),
      ),
    );
  }
}

final class _DomainVisual extends StatelessWidget {
  const _DomainVisual({
    required this.domain,
    required this.overview,
    required this.color,
  });

  final HealthDomain domain;
  final HealthOverview overview;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return switch (domain) {
      HealthDomain.camera => _VisualStage(
        painter: _CameraSketchPainter(color: color),
      ),
      HealthDomain.gait => SizedBox(
        height: 52,
        width: double.infinity,
        child: CustomPaint(
          painter: _SymmetryPainter(
            percent: overview.gait.symmetryPercent,
            color: color,
          ),
        ),
      ),
      HealthDomain.exercise => _VisualStage(
        painter: _ExerciseSketchPainter(color: color),
      ),
      _ => _IconBlob(icon: healthDomainIcon(domain), color: color),
    };
  }
}

/// 领域卡底部视觉的统一画布，沿用原有的 150×52 视觉区。
final class _VisualStage extends StatelessWidget {
  const _VisualStage({required this.painter});

  final CustomPainter painter;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: CustomPaint(painter: painter),
    );
  }
}

final class _IconBlob extends StatelessWidget {
  const _IconBlob({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 76,
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned(
            left: 2,
            top: 2,
            child: Transform.rotate(
              angle: -0.22,
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ),
          Positioned(
            right: 1,
            bottom: 1,
            child: Transform.rotate(
              angle: 0.3,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.17),
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          Icon(icon, size: PetIconSize.base, color: color),
        ],
      ),
    );
  }
}

/// 摄像头卡底部视觉：手绘取景框、宠物头像与声波。
///
/// 与运动卡的手绘轨迹同一套笔触：马克笔底色、错位复描和轻微不对称的轮廓。
final class _CameraSketchPainter extends CustomPainter {
  const _CameraSketchPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    _drawMarkerWash(canvas, size);
    _drawViewfinderCorners(canvas, size);
    _drawPet(canvas, size);
    _drawRecordingDot(canvas, size);
    _drawSoundWaves(canvas, size);
  }

  void _drawMarkerWash(Canvas canvas, Size size) {
    final wash = Path()
      ..moveTo(size.width * 0.08, size.height * 0.76)
      ..cubicTo(
        size.width * 0.27,
        size.height * 0.88,
        size.width * 0.43,
        size.height * 0.49,
        size.width * 0.62,
        size.height * 0.4,
      )
      ..cubicTo(
        size.width * 0.78,
        size.height * 0.33,
        size.width * 0.86,
        size.height * 0.45,
        size.width * 0.92,
        size.height * 0.28,
      );
    canvas.drawPath(
      wash,
      Paint()
        ..color = color.withValues(alpha: 0.055)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.height * 0.36
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _drawViewfinderCorners(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final corners = <Path>[
      Path()
        ..moveTo(width * 0.079, height * 0.41)
        ..quadraticBezierTo(
          width * 0.073,
          height * 0.23,
          width * 0.132,
          height * 0.244,
        ),
      Path()
        ..moveTo(width * 0.548, height * 0.232)
        ..quadraticBezierTo(
          width * 0.621,
          height * 0.22,
          width * 0.614,
          height * 0.41,
        ),
      Path()
        ..moveTo(width * 0.08, height * 0.62)
        ..quadraticBezierTo(
          width * 0.077,
          height * 0.813,
          width * 0.136,
          height * 0.808,
        ),
      Path()
        ..moveTo(width * 0.548, height * 0.812)
        ..quadraticBezierTo(
          width * 0.62,
          height * 0.82,
          width * 0.613,
          height * 0.62,
        ),
    ];
    for (final corner in corners) {
      _drawSketchPath(canvas, corner, width: 2.2, alpha: 0.7);
    }
  }

  void _drawPet(Canvas canvas, Size size) {
    final headCenter = Offset(size.width * 0.335, size.height * 0.535);
    final headWidth = size.height * 0.48;
    final headHeight = size.height * 0.44;
    for (final direction in <double>[-1, 1]) {
      _drawEar(canvas, headCenter, headWidth, headHeight, direction);
    }
    final head = _headPath(headCenter, headWidth, headHeight);
    canvas.drawPath(head, Paint()..color = PetColors.surface);
    _drawSketchPath(canvas, head, width: 2, alpha: 0.74);
    _drawFace(canvas, headCenter, headWidth, headHeight);
  }

  void _drawEar(
    Canvas canvas,
    Offset headCenter,
    double headWidth,
    double headHeight,
    double direction,
  ) {
    final ear = Path()
      ..addOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: headWidth * 0.31,
          height: headHeight * 0.72,
        ),
      );
    canvas.save();
    canvas.translate(
      headCenter.dx + direction * headWidth * 0.43,
      headCenter.dy + headHeight * 0.03,
    );
    canvas.rotate(direction * 0.42);
    canvas.drawPath(ear, Paint()..color = color.withValues(alpha: 0.12));
    _drawSketchPath(canvas, ear, width: 1.8, alpha: 0.58);
    canvas.restore();
  }

  Path _headPath(Offset center, double width, double height) {
    final cx = center.dx;
    final cy = center.dy;
    final left = cx - width * 0.46;
    return Path()
      ..moveTo(left, cy + height * 0.02)
      ..cubicTo(
        cx - width * 0.5,
        cy - height * 0.34,
        cx - width * 0.3,
        cy - height * 0.55,
        cx + width * 0.01,
        cy - height * 0.52,
      )
      ..cubicTo(
        cx + width * 0.31,
        cy - height * 0.56,
        cx + width * 0.51,
        cy - height * 0.34,
        cx + width * 0.48,
        cy + height * 0.02,
      )
      ..cubicTo(
        cx + width * 0.5,
        cy + height * 0.36,
        cx + width * 0.28,
        cy + height * 0.52,
        cx,
        cy + height * 0.5,
      )
      ..cubicTo(
        cx - width * 0.29,
        cy + height * 0.52,
        cx - width * 0.49,
        cy + height * 0.33,
        left,
        cy + height * 0.02,
      )
      ..close();
  }

  void _drawFace(Canvas canvas, Offset center, double width, double height) {
    final cx = center.dx;
    final cy = center.dy;
    final ink = Paint()..color = color.withValues(alpha: 0.76);
    for (final direction in <double>[-1, 1]) {
      canvas.drawCircle(
        Offset(cx + direction * width * 0.18, cy - height * 0.07),
        height * 0.064,
        ink,
      );
    }
    final nose = Path()
      ..moveTo(cx - 2.2, cy + 1.6)
      ..quadraticBezierTo(cx, cy + 1.2, cx + 2.2, cy + 1.6)
      ..quadraticBezierTo(cx + 0.8, cy + 3.8, cx, cy + 4)
      ..quadraticBezierTo(cx - 0.8, cy + 3.8, cx - 2.2, cy + 1.6)
      ..close();
    canvas.drawPath(nose, ink);
    final mouth = Path()
      ..moveTo(cx, cy + 4)
      ..quadraticBezierTo(cx - 0.6, cy + 5.9, cx - 2.4, cy + 4.9)
      ..moveTo(cx, cy + 4)
      ..quadraticBezierTo(cx + 0.6, cy + 5.9, cx + 2.4, cy + 4.9);
    canvas.drawPath(
      mouth,
      Paint()
        ..color = color.withValues(alpha: 0.52)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawRecordingDot(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.51, size.height * 0.35);
    canvas.drawCircle(
      center,
      size.height * 0.046,
      Paint()..color = color.withValues(alpha: 0.74),
    );
    _drawSketchPath(
      canvas,
      Path()
        ..addOval(Rect.fromCircle(center: center, radius: size.height * 0.095)),
      width: 1.6,
      alpha: 0.4,
    );
  }

  void _drawSoundWaves(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.68, size.height * 0.54);
    for (var index = 0; index < 3; index++) {
      final arc = Rect.fromCircle(
        center: center + Offset(index * 0.7, index * 0.3),
        radius: size.height * (0.2 + index * 0.125),
      );
      _drawSketchArc(
        canvas,
        arc,
        -0.58 - index * 0.03,
        1.12 - index * 0.07,
        width: 2.1 - index * 0.15,
        alpha: 0.58 - index * 0.13,
      );
    }
  }

  void _drawSketchPath(
    Canvas canvas,
    Path path, {
    required double width,
    required double alpha,
  }) {
    canvas.save();
    canvas.translate(0.7, 0.6);
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: alpha * 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _drawSketchArc(
    Canvas canvas,
    Rect rect,
    double startAngle,
    double sweepAngle, {
    required double width,
    required double alpha,
  }) {
    canvas.save();
    canvas.translate(0.6, 0.5);
    canvas.drawArc(
      rect,
      startAngle + 0.03,
      sweepAngle - 0.04,
      false,
      Paint()
        ..color = color.withValues(alpha: alpha * 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
    canvas.drawArc(
      rect,
      startAngle,
      sweepAngle,
      false,
      Paint()
        ..color = color.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _CameraSketchPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

/// 运动卡底部视觉：手绘轨迹、爪印和终点旗。
///
/// 标题旁仍是路线图标，但这里是完整的小场景，不再复用同一个字形。
final class _ExerciseSketchPainter extends CustomPainter {
  const _ExerciseSketchPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final trail = _trailPath(size);
    final metrics = trail.computeMetrics().toList(growable: false);

    canvas.drawPath(
      trail,
      Paint()
        ..color = color.withValues(alpha: 0.06)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.height * 0.38
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    canvas.save();
    canvas.translate(size.width * 0.006, size.height * 0.018);
    canvas.drawPath(
      trail,
      Paint()
        ..color = color.withValues(alpha: 0.2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();

    final dashes = Paint()
      ..color = color.withValues(alpha: 0.76)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final metric in metrics) {
      _drawSketchDashes(canvas, metric, dashes);
    }

    if (metrics.isNotEmpty) {
      final metric = metrics.first;
      final start = metric.getTangentForOffset(0)?.position;
      if (start != null) {
        final radius = size.height * 0.08;
        canvas.drawCircle(
          start,
          radius,
          Paint()..color = color.withValues(alpha: 0.12),
        );
        canvas.drawCircle(
          start,
          radius,
          Paint()
            ..color = color.withValues(alpha: 0.76)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }

      for (final step in <({double progress, double side})>[
        (progress: 0.36, side: -1),
        (progress: 0.68, side: 1),
      ]) {
        final tangent = metric.getTangentForOffset(
          metric.length * step.progress,
        );
        if (tangent == null) continue;
        final normal = Offset(-tangent.vector.dy, tangent.vector.dx);
        final center =
            tangent.position + normal * (size.height * 0.16 * step.side);
        _drawPaw(
          canvas,
          center,
          math.atan2(tangent.vector.dy, tangent.vector.dx) +
              math.pi / 2 +
              step.side * 0.08,
          size,
        );
      }
    }

    _drawFlag(canvas, size);
  }

  Path _trailPath(Size size) {
    final width = size.width;
    final height = size.height;
    return Path()
      ..moveTo(width * 0.08, height * 0.78)
      ..cubicTo(
        width * 0.17,
        height * 0.82,
        width * 0.21,
        height * 0.51,
        width * 0.3,
        height * 0.48,
      )
      ..cubicTo(
        width * 0.38,
        height * 0.45,
        width * 0.4,
        height * 0.7,
        width * 0.49,
        height * 0.71,
      )
      ..cubicTo(
        width * 0.58,
        height * 0.72,
        width * 0.61,
        height * 0.43,
        width * 0.68,
        height * 0.4,
      )
      ..cubicTo(
        width * 0.76,
        height * 0.37,
        width * 0.78,
        height * 0.57,
        width * 0.84,
        height * 0.55,
      )
      ..cubicTo(
        width * 0.86,
        height * 0.54,
        width * 0.87,
        height * 0.6,
        width * 0.875,
        height * 0.575,
      );
  }

  void _drawSketchDashes(Canvas canvas, PathMetric metric, Paint paint) {
    const dashLengths = <double>[9, 6, 10, 6];
    const gapLengths = <double>[5, 4, 5, 4];
    var cursor = 0.0;
    var index = 0;
    while (cursor < metric.length) {
      final end = math.min(
        cursor + dashLengths[index % dashLengths.length],
        metric.length,
      );
      if (end > cursor) {
        canvas.drawPath(metric.extractPath(cursor, end), paint);
      }
      cursor = end + gapLengths[index % dashLengths.length];
      index++;
    }
  }

  void _drawFlag(Canvas canvas, Size size) {
    final baseX = size.width * 0.875;
    final baseY = size.height * 0.58;
    final topY = size.height * 0.12;
    final pole = Path()
      ..moveTo(baseX, baseY)
      ..quadraticBezierTo(baseX + 1.5, size.height * 0.34, baseX + 0.8, topY);
    canvas.drawPath(
      pole,
      Paint()
        ..color = color.withValues(alpha: 0.78)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
    final flag = Path()
      ..moveTo(baseX + 0.8, topY)
      ..cubicTo(
        baseX + 4.5,
        topY - 1.8,
        baseX + 8.8,
        topY + 2.7,
        baseX + 13.2,
        topY + 2.2,
      )
      ..cubicTo(
        baseX + 10.2,
        topY + 5.5,
        baseX + 6.1,
        topY + 7,
        baseX + 1.3,
        topY + 6.8,
      )
      ..close();
    canvas.drawPath(flag, Paint()..color = color.withValues(alpha: 0.16));
    canvas.drawPath(
      flag,
      Paint()
        ..color = color.withValues(alpha: 0.74)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _drawPaw(Canvas canvas, Offset center, double rotation, Size size) {
    final height = size.height;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    final pawPaint = Paint()..color = color.withValues(alpha: 0.46);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, height * 0.035),
        width: height * 0.14,
        height: height * 0.108,
      ),
      pawPaint,
    );
    final toeRadius = height * 0.029;
    final toeY = -height * 0.05;
    final toeSpread = height * 0.069;
    for (final offset in <Offset>[
      Offset(-toeSpread, toeY + height * 0.012),
      Offset(-toeSpread * 0.4, toeY - height * 0.026),
      Offset(toeSpread * 0.4, toeY - height * 0.026),
      Offset(toeSpread, toeY + height * 0.012),
    ]) {
      canvas.drawCircle(offset, toeRadius, pawPaint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ExerciseSketchPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

final class _SymmetryPainter extends CustomPainter {
  const _SymmetryPainter({required this.percent, required this.color});

  final int percent;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final trackPaint = Paint()
      ..color = color.withValues(alpha: 0.13)
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    final progressPaint = Paint()
      ..color = color
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    final half = size.width * 0.4;
    canvas.drawLine(
      center - Offset(half, 0),
      center + Offset(half, 0),
      trackPaint,
    );
    final ratio = (percent.clamp(0, 100) / 100).toDouble();
    if (ratio <= 0) return;
    canvas.drawLine(
      center - Offset(half * ratio, 0),
      center + Offset(half * ratio, 0),
      progressPaint,
    );
    canvas.drawCircle(center, 6, Paint()..color = PetColors.surface);
    canvas.drawCircle(center, 3, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SymmetryPainter oldDelegate) {
    return oldDelegate.percent != percent || oldDelegate.color != color;
  }
}

final class _DevicePromoCard extends StatelessWidget {
  const _DevicePromoCard({
    required this.domain,
    required this.messages,
    required this.onTap,
  });

  final HealthDomain domain;
  final HealthMessages messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = healthDomainAccent(domain);
    final icon = domain == HealthDomain.weight
        ? LucideIcons.bed
        : healthDomainIcon(domain);
    final title = messages.promoTitleFor(domain);
    final body = messages.promoBodyFor(domain);
    return _HoverLift(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(
          HealthDashboardSpacing.domainCardRadius,
        ),
        boxShadow: HealthDashboardColors.homeCardShadowSoft,
      ),
      child: Material(
        color: HealthDashboardColors.surface,
        borderRadius: BorderRadius.circular(
          HealthDashboardSpacing.domainCardRadius,
        ),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          button: true,
          excludeSemantics: true,
          label: '$title，$body，${messages.addDevice}',
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  HealthDashboardColors.surface,
                  accent.withValues(alpha: 0.09),
                ],
              ),
              borderRadius: BorderRadius.circular(
                HealthDashboardSpacing.domainCardRadius,
              ),
              border: Border.all(color: accent.withValues(alpha: 0.16)),
            ),
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(
                  HealthDashboardSpacing.domainCardPadding,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      height: 46,
                      child: Center(
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.13),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, size: 24, color: accent),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: PetTypography.cardTitle,
                    ),
                    const SizedBox(height: 2),
                    Expanded(
                      child: Text(
                        body,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: PetTypography.caption.copyWith(
                          color: PetColors.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            messages.addDevice,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PetTypography.caption.copyWith(
                              color: HealthDashboardColors.actionText,
                              fontWeight: PetTextWeight.medium,
                            ),
                          ),
                        ),
                        const Icon(
                          LucideIcons.chevronRight,
                          size: PetIconSize.inline,
                          color: HealthDashboardColors.actionText,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 卡片悬停上浮：外层命中区域固定，内层卡片上浮并换用更大的浮起阴影。
///
/// 过渡全部交给隐式动画（等价于 CSS transition），内容不依赖动画初始化，任何
/// 时刻都直接可见。系统开启「减少动态」时照样上浮、影子加深，但不做过渡。
/// 悬停只响应能产生 hover 的指针设备；键盘焦点落在内部可聚焦控件（如推荐卡片
/// 的 InkWell）时也上浮，数据卡本身不可聚焦，不会新增焦点停靠点。
final class _HoverLift extends StatefulWidget {
  const _HoverLift({required this.decoration, required this.child});

  final BoxDecoration decoration;
  final Widget child;

  @override
  State<_HoverLift> createState() => _HoverLiftState();
}

final class _HoverLiftState extends State<_HoverLift> {
  final FocusNode _subtreeFocus = FocusNode(
    debugLabel: 'health-domain-card-hover-lift',
    canRequestFocus: false,
    skipTraversal: true,
  );

  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _subtreeFocus.addListener(_handleFocusChanged);
    FocusManager.instance.addHighlightModeListener(_handleHighlightModeChanged);
  }

  @override
  void dispose() {
    _subtreeFocus.removeListener(_handleFocusChanged);
    FocusManager.instance.removeHighlightModeListener(
      _handleHighlightModeChanged,
    );
    _subtreeFocus.dispose();
    super.dispose();
  }

  void _handleFocusChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _handleHighlightModeChanged(FocusHighlightMode mode) {
    if (!mounted || !_subtreeFocus.hasFocus) return;
    setState(() {});
  }

  void _setHovered(bool value) {
    if (_hovered == value) return;
    setState(() => _hovered = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final keyboardFocused =
        _subtreeFocus.hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    final lifted = _hovered || keyboardFocused;
    return MouseRegion(
      onEnter: (_) => _setHovered(true),
      onExit: (_) => _setHovered(false),
      child: Focus(
        focusNode: _subtreeFocus,
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : PetMotion.hoverLiftDuration,
          curve: PetMotion.hoverLiftCurve,
          transform: Matrix4.translationValues(
            0,
            lifted ? -PetMotion.hoverLiftDistance : 0,
            0,
          ),
          decoration: lifted
              ? widget.decoration.copyWith(boxShadow: PetShadows.hoverLift)
              : widget.decoration,
          child: widget.child,
        ),
      ),
    );
  }
}

({String value, String unit}) _mainValue(
  HealthDomain domain,
  HealthOverview overview,
  HealthMessages messages,
) {
  final data = switch (domain) {
    HealthDomain.exercise => (
      messages.formatDistance(overview.exercise.distanceKm),
      messages.kmUnit,
    ),
    HealthDomain.feeding => (
      messages.formatFood(overview.feeding.foodGrams),
      messages.gramUnit,
    ),
    HealthDomain.sleep => (
      messages.formatDuration(overview.sleep.durationMinutes),
      '',
    ),
    HealthDomain.weight => (
      messages.formatWeight(overview.weight.weightKg),
      messages.kgUnit,
    ),
    HealthDomain.temperature => (
      messages.formatTemperature(overview.temperature.celsius),
      messages.celsiusUnit,
    ),
    HealthDomain.toilet => ('${overview.toilet.boxUses}', messages.countUnit),
    HealthDomain.camera => (
      '${overview.camera.vocalizations}',
      messages.countUnit,
    ),
    HealthDomain.gait => (
      '${overview.gait.symmetryPercent}',
      messages.percentUnit,
    ),
  };
  return (value: data.$1, unit: data.$2);
}

List<String> _secondaryStats(
  HealthDomain domain,
  HealthOverview overview,
  HealthMessages messages,
) {
  return switch (domain) {
    HealthDomain.exercise => <String>[
      '${messages.shortSteps} ${messages.formatInt(overview.exercise.steps)}',
      '${messages.shortActive} ${messages.formatDuration(overview.exercise.activeMinutes)}',
      '${messages.shortCalories} ${messages.formatFood(overview.exercise.calories)}${messages.kcalUnit}',
    ],
    HealthDomain.feeding => <String>[
      '${messages.shortMeals} ${overview.feeding.mealCount}${messages.countUnit}',
      '${messages.shortSpeed} ${messages.formatSpeed(overview.feeding.speedGramsPerMinute)}${messages.speedUnit}',
      '${messages.waterIntake} ${overview.feeding.waterMl}${messages.milliliterUnit}',
    ],
    HealthDomain.sleep => <String>[
      '${messages.shortAwakenings} ${overview.sleep.awakenings}${messages.countUnit}',
    ],
    HealthDomain.toilet => <String>[
      '${messages.shortDwell} ${messages.formatDuration(overview.toilet.dwellMinutes)}',
      '${messages.shortUrine} ${overview.toilet.urineClumps}${messages.clumpUnit}',
      '${messages.shortBowel} ${overview.toilet.bowelMovements}${messages.countUnit}',
    ],
    HealthDomain.camera => <String>[
      '${messages.shortScratch} ${messages.formatDuration(overview.camera.scratchingMinutes)}',
      '${messages.shortVomit} ${overview.camera.vomitingCount}${messages.countUnit}',
      '${messages.shortSoftStool} ${overview.camera.softStoolCount}${messages.countUnit}',
    ],
    HealthDomain.weight ||
    HealthDomain.temperature ||
    HealthDomain.gait => const <String>[],
  };
}

DateTime? _lastReportedAt(HealthDomain domain, HealthOverview overview) =>
    switch (domain) {
      HealthDomain.exercise => overview.exercise.lastReportedAt,
      HealthDomain.feeding => overview.feeding.lastReportedAt,
      HealthDomain.sleep => overview.sleep.lastReportedAt,
      HealthDomain.weight => overview.weight.lastReportedAt,
      HealthDomain.temperature => overview.temperature.lastReportedAt,
      HealthDomain.toilet => overview.toilet.lastReportedAt,
      HealthDomain.camera => overview.camera.lastReportedAt,
      HealthDomain.gait => overview.gait.lastReportedAt,
    };
