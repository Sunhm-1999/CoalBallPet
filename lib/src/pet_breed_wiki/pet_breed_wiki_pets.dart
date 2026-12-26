import '../data/pet_breed_catalog.dart';
import '../home/home_models.dart';
import 'pet_breed_wiki_models.dart';

/// 账号里「在养」的一支主品种：排序用的宠物下标 + 同品种宠物只数。
///
/// [order] 取**该主品种在账号宠物列表里第一次出现的位置**：多只不同品种时，置顶顺序按
/// 账号顺序走（第一只宠物优先）；[count] 只用于判断要不要显示数量，当前列表卡只画「在养」。
typedef PetBreedWikiMine = ({int order, int count});

/// 把账号下的宠物汇总成「在养」索引：key 与百科卡同一口径（物种 + 主品种名）。
///
/// 归并规则（用户口径 2026-10-19：「如果是其他毛发、但是同一品种，还是展示那个相同品种的」）：
///
/// 1. `breed` 先走 [petBreedOptionFor] 归一——目录改名后的老落库值 / 别名（`金毛寻回犬`）
///    都会落到规范条目；
/// 2. 再走 [petBreedWikiMainName] 去掉毛色 / 幼年后缀（`英国短毛猫-蓝白` → `英国短毛猫`、
///    `泰迪犬-幼犬-棕色` → `泰迪犬`），所以同一支的不同毛色只点亮**一条**百科卡；
/// 3. 物种**以目录项为准**（老数据里 `pet.species` 与品种可能对不上）；目录认不出时才用
///    宠物自己的物种兜底，`unknown` 则直接跳过（不猜）。
///
/// 没有写品种（空串 / 纯空白）的宠物不参与：列表里没有可对应的卡，也就不该凭空标「在养」。
Map<String, PetBreedWikiMine> petBreedWikiMineIndex(List<HomePet> pets) {
  final result = <String, PetBreedWikiMine>{};
  for (var index = 0; index < pets.length; index++) {
    final key = petBreedWikiMineKey(pets[index]);
    if (key == null) continue;
    final existed = result[key];
    result[key] = existed == null
        ? (order: index, count: 1)
        : (order: existed.order, count: existed.count + 1);
  }
  return result;
}

/// 一只宠物对应的「在养」key（物种 + 主品种名）；认不出 / 没填品种时为 `null`。
String? petBreedWikiMineKey(HomePet pet) {
  final raw = pet.breed?.trim() ?? '';
  if (raw.isEmpty) return null;
  final option = petBreedOptionFor(raw);
  final base = option?.name ?? raw;
  final main = petBreedWikiMainName(base);
  if (main.isEmpty) return null;
  final species = petBreedWikiSpeciesOf(pet);
  if (species == null) return null;
  return '${species.name}|$main';
}

/// 宠物该按哪一类挂在百科上：**目录项的物种优先**（老数据里 `pet.species` 与品种可能
/// 对不上，目录认得出就以目录为准），认不出才用宠物自己的物种；`unknown` 返回 `null`。
///
/// 与 [petBreedWikiMineKey] 分开是为了让「没填品种、但物种明确」的宠物也能决定页面默认
/// 开在汪星人还是喵星人（见列表页的 `_defaultSpecies`）。
PetBreedSpecies? petBreedWikiSpeciesOf(HomePet pet) {
  final option = petBreedOptionFor(pet.breed);
  if (option != null) return option.species;
  return switch (pet.species) {
    HomePetSpecies.dog => PetBreedSpecies.dog,
    HomePetSpecies.cat => PetBreedSpecies.cat,
    HomePetSpecies.unknown => null,
  };
}

/// 一条百科卡对应的 key（与 [petBreedWikiMineKey] 同一拼法）。
///
/// [PetBreedWikiBreed.name] 本身就是归并后的主名，所以这里直接用，不再二次截断。
String petBreedWikiBreedKey(PetBreedWikiBreed breed) =>
    '${breed.option.species.name}|${breed.name}';
