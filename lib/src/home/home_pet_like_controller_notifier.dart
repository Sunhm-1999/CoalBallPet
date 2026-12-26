import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/in_flight_task.dart';
import '../app/providers/device_ui_providers.dart';
import '../first_use/first_use_repository.dart' show SecureUuidV7Generator;
import '../network/api_client.dart';
import '../profile/profile_data_controller_notifier.dart';
import 'home_pet_like_api.dart';
import 'home_pet_like_config.dart';
import 'home_pet_like_models.dart';
import 'home_pet_like_notifier.dart';
import 'home_pet_like_repository.dart';

/// 爱心点赞服务端数据源。
///
/// 默认 null：预览与测试沿用本地点赞统计（`homePetLikeStatsProvider`）；
/// 生产链路 `main.dart` 固定装配 `productionPetLikeRepositoryProvider`
/// （Remote 真实接口，mock 仓储已移除）。
final petLikeRepositoryProvider = Provider<PetLikeRepository?>((ref) => null);

/// 本地离线点赞队列的 shared_preferences 键前缀（按 petId 独立）。
const homePetLikeQueuePrefsPrefix = 'home_pet_like_queue_';

String _queuePrefsKey(String petId) => '$homePetLikeQueuePrefsPrefix$petId';

/// 一次双击点赞（或本地兜底点赞）的最终结果，供页面决定 toast/庆祝。
enum PetLikeTapOutcome { accepted, capReached, alreadyCapped, failed }

final class PetLikeTapResult {
  const PetLikeTapResult({
    required this.outcome,
    this.newAchievements = const <PetLikeNewAchievement>[],
    this.levelUpTo = 0,
  });

  final PetLikeTapOutcome outcome;

  /// 本次提交新解锁的成就（服务端自动发放，客户端只展示）。
  final List<PetLikeNewAchievement> newAchievements;

  /// 本次提交升级到的等级；无升级为 0。
  final int levelUpTo;

  bool get hasLevelUp => levelUpTo > 0;
}

/// 单只宠物爱心点赞状态。
///
/// [server] 为服务端快照（权威数据）；未取得快照前 [offlineStats] 展示本地
/// 兜底统计，首次成功拉到快照后本地统计即让位给服务端口径（不回填）。
/// [viewStats] 是服务端/本地基准叠加待确认点赞后的乐观展示值，页面统一读它。
final class PetLikeControllerState {
  const PetLikeControllerState({
    required this.viewStats,
    this.server,
    this.offlineStats,
    this.pendingLikeCount = 0,
    this.submitting = false,
    this.hasLoaded = false,
    this.lastError,
  });

  final PetLikeServerSnapshot? server;

  /// 尚未取得服务端快照时的本地兜底统计（不含待确认点赞）。
  final PetLikeStats? offlineStats;

  /// 页面展示值：服务端/本地基准 + 待确认点赞的乐观叠加。
  final PetLikeStats viewStats;

  /// 尚未被服务端确认、待补发的点赞数（含正在提交的一条）。
  final int pendingLikeCount;
  final bool submitting;
  final bool hasLoaded;
  final Object? lastError;

  /// 展示用每日爱心上限：服务端 goal 下发优先，本地常量兜底。
  int get dailyHeartCap =>
      server?.dailyHeartCap ?? PetLikeEconomy.dailyHeartCap;

  /// 冻结保护标记来自服务端快照；本地兜底无该能力时为 false。
  bool get streakFrozen => server?.streakFrozen ?? false;

