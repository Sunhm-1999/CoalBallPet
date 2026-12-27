import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
// `ScrollCacheExtent` 只由 rendering 导出（widgets/material 不转出它）；
// 这里只取这一个类型，避免整包 rendering 引进来造成同名冲突。
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/knowledge_qa_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../app/providers/new_user_registration_providers.dart';
import '../app/providers/pet_guide_providers.dart';
import '../app/providers/profile_providers.dart';
import '../auth/auth_models.dart';
import '../config/feature_flags.dart';
import '../data/pet_breed_catalog.dart';
import '../data/pet_demo_data.dart';
import '../device/camera_ai_repository.dart';
import '../device/camera_event_repository.dart';
import '../device/camera_preview_sources.dart';
import '../device/device_list_controller_notifier.dart';
import '../device/device_models.dart';
import '../first_use/first_use_messages.dart';
import '../first_use/first_use_models.dart';
import '../first_use/first_use_repository.dart';
import '../happy_time/covers/happy_time_cover_providers.dart';
import '../happy_time/happy_time_models.dart';
import '../happy_time/happy_time_repository.dart';
import '../home/home_controller_notifier.dart';
import '../home/home_messages.dart';
import '../home/home_models.dart';
import '../home/home_repository.dart';
import '../orders/device_service_package_controller_notifier.dart';
import '../pet_guide/pet_guide_models.dart';
import '../theme/pet_home_liquid_glass_tokens.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/home_card_frame.dart';
import '../widgets/home_dashboard.dart';
import '../widgets/home_header.dart';
import '../widgets/home_sheets.dart';
import '../widgets/home_backdrop.dart';
import '../widgets/pet_bottom_nav.dart';
import '../widgets/prototype_pull_to_refresh.dart';
import '../widgets/home_feature_grid.dart';
import '../widgets/home_archive_calendar_entries.dart';
import '../widgets/home_quick_entries.dart';
import '../widgets/furball_toast.dart';
import '../widgets/tab_shell_bridge.dart';
import 'camera_messages_page.dart';
import 'camera_virtual_live_page.dart';
import 'devices_page.dart';
import 'home_happy_time_page.dart';
import 'home_detail_pages.dart';
import 'main_tab_page.dart';
import 'knowledge_qa_page.dart';
import 'new_user_pet_creation_flow.dart';
import 'new_user_pet_device_product.dart';
import 'pet_breed_wiki_page.dart';
import 'pet_food_daily_page.dart';
import 'pet_guide_page.dart';
import 'pet_policy_page.dart';
import 'profile_page.dart';

const _homeNavLabelFontSize =
    PetSizes.bottomNavigationLabelSize / PetType.fixedScale;

/// 签到提醒等待首页初始加载的最长时间（大于单请求 5 秒超时）。
///
/// 首页加载因异常长时间停留在初始态时，超时后不再阻塞签到提醒，
/// 由关闭提醒后的恢复逻辑重新拉取首页数据。
/// 首页底部引导层（未绑定设备 / 没有设备）的本地状态。
///
/// 这三个字段原先直接挂在 `_HomePageState` 上：开关引导层都得走 `setState`，
/// 于是整页重跑 `build`（Header + 宫格 + 卡片 + SliverList 全部子项）。改用
/// [ValueNotifier] 承载后页面 `build` 不再读它 —— 开关只重建
/// 「`PopScope`（`canPop` 依赖它）+ 引导层子树」，重内容作为
/// `ValueListenableBuilder` 的 `child` 原样复用（§4.3 TEST-04）。
@immutable
final class _HomeBottomPrompt {
  const _HomeBottomPrompt({this.lockedDeviceId, this.noDeviceId});

  /// 未绑定设备引导层对应的设备；非空时展示绑定引导层。
  final String? lockedDeviceId;

  /// 「虚拟体验」引导层对应的设备（'water' / 'feeder' / 'camera' / 'happy_time'）。
  ///
  /// 非空时在底部展示「没有设备 + 虚拟体验」引导层，点击后进入模拟页面。
  final String? noDeviceId;

  /// 没有任何引导层时的取值。
  static const none = _HomeBottomPrompt();

  /// 是否有引导层开着（`PopScope.canPop` 与外壳返回委托都看它）。
  bool get isOpen => lockedDeviceId != null || noDeviceId != null;
}

class HomePage extends ConsumerStatefulWidget {
  const HomePage({this.navEntryIndex = 0, this.tabShellBridge, super.key});

  final int navEntryIndex;

  /// 主 Tab 外壳桥：非空表示本页作为 [MainTabPage] 的毛球小屋 Tab 内嵌，
  /// 此时不渲染自身底部导航与 PopScope，返回/回顶行为委托外壳统一处理。
  final TabShellBridge? tabShellBridge;

  /// 测试专用开关：允许在 widget 测试里验证自动弹签到的时序。
  @visibleForTesting
  static bool allowAutomaticCheckInReminderInTests = false;

