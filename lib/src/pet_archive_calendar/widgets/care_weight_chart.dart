import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/pet_archive_calendar_tokens.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import '../care_archive_messages.dart';
import '../care_archive_models.dart';

/// 体重折线图：列表与图表使用同一份已完成体重记录（按日期升序传入）。
class CareWeightChart extends StatelessWidget {
  const CareWeightChart({
    required this.entries,
    required this.messages,
    super.key,
  });

  final List<CareEntry> entries;
  final PetArchiveCalendarMessages messages;

  @override
  Widget build(BuildContext context) {
    final points = <_WeightPoint>[];
    for (final entry in entries) {
      final value = entry.details.weightKg;
      final date = entry.actualDate ?? entry.plannedDate;
      if (value == null || date == null) continue;
      points.add(_WeightPoint(date: date, value: value));
    }
    if (points.length < 2) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          vertical: PetArchiveCalendarStyle.blockGap,
        ),
        child: Text(
          messages.weightChartEmpty,
          textAlign: TextAlign.center,
          style: PetTypography.caption,
        ),
      );
    }
    final description = points
        .map(
          (point) =>
              '${messages.dateShortWithYear(point.date)} ${point.value.toStringAsFixed(1)} kg',
        )
        .join('，');
    return Semantics(
      image: true,
      label: '${messages.weightChartSemantic}：$description',
      child: SizedBox(
        height: PetArchiveCalendarStyle.chartHeight,
        child: CustomPaint(
          painter: _CareWeightChartPainter(
            points: points,
            lineColor: PetColors.coral,
            gridColor: PetColors.surfaceBorder,
            fillColor: PetColors.coral.withValues(alpha: 0.08),
          ),
        ),
      ),
    );
  }
}

final class _WeightPoint {
  const _WeightPoint({required this.date, required this.value});

  final DateTime date;
  final double value;
}

final class _CareWeightChartPainter extends CustomPainter {
  _CareWeightChartPainter({
    required this.points,
    required this.lineColor,
    required this.gridColor,
    required this.fillColor,
  });

  final List<_WeightPoint> points;
  final Color lineColor;
  final Color gridColor;
  final Color fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2 || size.width <= 0 || size.height <= 0) return;
    const left = PetSpacing.s2;
    const right = PetSpacing.s2;
    const top = PetSpacing.s3;
    const bottom = PetSpacing.s3;
    final chartWidth = math.max(1.0, size.width - left - right);
    final chartHeight = math.max(1.0, size.height - top - bottom);
    var minValue = points.first.value;
    var maxValue = points.first.value;
    for (final point in points) {
      minValue = math.min(minValue, point.value);
      maxValue = math.max(maxValue, point.value);
    }
    final span = maxValue - minValue == 0 ? 1.0 : maxValue - minValue;
    final rangeTop = maxValue + span * 0.15;
    final rangeBottom = minValue - span * 0.15;
    final range = rangeTop - rangeBottom == 0 ? 1.0 : rangeTop - rangeBottom;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = PetArchiveCalendarStyle.borderWidth;
    for (var index = 0; index < 3; index++) {
      final y = top + chartHeight * index / 2;
      canvas.drawLine(
        Offset(left, y),
        Offset(size.width - right, y),
        gridPaint,
      );
    }

    final offsets = <Offset>[];
    for (var index = 0; index < points.length; index++) {
      final x = left + chartWidth * index / (points.length - 1);
      final normalized = (points[index].value - rangeBottom) / range;
      final y = top + chartHeight * (1 - normalized);
      offsets.add(Offset(x, y));
    }

    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = PetArchiveCalendarStyle.chartLineWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (var index = 1; index < offsets.length; index++) {
      path.lineTo(offsets[index].dx, offsets[index].dy);
    }
    final area = Path.from(path)
      ..lineTo(offsets.last.dx, top + chartHeight)
      ..lineTo(offsets.first.dx, top + chartHeight)
      ..close();
    canvas.drawPath(area, Paint()..color = fillColor);
    canvas.drawPath(path, linePaint);

    final dotPaint = Paint()..color = lineColor;
    for (final offset in offsets) {
      canvas.drawCircle(offset, PetArchiveCalendarStyle.chartDot, dotPaint);
      canvas.drawCircle(
        offset,
        PetArchiveCalendarStyle.chartDot / 2,
        Paint()..color = PetColors.surface,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CareWeightChartPainter oldDelegate) {
    if (oldDelegate.lineColor != lineColor ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.points.length != points.length) {
      return true;
    }
    for (var index = 0; index < points.length; index++) {
      if (oldDelegate.points[index].date != points[index].date ||
          oldDelegate.points[index].value != points[index].value) {
        return true;
      }
    }
    return false;
  }
}
