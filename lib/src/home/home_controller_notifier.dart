import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../network/api_transport_types.dart';
import '../widgets/pet_signed_url_image.dart';
import 'home_models.dart';
import 'home_repository.dart';

enum HomePagePhase { initialLoading, content, switching, noPets, error }

const _unset = Object();

final class HomePageState {
  const HomePageState({
    required this.phase,
    required this.pets,
    required this.snapshot,
    required this.lastFailure,
    required this.failureSequence,
  });

  final HomePagePhase phase;
  final List<HomePet> pets;
  final HomeDashboardSnapshot? snapshot;
  final HomeFailure? lastFailure;
  final int failureSequence;

  static const initial = HomePageState(
    phase: HomePagePhase.initialLoading,
    pets: <HomePet>[],
    snapshot: null,
    lastFailure: null,
    failureSequence: 0,
  );
}

final class HomeControllerNotifier extends Notifier<HomePageState> {
  RequestCancellation? _cancellation;
  HomeRepository? _fallbackRepository;
  int _generation = 0;
  int _failureSequence = 0;
  bool _disposed = false;

  /// 宠物列表最近一次成功拉取的时刻（本 Notifier 生命周期内）。
  ///
  /// 宠物 `avatarUrl` 是服务端**短期签名地址**（实测腾讯云 COS `q-sign-time`
  /// 有效期 2 小时，签名起点即该次响应时刻）。签名过期后，任何「尚未解码缓存
  /// 过」的头像尺寸都会取图失败并回退默认图，且展示侧不会自行重试——只有重新
  /// 拉一次宠物列表拿到新签名才能恢复。这里记录载荷年龄，「我的」页据此判断
  /// 是否需要静默续签；不放进 [HomePageState] 是因为它变化时不需要任何重建。
  DateTime? _petsLoadedAt;

  /// 宠物媒体地址续签阈值：服务端签名窗口 2 小时，留 30 分钟余量。
  static const petMediaUrlRenewAfter = Duration(minutes: 90);

  /// Splash 并行预取的 dashboard 结果最多等待预算（超出即回退常规加载）。
  static const _dashboardPreloadBudget = Duration(milliseconds: 800);

  DateTime? get petsLoadedAt => _petsLoadedAt;

  /// 当前宠物清单里的媒体地址是否已接近/超过签名有效期。
  ///
  /// 本会话尚未取过列表（[petsLoadedAt] 为空）时返回 false：那种情况由既有的
  /// 初始化链路负责取数，续签不该抢在它前面。[now] 仅用于测试注入时钟。
  bool petsMediaUrlsStale({
    DateTime? now,
    Duration maxAge = petMediaUrlRenewAfter,
  }) {
    final loadedAt = _petsLoadedAt;
    if (loadedAt == null) return false;
    return (now ?? DateTime.now()).difference(loadedAt) >= maxAge;
  }

  HomeRepository? get _repository {
    final providerRepository = ref.read(homeRepositoryProvider);
    if (providerRepository != null) return providerRepository;
    return _fallbackRepository;
  }

  HomePagePhase get phase => state.phase;
  List<HomePet> get pets => state.pets;
  HomeDashboardSnapshot? get snapshot => state.snapshot;
  HomePet? get selectedPet => state.snapshot?.pet;
  HomeFailure? get lastFailure => state.lastFailure;
  int get failureSequence => state.failureSequence;

