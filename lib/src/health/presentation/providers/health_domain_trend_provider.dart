import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/infrastructure_providers.dart';
import '../../data/health_domain_trend_repository.dart';
import '../../domain/health_models.dart';
import '../../domain/health_trend_models.dart';
import 'health_pet_provider.dart';

/// 趋势数据源装配。
///
/// 当前按用户口径先接 mock；正式趋势接口就绪后，只需替换这里的仓库注入。
final healthDomainTrendRepositoryProvider =
    Provider<HealthDomainTrendRepository>(
      (ref) =>
          MockHealthDomainTrendRepository(clock: ref.watch(appClockProvider)),
    );

/// 详情页一次趋势查询的唯一键。
///
/// [periodStart] 是周期起点而不是选中日期：同一周期内点选柱子只改变选中项，
/// 不会重新取数；切 Tab、切上/下一周期或选择其他日期导致周期变化时才刷新。
final class HealthDomainTrendQuery {
  const HealthDomainTrendQuery({
    required this.domain,
    required this.period,
    required this.periodStart,
  });

  final HealthDomain domain;
  final HealthTrendPeriod period;
  final DateTime periodStart;

  @override
  bool operator ==(Object other) {
    return other is HealthDomainTrendQuery &&
        other.domain == domain &&
        other.period == period &&
        other.periodStart == periodStart;
  }

  @override
  int get hashCode => Object.hash(domain, period, periodStart);
}

/// 当前宠物、当前领域、当前周期的趋势点。
final healthDomainTrendProvider = FutureProvider.autoDispose
    .family<HealthDomainTrend, HealthDomainTrendQuery>((ref, query) async {
      final pet = ref.watch(healthPetProvider);
      if (pet == null) {
        return HealthDomainTrend(
          period: query.period,
          anchor: query.periodStart,
          points: const <HealthTrendPoint>[],
          cumulative: false,
        );
      }
      return ref
          .watch(healthDomainTrendRepositoryProvider)
          .fetchTrend(
            petId: pet.petId,
            species: pet.species,
            weightKg: pet.weightKg,
            domain: query.domain,
            period: query.period,
            periodStart: query.periodStart,
          );
    });
