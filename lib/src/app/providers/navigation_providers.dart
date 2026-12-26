import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/pet_breed_catalog.dart';
import '../../data/pet_demo_data.dart';
import '../../home/home_controller_notifier.dart';
import '../../home/home_models.dart';
import '../../home/home_repository.dart';
import '../../theme/pet_tokens.dart';
import 'app_providers.dart';
import 'profile_providers.dart';

/// 主 Tab 的固定下标（顺序与底栏一致：毛球小屋 / 健康 / 设备 / 我的）。
abstract final class MainTabIndex {
  static const int home = 0;
  static const int health = 1;
  static const int devices = 2;
  static const int profile = 3;
  static const int count = 4;
}

/// Current main-tab index shared by the four primary pages.
final class SelectedTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) {
    state = index;
  }
}

final selectedTabProvider = NotifierProvider<SelectedTabNotifier, int>(
  SelectedTabNotifier.new,
);

/// Home pets shared by home, devices, shop, profile and detail pages.
final homePetsProvider = Provider<List<HomePet>>((ref) {
  return ref.watch(homePageStateProvider.select((s) => s.pets));
});

/// One-shot initial device detail for the devices page.
class DevicesInitialDetailNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? deviceId) {
    state = deviceId;
  }
}

final devicesInitialDetailProvider =
    NotifierProvider<DevicesInitialDetailNotifier, String?>(
      DevicesInitialDetailNotifier.new,
    );

/// One-shot initial pet for the home page.
class HomeInitialPetNotifier extends Notifier<PetDemoProfile?> {
  @override
  PetDemoProfile? build() => null;

  void set(PetDemoProfile? pet) {
    state = pet;
  }

  PetDemoProfile? take() {
    final pet = state;
    state = null;
    return pet;
  }
}

final homeInitialPetProvider =
    NotifierProvider<HomeInitialPetNotifier, PetDemoProfile?>(
      HomeInitialPetNotifier.new,
    );

/// One-shot preloaded pet used while the home controller is still loading.
class HomePreloadedPetNotifier extends Notifier<HomePet?> {
  @override
  HomePet? build() => null;

  void set(HomePet? pet) {
    state = pet;
  }

  HomePet? take() {
    final pet = state;
    state = null;
    return pet;
  }
}

final homePreloadedPetProvider =
    NotifierProvider<HomePreloadedPetNotifier, HomePet?>(
      HomePreloadedPetNotifier.new,
    );

/// One-shot preloaded pets (splash 已取回的完整宠物列表，避免冷启动重复
/// 拉取 pets 接口；进入首页 initialize 时 seed，post-frame take() 清空)。
class HomePreloadedPetsNotifier extends Notifier<List<HomePet>?> {
  @override
  List<HomePet>? build() => null;

  void set(List<HomePet>? pets) {
    // 状态按不可变交出（§12）：下游 seed 时自己也会再包一层，这里让状态自身成立。
    state = pets == null ? null : List<HomePet>.unmodifiable(pets);
  }

  List<HomePet>? take() {
    final pets = state;
    state = null;
    return pets;
  }
}

final homePreloadedPetsProvider =
    NotifierProvider<HomePreloadedPetsNotifier, List<HomePet>?>(
      HomePreloadedPetsNotifier.new,
    );

/// One-shot 首屏 dashboard 预取结果（§7.1 Splash 并行预取，首页 initialize
/// 在预算内复用以跳过二次请求；未消费时 take() 清空）。
class HomePreloadedDashboardNotifier
    extends Notifier<Future<HomeResult<HomeDashboardSnapshot>>?> {
  @override
  Future<HomeResult<HomeDashboardSnapshot>>? build() => null;

  void set(Future<HomeResult<HomeDashboardSnapshot>>? value) {
    state = value;
  }

  Future<HomeResult<HomeDashboardSnapshot>>? take() {
    final future = state;
    state = null;
    return future;
  }
}

final homePreloadedDashboardProvider =
    NotifierProvider<
      HomePreloadedDashboardNotifier,
      Future<HomeResult<HomeDashboardSnapshot>>?
    >(HomePreloadedDashboardNotifier.new);

/// 首页**刚创建 / 刚加入**的那只宠物：数据源（首页快照）还没切到它之前，
/// 底部导航与其它全局展示先用它。
///
/// 用户 2026-12-03 视频：在毛球小屋添加一只西高地，保存回到首页后，卡片与底栏
/// 头像还指着上一只泰迪，约两秒后才换成西高地。首页在拿到创建结果时写这里，
/// 快照的 `petId` 追上它（或用户主动切宠）时清空。
///
/// 与一次性预取 provider 的区别：这是**正在发生的一次交接**，不是缓存；所以用
/// 独立 provider，不混进 `homePreloadedPetProvider`（那个是给下一次 `HomePage`
/// 的 `initState` 消费的）。
class PetHandoffNotifier extends Notifier<HomePet?> {
  @override
  HomePet? build() => null;

  void set(HomePet? pet) => state = pet;
}

final petHandoffProvider = NotifierProvider<PetHandoffNotifier, HomePet?>(
  PetHandoffNotifier.new,
);

/// 全 App 的「当前宠物」：底部导航那枚**跟随头像**（一级底栏 `PetBottomNavBar` 与
/// 设备详情底栏 `DeviceDetailMenu`）共用同一份口径。
///
/// 逐字沿用 `MainTabPage` 原先的私有实现（抽取时行为未改）：优先一次性选中的
/// [profileSelectedPetProvider]（从其它 Tab / 分享入口带过来的宠物），其次首页快照里的
/// 真实宠物，最后回落示例数据第一只（未绑宠物 / 首屏未到达时的兜底）。
final navPetProvider = Provider<PetDemoProfile>((ref) {
  // 刚创建 / 刚加入的那只优先：它是"用户此刻正在看的那只"，比还没追上的快照新。
  final handoff = ref.watch(petHandoffProvider);
  if (handoff != null) return petDemoProfileFromHomePet(handoff);
  final selected = ref.watch(profileSelectedPetProvider);
  if (selected != null) return selected;
  final pet = ref.watch(homePageStateProvider.select((s) => s.snapshot?.pet));
  if (pet == null) return demoPetsFor(ref.watch(appLanguageProvider)).first;
  return petDemoProfileFromHomePet(pet);
});

/// [HomePet]（接口返回的真实宠物）→ [PetDemoProfile]（页面与底栏统一吃的展示模型）。
///
/// 抽出来是因为有两条使用路径，两处必须逐字同口径：底栏读当前宠物
/// （[navPetProvider]），以及首页快照到达 / 切宠物后把它写回
/// [profileSelectedPetProvider] 供其它 Tab 复用（`MainTabPage`）。
PetDemoProfile petDemoProfileFromHomePet(HomePet pet) {
  final cat = pet.species == HomePetSpecies.cat;
  final breed = pet.breed?.trim();
  return PetDemoProfile(
    petId: pet.petId,
    name: pet.name,
    // 卡片 meta 的品种段按**目录里的规范名**展示（目录项改名后老数据显示规范名）。
    meta: breed == null || breed.isEmpty
        ? (cat ? '猫咪' : '狗狗')
        : petBreedCanonicalName(breed),
    image: cat ? PetAssets.petCat : PetAssets.petSamoyed,
    networkImageUrl: pet.avatarUrl,
    companionDays: 0,
    weight: 0,
    waterCount: 0,
    waterTotal: '0 ml',
    mealCount: 0,
    mealTotal: '0 g',
    activityMinutes: 0,
  );
}