  /// 爱心等级进度（0~1，满级恒为 1）。
  ///
  /// 服务端快照在时用快照等级门槛（`goal.levels` 服务端下发，客户端不硬
  /// 编码）；快照未取得时回退本地等级常量。分子用 [viewStats.totalHearts]，
  /// 与徽标展示的累计爱心口径一致（含待确认乐观点赞）。
  double get levelProgress {
    final server = this.server;
    if (server != null) {
      if (server.isMaxLevel) return 1.0;
      final span = server.nextLevelThreshold - server.currentLevelThreshold;
      if (span <= 0) return 1.0;
      return ((viewStats.totalHearts - server.currentLevelThreshold) / span)
          .clamp(0.0, 1.0)
          .toDouble();
    }
    final next = viewStats.nextLevel;
    if (next == null) return 1.0;
    final span = next.threshold - viewStats.level.threshold;
    if (span <= 0) return 1.0;
    return ((viewStats.totalHearts - viewStats.level.threshold) / span)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  // ---------- 宠物等级统一展示口径 ----------
  //
  // 爱心档案等级（双击爱心/任务/会员经验累计）是宠物唯一的等级来源；
  // 毛球小屋（回家后顶栏、宠物信息页的 Lv/经验条）直接消费以下 getter，
  // 与宠物卡徽标/爱心档案页展示同一份数据，保证数字一致。
  // 注 2026-10-19：宠物信息页已整页下线，小屋顶栏也不再展示 Lv；
  // 仍在使用的是宠物卡徽标 / 爱心档案页。

  /// 展示用爱心等级：服务端快照优先，未取得时回退本地等级常量。
  int get displayLevel {
    final server = this.server;
    if (server != null) return server.level;
    return viewStats.level.level;
  }

  /// 展示用当前爱心等级门槛（累计爱心）；本地兜底取本地阶梯。
  int get displayCurrentLevelThreshold {
    final server = this.server;
    if (server != null) return server.currentLevelThreshold;
    return viewStats.level.threshold;
  }

  /// 展示用下一爱心等级门槛；已是最高等级返回 0。
  int get displayNextLevelThreshold {
    final server = this.server;
    if (server != null) return server.nextLevelThreshold;
    return viewStats.nextLevel?.threshold ?? 0;
  }

  /// 展示是否已达最高爱心等级。
  bool get displayIsMaxLevel => displayNextLevelThreshold <= 0;

  /// 展示距下一爱心等级还差多少爱心（含待确认乐观点赞口径）。
  int get displayHeartsToNextLevel {
    if (displayIsMaxLevel) return 0;
    return (displayNextLevelThreshold - viewStats.totalHearts).clamp(
      0,
      displayNextLevelThreshold,
    );
  }

  PetLikeControllerState copyWith({
    PetLikeServerSnapshot? server,
    bool clearServer = false,
    PetLikeStats? offlineStats,
    bool clearOfflineStats = false,
    PetLikeStats? viewStats,
    int? pendingLikeCount,
    bool? submitting,
    bool? hasLoaded,
    Object? lastError,
    bool clearLastError = false,
  }) {
    return PetLikeControllerState(
      server: clearServer ? null : server ?? this.server,
      offlineStats: clearOfflineStats
          ? null
          : offlineStats ?? this.offlineStats,
      viewStats: viewStats ?? this.viewStats,
      pendingLikeCount: pendingLikeCount ?? this.pendingLikeCount,
      submitting: submitting ?? this.submitting,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      lastError: clearLastError ? null : lastError ?? this.lastError,
    );
  }
}

final class _PendingLike {
  const _PendingLike({required this.idempotencyKey, required this.completer});

