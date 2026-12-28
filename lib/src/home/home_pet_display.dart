import '../data/pet_breed_catalog.dart';
import 'home_messages.dart';
import 'home_models.dart';

/// 宠物卡与切换弹层共用的「品种 · 年龄」展示文案。
String homePetMetaLabel(HomePet pet, HomeMessageCatalog messages) {
  final String? storedBreed = pet.breed?.trim();
  final String? breed = storedBreed == null || storedBreed.isEmpty
      ? null
      : petBreedCanonicalName(storedBreed);
  final String breedLabel =
      breed ??
      (pet.hasIncompleteProfile
          ? messages.breedUnknownLabel
          : switch (pet.species) {
              HomePetSpecies.dog => messages.dogLabel,
              HomePetSpecies.cat => messages.catLabel,
              HomePetSpecies.unknown => messages.petLabel,
            });
  final String ageLabel = switch ((pet.ageMonths, pet.ageYears)) {
    (final months?, _) => messages.ageMonthsLabel(months),
    (null, final years?) => messages.ageYearsLabel(years),
    (null, null) => messages.ageUnknownLabel,
  };
  return '$breedLabel · $ageLabel';
}
