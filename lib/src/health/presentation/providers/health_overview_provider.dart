import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/infrastructure_providers.dart';
import '../../data/health_repository.dart';
import '../../domain/health_models.dart';
import 'health_pet_provider.dart';

/// 健康页数据源装配。
///
/// 当前按用户要求整体走 [MockHealthRepository]；真实后端接口就绪后，
/// 把这里替换成 Remote 实现即可，页面无需改动。
final healthRepositoryProvider = Provider<HealthRepository>(
  (ref) => MockHealthRepository(clock: ref.watch(appClockProvider)),
);

/// 当前宠物的健康概览（mock 后端异步返回）。
///
/// 今日指标、三环 / 花瓣、领域快照与设备可用性都由同一个 mock 数据源提供；
/// 切换宠物时依赖变化会自动取消旧请求并重新加载。
/// 健康摘要走独立的 `healthSummaryProvider`，不从这里派生。
final healthOverviewProvider = FutureProvider.autoDispose<HealthOverview>((
  ref,
) async {
  final pet = ref.watch(healthPetProvider);
  if (pet == null) return HealthOverview.empty;
  return ref
      .watch(healthRepositoryProvider)
      .fetchOverview(
        petId: pet.petId,
        species: pet.species,
        weightKg: pet.weightKg,
      );
});
