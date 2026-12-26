import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/knowledge_qa_providers.dart';
import '../config/app_log.dart';
import 'knowledge_qa_models.dart';
import 'knowledge_qa_repository.dart';

/// 历史会话列表状态。
final class KnowledgeQaSessionsState {
  const KnowledgeQaSessionsState({
    this.sessions = const <KnowledgeQaSessionSummary>[],
    this.loading = false,
    this.loaded = false,
    this.failure,
    this.deletingIds = const <String>{},
  });

  final List<KnowledgeQaSessionSummary> sessions;
  final bool loading;
  final bool loaded;
  final KnowledgeQaFailure? failure;
  final Set<String> deletingIds;

  KnowledgeQaSessionsState copyWith({
    List<KnowledgeQaSessionSummary>? sessions,
    bool? loading,
    bool? loaded,
    Object? failure = _unset,
    Set<String>? deletingIds,
  }) {
    return KnowledgeQaSessionsState(
      sessions: sessions ?? this.sessions,
      loading: loading ?? this.loading,
      loaded: loaded ?? this.loaded,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as KnowledgeQaFailure?,
      deletingIds: deletingIds ?? this.deletingIds,
    );
  }

  static const Object _unset = Object();
}

/// 历史会话列表：加载、删除（删除失败恢复原列表并保留失败态）。
final class KnowledgeQaSessionsNotifier
    extends Notifier<KnowledgeQaSessionsState> {
  KnowledgeQaRepository get _repository =>
      ref.read(knowledgeQaRepositoryProvider) ??
      ref.read(previewKnowledgeQaRepositoryProvider);

  @override
  KnowledgeQaSessionsState build() => const KnowledgeQaSessionsState();

  Future<void> load() async {
    if (state.loading) return;
    state = state.copyWith(loading: true, failure: null);
    final result = await _repository.fetchSessions();
    switch (result) {
      case KnowledgeQaSucceeded<List<KnowledgeQaSessionSummary>>(:final value):
        state = state.copyWith(
          sessions: List<KnowledgeQaSessionSummary>.unmodifiable(value),
          loading: false,
          loaded: true,
        );
      case KnowledgeQaFailed<List<KnowledgeQaSessionSummary>>(:final failure):
        // 页面按空态展示（不弹错误），这里留一条调试日志保住可诊断性。
        appLog('[knowledge_qa] 历史会话加载失败，按空态展示：${failure.kind.name}');
        state = state.copyWith(loading: false, failure: failure);
    }
  }

  Future<void> delete(String sessionId) async {
    if (state.deletingIds.contains(sessionId) || state.loading) return;
    state = state.copyWith(
      deletingIds: Set<String>.unmodifiable(<String>{
        ...state.deletingIds,
        sessionId,
      }),
      failure: null,
    );
    final result = await _repository.deleteSession(sessionId: sessionId);
    final deletingIds = Set<String>.of(state.deletingIds)..remove(sessionId);
    switch (result) {
      case KnowledgeQaSucceeded<void>():
        state = state.copyWith(
          sessions: state.sessions
              .where((session) => session.sessionId != sessionId)
              .toList(growable: false),
          deletingIds: Set<String>.unmodifiable(deletingIds),
        );
      case KnowledgeQaFailed<void>(:final failure):
        state = state.copyWith(
          deletingIds: Set<String>.unmodifiable(deletingIds),
          failure: failure,
        );
    }
  }
}