  /// 测试专用重建探针：`_HomePageState.build` 的调用次数。
  ///
  /// 供「开关底部引导层不再重跑整页 build」这类重建口径用例断言（§4.3 TEST-04）；
  /// 计数本身只是自增一个 int，运行期开销可忽略。
  @visibleForTesting
  static int debugBuildCount = 0;

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage>
    with AutomaticKeepAliveClientMixin {
  final _scrollController = ScrollController();
  HomeMessageCatalog _homeMessages = const HomeMessageCatalog.chinese();
  FirstUseRepository? _firstUseRepository;
  FirstUseMessageCatalog _firstUseMessages =
      const FirstUseMessageCatalog.chinese();
  bool _previewMode = false;
  PetDemoProfile? _initialPet;
  HomePet? _initialHomePet;

  /// Splash 冷启动预取成功的完整宠物列表（§7.1 seed，见 initState/initialize）。
  List<HomePet>? _preloadedHomePets;

  /// Splash 并行预取的 dashboard 结果（§7.1，首页 initialize 预算内复用）。
  Future<HomeResult<HomeDashboardSnapshot>>? _preloadedDashboard;
  int _handledFailureSequence = 0;
  bool _handledNoPets = false;

  /// 「每日必做」清单已经为哪个分档键拉过一次（`账号/petId`）。
  ///
  /// 照护入口卡底部那行轮播文案读的就是这份清单里「还没做完」的那几条
  /// （见 [_pendingDailyTaskTitles]）：换宠物 / 换账号时键变了才重拉一次，
  /// 之后由任务中心的写入与下拉刷新同步（AGENTS §16：同一份状态只有一个真源）。
  bool _imagesPrecached = false;

  /// 已排过「快乐时光」品种封面预取的 `物种|品种`（见 [_prefetchHappyTimeCovers]）。
  final Set<String> _prefetchedHappyTimeCovers = <String>{};

  bool _homeControllerResolved = false;

  /// 「项圈电量」数据源（全局设备清单）是否已确保加载，每会话只补一次。
  bool _collarBatterySourceEnsured = false;

  /// 摄像头入口判定用的全局设备清单是否已补拉过（每会话一次）。
  bool _cameraDeviceListEnsured = false;
  bool _homeProviderListenerAttached = false;
  bool _navProviderSynced = false;

  PetDemoProfile? _uiSelectedPet;
  String? _preferredPetId;

  /// 底部引导层状态（见 [_HomeBottomPrompt]）：**不走 `setState`**，页面 build
  /// 不读它，只有订阅它的 `PopScope` 与引导层子树随之重建。
  final _bottomPrompt = ValueNotifier<_HomeBottomPrompt>(
    _HomeBottomPrompt.none,
  );

  /// 主 Tab 外壳内嵌时需要保持页面存活（切走再切回不重建）。
  @override
  bool get wantKeepAlive => true;

  UserProfile? get _resolvedInitialUserProfile =>
      ref.read(resolvedUserProfileProvider);

  /// 首屏资料还没回来时的占位档案。`meta` 是用户可见文案，必须随语言走，
  /// 所以这里按当前语言目录现拼（原来是一份 `static const` 中文常量）。
  PetDemoProfile get _loadingPet => PetDemoProfile(
    name: '—',
    meta: _homeMessages.petProfileLoadingLabel,
    image: PetAssets.petSamoyed,
    companionDays: 0,
    weight: 0,
    waterCount: 0,
    waterTotal: '0 ml',
    mealCount: 0,
    mealTotal: '0 g',
    activityMinutes: 0,
  );

  List<HomePet> get _homePets => ref.read(homePageStateProvider).pets;

  HomeDashboardSnapshot? get _homeSnapshot =>
      ref.read(homePageStateProvider).snapshot;

  /// 快乐时光二级页数据源：优先取 provider 注入（生产已装配），
  /// 预览模式回退到原型 fixture（演示素材标题随当前语言目录）。
  HappyTimeRepository? get _happyTimeRepository {
    final providerRepository = ref.read(happyTimeRepositoryProvider);
    if (providerRepository != null) return providerRepository;
    return _previewMode
        ? PreviewHappyTimeRepository(
            messages: ref.read(happyTimeMessagesProvider),
          )
        : null;
  }

  /// 「快乐时光」品种封面预取：把账户里每只宠物的品种封面在后台先下好。
  ///
  /// 目的只有一个——**切宠物时不要出现过渡**：卡片先取同步命中的磁盘文件，目标
  /// 品种已经在本地就直接是那张图，不会先闪一张包内兜底图（萨摩耶）再换过去。
  /// 每个 `物种|品种` 只排一次；失败不重试（下次进首页再排）。串行下载，避免一次
  /// 占满带宽（见 [HappyTimeCoverCache.prefetch]）。
  void _prefetchHappyTimeCovers(List<HomePet> pets) {
    if (!debugShowHappyTimeBreedCovers) return;
    final queries = <({String breed, String species})>[];
    void schedule(String breed, String species) {
      final canonical = petBreedCanonicalName(breed);
      if (canonical.isEmpty) return;
      if (!_prefetchedHappyTimeCovers.add('$species|$canonical')) return;
      queries.add((breed: canonical, species: species));
    }

    // 当前选中的宠物排在最前：它最可能被立刻切换，也一定是首屏那张卡。
    schedule(
      _homePetBreedStored,
      _homePetSpecies == HomePetSpecies.dog ? 'dog' : 'cat',
    );
    for (final pet in pets) {
      schedule(
        pet.breed ?? '',
        pet.species == HomePetSpecies.dog ? 'dog' : 'cat',
      );
    }
    if (queries.isEmpty) return;
    unawaited(ref.read(happyTimeCoverCacheProvider).prefetch(queries));
  }

  PetDemoProfile get _pet {
    if (ref.read(petHandoffProvider) case final created?) {
      return _toPetProfile(created);
    }
    if (_uiSelectedPet case final selected?) return selected;
    final selected = _homeSnapshot?.pet;
    if (selected != null) return _toPetProfile(selected);
    if (_initialPet case final initial?) return initial;
    if (_initialHomePet case final initial?) {
      return _toPetProfile(initial);
    }
    return _previewMode
        ? demoPetsFor(ref.read(appLanguageProvider)).first
        : _loadingPet;
  }

  List<PetDemoProfile> get _pets {
    final pets = _homePets;
    late final List<PetDemoProfile> availablePets;
    if (pets.isNotEmpty) {
      availablePets = pets.map(_toPetProfile).toList(growable: false);
    } else if (_previewMode) {
      final initial = _initialPet;
      availablePets = <PetDemoProfile>[
        ?initial,
        ...demoPetsFor(
          ref.read(appLanguageProvider),
        ).where((pet) => pet.petId != initial?.petId),
      ];
    } else if (_initialPet case final initial?) {
      availablePets = <PetDemoProfile>[initial];
    } else {
      availablePets = const <PetDemoProfile>[];
    }
    return List<PetDemoProfile>.unmodifiable(availablePets);
  }

  HomePet? get _loadedPet {
    if (ref.read(petHandoffProvider) case final created?) return created;
    final selected = _homeSnapshot?.pet;
    if (selected != null) return selected;
    final pets = _homePets;
    if (pets.isEmpty) return _initialHomePet;
    final preferredPetId = _preferredPetId;
    final preferred = preferredPetId == null
        ? null
        : pets.where((pet) => pet.petId == preferredPetId).firstOrNull;
    return preferred ?? pets.first;
  }

  /// 账号实际拥有的摄像头设备（全局共享设备清单，含绑到其它宠物的设备）。
  ///
  /// 首页 dashboard 快照里的摄像头能力是**按当前宠物**下发的：宠物切换、
  /// 快照失败或设备刚绑定时都可能拿不到，于是「摄像头」入口会误判成未接入。
  /// 这里以设备清单为准补齐——有摄像头设备就该进真实设备消息页，
  /// 而不是「虚拟体验」的模拟消息页（与家园 `pet_room_home_tab` 的口径一致）。
  DeviceSummary? get _boundCameraDevice {
    for (final device in ref.read(deviceListStateProvider).devices) {
      if (device.type != DeviceType.camera) continue;
      if ((device.license?.trim() ?? '').isEmpty) continue;
      return device;
    }
    return null;
  }

  /// 保证摄像头入口判定用的全局设备清单已加载（每会话一次）。
  ///
  /// 清单未就绪就判断不出账号是否已有摄像头设备：宠物卡的摄像机格会误显示成
  /// 「未接入」（点击落进引导层），而且带着空清单进设备页详情时首帧起不了直播
  /// （`devices_page` 的起流判定要拿设备清单里的摄像机）。所以首页 dashboard
  /// 一到就补一次。
  ///
  /// 与设备页 `_ensureDeviceListInitializedIfNeeded` 同一写法：真实的 `initialize()`
  /// 落到帧后回调里发（本方法会被 dashboard 监听器在 `didChangeDependencies` 的
  /// `fireImmediately` 那一次调用到，直接改 provider 会抛「Tried to modify a
  /// provider while the widget tree was building」）。
  void _ensureDeviceListForCameraEntry() {
    if (_cameraDeviceListEnsured) return;
    _cameraDeviceListEnsured = true;
    if (ref.read(deviceRepositoryProvider) == null) return;
    final listState = ref.read(deviceListStateProvider);
    if (listState.devices.isNotEmpty ||
        listState.phase != DeviceListPhase.initialLoading) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ref.read(deviceRepositoryProvider) == null) return;
      final current = ref.read(deviceListStateProvider);
      if (current.devices.isEmpty &&
          current.phase == DeviceListPhase.initialLoading) {
        unawaited(ref.read(deviceListStateProvider.notifier).initialize());
      }
    });
  }

  /// 当前宠物项圈的 license：用于从全局设备清单里取电量（安全确认要素②）。
  /// 保证「项圈电量」的数据源已加载（每会话一次）。
  ///
  /// 电量不在首页 dashboard 快照里，而在**全局共享**的设备清单
  /// （[deviceListStateProvider]，非 autoDispose）中；设备 Tab / 签到 /
  /// 福利兑换都会加载它，因此多数会话已经就绪、本方法不产生请求。
  ///
  /// 这里只在「接入项圈但清单尚未加载」时补一次 `initialize()`：
  /// - 不这样做，低电量告警会像离线告警那样**永远不出现**（数据缺失被当成
  ///   「没有告警」），是同一类盲区；
  /// - 也不在 build 里触发（AGENTS §20），只在首页 dashboard 首次到达时补一次。
  void _ensureCollarBatterySource(HomePageState state) {
    if (_collarBatterySourceEnsured) return;
    final items =
        state.snapshot?.deviceCapabilities.items ??
        const <HomeDeviceCapability>[];
    if (!items.any((item) => item.deviceType == HomeDeviceType.collar)) return;
    _collarBatterySourceEnsured = true;
    if (ref.read(deviceRepositoryProvider) == null) return;
    final listState = ref.read(deviceListStateProvider);
    if (listState.devices.isEmpty &&
        listState.phase == DeviceListPhase.initialLoading) {
      unawaited(ref.read(deviceListStateProvider.notifier).initialize());
    }
  }

  ({String animation, String still}) get _homePetDefaultMotion {
    final isCat = _homePetSpecies == HomePetSpecies.cat;
    return isCat
        ? (
            animation: PetAssets.homeCatDefaultAnimation,
            still: PetAssets.homeCatDefaultAnimationStill,
          )
        : (
            animation: PetAssets.homeDogDefaultAnimation,
            still: PetAssets.homeDogDefaultAnimationStill,
          );
  }

  /// 当前展示宠物的物种：优先取服务端资料，UI 选中/预览宠物按头像回退判断。
  HomePetSpecies get _homePetSpecies {
    final selectedSpecies = _uiSelectedPet == null ? _loadedPet?.species : null;
    return selectedSpecies ??
        (_pet.image == PetAssets.petCat
            ? HomePetSpecies.cat
            : HomePetSpecies.dog);
  }

  /// 新手指南页的物种口径（[HomePetSpecies] → [PetGuideSpecies]）。
  ///
  /// 只此一处换算：指南页内部只有 [PetGuideSpecies] 一套物种判断，不再自己解析
  /// `HomePetSpecies`。`unknown` 与狗同档。
  PetGuideSpecies get _petGuideSpecies => _homePetSpecies == HomePetSpecies.cat
      ? PetGuideSpecies.cat
      : PetGuideSpecies.dog;

  /// 当前展示宠物的**落库原样**品种文案（形象解析按它查表）。
  ///
  /// 来源与 UI 选中/预览宠物一致：UI 选中/预览宠物取 profile meta 的第一段
  /// （`PetDemoProfile.meta` 恒为 `品种 · 年龄`，见 [_toPetProfile]），否则优先
  /// 服务端快照 `HomePet.breed`，再退回本地 `_pet.meta`。
  ///
  /// ⚠ 这里**故意不过** [petBreedCanonicalName]（展示用的规范名由它给出）：
  /// 归一会把年龄档条目换成成年条目（`英国短毛猫-银点-幼猫` → `英国短毛猫-银点`），
  /// 而这一步既丢掉「建档时指定的年龄档」、也丢掉年龄档条目自带的毛色
  /// （`泰迪犬-幼犬-棕色` / `柯基-幼犬-黄白` / `边境牧羊犬-幼犬-黑白` /
  /// `美国短毛猫-虎斑猫-幼猫`）——[petIdleAnimationFor] 与 [petLifeStageForPet] 都要
  /// **原文案**才选得中该品种的幼年那一支（用户口径 2026-10-13：幼年素材要正常显示）。
  String get _homePetBreedStored {
    String metaBreed(String meta) => meta.split('·').first.trim();
    if (_uiSelectedPet case final selected?) return metaBreed(selected.meta);
    final loadedBreed = _loadedPet?.breed?.trim();
    if (loadedBreed != null && loadedBreed.isNotEmpty) return loadedBreed;
    return metaBreed(_pet.meta);
  }

  @override
  void initState() {
    super.initState();
    _initialPet = ref.read(homeInitialPetProvider);
    _initialHomePet = ref.read(homePreloadedPetProvider);
    // Splash 冷启动预取成功的完整宠物列表（seed 用，见 §7.1）；为空回退
    // initialize 常规拉取，语义不变。
    _preloadedHomePets = ref.read(homePreloadedPetsProvider);
    // Splash 并行预取的 dashboard 结果（§7.1）；为空/超时则 initialize 常规加载。
    _preloadedDashboard = ref.read(homePreloadedDashboardProvider);
    final bridge = widget.tabShellBridge;
    if (bridge != null) {
      bridge.attach(
        scrollToTop: () {
          if (!mounted) return;
          unawaited(
            _scrollController.animateTo(
              0,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : PetMotion.normal,
              curve: Curves.easeOutCubic,
            ),
          );
        },
        handleBack: _handleHomeShellBack,
        routePopAllowed: () => !_bottomPrompt.value.isOpen,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(homeInitialPetProvider.notifier).take();
      ref.read(homePreloadedPetProvider.notifier).take();
      ref.read(homePreloadedPetsProvider.notifier).take();
      unawaited(ref.read(homePreloadedDashboardProvider.notifier).take());
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ensureHomeController();
    // 主 Tab 外壳内嵌时由外壳负责初始 Tab，避免与 PageView 竞争；
    // 独立路由进入时仍保持「回到毛球小屋 Tab 0」的原有行为。
    if (!_navProviderSynced && widget.tabShellBridge == null) {
      _navProviderSynced = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(selectedTabProvider.notifier).select(0);
      });
    }
    if (!_homeProviderListenerAttached) {
      _homeProviderListenerAttached = true;
      ref.listenManual<HomePageState>(
        homePageStateProvider,
        _handleHomeProviderChanged,
        fireImmediately: true,
      );
    }
    if (_imagesPrecached) return;
    _imagesPrecached = true;
    // 预取键必须与展示侧解码尺寸一致：此前 5 项全是裸 `AssetImage`，而首页
    // 各展示位一律带 `cacheWidth`（ResizeImage key 与裸 key 不同），解出来的
    // 缓存条目展示侧永远读不到——等于白解码 pet-samoyed.png 509×1100≈2.1MB、
    // pet-cat.jpg 700×980≈2.6MB。尺寸取自各素材在首页首屏的真实展示位。
    for (final target in const <({String asset, int width})>[
      // 底部导航宠物头像（`pairAvatarStyle` → `_PairAvatar` 的 fallback/
      // decodeWidth 都是 108）。
      (asset: PetAssets.petSamoyed, width: 108),
      (asset: PetAssets.petCat, width: 108),
      // 顶部宠物头像（`home_header.dart` 的 `_PetAvatarImage(cacheWidth: 192)`）
      // 与底部导航并非同一个 key：此前只预热 108，头图首帧仍要同步解码一次。
      (asset: PetAssets.petSamoyed, width: 192),
      (asset: PetAssets.petCat, width: 192),
      // 新用户宠物立绘（`pet_create_hero.dart` 的 `cacheWidth: 144`）。
      (asset: PetAssets.newUserNavPets, width: 144),
    ]) {
      unawaited(
        precacheImage(
          ResizeImage.resizeIfNeeded(
            target.width,
            null,
            AssetImage(target.asset),
          ),
          context,
        ),
      );
    }
  }

  @override
  void dispose() {
    widget.tabShellBridge?.detach();
    _scrollController.dispose();
    _bottomPrompt.dispose();
    super.dispose();
  }

  void _ensureHomeController() {
    if (_homeControllerResolved) return;
    _homeControllerResolved = true;
    final providerHomeRepository = ref.read(homeRepositoryProvider);
    _previewMode = providerHomeRepository == null;
    final preferredPet = _initialPet == null ? null : _toHomePet(_initialPet!);
    _preferredPetId =
        _initialPet?.petId ??
        _initialHomePet?.petId ??
        _resolvedInitialUserProfile?.currentPetId;
    final preferredPetId = _preferredPetId;
    final resolvedRepository =
        providerHomeRepository ??
        PreviewHomeRepository(initialPet: preferredPet);
    _homeMessages = ref.read(homeMessagesProvider);
    _firstUseRepository =
        ref.read(firstUseRepositoryProvider) ??
        (_previewMode ? const PreviewFirstUseRepository() : null);
    _firstUseMessages = ref.read(firstUseMessagesProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(homePageStateProvider.notifier)
            .initialize(
              preferredPetId: preferredPetId,
              repository: resolvedRepository,
              preloadedPets: _preloadedHomePets,
              preloadedDashboard: _preloadedDashboard,
            ),
      );
    });
  }

  void _handleHomeProviderChanged(HomePageState? previous, HomePageState next) {
    if (!mounted) return;
    // 数据源已经切到刚创建的那只：交接状态退场，之后一切以快照为准（用户切宠、
    // 刷新都走原来的路径）。
    final createdHomePet = ref.read(petHandoffProvider);
    if (createdHomePet != null &&
        next.snapshot?.pet.petId == createdHomePet.petId) {
      ref.read(petHandoffProvider.notifier).set(null);
    }
    // 电量（安全确认要素②）来自全局设备清单：dashboard 一到就补一次数据源，
    // 否则低电量告警会因数据缺失而永远不触发。
    _ensureCollarBatterySource(next);
    // 摄像头入口判定（宠物卡设备条的摄像机格，设备条默认隐藏、见
    // `debugShowHomePetEquipmentStrip`）同样要全局设备清单：dashboard 一到就补一次，
    // 卡片状态与点击目标才与设备页/家园一致。
    _ensureDeviceListForCameraEntry();
    if (next.phase == HomePagePhase.noPets &&
        !_handledNoPets &&
        _initialPet == null) {
      _handledNoPets = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        // 普通登录一个无宠物账号会走到这里：注册礼引导不再弹（用户 2026-09-30 口径）。
        ref.read(ordinaryLoginEntryProvider.notifier).set(true);
        unawaited(Navigator.of(context).pushReplacementNamed('/new-user-home'));
      });
    }
    if (next.failureSequence > _handledFailureSequence) {
      _handledFailureSequence = next.failureSequence;
      final failure = next.lastFailure;
      // 会话失效不弹 toast：登录态问题统一由全局失效处理（app.dart 的失效弹窗 +
      // 回登录页）兜底；主动退出登录时在途请求的 401 更不该弹（用户 2026-09-23）。
      if (failure != null && failure.kind != HomeFailureKind.unauthenticated) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _showToast(_homeMessages.presentFailure(failure));
        });
      }
    }
  }

  /// 当前展示宠物对应的 [HomePet]：首页任务中心入口卡的「每日必做」进度入参。
  ///
  /// 优先取服务端快照那只（[_loadedPet]：带品种 / 物种 / 年龄，服务端按它下发文案
  /// 参数，与任务中心拿到的是同一只）；快照还没到、而展示的正是同一只时才由本页
  /// 自己那份 [PetDemoProfile] 转换。没有 petId（预览兜底立绘）时返回 null——
  /// 「每日必做」是按 petId 分档的，编不出这一档就不去拉。
  HomePet? get _dailyPlanPet {
    final petId = _pet.petId;
    if (petId == null || petId.isEmpty) return null;
    final loaded = _loadedPet;
    if (loaded != null && loaded.petId == petId) return loaded;
    return _toHomePet(_pet);
  }

  Future<void> _selectPet(PetDemoProfile pet) async {
    // 用户主动切到别的宠物：刚创建的交接状态立刻作废（否则新宠物会一直顶在
    // 头部/卡片上，直到快照恰好和它同 id）。
    if (ref.read(petHandoffProvider) != null) {
      ref.read(petHandoffProvider.notifier).set(null);
    }
    final petId = pet.petId;
    final pets = _homePets;
    var selected = pets
        .where(
          (candidate) => petId == null
              ? candidate.name == pet.name
              : candidate.petId == petId,
        )
        .firstOrNull;
    if (selected == null) return;
    final HomeFailure? failure;
    final String? selectedPetId;
    failure = await ref
        .read(homePageStateProvider.notifier)
        .selectPet(selected);
    selectedPetId = ref.read(homePageStateProvider).snapshot?.pet.petId;
    if (!mounted || failure != null || selectedPetId != selected.petId) {
      return;
    }
    setState(() => _uiSelectedPet = null);
    // 文案口径：这里是毛球小屋（不是「成长首页」，用户 2026-09-22 反馈）。
    _showToast(_homeMessages.switchedToHouseToast(pet.name));
  }

  /// 箭头切宠的防抖标记：`_selectPet` 是异步的（拉新快照），连点时不叠加请求。
  bool _petSwitching = false;

  /// 宠物卡横滑切宠的累计位移（dp）：松手时按总位移与速度判定切不切。
  double _petSwipeDx = 0;

  /// 横滑判定阈值：总位移超过 32dp、或横向速度超过 350dp/s 才切。
  static const double _petSwipeDistance = 32;
  static const double _petSwipeVelocity = 350;

  void _handlePetSwipeStart(DragStartDetails details) {
    _petSwipeDx = 0;
  }

  void _handlePetSwipeUpdate(DragUpdateDetails details) {
    _petSwipeDx += details.delta.dx;
  }

  /// 2026-11-24 用户口径（逐字）：「宠物卡片增加左右滑动手势切换」——卡片上
  /// 左右滑动即切上 / 下一只，和左右箭头走同一条 [_switchPetBy]。
  ///
  /// 只挂**水平**拖动识别器：竖向手势归外层的首页列表，Flutter 的手势竞技场按
  /// 主方向裁决，斜着拖也是「谁先达到自己的 slop 谁赢」，不会把上下滚动抢掉。
  void _handlePetSwipeEnd(DragEndDetails details) {
    final dx = _petSwipeDx;
    _petSwipeDx = 0;
    final velocity = details.velocity.pixelsPerSecond.dx;
    if (dx <= -_petSwipeDistance || velocity <= -_petSwipeVelocity) {
      // 2026-11-24 用户口径（逐字）：「左右滑动切换到头了，应该要有页面中间的
      // toast 提示呀，现在是滑动无法切换后，滑动没有提示」——到头时给统一 toast。
      if (_petNeighbor(1) == null) {
        _showPetBoundaryToast(last: true);
        return;
      }
      unawaited(_switchPetBy(1));
    } else if (dx >= _petSwipeDistance || velocity >= _petSwipeVelocity) {
      if (_petNeighbor(-1) == null) {
        _showPetBoundaryToast(last: false);
        return;
      }
      unawaited(_switchPetBy(-1));
    }
  }

  /// 当前宠物在 [_pets] 里的上 / 下一只；边界或单只宠物返回 null
  /// （对应那枚箭头置灰不可点）。
  PetDemoProfile? _petNeighbor(int delta) {
    final pets = _pets;
    if (pets.length < 2) return null;
    final current = _pet;
    var index = -1;
    if (current.petId != null) {
      index = pets.indexWhere((pet) => pet.petId == current.petId);
    }
    if (index < 0) {
      index = pets.indexWhere((pet) => pet.name == current.name);
    }
    if (index < 0) return null;
    final target = index + delta;
    if (target < 0 || target >= pets.length) return null;
    return pets[target];
  }

  /// 宠物卡左右箭头：切到上 / 下一只，复用弹窗同一条 [_selectPet]。
  Future<void> _switchPetBy(int delta) async {
    if (_petSwitching) return;
    final target = _petNeighbor(delta);
    if (target == null) return;
    _petSwitching = true;
    try {
      await _selectPet(target);
    } finally {
      if (mounted) _petSwitching = false;
    }
  }

  /// 横滑到第一只 / 最后一只时的提示（走页面中间的统一样式 toast）。
  void _showPetBoundaryToast({required bool last}) {
    if (!mounted) return;
    _showToast(
      last
          ? _homeMessages.lastPetBoundaryToast
          : _homeMessages.firstPetBoundaryToast,
    );
  }

  HomePet _toHomePet(PetDemoProfile pet) {
    final cat = pet.image == PetAssets.petCat;
    return HomePet(
      petId: pet.petId ?? 'preview:${pet.name}',
      name: pet.name,
      species: cat ? HomePetSpecies.cat : HomePetSpecies.dog,
      relationship: HomePetRelationship.owner,
      avatarUrl: pet.networkImageUrl,
      breed: pet.meta.split('·').first.trim(),
      sex: pet.sex,
    );
  }

  PetDemoProfile _toPetProfile(HomePet pet) {
    final image = pet.species == HomePetSpecies.cat
        ? PetAssets.petCat
        : PetAssets.petSamoyed;
    // 宠物卡 meta 的品种段按**目录里的规范名**展示（目录项改名后老数据显示规范名）。
    final storedBreed = pet.breed?.trim();
    final breed = storedBreed == null || storedBreed.isEmpty
        ? storedBreed
        : petBreedCanonicalName(storedBreed);
    final age = pet.ageYears == null
        ? _homeMessages.ageUnknownLabel
        : _homeMessages.ageYearsLabel(pet.ageYears!);
    return PetDemoProfile(
      petId: pet.petId,
      name: pet.name,
      meta:
          '${breed == null || breed.isEmpty ? _speciesName(pet.species) : breed} · $age',
      image: image,
      networkImageUrl: pet.avatarUrl,
      companionDays: 0,
      weight: 0,
      waterCount: 0,
      waterTotal: '0 ml',
      mealCount: 0,
      mealTotal: '0 g',
      activityMinutes: 0,
      sex: pet.sex,
      sharedByDisplayName: pet.sharedByDisplayName,
    );
  }

  String _speciesName(HomePetSpecies species) => switch (species) {
    HomePetSpecies.dog => _homeMessages.dogLabel,
    HomePetSpecies.cat => _homeMessages.catLabel,
    HomePetSpecies.unknown => _homeMessages.petLabel,
  };

  Future<T?> _showHomeSheet<T>(Widget child) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x3B0F172A),
      constraints: const BoxConstraints(maxWidth: 600),
      sheetAnimationStyle: const AnimationStyle(
        duration: PetMotion.slow,
        reverseDuration: PetMotion.normal,
      ),
      builder: (_) => child,
    );
  }

  Future<void> _showPetSwitcher() async {
    final result = await _showHomeSheet<HomePetSheetResult>(
      PetSwitchSheet(
        pets: _pets,
        selected: _pet,
        messages: _homeMessages,
        // 2026-10-29 用户口径：「当毛球小屋页面有宠物了，添加宠物的按钮放在切换宠物
        // 弹窗的底部」——底部按钮把结果抛回本页，再走原来的创建 / 分享选择流程。
        onAddPet: () =>
            Navigator.of(context).pop(const HomePetSheetResult.addPet()),
      ),
    );
    if (!mounted || result == null) return;
    if (result.addPet) {
      await _showPetEntryChoice();
      return;
    }
    if (result.pet case final pet?) {
      _selectPet(pet);
    }
  }

  Future<void> _showPetEntryChoice() async {
    final choice = await _showHomeSheet<PetEntryChoice>(
      PetEntryChoiceSheet(messages: _homeMessages),
    );
    if (!mounted || choice == null) return;
    if (choice == PetEntryChoice.create) {
      // 弹层刚退场的**同一帧**就 push 时，新页面的首帧构建会吃掉转场开头的那几帧，
      // 读起来就是「闪一下、直接进入」而不是从右往左滑（2026-11-20 用户口径）。
      // 等当前帧走完再推，slide 从 0 开始跑。
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final repository = _firstUseRepository;
      if (repository == null) {
        _showToast(
          _firstUseMessages.present(
            const FirstUseFailure(
              kind: FirstUseFailureKind.unsupportedPlatform,
            ),
          ),
        );
        return;
      }
      final pet = await Navigator.of(context).push<FirstUsePet>(
        // 2026-11-20 用户口径（逐字）：「点击毛球小屋-创建宠物，进入还是闪一下进入，
        // 不是跟添加分享宠物一样的，从右往左的滑动进入……请使用一样的」——之前这里
        // 比「添加分享宠物」多传了 `opaque: false` + 透明 barrier，进入时下层页面
        // 会参与绘制，首帧露黑。现在两个入口用**完全同一份**默认 `petSlideRoute`
        //（不透明路由 + 右向左推进）。
        petSlideRoute<FirstUsePet>(
          pageBuilder: (_) => PetCreationFlowPage(
            repository: repository,
            messages: _firstUseMessages,
            // 创建成功后在庆祝页成功态里预热（pets / dashboard / 钱包 / 头像），
            // 回来时首页可以直接用这份数据，不再经历「先画上一只宠物」的两秒。
            warmHomeOnSave: true,
          ),
        ),
      );
      if (mounted && pet != null) {
        await _enterCreatedPet(pet);
      }
      return;
    }
    final repository = _firstUseRepository;
    if (repository == null) {
      _showToast(
        _firstUseMessages.present(
          const FirstUseFailure(kind: FirstUseFailureKind.unsupportedPlatform),
        ),
      );
      return;
    }
    // 扫描分享宠物：整页跳转（2026-09-21 起由弹窗改为全屏页）。
    final pet = await Navigator.of(context).push<FirstUsePet>(
      petSlideRoute<FirstUsePet>(pageBuilder: (_) => const SharedPetScanPage()),
    );
    if (!mounted || pet == null) return;
    ref.read(selectedTabProvider.notifier).select(0);
    // 与「新建宠物」同一条交接：卡片/底栏立刻换成刚加入的这只，不再先画上一只；
    // 也不再弹居中 1.8s 的「分享宠物已添加」——它正好盖在宠物卡与「小屋」按钮上。
    await _enterCreatedPet(pet);
  }

  void _showToast(
    String message, {
    Duration duration = const Duration(milliseconds: 1800),
  }) {
    showFurballToast(context, message: message, duration: duration);
  }

  Future<void> _onNavSelected(int index) async {
    if (index == 0) {
      if (ref.read(selectedTabProvider) != 0) {
        ref.read(selectedTabProvider.notifier).select(0);
      }
      _scrollController.animateTo(
        0,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : PetMotion.normal,
        curve: Curves.easeOutCubic,
      );
      return;
    }
    if (index == MainTabIndex.health) {
      final previousIndex = ref.read(selectedTabProvider);
      ref.read(selectedTabProvider.notifier).select(MainTabIndex.health);
      await Navigator.of(context).push<void>(
        petSlideRoute<void>(
          animate: true,
          slideFromRight: index > previousIndex,
          pageBuilder: (_) =>
              const MainTabPage(navEntryIndex: MainTabIndex.health),
        ),
      );
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
        ref.read(selectedTabProvider.notifier).select(0);
      }
      return;
    }
    if (index == MainTabIndex.devices) {
      final previousIndex = ref.read(selectedTabProvider);
      ref.read(profileSelectedPetProvider.notifier).set(_pet);
      ref.read(selectedTabProvider.notifier).select(MainTabIndex.devices);
      await Navigator.of(context).push<void>(
        petSlideRoute<void>(
          animate: true,
          slideFromRight: index > previousIndex,
          pageBuilder: (_) => DevicesPage(navEntryIndex: previousIndex),
        ),
      );
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
        ref.read(selectedTabProvider.notifier).select(0);
      }
      return;
    }
    final previousIndex = ref.read(selectedTabProvider);
    ref.read(selectedTabProvider.notifier).select(MainTabIndex.profile);
    ref.read(profileSelectedPetProvider.notifier).set(_pet);
    await Navigator.of(context).push<void>(
      petSlideRoute<void>(
        animate: true,
        slideFromRight: MainTabIndex.profile > previousIndex,
        pageBuilder: (_) => ProfilePage(
          navEntryIndex: previousIndex,
          onPetCreated: _refreshAfterPetCreated,
          onPetUpdated: _applyUpdatedPet,
        ),
      ),
    );
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
      ref.read(selectedTabProvider.notifier).select(0);
    }
  }

  Future<void> _refreshHome() async {
    await ref.read(homePageStateProvider.notifier).refresh();
    // 「问问毛球」入口红点按终身免费剩余额度展示：下拉刷新时重新拉取配置，
    // 保证额度状态与最新提问结果一致（免费次数用尽后红点消失）。
    ref.invalidate(knowledgeQaConfigProvider);
    // 「任务中心」入口红点按「今日任务是否还有未完成的」展示：下拉刷新时重拉
    // 任务清单，完成任务后红点能随之消失。
    // 照护入口卡那行轮播读的是「每日必做」清单里还没做完的几条：下拉刷新一并重拉，
    // 用户在任务中心做完一条回到首页时这行文案不会停在旧清单上（同分档的并发刷新由
    // notifier 的 generation 门控收敛到最后一次结论）。
  }

  /// 建档 / 扫码回来后**立刻**把新宠物接到本页，再让数据源跟上。
  ///
  /// 顺序：
  /// 1. 取建档页预热好的 `pets` / `HomePet` / dashboard future（没预热到就自建一份
  ///    只有档案字段的 `HomePet`，够头部与卡片显示名字、品种、头像）；
  /// 2. 写 `petHandoffProvider`：头部、宠物卡、底部导航立刻变成新宠物
  ///    （**不再先画上一只**）；
  /// 3. `initialize` 带上预取结果，数据一到就接管、交接退场。
  ///
  /// 用户口径 2026-12-03（视频）：添加一只西高地，保存回到毛球小屋先看到泰迪、
  /// 约两秒后才换成西高地。
  Future<void> _enterCreatedPet(FirstUsePet pet) async {
    // 这三个 provider 是一次性的：本页已经在树上了，`HomePage.initState` 不会再读，
    // 由这里取走；留在全局只会被下一次进首页的那个实例当成"新预取"。
    final preloadedPets = ref.read(homePreloadedPetsProvider.notifier).take();
    final preloadedPet = ref.read(homePreloadedPetProvider.notifier).take();
    final preloadedDashboard = ref
        .read(homePreloadedDashboardProvider.notifier)
        .take();
    if (!mounted) return;
    final homePet = preloadedPet ?? _homePetFromFirstUse(pet);
    // 先接到全局：头部、宠物卡、底部导航同时切到新宠物；数据源（快照）一到就退场。
    ref.read(petHandoffProvider.notifier).set(homePet);
    await ref
        .read(homePageStateProvider.notifier)
        .initialize(
          preferredPetId: pet.petId,
          preloadedPets: preloadedPets,
          preloadedDashboard: preloadedDashboard,
        );
  }

  /// [FirstUsePet] → [HomePet] 的**最小档案**：只在建档页没预热到 pets 列表时兜底，
  /// 因此不带 `homeAnimationSetId` / `activeAvatarId`（素材集要等 `GET pets`）。
  HomePet _homePetFromFirstUse(FirstUsePet pet) => HomePet(
    petId: pet.petId,
    name: pet.name,
    species: pet.species == PetSpecies.cat
        ? HomePetSpecies.cat
        : HomePetSpecies.dog,
    relationship: pet.relationship == PetRelationship.caregiver
        ? HomePetRelationship.caregiver
        : HomePetRelationship.owner,
    birthDate: pet.birthDate,
    ageYears: pet.ageYears,
    avatarUrl: pet.avatarUrl,
    breed: pet.breed,
    sex: pet.sex,
    ageStage: pet.ageStage,
  );

  Future<List<HomePet>> _refreshAfterPetCreated(String petId) async {
    await _refreshHomeAfterPetChange(petId);
    if (!mounted) return const <HomePet>[];
    return _homePets;
  }

  Future<void> _refreshHomeAfterPetChange(String petId) async {
    await ref
        .read(homePageStateProvider.notifier)
        .refresh(preferredPetId: petId);
  }

  void _applyUpdatedPet(HomePet pet) {
    ref.read(homePageStateProvider.notifier).applyUpdatedPet(pet);
  }

  Future<void> _openHomeDetail(Widget page) async {
    await Navigator.of(
      context,
    ).push<void>(petSlideRoute<void>(pageBuilder: (_) => page));
  }

  /// 「新手指南」入口：进指南页，默认展示**当前这只宠物**的版本（物种 + 品种）。
  ///
  /// 2026-10-20 重构：指南页改成按宠物 + 品种定制，入参与「能不能吃」同一套——
  /// 优先带当前展示宠物的 `HomePet`（含服务端真实品种），拿不到 petId（预览兜底立绘）
  /// 时只带物种，页面按物种通用版打开。
  Future<void> _openPetGuide() async {
    final pet = _dailyPlanPet;
    final subject = pet == null
        ? PetGuideSubject.generic(species: _petGuideSpecies)
        : PetGuideSubject.fromHomePet(pet);
    // 每次从首页进入都按**当前宠物**重置一次：指南页的宠物由
    // `petGuideSubjectSelectionProvider` 在两张页面间共享，若不重置，上一次切换的
    // 宠物会带进这一次（屋里站着狗、页面却显示上一只猫的指南）。
    ref.read(petGuideSubjectSelectionProvider.notifier).reset(subject);
    await _openHomeDetail(
      PetGuidePage(initialPet: pet, fallbackSpecies: _petGuideSpecies),
    );
  }

  /// 「能不能吃」整页：把**当前展示的宠物**带进去，清单默认就是它；页内还能切到账号下
  /// 别的宠物或物种通用清单。
  ///
  /// 宠物取 [_dailyPlanPet]（与照护入口卡同一份"当前展示宠物 → HomePet"口径，含服务端
  /// 真实物种与品种）：拿不到 petId（预览兜底立绘）时传 null，页面按账号清单第一只 /
  /// 物种通用清单兜底，不会开出一张空页。
  /// 「今天吃什么」整页（一级页）：宠物卡 → 能不能吃入口 → 今日营养套餐。
  ///
  /// 用户口径 2026-10-21：「能不能吃的入口改为今天吃什么」，原来的「能不能吃」清单页
  /// 从这一页的按钮进入（见 `pet_food_daily_page.dart`）。
  Future<void> _openPetFoodSafety() async {
    await _openHomeDetail(PetFoodDailyPage(initialPet: _dailyPlanPet));
  }

  /// 「品种百科」整页：搜索犬猫品种，看性格、特点与饲养注意。
  ///
  /// 这一页与"当前是哪只宠物"无关（看的是品种本身），所以不带任何入参。
  Future<void> _openBreedWiki() async {
    await _openHomeDetail(const PetBreedWikiPage());
  }

  /// 「养宠政策」整页：进页先定位当前城市，展示该城市的管理条例、狗证办理、
  /// 办理地点与禁养品种。
  ///
  /// 政策数据是随包离线目录，页面自己负责定位与选城市；首页只负责导航，
  /// 不缓存城市（用户可能在两座城市之间往返，每次进页重新定位最准确）。
  Future<void> _openPetPolicy() async {
    await _openHomeDetail(const PetPolicyPage());
  }

  void _closeLockedDevicePrompt() {
    final prompt = _bottomPrompt.value;
    if (prompt.lockedDeviceId == null) return;
    // 只清「未绑定设备」这一层；「没有设备」那层（若有）保持原样。
    _bottomPrompt.value = _HomeBottomPrompt(noDeviceId: prompt.noDeviceId);
    widget.tabShellBridge?.setOverlayOpen(false);
  }

  /// 主 Tab 外壳返回统一入口：按当前打开的底部引导层逐层关闭，
  /// 不存在引导层时交给外壳做路由返回判断。
  void _handleHomeShellBack() {
    if (_bottomPrompt.value.noDeviceId != null) {
      _closeNoDeviceExperience();
      return;
    }
    _closeLockedDevicePrompt();
  }

  void _openLockedDeviceProduct(String deviceId) {
    // 只清「未绑定设备」这一层；「没有设备」那层（若有）保持原样。
    _bottomPrompt.value = _HomeBottomPrompt(
      noDeviceId: _bottomPrompt.value.noDeviceId,
    );
    widget.tabShellBridge?.setOverlayOpen(false);
    unawaited(_openHomeDetail(PetDeviceProductDetailPage(deviceId: deviceId)));
  }

  List<HappyTimePetOption> _happyTimePets() {
    return _pets
        .map(
          (pet) => HappyTimePetOption(
            id: pet.petId ?? 'preview:${pet.name}',
            name: pet.name,
            imageAsset: pet.image,
            imageUrl: pet.networkImageUrl,
          ),
        )
        .toList(growable: false);
  }

  void _openHappyTime() {
    unawaited(
      _openHomeDetail(
        HomeHappyTimePage(
          pets: _happyTimePets(),
          repository: _happyTimeRepository,
        ),
      ),
    );
  }

  void _closeNoDeviceExperience() {
    final prompt = _bottomPrompt.value;
    if (prompt.noDeviceId == null) return;
    _bottomPrompt.value = _HomeBottomPrompt(
      lockedDeviceId: prompt.lockedDeviceId,
    );
    widget.tabShellBridge?.setOverlayOpen(false);
  }

  /// 虚拟体验按钮：关闭引导层后进入对应设备的模拟页面。
  ///
  /// 饮水/进食走 [HomeDailyDetailPage] 的预览数据源，摄像机走
  /// [CameraVirtualLivePage] 的演示监控页（实时监控版式 + 原型画面，不建立直播
  /// 会话、不请求真实接口；页内「消息」入口再进 [CameraMessagesPage] 的预览
  /// 消息链路），猫砂盆没有独立模拟页，走 [PetDeviceVirtualDetailPage] 的模拟读数。
  ///
  /// 摄像机例外：账号**已有**摄像头设备（设备清单为准）时不进模拟页，而是进
  /// 真实设备消息页（真实事件/AI 链路）——模拟数据只服务于「还没有设备」。
  void _openVirtualExperience(String deviceId) {
    _bottomPrompt.value = _HomeBottomPrompt.none;
    widget.tabShellBridge?.setOverlayOpen(false);
    // 项圈虚拟体验（毛球运动健康模拟页）已下线，不再提供入口。
    if (deviceId == 'collar') return;
    switch (deviceId) {
      case 'water':
        unawaited(
          _openHomeDetail(
            HomeDailyDetailPage(
              metric: HomeDailyMetric.water,
              petId: _pet.petId ?? 'preview:${_pet.name}',
              repository: const PreviewHomeRepository(),
              messages: _homeMessages,
            ),
          ),
        );
      case 'feeder':
        unawaited(
          _openHomeDetail(
            HomeDailyDetailPage(
              metric: HomeDailyMetric.food,
              petId: _pet.petId ?? 'preview:${_pet.name}',
              repository: const PreviewHomeRepository(),
              messages: _homeMessages,
            ),
          ),
        );
      case 'camera':
        // 账号已有摄像头设备（设备清单为准）时必须进真实设备消息页：
        // 未接入时的模拟数据只服务于「还没有设备先看效果」。
        if (_boundCameraDevice case final camera?) {
          _openBoundCameraMessages(camera);
          return;
        }
        unawaited(
          _openHomeDetail(
            CameraVirtualLivePage(
              // 演示监控页的「消息」入口仍走预览消息链路（页面自己不知道账号
              // 设备清单，分流统一留在首页这一层）。
              onMessagesTap: () => unawaited(_openPreviewCameraMessages()),
            ),
          ),
        );
      default:
        unawaited(
          _openHomeDetail(
            PetDeviceVirtualDetailPage(deviceId: deviceId, petName: _pet.name),
          ),
        );
    }
  }

  /// 打开「虚拟体验」的**预览**消息页（未接入摄像机时的内置演示消息链路）。
  ///
  /// 入口只有一个：摄像机演示监控页（[CameraVirtualLivePage]）设备 Tab 的
  /// 「消息」行。预览数据源必须随构造参数注入：嵌套 `ProviderScope` 的 override
  /// 不会为 family provider 重建实例，页面仍会拿生产数据源 + 演示 license 发
  /// 真实请求（表现为消息列表「消息加载失败，请稍后重试」）。
  Future<void> _openPreviewCameraMessages() => _openHomeDetail(
    CameraMessagesPage(
      license: 'preview-camera',
      deviceId: 'preview-camera',
      deviceName: _homeMessages.cameraDeviceName,
      cloudPlaybackActive: true,
      canManage: true,
      preview: CameraPreviewSources(
        events: PreviewCameraEventRepository(
          language: ref.read(appLanguageProvider),
        ),
        ai: MockCameraAiRepository(
          language: ref.read(appLanguageProvider),
          delay: Duration.zero,
        ),
      ),
    ),
  );

  /// 打开账号已有摄像头设备的**真实**消息页（真实事件/AI 链路，不注入预览数据源）。
  ///
  /// 口径与家园摄像头气泡菜单的「消息」一致：先拉一次设备套餐台账（云回看态），
  /// 设备名/设备 ID 缺失时按设备页既有约定回退。
  void _openBoundCameraMessages(DeviceSummary device) {
    final license = device.license?.trim() ?? '';
    if (license.isEmpty) return;
    unawaited(
      ref.read(deviceServicePackageStateProvider(license).notifier).load(),
    );
    final ledger = ref.read(deviceServicePackageStateProvider(license)).ledger;
    final deviceId = device.deviceId.trim();
    final deviceName = device.name.trim();
    unawaited(
      _openHomeDetail(
        CameraMessagesPage(
          license: license,
          deviceId: deviceId.isNotEmpty ? deviceId : 'preview-camera',
          deviceName: deviceName.isNotEmpty
              ? deviceName
              : _homeMessages.cameraDeviceName,
          cloudPlaybackActive: ledger?.hasCloudPlayback ?? false,
          canManage: device.isOwner,
        ),
      ),
    );
  }

  /// 打开「问问毛球」知识问答页；[question] 非空时**只预填到输入框**，
  /// 是否提问由用户自己决定（照护卡的问句、首页引导问题 chips 都走这条路径），
  /// 因此点一下问句不会消耗免费提问次数。
  void _openKnowledgeQa([String? question]) {
    unawaited(
      _openHomeDetail(
        KnowledgeQaPage(
          initialQuestion: question?.trim().isEmpty ?? true ? null : question,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    HomePage.debugBuildCount++;
    // 宠物交接（新建 / 分享宠物后、快照追上之前）要整页跟着换：头部、宠物卡、
    // 底部导航都读它。写入与清空都在本页，`ref.watch` 只负责触发重建。
    ref.watch(petHandoffProvider);
    final homePets = ref.watch(homePageStateProvider.select((s) => s.pets));
    // 快乐时光品种封面预取（见 [_prefetchHappyTimeCovers]）：宠物列表一到就排队，
    // 切宠物时目标品种已经在本地，卡片直接是对应品种，不出现过渡。
    _prefetchHappyTimeCovers(homePets);
    // 快照驱动首页头部、宠物卡与设备能力等派生内容重建。
    ref.watch(homePageStateProvider.select((s) => s.snapshot));
    // 内嵌到主 Tab 外壳时底部导航由外壳渲染，本页不监听 Tab 变化，
    // 避免切 Tab 时整页重建。
    final selectedTab = widget.tabShellBridge == null
        ? ref.watch(selectedTabProvider)
        : 0;
    // 钱包余额只被顶部 Header 消费：订阅下沉到 `_HomeHeaderBalanceScope`，
    // 充值/签到/点赞同步钱包等余额写入不再触发首页整页重建。
    final knowledgeQaRepository = ref.watch(knowledgeQaRepositoryProvider);
    // 问答入口的文案在宫格内部订阅，文案变化只重建宫格子树。
    final featureGrid = Consumer(
      builder: (context, ref, _) {
        final askMessages = ref.watch(knowledgeQaMessagesProvider);
        return HomePetFeatureGrid(
          frosted: kHomeCardFrosted,
          // 与宠物卡、饮水/进食卡一致：宫格内的浅色卡也用
          // flutter_glass_ui_kit 毛玻璃。
          edgeStyle: HomeCardEdgeStyle.glassUiKit,
          messages: _homeMessages,
          ask: knowledgeQaRepository == null
              ? null
              : HomeAskEntry(
                  id: 'ask',
                  pillLabel: askMessages.entryPillLabel,
                  pillCaption: askMessages.entryPillCaption,
                  questions: askMessages.entryTypingQuestions,
                  suggestions: askMessages.entrySuggestionChips,
                  semanticLabel: askMessages.pageTitle,
                  // 点整卡、发送按钮、建议问题都进问答页，并把问句带过去预填。
                  onAsk: _openKnowledgeQa,
                ),
        );
      },
    );
    final showsHappyTimeCard = debugShowHomeHappyTimeCard;
    final page = AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemStatusBarContrastEnforced: false,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        extendBody: true,
        extendBodyBehindAppBar: true,
        // 2026-11-25 用户口径（逐字）：「为啥在品种百科页面搜索后，然后此时点击返回到
        // 毛球小屋页面，毛球小屋的背景图片会从上面移动到正常位置，会有变化」——首页
        // 自己没有输入框，却按默认 `resizeToAvoidBottomInset: true` 响应键盘：二级页
        // （如品种百科搜索）弹键盘时这一层的 body 被压矮，铺满的背景图随之重算
        // `BoxFit.cover` 的裁切比例；键盘收起 / 返回时高度长回去，背景就「从上往下
        // 移回正常位置」。关掉它，首页高度不再随键盘变化。
        resizeToAvoidBottomInset: false,
        // 用户口径 2026-10-15：毛球小屋的页面底与「设备」页对齐——草坪插画做高斯
        // 模糊后铺满 + 暖白蒙层（原先是全 App 通用的**极光底** `PetAppBackground`）。
        // Scaffold 底色留近白兜底，底图解码前不会闪黑。
        backgroundColor: PetColors.homeCanvas,
        body: LayoutBuilder(
          builder: (context, constraints) {
            // 手机（< 600dp）**撑满**，只有平板 / 大屏才居中定宽 390。
            //
            // 390 定宽这套本来只服务 iPad（出图目标 `home_page_ipad`：1024 宽时外壳居中
            // 定宽 390）。早先它 `min(maxWidth, 390)` 无条件生效，于是 430dp 的手机
            // （iPhone Pro Max / 大屏安卓）内容被压成 390 居中 → 左右各多出
            // (430 − 390) / 2 = 20dp，再叠加列表自己的 `pageGutter`(20dp)，就是用户
            // 2026-10-13 报的「毛球小屋左右空白很大、我的 / 设备 / 福利中心正常」
            // ——别的 tab 没有这层外壳。
            final shellWidth = constraints.maxWidth >= 600
                ? 390.0
                : constraints.maxWidth;
            final systemTop = MediaQuery.paddingOf(context).top;
            final bottomInset = MediaQuery.paddingOf(context).bottom;

            return Center(
              child: SizedBox(
                width: shellWidth,
                height: constraints.maxHeight,
                child: Stack(
                  children: [
                    const Positioned.fill(
                      // 首页页底保持**暖白插画底**（草坪插画做高斯模糊后铺满 +
                      // 暖白蒙层）：2026-10-23 那轮全 App 换薄荷白时首页也被一起
                      // 换掉，2026-10-25 用户口径「app首页不要改，不要改成那个
                      // 颜色」把首页单独回退回来。底图 / 模糊 / 蒙层仍只有
                      // `FurballBlurredIllustrationBackground` 一份实现，这里经
                      // [HomeBackdrop] 只绑定首页的暖白三色。
                      //
                      // 键名保留：预览外壳与既有断言仍按 `home-background-paint`
                      // 找这一层。
                      child: HomeBackdrop(
                        key: ValueKey('home-background-paint'),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: systemTop + HomeHeader.height,
                      bottom: 0,
                      child: NotificationListener<OverscrollIndicatorNotification>(
                        onNotification:
                            defaultTargetPlatform == TargetPlatform.android
                            ? (notification) {
                                // Android 的 StretchingOverscrollIndicator 在
                                // 下拉过冲时会把整个滚动视图隔离进 ImageFilter
                                // 拉伸层，导致宠物卡 BackdropFilter 玻璃模糊
                                // 采样不到背景而闪丢（flutter/flutter#138940）。
                                // 首页已有毛小球下拉刷新指示器，这里禁用平台
                                // 拉伸反馈，让玻璃效果恒定；返回 false 让通知
                                // 继续冒泡，指示器在 dispatch 结束后读取
                                // accepted=false 即不再应用拉伸。
                                notification.disallowIndicator();
                                return false;
                              }
                            : null,
                        child: PrototypePullToRefresh(
                          key: const ValueKey('home-pull-refresh'),
                          keyPrefix: 'home-pull-refresh',
                          indicatorTopInset: 8,
                          labelTextScaler: TextScaler.noScaling,
                          onRefresh: _refreshHome,
                          child: CustomScrollView(
                            key: const PageStorageKey('home-scroll'),
                            controller: _scrollController,
                            // 预取 / 保留范围：默认 250dp 会让「滑下去再滑回来」把
                            // 同一批玻璃卡反复销毁重建，而单张卡的首次栅格极贵
                            // （σ22 离屏模糊 + 3 次 mask 模糊 + saveLayer，见
                            // `widgets/home_card_frame.dart`），这就是上下滑周期
                            // 性卡一下的直接来源。600dp ≈ 一屏半：覆盖用户典型
                            // 的「宠物卡 ↔ 快乐时光」来回滑，又不至于把整张地图卡
                            // （惰性列表里的原生平台视图）长期挂在预取区里。
                            // 只影响预取/保留范围，不改布局、命中、语义与滚动范围。
                            //
                            // 注意：Flutter 3.41 起 `cacheExtent` 已废弃，像素口径的
                            // 写法是 `ScrollCacheExtent.pixels(...)`。
                            scrollCacheExtent: const ScrollCacheExtent.pixels(
                              600,
                            ),
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: ClampingScrollPhysics(),
                            ),
                            clipBehavior: Clip.hardEdge,
                            slivers: [
                              SliverPadding(
                                padding: EdgeInsets.fromLTRB(
                                  PetSizes.pageGutter,
                                  // 列表顶距：页头内容在 `HomeHeader.height`（60dp）
                                  // 行内垂直居中后整体下移 7dp，首项同步补 7。
                                  7,
                                  PetSizes.pageGutter,
                                  PetSizes.bottomNavigationFloatingExtent +
                                      PetSizes.dockedBottomNavigationClearance +
                                      bottomInset,
                                ),
                                sliver: SliverList.list(
                                  // 每个模块的尾随间距
                                  // `PetSpacing.homeCardStack` 贴在模块自己底部；
                                  // 各段间距数值一字未改——原来独立的 `SizedBox`
                                  // 换成同值的尾随 `Padding`，列表末尾那块不带尾随间距。
                                  children: [
                                    // 首张宠物卡**不做顶边渐隐**。
                                    //
                                    // 用户口径（2026-10-12，附首页截图两个红框圈住卡片两个顶角）：
                                    // 「这个角不对，要高光高透，圆角」。卡面自换成高透玻璃之后，卡片
                                    // 的边界全靠 `HomeCardFrame` 那一圈白高光边 + 四角高光晕给；再在
                                    // 首项上罩一层渐隐，等于把这道边界连同两个圆角一起擦掉——于是卡片
                                    // 左 / 右边线从半空中冒出一截直边，读起来就是「这边没有圆角」。
                                    //
                                    // 渐隐当初（2026-10-10）是为了盖住「顶部实面下沿那道硬切边」：
                                    // 那时的卡面是近乎不透明的暖白卡纸，顶边是一条实线；现在卡面已是
                                    // 高透玻璃，顶边自己就是一条柔和的白高光边，不再需要遮罩（§33）。
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: PetSpacing.homeCardStack,
                                      ),
                                      child: Builder(
                                        builder: (context) {
                                          final petMotion =
                                              _homePetDefaultMotion;
                                          final card = HomePlayCard(
                                            frosted: kHomeCardFrosted,
                                            edgeStyle:
                                                HomeCardEdgeStyle.glassUiKit,
                                            liquidGlass:
                                                PetHomeLiquidGlass.standard,
                                            animationAsset: petMotion.animation,
                                            stillAsset: petMotion.still,
                                            messages: _homeMessages,
                                            sharedByDisplayName:
                                                _pet.sharedByDisplayName,
                                          );
                                          if (_pets.length < 2) return card;
                                          return GestureDetector(
                                            behavior:
                                                HitTestBehavior.translucent,
                                            onHorizontalDragStart:
                                                _handlePetSwipeStart,
                                            onHorizontalDragUpdate:
                                                _handlePetSwipeUpdate,
                                            onHorizontalDragEnd:
                                                _handlePetSwipeEnd,
                                            child: card,
                                          );
                                        },
                                      ),
                                    ),
                                    // 宠物卡下方那排快捷入口（用户口径 2026-10-16：
                                    // 「在毛球小屋的宠物卡片下面加一排这个按钮」）——
                                    // 四个功能页里「能不能吃」与「品种百科」已接入
                                    // （走 `_openPetFoodSafety` / `_openBreedWiki`），
                                    // 其余两个仍是**只做 UI** 的统一轻提示，接入后逐个
                                    // 换成各自路由即可（见 `HomeQuickEntries`）。
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: PetSpacing.homeCardStack,
                                      ),
                                      child: HomeQuickEntries(
                                        frosted: kHomeCardFrosted,
                                        edgeStyle: HomeCardEdgeStyle.glassUiKit,
                                        items: [
                                          HomeQuickEntry(
                                            kind: HomeQuickEntryKind.guide,
                                            label:
                                                _homeMessages.quickEntryGuide,
                                            semanticLabel:
                                                _homeMessages.quickEntryGuide,
                                            // **不带红点**（用户口径 2026-12-03：「新手指南不要
                                            // 那个红点哦」）：原先照参考图挂了一枚恒亮占位红点，
                                            // 现在整排换成成品图标，这一枚也回到干净的图片本身。
                                            //
                                            // 入口接的是已落地的指南页（`_openPetGuide()`）；红点那套
                                            // 「按物种记看过」的驱动（`petGuideSeenProvider`）按上面这条
                                            // 口径不接——用户要的就是这一枚没有红点。
                                            showDot: false,
                                            onTap: () =>
                                                unawaited(_openPetGuide()),
                                          ),
                                          HomeQuickEntry(
                                            kind: HomeQuickEntryKind.canEat,
                                            label:
                                                _homeMessages.quickEntryCanEat,
                                            semanticLabel:
                                                _homeMessages.quickEntryCanEat,
                                            onTap: () =>
                                                unawaited(_openPetFoodSafety()),
                                          ),
                                          HomeQuickEntry(
                                            kind: HomeQuickEntryKind.policy,
                                            label:
                                                _homeMessages.quickEntryPolicy,
                                            semanticLabel:
                                                _homeMessages.quickEntryPolicy,
                                            onTap: () =>
                                                unawaited(_openPetPolicy()),
                                          ),
                                          HomeQuickEntry(
                                            kind: HomeQuickEntryKind.breedWiki,
                                            label: _homeMessages
                                                .quickEntryBreedWiki,
                                            semanticLabel: _homeMessages
                                                .quickEntryBreedWiki,
                                            onTap: () =>
                                                unawaited(_openBreedWiki()),
                                          ),
                                        ],
                                      ),
                                    ),
                                    // 宠物档案 / 照护日历：两个同级常驻入口卡（同尺寸、
                                    // 同权重），不改变现有四个底部主 Tab。
                                    const Padding(
                                      padding: EdgeInsets.only(
                                        bottom: PetSpacing.homeCardStack,
                                      ),
                                      child: HomeArchiveCalendarEntries(),
                                    ),
                                    // 首页所有整宽卡共用同一个竖直间距
                                    // `PetSpacing.homeCardStack`（15dp）：宠物卡 /
                                    // 宫格 / 快乐时光 / 饮水进食之间处处一致。
                                    // 这道间距贴在各自模块底部；快乐时光不出时，
                                    // 宫格就是最后一项，不再留尾随间距。
                                    Padding(
                                      padding: EdgeInsets.only(
                                        bottom: showsHappyTimeCard
                                            ? PetSpacing.homeCardStack
                                            : 0,
                                      ),
                                      child: RepaintBoundary(
                                        child: featureGrid,
                                      ),
                                    ),
                                    // 快乐时光入口始终可见：私人回忆不依赖设备
                                    // 当前是否在线，没有设备时页内显示空态。
                                    if (showsHappyTimeCard)
                                      RepaintBoundary(
                                        child: HomeFamilyMomentCard(
                                          messages: _homeMessages,
                                          species: _homePetSpecies,
                                          breed: petBreedCanonicalName(
                                            _homePetBreedStored,
                                          ),
                                          onTap: _openHappyTime,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // 状态栏那一条不再单独挂一层 `PetTopSolidSurface`（2026-11-17）：
                    // 它铺的是「按视口对齐的同一张底」，而这层页面底（上面那个
                    // `Positioned.fill` 的 [HomeBackdrop]）本来就画在同一视口顶端，
                    // 两者逐像素重合。正文区从 `systemTop + HomeHeader.height` 起排、
                    // 滚动内容进不到
                    // 这条带子里，所以它纯粹是第二张整屏模糊——删掉后主 Tab 每页只剩
                    // 一张模糊底，顶栏那条的观感不变。
                    Positioned(
                      left: 0,
                      right: 0,
                      top: systemTop,
                      child: HomeHeader(
                        key: const ValueKey('home-header'),
                        pet: _pet,
                        onPetTap: _showPetSwitcher,
                        onAddTap: _showPetEntryChoice,
                        messages: _homeMessages,
                      ),
                    ),
                    if (widget.tabShellBridge == null)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: PetBottomNav(
                          key: const ValueKey('home-bottom-nav'),
                          entryIndex: widget.navEntryIndex,
                          petName: _pet.name,
                          petImage: _pet.image,
                          petImageUrl: _pet.networkImageUrl,
                          htmlHomeStyle: true,
                          dockedStyle: true,
                          pairAvatarStyle: true,
                          htmlLabelFontSize: _homeNavLabelFontSize,
                          selectedIndex: selectedTab,
                          onSelected: _onNavSelected,
                        ),
                      ),
                    // 底部引导层订阅 notifier：开关引导层只重建这一段，
                    // 页面与其余卡片不重建（§4.3 TEST-04）。两个引导层互斥，
                    // 且都是 `Positioned.fill`，所以这里用 `Positioned.fill` 套一层
                    // 内层 `Stack`（同一个矩形、同样的默认 fit/alignment）——
                    // 布局与原先「直接挂在页面 Stack 上」逐像素一致。
                    Positioned.fill(
                      child: ValueListenableBuilder<_HomeBottomPrompt>(
                        valueListenable: _bottomPrompt,
                        builder: (context, prompt, _) => Stack(
                          children: [
                            if (prompt.lockedDeviceId case final deviceId?)
                              buildPetDeviceProductPrompt(
                                deviceId: deviceId,
                                safeBottom: bottomInset,
                                onClose: _closeLockedDevicePrompt,
                                onViewProduct: () =>
                                    _openLockedDeviceProduct(deviceId),
                                // 未绑定设备的主按钮是「虚拟体验」：先假装体验这台设备
                                // （猫砂盆走模拟详情页；项圈虚拟体验已下线）。
                                onExperience: deviceId == 'collar'
                                    ? null
                                    : () => _openVirtualExperience(deviceId),
                              ),
                            if (prompt.noDeviceId case final deviceId?
                                when deviceId != 'collar')
                              buildNoDeviceExperiencePrompt(
                                deviceId: deviceId,
                                safeBottom: bottomInset,
                                onClose: _closeNoDeviceExperience,
                                onExperience: () =>
                                    _openVirtualExperience(deviceId),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    if (widget.tabShellBridge != null) return page;
    // `canPop` 依赖引导层：只让这一层随 notifier 重建，`page`（重内容）
    // 作为 `child` 原样复用，不会被重建。
    return ValueListenableBuilder<_HomeBottomPrompt>(
      valueListenable: _bottomPrompt,
      builder: (context, prompt, child) => PopScope(
        canPop: !prompt.isOpen,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) _handleHomeShellBack();
        },
        child: child!,
      ),
      child: page,
    );
  }
}