  @override
  HomePageState build() {
    // Riverpod 在 provider invalidate 后重建时复用同一 Notifier 实例并重新
    // 执行 build()（见 Notifier 文档：实例在 build 之间保留），因此必须重置
    // 上一次生命周期遗留的一次性状态；否则重建后的实例会带着 _disposed=true
    // 运行，initialize 的 _isCurrent 永远不通过，首页停留在初始加载态。
    _disposed = false;
    _generation = 0;
    _failureSequence = 0;
    _petsLoadedAt = null;
    _cancellation?.cancel();
    _cancellation = null;
    _fallbackRepository = null;
    // 重建后不得沿用上一生命周期的在飞刷新引用。
    _refreshInFlight = null;
    _refreshPetId = null;
    _dashboardRefreshCancellation?.cancel();
    _dashboardRefreshCancellation = null;
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
      _cancellation?.cancel();
      _cancellation = null;
      _dashboardRefreshCancellation?.cancel();
      _dashboardRefreshCancellation = null;
      _fallbackRepository = null;
    });
    return HomePageState.initial;
  }

  Future<void> initialize({
    String? preferredPetId,
    HomeRepository? repository,
    List<HomePet>? preloadedPets,
    Future<HomeResult<HomeDashboardSnapshot>>? preloadedDashboard,
  }) async {
    final resolvedRepository = repository ?? _repository;
    if (resolvedRepository == null) return;
    if (ref.read(homeRepositoryProvider) == null && repository != null) {
      _fallbackRepository = resolvedRepository;
    }
    final generation = _beginRequest(HomePagePhase.initialLoading);
    final cancellation = _cancellation!;
    // §7.1：Splash 冷启动预取成功的 pets 直接 seed（本页仍是权威后续来源：
    // refresh/下拉刷新仍走网络 getPets），失败/为空时保持原拉取语义。
    if (preloadedPets case final pets? when pets.isNotEmpty) {
      state = _copy(pets: List<HomePet>.unmodifiable(pets));
      _markPetsLoaded();
    } else {
      final petsResult = await resolvedRepository.getPets(
        cancellation: cancellation,
      );
      if (!_isCurrent(generation)) return;

      switch (petsResult) {
        case HomeFailed<List<HomePet>>(:final failure):
          _recordFailure(failure, HomePagePhase.error);
          return;
        case HomeSucceeded<List<HomePet>>(:final value):
          state = _copy(pets: List<HomePet>.unmodifiable(value));
          _markPetsLoaded();
      }
    }

    if (state.pets.isNotEmpty) _notify();

    if (state.pets.isEmpty) {
      state = _copy(phase: HomePagePhase.noPets);
      _notify();
      return;
    }

    final requestedPet = preferredPetId == null
        ? null
        : state.pets.where((pet) => pet.petId == preferredPetId).firstOrNull;
    final pet = requestedPet ?? state.pets.first;
    // §7.1：Splash 期间已并行发起 dashboard 预取时，这里最多等 [_dashboardPreloadBudget]
    // 复用其结果（跳过二次请求）；超时/取消回退常规加载，预取失败按同一次请求的
    // 失败语义处理，避免把「预取失败」误判成首屏失败或重复请求。
    if (preloadedDashboard != null) {
      HomeResult<HomeDashboardSnapshot>? preloaded;
      try {
        preloaded = await preloadedDashboard.timeout(_dashboardPreloadBudget);
      } on Object {
        preloaded = null;
      }
      if (!_isCurrent(generation)) return;
      switch (preloaded) {
        case HomeSucceeded<HomeDashboardSnapshot>(:final value):
          state = _copy(
            snapshot: value,
            lastFailure: null,
            phase: HomePagePhase.content,
          );
          return;
        case HomeFailed<HomeDashboardSnapshot>(:final failure):
          if (failure.kind != HomeFailureKind.cancelled) {
            _recordFailure(failure, HomePagePhase.error);
            return;
          }
        case null:
          break;
      }
    }
    await _loadInitialDashboard(
      pet,
      repository: resolvedRepository,
      generation: generation,
      cancellation: cancellation,
    );
  }

  /// 在飞的刷新（在飞合并）。
  ///
  /// [refresh] 有 3 处调用点（设备页增删设备后、首页下拉刷新、首页回前台），
  /// 相邻触发会在同一刻各调一次；而 [initialize] 经 `_beginRequest` 每次都会
  /// **取消上一个在飞请求再重发**——被取消的那个其实已经发出，等于产生重复 wire
  /// 请求（并对已画出的骨架闪一次 loading）。
  ///
  /// 只在「同一次刷新仍在飞、且期间没有别的请求把它顶掉」时合并：`selectPet`/
  /// 直接 `initialize` 会推进 `_generation`，此时不合并、按原语义重新发。
  Future<void>? _refreshInFlight;
  String? _refreshPetId;
  int _refreshGeneration = 0;

  /// 在飞的「静默重拉首页快照」请求（见 [refreshDashboard]）。
  RequestCancellation? _dashboardRefreshCancellation;

  /// [force] = **必须拿删除后的权威列表**：跳过在飞合并，直接取消旧请求并重拉。
  ///
  /// 删除宠物成功后不能复用「删除前已在飞」的那次刷新——它的响应可能是删除前的
  /// 快照，会把刚移除的宠物又写回列表。其它刷新入口不传，合并语义不变。
  Future<void> refresh({String? preferredPetId, bool force = false}) {
    final petId = preferredPetId ?? selectedPet?.petId;
    final existing = _refreshInFlight;
    if (!force &&
        existing != null &&
        _refreshPetId == petId &&
        _refreshGeneration == _generation) {
      return existing;
    }
    late final Future<void> operation;
    operation = initialize(preferredPetId: petId).whenComplete(() {
      if (identical(_refreshInFlight, operation)) {
        _refreshInFlight = null;
        _refreshPetId = null;
      }
    });
    _refreshInFlight = operation;
    _refreshPetId = petId;
    // `initialize` 在首个 await 之前已同步执行 `_beginRequest`，此处取到的就是
    // 本次刷新自己的 generation。
    _refreshGeneration = _generation;
    return operation;
  }

  /// 静默重拉**当前宠物**的首页快照：不切加载态、不重拉宠物列表。
  ///
  /// 用于「设备 ↔ 宠物的绑定关系变了」之后（项圈绑定 / 换绑宠物）：首页运动健康
  /// 卡是否接入、运动时长 / 距离 / 体温都来自快照里的 `deviceCapabilities` 与
  /// `activityStats`，而首页是保活的主 Tab，切回来不会自己重取——此前要等用户
  /// 手动下拉（用户口径 2026-12-03：「绑定宠物之后，返回毛球小屋界面要自动重新
  /// 加载毛球运动健康。现在必须手动下滑加载。」）。
  ///
  /// 快照还没落地（首屏未完成 / 首屏失败）时退回既有的整页 [refresh]；静默刷新
  /// 自身失败不改首页任何状态：保留上一份快照，用户下拉仍可重试。
  Future<void> refreshDashboard() async {
    final pet = state.snapshot?.pet;
    if (pet == null) {
      await refresh();
      return;
    }
    final repository = _repository;
    if (repository == null) return;
    final generation = _generation;
    _dashboardRefreshCancellation?.cancel();
    final cancellation = RequestCancellation();
    _dashboardRefreshCancellation = cancellation;
    final result = await repository.getDashboard(
      pet: pet,
      localDate: ref.read(appClockProvider)(),
      cancellation: cancellation,
    );
    if (!_isCurrent(generation) ||
        !identical(_dashboardRefreshCancellation, cancellation)) {
      return;
    }
    _dashboardRefreshCancellation = null;
    if (result case HomeSucceeded<HomeDashboardSnapshot>(:final value)) {
      state = _copy(snapshot: value);
    }
  }

  /// 用刚拉取的宠物清单做**轻量续签式写回**：只替换 `pets`（已拉过就等于最新
  /// 签名地址），并把同 `petId` 的首页快照宠物一起换掉（顶部头像/底部导航头像
  /// 读的是快照宠物），不进入 loading、不重拉 dashboard、不推进 generation。
  ///
  /// 与 [refresh] 的区别：`refresh()` 走 [initialize] → `_beginRequest` 会把首页
  /// 切到 `initialLoading` 并重拉看板——「我的」页只是发现头像签名过期时，不该
  /// 让首页闪一次骨架。空清单直接忽略：续签只服务于「本来就有宠物」的账号。
  void applyPets(List<HomePet> pets) {
    if (pets.isEmpty) return;
    _markPetsLoaded();
    final snapshot = state.snapshot;
    final snapshotPet = snapshot?.pet;
    final renewed = snapshotPet == null
        ? null
        : pets.where((pet) => pet.petId == snapshotPet.petId).firstOrNull;
    state = _copy(
      pets: List<HomePet>.unmodifiable(pets),
      snapshot: renewed == null || identical(renewed, snapshotPet)
          ? snapshot
          : HomeDashboardSnapshot(
              pet: renewed,
              deviceCapabilities: snapshot!.deviceCapabilities,
              care: snapshot.care,
              voice: snapshot.voice,
              activityStats: snapshot.activityStats,
            ),
    );
  }

  void _markPetsLoaded() {
    _petsLoadedAt = DateTime.now();
  }

  /// 把「刚保存成功的宠物」写回首页数据源：换掉清单里同 id 的那只，并把同 id 的
  /// 首页快照宠物一起换掉（顶部头像、底部导航头像、宠物卡都读这两处）。
  ///
  /// **同一个实例重复写直接返回**：保存成功后「宠物详情页」自己写一次，
  /// `ProfilePage.onPetUpdated` 那条路（从毛球小屋顶栏进来的 ProfilePage）还会再写
  /// 一次同一个实例，重复写不产生新状态、也不该多通知一次监听者（首页会多重建一帧）。
  void applyUpdatedPet(HomePet pet) {
    final index = state.pets.indexWhere(
      (candidate) => candidate.petId == pet.petId,
    );
    if (index < 0) return;
    final previous = state.pets[index];
    if (identical(previous, pet)) return;
    _evictAvatarThumbIfChanged(previous, pet);
    final pets = state.pets.toList(growable: false)..[index] = pet;
    final snapshot = state.snapshot;
    final dashboardSnapshot = snapshot;
    state = _copy(
      pets: List<HomePet>.unmodifiable(pets),
      snapshot:
          dashboardSnapshot != null && dashboardSnapshot.pet.petId == pet.petId
          ? HomeDashboardSnapshot(
              pet: pet,
              deviceCapabilities: dashboardSnapshot.deviceCapabilities,
              care: dashboardSnapshot.care,
              voice: dashboardSnapshot.voice,
              activityStats: dashboardSnapshot.activityStats,
            )
          : dashboardSnapshot,
    );
  }

  /// 头像换过就丢掉这只宠物的缩略图缓存（大头针头像）。
  ///
  /// 比较的是**去掉签名参数后的稳定标识**（`petStableMediaIdentity`）：服务端每次
  /// 响应都会重新签名，直接比 URL 会把「只改了个名字」也当成换头像，白丢缓存再重下。
  void _evictAvatarThumbIfChanged(HomePet previous, HomePet next) {
    final before = petStableMediaIdentity(previous.avatarUrl ?? '');
    final after = petStableMediaIdentity(next.avatarUrl ?? '');
    if (before == after) return;
    unawaited(ref.read(petAvatarThumbRepositoryProvider).evictPet(next.petId));
  }

  /// 删除接口成功后的**本地收口**：把该宠物从列表里移除；若删的正是当前宠物，
  /// 同时清空快照，绝不让本地 `current pet` 继续指向已删除的 `petId`。
  ///
  /// 返回下一次刷新应优先选择的 `petId`：
  /// * 删的是当前宠物 → 剩余第一只（没有则 `null`）；
  /// * 删的不是当前宠物 → 保持当前快照宠物（没有则 `null`），不能借机切宠。
  ///
  /// 只改本地状态、**不在这里发网络**：调用方随后必须 `refresh(preferredPetId: ...)`
  /// 拉服务端权威列表（并让空列表收敛到 `noPets`）。**不做乐观删除**：只能在删除
  /// 接口成功（含幂等 / 404 已删除）之后调用。
  String? removeDeletedPet(String petId) {
    final id = petId.trim();
    if (id.isEmpty) return state.snapshot?.pet.petId;
    final remaining = state.pets
        .where((pet) => pet.petId != id)
        .toList(growable: false);
    if (remaining.length == state.pets.length) {
      return state.snapshot?.pet.petId;
    }
    // 删除前已在飞的刷新结果可能还包含这只宠物：取消并推进代次，让它的回包作废，
    // 避免刚移除的宠物被旧快照写回列表（调用方随后会强制重拉权威列表）。
    _cancellation?.cancel();
    _cancellation = null;
    _generation += 1;
    _refreshInFlight = null;
    _refreshPetId = null;
    final previousSnapshot = state.snapshot;
    final removedCurrent = previousSnapshot?.pet.petId == id;
    final nextPetId = removedCurrent
        ? (remaining.isEmpty ? null : remaining.first.petId)
        : previousSnapshot?.pet.petId;
    state = _copy(
      pets: List<HomePet>.unmodifiable(remaining),
      snapshot: removedCurrent ? null : previousSnapshot,
      phase: removedCurrent || remaining.isEmpty
          ? HomePagePhase.initialLoading
          : state.phase,
      lastFailure: null,
    );
    return nextPetId;
  }

  Future<HomeFailure?> selectPet(HomePet pet) async {
    final resolvedRepository = _repository;
    if (resolvedRepository == null || state.snapshot?.pet.petId == pet.petId) {
      return null;
    }
    final previousSnapshot = state.snapshot;
    final generation = _beginRequest(HomePagePhase.switching);
    final selectResult = await resolvedRepository.selectCurrentPet(
      petId: pet.petId,
      cancellation: _cancellation,
    );
    if (!_isCurrent(generation)) return null;
    switch (selectResult) {
      case HomeSucceeded<void>():
        break;
      case HomeFailed<void>(:final failure):
        _recordFailure(
          failure,
          previousSnapshot == null
              ? HomePagePhase.error
              : HomePagePhase.content,
        );
        return failure;
    }
    final result = await resolvedRepository.getDashboard(
      pet: pet,
      localDate: ref.read(appClockProvider)(),
      cancellation: _cancellation,
    );
    if (!_isCurrent(generation)) return null;

    switch (result) {
      case HomeSucceeded<HomeDashboardSnapshot>(:final value):
        state = _copy(
          snapshot: value,
          lastFailure: null,
          phase: HomePagePhase.content,
        );
        return null;
      case HomeFailed<HomeDashboardSnapshot>(:final failure):
        state = _copy(snapshot: previousSnapshot);
        _recordFailure(
          failure,
          previousSnapshot == null
              ? HomePagePhase.error
              : HomePagePhase.content,
        );
        return failure;
    }
  }

  Future<void> _loadInitialDashboard(
    HomePet pet, {
    required HomeRepository repository,
    required int generation,
    required RequestCancellation cancellation,
  }) async {
    final result = await repository.getDashboard(
      pet: pet,
      localDate: ref.read(appClockProvider)(),
      cancellation: cancellation,
    );
    if (!_isCurrent(generation)) return;
    switch (result) {
      case HomeSucceeded<HomeDashboardSnapshot>(:final value):
        state = _copy(
          snapshot: value,
          lastFailure: null,
          phase: HomePagePhase.content,
        );
      case HomeFailed<HomeDashboardSnapshot>(:final failure):
        _recordFailure(failure, HomePagePhase.error);
    }
  }

  HomePageState _copy({
    HomePagePhase? phase,
    List<HomePet>? pets,
    Object? snapshot = _unset,
    Object? lastFailure = _unset,
    int? failureSequence,
  }) {
    return HomePageState(
      phase: phase ?? state.phase,
      pets: pets ?? state.pets,
      snapshot: identical(snapshot, _unset)
          ? state.snapshot
          : snapshot as HomeDashboardSnapshot?,
      lastFailure: identical(lastFailure, _unset)
          ? state.lastFailure
          : lastFailure as HomeFailure?,
      failureSequence: failureSequence ?? state.failureSequence,
    );
  }

  int _beginRequest(HomePagePhase phase) {
    _cancellation?.cancel();
    _cancellation = RequestCancellation();
    _generation += 1;
    state = _copy(phase: phase, lastFailure: null);
    return _generation;
  }

  bool _isCurrent(int generation) {
    return !_disposed && generation == _generation;
  }

  void _recordFailure(HomeFailure failure, HomePagePhase phase) {
    if (failure.kind == HomeFailureKind.cancelled) return;
    _failureSequence += 1;
    state = _copy(
      lastFailure: failure,
      failureSequence: _failureSequence,
      phase: phase,
    );
  }

  void _notify() {
    // Setting state through Notifier is the notification boundary.
  }
}

final homePageStateProvider =
    NotifierProvider<HomeControllerNotifier, HomePageState>(
      HomeControllerNotifier.new,
    );
