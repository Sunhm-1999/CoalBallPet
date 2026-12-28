import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/infrastructure_providers.dart';
import '../../data/health_summary_repository.dart';
import '../../domain/health_summary_models.dart';
import 'health_pet_provider.dart';

/// 健康摘要数据源装配。
///
/// 与 [healthRepositoryProvider] 分开，方便正式接口就绪后单独替换；
/// 当前按用户要求走独立的 [MockHealthSummaryRepository]。
final healthSummaryRepositoryProvider = Provider<HealthSummaryRepository>(
  (ref) => MockHealthSummaryRepository(clock: ref.watch(appClockProvider)),
);

/// 当前宠物的周期健康摘要（独立 mock 接口）。
///
/// 以宠物档案的创建时间作为 mock 的数据历史起点：正式接口可由服务端按账号 /
/// 宠物数据历史返回周期，客户端只负责展示接口给出的 [HealthSummary.period]。
final healthSummaryProvider = FutureProvider.autoDispose<HealthSummary>((
  ref,
) async {
  final pet = ref.watch(healthPetProvider);
  if (pet == null) return HealthSummary.empty;
  return ref
      .watch(healthSummaryRepositoryProvider)
      .fetchSummary(
        petId: pet.petId,
        species: pet.species,
        historyStartedAt: pet.createdAt,
      );
});
