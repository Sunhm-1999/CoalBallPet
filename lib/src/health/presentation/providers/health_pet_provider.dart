import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/navigation_providers.dart';
import '../../../app/providers/profile_providers.dart';
import '../../../home/home_controller_notifier.dart';
import '../../../home/home_models.dart';

/// 健康页当前展示的宠物。
///
/// 与毛球小屋/底栏同一口径：优先顶栏切换宠物后写入的交接态，其次首页快照里的
/// 当前宠物，再次档案里选中的宠物，最后回落到宠物清单的第一只。没有宠物时
/// 返回 null（健康页给空态）。
final healthPetProvider = Provider<HomePet?>((ref) {
  final HomePet? handoffPet = ref.watch(petHandoffProvider);
  if (handoffPet != null) return handoffPet;
  final HomePet? snapshotPet = ref.watch(
    homePageStateProvider.select((HomePageState s) => s.snapshot?.pet),
  );
  if (snapshotPet != null) return snapshotPet;
  final List<HomePet> pets = ref.watch(
    homePageStateProvider.select((HomePageState s) => s.pets),
  );
  final String? selectedId = ref.watch(profileSelectedPetProvider)?.petId;
  if (selectedId != null) {
    for (final HomePet pet in pets) {
      if (pet.petId == selectedId) return pet;
    }
  }
  return pets.isEmpty ? null : pets.first;
});

/// 健康页的品种标准查询入参，统一从这里换算（健康数据区用）。
BreedStandardQueryFields healthQueryOf(HomePet? pet) {
  final bool cat = pet?.species == HomePetSpecies.cat;
  return (
    species: cat ? 'cat' : 'dog',
    breedName: pet?.breed ?? '',
    ageYears: pet?.ageYears,
    weightKg: pet?.weightKg,
  );
}

/// 健康页查询字段的轻量载体。
typedef BreedStandardQueryFields = ({
  String species,
  String breedName,
  int? ageYears,
  double? weightKg,
});
