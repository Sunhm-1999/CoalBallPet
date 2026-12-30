import '../data/pet_breed_catalog.dart';
import '../theme/pet_tokens.dart';
import 'home_messages.dart';
import 'home_models.dart';

/// 宠物暂无自定义头像时的兜底：优先取当前品种的品种头像，
/// 品种无法识别时再按物种回落到通用犬 / 通用猫。
String homePetAvatarFallbackAsset(String? breed, HomePetSpecies species) {
  final petType = switch (species) {
    HomePetSpecies.cat => '猫咪',
    HomePetSpecies.dog => '狗狗',
    HomePetSpecies.unknown => null,
  };
  return petBreedAvatarAssetFor(breed ?? '', petType) ??
      switch (species) {
        HomePetSpecies.cat => PetAssets.breedCatGeneric,
        HomePetSpecies.dog ||
        HomePetSpecies.unknown => PetAssets.breedDogGeneric,
      };
}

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
  return '$breedLabel · ${homePetAgeLabel(pet, messages)}';
}

/// 宠物年龄文案（顶栏身份区 / 切换弹层 / 宠物卡共用同一份口径）。
String homePetAgeLabel(HomePet pet, HomeMessageCatalog messages) {
  return switch ((pet.ageMonths, pet.ageYears)) {
    (final months?, _) => messages.ageMonthsLabel(months),
    (null, final years?) => messages.ageYearsLabel(years),
    (null, null) => messages.ageUnknownLabel,
  };
}
