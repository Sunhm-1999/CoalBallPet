import 'package:flutter/material.dart';

import '../../domain/entities/daily_metrics.dart';
import '../../domain/services/breed_standard_resolver.dart';
import 'metric_detail_overview_page.dart';

/// 指标详情的入口：统一走「摘要 / 趋势」两签。
class MetricDetailPage extends StatelessWidget {
  const MetricDetailPage({
    super.key,
    required this.metric,
    required this.query,
    this.petName,
  });

  final HealthMetric metric;
  final BreedStandardQuery query;
  final String? petName;

  @override
  Widget build(BuildContext context) {
    return MetricDetailOverviewPage(
      metric: metric,
      query: query,
      petName: petName,
    );
  }
}