  final String idempotencyKey;
  final Completer<PetLikeTapResult> completer;
}

/// 宠物卡爱心点赞控制器：服务端快照 + 逐次提交，失败入本地离线队列，
/// 网络恢复后按同一 idempotencyKey 自动补发。
///
/// 队列键经 shared_preferences 持久化，重启后仍按原键补发；
/// 服务端成功响应一律用 `snapshot` 全量刷新并同步共享毛球余额。
final class HomePetLikeControllerNotifier
    extends Notifier<PetLikeControllerState> {
  HomePetLikeControllerNotifier(this.petId);

  final String petId;

  final List<_PendingLike> _queue = <_PendingLike>[];
  bool _draining = false;
  bool _capNotified = false;
  bool _disposed = false;
  bool _queueRestored = false;

  /// 快照请求的在飞合并槽位：同刻多个调用点只发一条（见 [load]）。
  final InFlightTask<void> _loadTask = InFlightTask<void>();

  /// 快照拉取是否进行中（页面据此避免重复调度首次 load）。
  bool get isLoading => _loadTask.isRunning;

  @override
  PetLikeControllerState build() {
    ref.onDispose(() {
      _disposed = true;
      for (final pending in _queue) {
        if (!pending.completer.isCompleted) {
          pending.completer.complete(
            const PetLikeTapResult(outcome: PetLikeTapOutcome.failed),
          );
        }
      }
      _queue.clear();
    });
    final fallback = _effectiveLocalStats();
    return PetLikeControllerState(offlineStats: fallback, viewStats: fallback);
  }

  /// 拉取服务端快照；成功后按快照刷新并尝试补发待确认点赞。
  ///
  /// 服务端不可达时保留本地兜底展示，不阻塞页面。
  ///
  /// 在飞合并（§7.4 / TEST-06）：首页 / 宠物房 / 动态页等处会在同刻各调一次，
  /// 原先 `_loading` 是**跳过式**（后来者立刻返回、拿不到本次结果），现在共享同一条
  /// 请求 ⇒ 同刻只发一条 wire，且 `await load()` 的调用方等到的就是本次请求的真实
  /// 完成。槽位完成后自动释放 ⇒ 失败后的重试仍会真的重发。
  Future<void> load() {
    if (_disposed) return Future<void>.value();
    return _loadTask.run(_load);
  }

  Future<void> _load() async {
    final repository = ref.read(petLikeRepositoryProvider);
    if (repository == null) {
      state = state.copyWith(hasLoaded: true, clearLastError: true);
      return;
    }
    await _restoreQueue();
    try {
      final snapshot = await repository.fetchSnapshot(petId: petId);
      if (_disposed) return;
      if (snapshot.todayHearts < snapshot.dailyHeartCap) {
        _capNotified = false;
      }
      _setServer(snapshot);
      // 快照能拉到说明网络已恢复：顺手补发离线队列（同键幂等）。
      await _drain();
    } on Object catch (error) {
      if (_disposed) return;
      state = state.copyWith(hasLoaded: true, lastError: error);
    }
  }

  /// 双击点赞入口。
  ///
  /// 服务端模式：本地可判断已触顶时立即返回 `capReached`/`alreadyCapped`，
  /// 否则生成一个新的 UUID v7 入队并异步提交；返回的 Future 在本次提交有
  /// 服务端结论（成功/触顶/确定性失败）时完成，页面据此弹提示。
  /// 预览/测试模式（仓储为 null，不装配生产仓储）：沿用本地点赞统计。
  Future<PetLikeTapResult> like() async {
    if (_disposed) {
      return const PetLikeTapResult(outcome: PetLikeTapOutcome.failed);
    }
    final repository = ref.read(petLikeRepositoryProvider);
    if (repository == null) {
      final legacyResult = ref
          .read(homePetLikeStatsProvider.notifier)
          .like(petId);
      final fallback = _effectiveLocalStats();
      state = state.copyWith(
        offlineStats: fallback,
        viewStats: fallback,
        clearLastError: true,
        hasLoaded: true,
      );
      return PetLikeTapResult(
        outcome: switch (legacyResult) {
          HomePetLikeResult.added => PetLikeTapOutcome.accepted,
          HomePetLikeResult.capReached => PetLikeTapOutcome.capReached,
          HomePetLikeResult.alreadyCapped => PetLikeTapOutcome.alreadyCapped,
        },
      );
    }
    await _restoreQueue();

    final view = state.viewStats;
    final cap = state.dailyHeartCap;
    if (view.todayHearts >= cap) {
      final first = !_capNotified;
      _capNotified = true;
      return PetLikeTapResult(
        outcome: first
            ? PetLikeTapOutcome.capReached
            : PetLikeTapOutcome.alreadyCapped,
      );
    }
    _capNotified = false;

    final key = SecureUuidV7Generator().generate();
    final completer = Completer<PetLikeTapResult>();
    _queue.add(_PendingLike(idempotencyKey: key, completer: completer));
    unawaited(_persistQueue());
    _refreshState(submitting: true, clearLastError: true);
    unawaited(_drain());
    return completer.future;
  }

  /// 领取一条每日任务补给（Step 1，成长爱心）。
  ///
  /// 预览/测试模式（仓储为 null）或请求失败时返回未领取结果，页面据此提示；
  /// 成功后用响应快照刷新并同步毛球余额。
  Future<PetLikeTaskBonusResult> claimTaskBonus(String taskCode) async {
    if (_disposed) {
      return const PetLikeTaskBonusResult(
        claimed: false,
        reason: PetLikeBonusRejectReason.other,
      );
    }
    final repository = ref.read(petLikeRepositoryProvider);
    if (repository == null) {
      return const PetLikeTaskBonusResult(
        claimed: false,
        reason: PetLikeBonusRejectReason.other,
      );
    }
    try {
      final result = await repository.claimTaskBonus(
        petId: petId,
        taskCode: taskCode,
        idempotencyKey: SecureUuidV7Generator().generate(),
      );
      if (_disposed) return result;
      final snapshot = result.snapshot;
      if (result.claimed && snapshot != null) {
        _setServer(snapshot);
        _syncWalletBalance(snapshot.balance);
      }
      return result;
    } on Object {
      return const PetLikeTaskBonusResult(
        claimed: false,
        reason: PetLikeBonusRejectReason.other,
      );
    }
  }

  /// 领取一条一次性设备奖励任务（每类设备首次添加）。
  ///
  /// 预览/测试模式（仓储为 null）或请求失败时返回未领取结果，页面据此提示；
  /// 成功后用响应快照刷新并同步毛球余额（经验计入爱心等级口径）。
  Future<PetLikeDeviceTaskResult> claimDeviceTask(String taskCode) async {
    if (_disposed) {
      return const PetLikeDeviceTaskResult(
        claimed: false,
        reason: PetLikeBonusRejectReason.other,
      );
    }
    final repository = ref.read(petLikeRepositoryProvider);
    if (repository == null) {
      return const PetLikeDeviceTaskResult(
        claimed: false,
        reason: PetLikeBonusRejectReason.other,
      );
    }
    try {
      final result = await repository.claimDeviceTask(
        petId: petId,
        taskCode: taskCode,
        idempotencyKey: SecureUuidV7Generator().generate(),
      );
      if (_disposed) return result;
      final snapshot = result.snapshot;
      if (result.claimed && snapshot != null) {
        _setServer(snapshot);
        _syncWalletBalance(result.balance);
      }
      return result;
    } on Object {
      return const PetLikeDeviceTaskResult(
        claimed: false,
        reason: PetLikeBonusRejectReason.other,
      );
    }
  }

  /// 领取会员每日成长经验（每日 1 次，仅会员生效时可用）。
  ///
  /// 预览/测试模式（仓储为 null）或请求失败时返回未领取结果；成功后用响应快照
  /// 刷新控制器状态。
  Future<PetLikeMemberDailyResult> claimMemberDaily() async {
    if (_disposed) {
      return const PetLikeMemberDailyResult(
        claimed: false,
        reason: PetLikeBonusRejectReason.other,
      );
    }
    final repository = ref.read(petLikeRepositoryProvider);
    if (repository == null) {
      return const PetLikeMemberDailyResult(
        claimed: false,
        reason: PetLikeBonusRejectReason.other,
      );
    }
    try {
      final result = await repository.claimMemberDaily(
        petId: petId,
        idempotencyKey: SecureUuidV7Generator().generate(),
      );
      if (_disposed) return result;
      final snapshot = result.snapshot;
      if (result.claimed && snapshot != null) _setServer(snapshot);
      return result;
    } on Object {
      return const PetLikeMemberDailyResult(
        claimed: false,
        reason: PetLikeBonusRejectReason.other,
      );
    }
  }

  /// 购买一份成长爱心补给包（Step 2，扣除毛球）。
  ///
  /// 余额不足/超限等拒绝原因由仓储返回，不抛异常；成功后用响应快照刷新
  /// 并同步共享毛球余额。
  Future<PetLikeSupplementResult> purchaseSupplement() async {
    if (_disposed) {
      return const PetLikeSupplementResult(
        accepted: false,
        reason: PetLikeBonusRejectReason.other,
        heartsAdded: 0,
        cost: 0,
        balance: 0,
      );
    }
    final repository = ref.read(petLikeRepositoryProvider);
    if (repository == null) {
      return const PetLikeSupplementResult(
        accepted: false,
        reason: PetLikeBonusRejectReason.other,
        heartsAdded: 0,
        cost: 0,
        balance: 0,
      );
    }
    try {
      final result = await repository.purchaseSupplement(
        petId: petId,
        idempotencyKey: SecureUuidV7Generator().generate(),
      );
      if (_disposed) return result;
      final snapshot = result.snapshot;
      if (result.accepted && snapshot != null) {
        _setServer(snapshot);
        _syncWalletBalance(result.balance);
      }
      return result;
    } on Object {
      return const PetLikeSupplementResult(
        accepted: false,
        reason: PetLikeBonusRejectReason.other,
        heartsAdded: 0,
        cost: 0,
        balance: 0,
      );
    }
  }

  /// 顺序提交离线队列；网络失败保留队首键待下次恢复，确定性失败丢弃该键。
  Future<void> _drain() async {
    if (_draining || _disposed) return;
    _draining = true;
    try {
      final repository = ref.read(petLikeRepositoryProvider);
      if (repository == null) return;
      await _restoreQueue();
      if (_queue.isEmpty) return;
      while (_queue.isNotEmpty) {
        final pending = _queue.first;
        _refreshState(submitting: true);
        final PetLikeSubmitResult result;
        try {
          result = await repository.submitLike(
            petId: petId,
            idempotencyKey: pending.idempotencyKey,
          );
        } on ApiException catch (error) {
          if (_isRetryable(error)) {
            _refreshState(submitting: false);
            return;
          }
          _queue.removeAt(0);
          unawaited(_persistQueue());
          pending.completer.complete(
            const PetLikeTapResult(outcome: PetLikeTapOutcome.failed),
          );
          _refreshState(submitting: false, lastError: error.failure);
          continue;
        } on Object catch (error) {
          _queue.removeAt(0);
          unawaited(_persistQueue());
          pending.completer.complete(
            const PetLikeTapResult(outcome: PetLikeTapOutcome.failed),
          );
          _refreshState(submitting: false, lastError: error);
          continue;
        }

        if (_disposed) return;
        _queue.removeAt(0);
        unawaited(_persistQueue());
        final capRejected = !result.accepted && result.capReached;
        if (capRejected) {
          for (final remaining in _queue) {
            if (!remaining.completer.isCompleted) {
              remaining.completer.complete(
                const PetLikeTapResult(
                  outcome: PetLikeTapOutcome.alreadyCapped,
                ),
              );
            }
          }
          _queue.clear();
          unawaited(_persistQueue());
          _capNotified = true;
        }
        if (result.accepted || !capRejected) {
          // 有新的一天或再次被接受时重置触顶去重，保证次日重新提示。
          if (result.snapshot.todayHearts < result.snapshot.dailyHeartCap) {
            _capNotified = false;
          }
        }
        final previousLevel = _serverLevel();
        _setServer(result.snapshot);
        _syncWalletBalance(result.balance);
        // 只有操作前的服务端等级已知（快照已取得）且本次确实提升时才提示升级：
        // 未取得过快照时基准不可知，不能拿本地兜底阶梯当基准，否则会把
        // 「首次拿到服务端快照」误报为一次并不存在的「爱心升级 · LvN · 阶段」。
        final levelUpTo =
            previousLevel > 0 && result.snapshot.level > previousLevel
            ? result.snapshot.level
            : 0;
        if (!pending.completer.isCompleted) {
          pending.completer.complete(
            PetLikeTapResult(
              outcome: capRejected
                  ? PetLikeTapOutcome.capReached
                  : PetLikeTapOutcome.accepted,
              newAchievements: result.newAchievements,
              levelUpTo: levelUpTo,
            ),
          );
        }
        if (capRejected) return;
      }
    } finally {
      _draining = false;
      _refreshState(submitting: false);
    }
  }

  void _setServer(PetLikeServerSnapshot snapshot) {
    if (_disposed) return;
    final base = _statsFromServer(snapshot);
    state = PetLikeControllerState(
      server: snapshot,
      offlineStats: null,
      viewStats: _optimisticView(base),
      pendingLikeCount: _queue.length,
      submitting: state.submitting,
      hasLoaded: true,
    );
  }

  /// 用当前内存队列（键 + 乐观计数）刷新展示状态。
  void _refreshState({
    bool? submitting,
    Object? lastError,
    bool clearLastError = false,
  }) {
    if (_disposed) return;
    final server = state.server;
    final base = server == null
        ? _effectiveLocalStats()
        : _statsFromServer(server);
    state = PetLikeControllerState(
      server: server,
      offlineStats: server == null ? base : null,
      viewStats: _optimisticView(base),
      pendingLikeCount: _queue.length,
      submitting: submitting ?? state.submitting,
      hasLoaded: true,
      lastError: clearLastError ? null : lastError ?? state.lastError,
    );
  }

  /// 恢复上次会话未补发的离线点赞（重启后仍复用原幂等键）。
  Future<void> _restoreQueue() async {
    if (_queueRestored || _disposed) return;
    _queueRestored = true;
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      final raw = prefs.getString(_queuePrefsKey(petId));
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      for (final item in decoded) {
        if (item is! String || item.isEmpty) continue;
        _queue.add(
          _PendingLike(
            idempotencyKey: item,
            completer: Completer<PetLikeTapResult>(),
          ),
        );
      }
      if (_queue.isNotEmpty) _refreshState();
    } on Object {
      // 队列恢复失败不阻断体验（如测试环境无插件实现时静默）；
      // 保留重试机会，下次 load/like 再尝试。
      _queueRestored = false;
    }
  }

