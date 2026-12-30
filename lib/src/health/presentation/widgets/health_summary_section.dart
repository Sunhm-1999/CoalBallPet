import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../theme/health_dashboard_tokens.dart';
import '../../../theme/pet_tokens.dart';
import '../../../theme/pet_typography.dart';
import '../../domain/health_models.dart';
import '../../domain/health_summary_models.dart';
import '../health_messages.dart';
import 'health_common.dart';

/// 健康摘要：按周期日均可比指标展示环比变化。
///
/// 数据来自独立的 `healthSummaryProvider`，不使用今日概览，也没有“今日”口径；
/// 周期由接口返回（上周 / 上月 / 去年同期），这里只把变化翻译成事实句，
/// 不做正常 / 关注 / 异常判断。
final class HealthSummarySection extends StatelessWidget {
  const HealthSummarySection({
    required this.summary,
    required this.hasError,
    required this.petName,
    required this.messages,
    required this.onRetry,
    required this.onViewDetails,
    super.key,
  });

  final HealthSummary? summary;
  final bool hasError;
  final String petName;
  final HealthMessages messages;
  final VoidCallback onRetry;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        HealthSectionTitle(
          title: messages.healthSummary,
          trailing: Semantics(
            button: true,
            excludeSemantics: true,
            label: '${messages.viewDetails}，${messages.healthSummary}',
            child: Material(
              color: PetColors.surface.withValues(alpha: 0),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onViewDetails,
                child: SizedBox(
                  height: 44,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        messages.viewDetails,
                        style: PetTypography.caption.copyWith(
                          color: PetColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        LucideIcons.chevronRight,
                        size: PetIconSize.inline,
                        color: PetColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: PetSpacing.s2),
        Container(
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
          padding: const EdgeInsets.all(PetSpacing.s4),
          child: _buildBody(),
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (hasError) {
      return _SummaryError(messages: messages, onRetry: onRetry);
    }
    final summary = this.summary;
    if (summary == null) {
      return _SummaryLoading(messages: messages);
    }
    if (summary.metrics.isEmpty) {
      return _SummaryEmpty(messages: messages);
    }
    return _SummaryContent(
      summary: summary,
      petName: petName,
      messages: messages,
    );
  }
}

final class _SummaryContent extends StatelessWidget {
  const _SummaryContent({
    required this.summary,
    required this.petName,
    required this.messages,
  });

  final HealthSummary summary;
  final String petName;
  final HealthMessages messages;

  @override
  Widget build(BuildContext context) {
    final period = summary.period;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          messages.summaryIntro(petName),
          style: PetTypography.body.copyWith(color: PetColors.textSecondary),
        ),
        const SizedBox(height: PetSpacing.s3),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: <Widget>[
                        Text(
                          messages.summaryChangeCountValue,
                          style: PetTypography.display.copyWith(
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          messages.summaryChangeCountUnit,
                          style: PetTypography.body.copyWith(
                            color: PetColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    messages.summaryAttentionLabel,
                    style: PetTypography.caption.copyWith(
                      color: PetColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: PetSpacing.s3),
            const _SummaryVitalityIcon(),
          ],
        ),
        const SizedBox(height: PetSpacing.s3),
        for (var i = 0; i < summary.metrics.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: PetSpacing.s1),
          _SummaryMetricRow(
            metric: summary.metrics[i],
            period: period,
            messages: messages,
          ),
        ],
      ],
    );
  }
}

final class _SummaryMetricRow extends StatelessWidget {
  const _SummaryMetricRow({
    required this.metric,
    required this.period,
    required this.messages,
  });

  final HealthSummaryMetric metric;
  final HealthSummaryPeriod period;
  final HealthMessages messages;

  @override
  Widget build(BuildContext context) {
    final comparison = messages.summaryMetricComparison(metric, period);
    final change = metric.changePercent;
    final trend = messages.summaryTrend(change);
    final IconData trendIcon;
    if (change == null || change.abs() < 0.05) {
      trendIcon = LucideIcons.minus;
    } else if (change > 0) {
      trendIcon = LucideIcons.arrowUp;
    } else {
      trendIcon = LucideIcons.arrowDown;
    }

    return Semantics(
      container: true,
      excludeSemantics: true,
      label: comparison,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: <Widget>[
            HealthDomainBadge(
              domain: _domainFor(metric.kind),
              icon: _metricIconFor(metric.kind),
              accent: _metricAccentFor(metric.kind),
              size: 28,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                comparison,
                style: PetTypography.body.copyWith(
                  color: PetColors.text,
                  fontWeight: PetTextWeight.medium,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ),
            const SizedBox(width: PetSpacing.s2),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: PetSpacing.s2,
                vertical: PetSpacing.s1,
              ),
              decoration: BoxDecoration(
                color: PetColors.surfaceMuted,
                borderRadius: BorderRadius.circular(
                  HealthDashboardSpacing.radiusFull,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    trendIcon,
                    size: PetIconSize.inline,
                    color: PetColors.textSecondary,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    trend,
                    style: PetTypography.caption.copyWith(
                      color: PetColors.textSecondary,
                      fontWeight: PetTextWeight.medium,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

HealthDomain _domainFor(HealthSummaryMetricKind kind) => switch (kind) {
  HealthSummaryMetricKind.activeMinutes ||
  HealthSummaryMetricKind.steps => HealthDomain.exercise,
  HealthSummaryMetricKind.foodGrams ||
  HealthSummaryMetricKind.waterMl => HealthDomain.feeding,
  HealthSummaryMetricKind.sleepMinutes => HealthDomain.sleep,
};

IconData _metricIconFor(HealthSummaryMetricKind kind) => switch (kind) {
  HealthSummaryMetricKind.activeMinutes => LucideIcons.timer,
  HealthSummaryMetricKind.steps => LucideIcons.footprints,
  HealthSummaryMetricKind.foodGrams => LucideIcons.utensils,
  HealthSummaryMetricKind.waterMl => LucideIcons.droplets,
  HealthSummaryMetricKind.sleepMinutes => LucideIcons.moonStar,
};

Color _metricAccentFor(HealthSummaryMetricKind kind) => switch (kind) {
  HealthSummaryMetricKind.activeMinutes => HealthDashboardColors.move,
  HealthSummaryMetricKind.steps => PetColors.iconFaceGreen,
  HealthSummaryMetricKind.foodGrams => HealthDashboardColors.feeding,
  HealthSummaryMetricKind.waterMl => HealthDashboardColors.water,
  HealthSummaryMetricKind.sleepMinutes => HealthDashboardColors.sleep,
};

final class _SummaryLoading extends StatelessWidget {
  const _SummaryLoading({required this.messages});

  final HealthMessages messages;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: messages.summaryLoading,
      child: SizedBox(
        height: 140,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox(
                width: PetSpacing.s6,
                height: PetSpacing.s6,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: HealthDashboardColors.move,
                ),
              ),
              const SizedBox(height: PetSpacing.s2),
              Text(
                messages.summaryLoading,
                style: PetTypography.caption.copyWith(
                  color: PetColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _SummaryError extends StatelessWidget {
  const _SummaryError({required this.messages, required this.onRetry});

  final HealthMessages messages;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Icon(
              LucideIcons.cloudOff,
              size: PetSpacing.s5,
              color: PetColors.textSecondary,
            ),
            const SizedBox(width: PetSpacing.s2),
            Expanded(
              child: Text(
                messages.summaryLoadFailed,
                style: PetTypography.body.copyWith(
                  color: PetColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: PetSpacing.s1),
        SizedBox(
          height: 44,
          child: TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(LucideIcons.refreshCw, size: 16),
            label: Text(messages.retry),
          ),
        ),
      ],
    );
  }
}

final class _SummaryEmpty extends StatelessWidget {
  const _SummaryEmpty({required this.messages});

  final HealthMessages messages;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: messages.summaryEmpty,
      child: Row(
        children: <Widget>[
          const Icon(
            LucideIcons.history,
            size: PetSpacing.s5,
            color: PetColors.textSecondary,
          ),
          const SizedBox(width: PetSpacing.s2),
          Expanded(
            child: Text(
              messages.summaryEmpty,
              style: PetTypography.body.copyWith(
                color: PetColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

final class _SummaryVitalityIcon extends StatelessWidget {
  const _SummaryVitalityIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 56,
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: healthSoftTint(PetColors.iconFaceGreen),
        shape: BoxShape.circle,
      ),
      child: const SizedBox.square(
        dimension: PetIconSize.large,
        child: CustomPaint(painter: _CloverPainter()),
      ),
    );
  }
}

final class _CloverPainter extends CustomPainter {
  const _CloverPainter();

  /// 用户提供的三叶草 SVG 外轮廓；去掉内部留白后作为实心图标绘制。
  static final Path _cloverPath = _buildCloverPath();

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = _cloverPath.getBounds();
    final scale = math.min(
      size.width / bounds.width,
      size.height / bounds.height,
    );
    canvas.save();
    canvas.translate(
      (size.width - bounds.width * scale) / 2 - bounds.left * scale,
      (size.height - bounds.height * scale) / 2 - bounds.top * scale,
    );
    canvas.scale(scale);
    canvas.drawPath(
      _cloverPath,
      Paint()
        ..color = PetColors.iconFaceGreen
        ..style = PaintingStyle.fill,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CloverPainter oldDelegate) => false;
}

Path _buildCloverPath() {
  return Path()
    ..moveTo(227.508, 114.1)
    ..cubicTo(213.806, 118.096, 203.872, 126.66, 197.478, 139.905)
    ..cubicTo(194.167, 146.756, 193.939, 148.241, 193.939, 159.316)
    ..cubicTo(193.939, 168.908, 194.509, 172.904, 196.679, 179.298)
    ..cubicTo(201.931, 194.827, 218.374, 224.857, 232.304, 244.04)
    ..cubicTo(235.387, 248.265, 237.899, 252.033, 237.899, 252.261)
    ..cubicTo(237.899, 252.946, 235.958, 252.261, 212.779, 244.383)
    ..cubicTo(202.388, 240.843, 186.973, 236.047, 178.524, 233.764)
    ..cubicTo(164.708, 229.996, 161.625, 229.653, 148.836, 229.539)
    ..cubicTo(134.449, 229.539, 134.449, 229.539, 125.771, 233.878)
    ..cubicTo(101.907, 245.639, 92.887, 274.413, 106.132, 296.907)
    ..cubicTo(109.443, 302.73, 116.522, 309.353, 121.889, 311.979)
    ..cubicTo(125.771, 313.806, 125.771, 313.806, 124.173, 317.688)
    ..cubicTo(112.754, 344.864, 134.107, 376.492, 164.936, 378.319)
    ..cubicTo(184.347, 379.461, 200.447, 371.468, 216.433, 352.628)
    ..cubicTo(224.083, 343.608, 236.529, 324.882, 243.837, 311.522)
    ..cubicTo(247.034, 305.471, 250.002, 301.132, 250.231, 301.817)
    ..cubicTo(250.459, 302.616, 249.774, 307.183, 248.746, 312.093)
    ..cubicTo(243.494, 335.729, 229.792, 362.905, 213.007, 383.001)
    ..cubicTo(206.042, 391.222, 204.558, 394.99, 207.298, 397.73)
    ..cubicTo(208.097, 398.53, 210.038, 399.101, 211.865, 399.101)
    ..cubicTo(214.263, 399.101, 216.433, 397.388, 221.799, 391.222)
    ..cubicTo(238.927, 371.354, 251.373, 347.376, 258.452, 320.999)
    ..lineTo(261.421, 309.695)
    ..lineTo(267.472, 327.28)
    ..cubicTo(282.545, 371.24, 295.447, 388.596, 318.284, 395.104)
    ..cubicTo(332.328, 399.215, 350.141, 395.447, 361.559, 386.084)
    ..cubicTo(373.092, 376.721, 377.887, 366.444, 377.659, 351.372)
    ..cubicTo(377.431, 342.123, 377.545, 342.009, 380.514, 341.21)
    ..cubicTo(390.219, 338.926, 402.208, 329.449, 406.89, 320.429)
    ..cubicTo(411.457, 311.522, 412.942, 302.844, 411.457, 293.71)
    ..cubicTo(408.26, 272.7, 394.672, 258.541, 373.092, 253.403)
    ..cubicTo(359.618, 250.206, 320.339, 251.348, 287.797, 255.915)
    ..lineTo(283.001, 256.6)
    ..lineTo(287.112, 252.718)
    ..cubicTo(289.396, 250.663, 297.959, 242.784, 306.18, 235.362)
    ..cubicTo(322.28, 220.747, 335.525, 206.131, 341.463, 196.654)
    ..cubicTo(353.681, 177.129, 352.31, 153.265, 338.037, 137.051)
    ..cubicTo(329.36, 127.117, 313.945, 120.837, 301.156, 121.979)
    ..cubicTo(292.935, 122.778, 283.23, 126.203, 279.462, 129.743)
    ..lineTo(276.835, 132.141)
    ..lineTo(270.555, 125.747)
    ..cubicTo(262.106, 116.954, 254.227, 113.529, 242.124, 112.958)
    ..cubicTo(236.415, 112.73, 230.705, 113.186, 227.508, 114.1)
    ..close();
}
