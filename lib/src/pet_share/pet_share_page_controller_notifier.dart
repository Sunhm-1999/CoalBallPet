import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../network/api_transport_types.dart';
import 'pet_share_models.dart';
import 'pet_share_repository.dart';

enum PetSharePagePhase { loading, content, error }

final class PetSharePageState {
  const PetSharePageState({
    this.phase = PetSharePagePhase.loading,
    this.overview,
    this.invitation,
    this.error,
    this.refreshing = false,
    this.removingMemberUid,
  });

  final PetSharePagePhase phase;
  final PetShareOverview? overview;
  final PetShareInvitation? invitation;
  final String? error;
  final bool refreshing;
  final String? removingMemberUid;
}

final class PetSharePageControllerNotifier extends Notifier<PetSharePageState> {
  RequestCancellation? _cancellation;
  int _generation = 0;
  bool _disposed = false;

  @override
  PetSharePageState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
      _cancellation?.cancel();
      _cancellation = null;
    });
    return const PetSharePageState();
  }

  Future<PetShareInvitationResult?> load({required String petId}) async {
    final repository = ref.read(petShareRepositoryProvider);
    if (repository == null) return null;
    // 换宠物时先丢弃上一只宠物的概览与邀请。本 Provider **不是 autoDispose**（跨页面
    // 存活），而 `_copy` 的 null 语义是「不改」，于是残留的邀请会被当成「还没过期」
    // 复用：新宠物的分享页标题是自己的名字，二维码却是**上一只宠物**的——对方扫码后
    // 「确认分享宠物」页显示的就是上一只宠物的名字（用户 2026-10-12 报的现象）。
    // 同一只宠物重复进页（含错误态重试）不受影响，仍走既有的复用逻辑。
    if (state.overview?.petId != petId) {
      state = const PetSharePageState();
    }
    final generation = _beginRequest(
      state.overview == null ? PetSharePagePhase.loading : state.phase,
    );
    final overviewResult = await repository.getOverview(
      petId: petId,
      cancellation: _cancellation,
    );
    if (!_isCurrent(generation)) return null;
    _cancellation = null;
    switch (overviewResult) {
      case PetShareOverviewSucceeded(:final overview):
        ref
            .read(analyticsClientProvider)
            .track(
              AnalyticsEventKey.loadResult2,
              etype: AnalyticsEtype.result,
              pageId: AnalyticsPageId.contentShare,
              flowId: AnalyticsFlowId.contentShare,
              params: <String, Object?>{
                'ok': true,
                'memberCount': overview.members.length,
              },
            );
        state = _copy(phase: PetSharePagePhase.content, overview: overview);
        return _ensureInvitation(petId: petId, generation: generation);
      case PetShareOverviewFailed(:final failure):
        if (failure.kind == PetShareFailureKind.cancelled) return null;
        ref
            .read(analyticsClientProvider)
            .track(
              AnalyticsEventKey.loadResult2,
              etype: AnalyticsEtype.result,
              pageId: AnalyticsPageId.contentShare,
              flowId: AnalyticsFlowId.contentShare,
              params: <String, Object?>{
                'ok': false,
                'code': failure.serverCode ?? failure.kind.name.toUpperCase(),
                'memberCount': 0,
              },
            );
        state = _copy(
          phase: PetSharePagePhase.error,
          error: ref.read(petShareMessagesProvider).presentFailure(failure),
        );
        return null;
    }
  }

  Future<PetShareInvitationResult?> refreshInvitation({
    required String petId,
  }) async {
    final repository = ref.read(petShareRepositoryProvider);
    if (repository == null || state.refreshing) return null;
    state = _copy(refreshing: true);
    final generation = _beginRequest(state.phase);
    final result = await repository.refreshInvitation(
      petId: petId,
      cancellation: _cancellation,
    );
    if (!_isCurrent(generation)) return null;
    _cancellation = null;
    switch (result) {
      case PetShareInvitationSucceeded(:final invitation):
        state = _copy(invitation: invitation, refreshing: false);
      case PetShareInvitationFailed():
        state = _copy(refreshing: false);
    }
    return result;
  }

  Future<PetShareActionResult?> removeCaregiver({
    required String petId,
    required PetShareMember member,
  }) async {
    final repository = ref.read(petShareRepositoryProvider);
    if (repository == null || state.removingMemberUid != null) return null;
    state = _copy(removingMemberUid: member.memberUserUid);
    final result = await repository.removeCaregiver(
      petId: petId,
      memberUserUid: member.memberUserUid,
    );
    if (_disposed) return null;
    final current = state.overview;
    state = _copy(
      removingMemberUid: null,
      overview: result is PetShareActionSucceeded && current != null
          ? PetShareOverview(
              petId: current.petId,
              petName: current.petName,
              members: List<PetShareMember>.unmodifiable(
                current.members.where(
                  (candidate) =>
                      candidate.memberUserUid != member.memberUserUid,
                ),
              ),
              total: current.total - 1,
              page: current.page,
              pageSize: current.pageSize,
            )
          : current,
    );
    return result;
  }

  Future<PetShareInvitationResult?> _ensureInvitation({
    required String petId,
    required int generation,
  }) async {
    final current = state.invitation;
    final now = ref.read(appClockProvider)().toUtc();
    // `current.petId == petId` 是必须的：只比过期时间的话，换宠物时会直接把上一只
    // 宠物的二维码贴到新宠物页上（见 `load` 的说明）。
    if (current != null &&
        current.petId == petId &&
        current.expiresAt.isAfter(now)) {
      return PetShareInvitationSucceeded(current);
    }
    final repository = ref.read(petShareRepositoryProvider);
    if (repository == null) return null;
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    final result = await repository.refreshInvitation(
      petId: petId,
      cancellation: cancellation,
    );
    if (!_isCurrent(generation)) return null;
    _cancellation = null;
    switch (result) {
      case PetShareInvitationSucceeded(:final invitation):
        state = _copy(invitation: invitation);
      case PetShareInvitationFailed():
        break;
    }
    return result;
  }

  PetSharePageState _copy({
    PetSharePagePhase? phase,
    PetShareOverview? overview,
    PetShareInvitation? invitation,
    String? error,
    bool? refreshing,
    String? removingMemberUid,
  }) {
    return PetSharePageState(
      phase: phase ?? state.phase,
      overview: overview ?? state.overview,
      invitation: invitation ?? state.invitation,
      error: error ?? state.error,
      refreshing: refreshing ?? state.refreshing,
      removingMemberUid: removingMemberUid ?? state.removingMemberUid,
    );
  }

  int _beginRequest(PetSharePagePhase phase) {
    _cancellation?.cancel();
    _cancellation = RequestCancellation();
    _generation += 1;
    return _generation;
  }

  bool _isCurrent(int generation) => !_disposed && generation == _generation;
}

final petSharePageStateProvider =
    NotifierProvider<PetSharePageControllerNotifier, PetSharePageState>(
      PetSharePageControllerNotifier.new,
    );