  Future<void> _persistQueue() async {
    if (_disposed) return;
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      final keys = _queue
          .map((pending) => pending.idempotencyKey)
          .toList(growable: false);
      if (keys.isEmpty) {
        await prefs.remove(_queuePrefsKey(petId));
      } else {
        await prefs.setString(_queuePrefsKey(petId), jsonEncode(keys));
      }
    } on Object {
      // 本地持久化失败不阻断点赞体验（与本地 MVP 落盘语义一致）。
    }
  }

  PetLikeStats _optimisticView(PetLikeStats base) {
    var view = base;
    final cap = state.server?.dailyHeartCap ?? PetLikeEconomy.dailyHeartCap;
    for (var i = 0; i < _queue.length; i++) {
      view = _applyOptimisticLike(view, cap: cap);
    }
    return view;
  }

  /// 与本地 MVP 一致的单次乐观点赞语义（不落盘；服务端确认后以快照覆盖）。
  PetLikeStats _applyOptimisticLike(PetLikeStats current, {required int cap}) {
    final today = petLikeUtcToday();
    final isTodayLike = current.lastLikeDate == today;
    if (isTodayLike && current.todayHearts >= cap) return current;
    final yesterday = DateTime.utc(today.year, today.month, today.day - 1);
    final nextStreak = isTodayLike
        ? current.streakDays
        : current.lastLikeDate == yesterday
        ? current.streakDays + 1
        : 1;
    return PetLikeStats(
      totalHearts: current.totalHearts + 1,
      todayHearts: current.todayHearts + 1,
      streakDays: nextStreak,
      lastLikeDate: today,
    );
  }

  /// 本次提交前的**服务端**等级；未取得过快照时返回 0（升级基准不可知）。
  ///
  /// 不能用 [PetLikeControllerState.displayLevel]/本地兜底等级当基准：本地
  /// `petLikeLevels` 是按公式生成的兜底阶梯，与服务端 `goal.levels` 不同源，
  /// 拿它比较会把「首次拿到服务端快照」误报成升级。
  int _serverLevel() {
    final server = state.server;
    return server == null ? 0 : server.level;
  }

  PetLikeStats _effectiveLocalStats() {
    final stats =
        ref.read(homePetLikeStatsProvider)[petId] ?? PetLikeStats.initial;
    return petLikeStatsEffective(stats, petLikeUtcToday());
  }

  PetLikeStats _statsFromServer(PetLikeServerSnapshot server) => PetLikeStats(
    totalHearts: server.totalHearts,
    todayHearts: server.todayHearts,
    streakDays: server.streakDays,
    lastLikeDate: server.lastLikeDateUtc,
  );

  bool _isRetryable(ApiException error) => switch (error.failure) {
    ApiConnectionFailure() || ApiTimeoutFailure() => true,
    _ => false,
  };

  /// 与签到/兑换等付费流程一致：成功后把服务端余额同步到共享钱包
  /// （资料页、首页、毛球明细与签到共用同一余额来源）。
  /// 收敛单一实现：统一委托
  /// [ProfileDataControllerNotifier.updateWalletFromBalance]（§4 P2-4）。
  void _syncWalletBalance(int balance) {
    ref
        .read(profileDataStateProvider.notifier)
        .updateWalletFromBalance(balance);
  }
}

/// 按 petId 键控的爱心点赞控制器（页面共享同一状态，不各自维护副本）。
final homePetLikeControllerProvider =
    NotifierProvider.family<
      HomePetLikeControllerNotifier,
      PetLikeControllerState,
      String
    >(HomePetLikeControllerNotifier.new);
