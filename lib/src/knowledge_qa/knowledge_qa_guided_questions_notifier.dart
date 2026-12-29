import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/knowledge_qa_providers.dart';
import '../network/api_transport_types.dart';
import 'knowledge_qa_models.dart';
import 'knowledge_qa_repository.dart';

/// 「大家都在问」的滚动批次状态。
///
/// 先用本地 10 条问题拆成两屏（每屏最多 5 条）展示；两屏都滑完后，再由
/// [KnowledgeQaGuidedQuestionsNotifier.loadNext] 调接口取下一批热度更高的问题。
final class KnowledgeQaGuidedQuestionsState {
  const KnowledgeQaGuidedQuestionsState({
    this.batches = const <List<KnowledgeQaGuidedQuestion>>[],
    this.currentIndex = 0,
    this.loading = false,
    this.exhausted = false,
    this.failure,
  });

  /// 按浏览顺序保留的批次，每批最多 [knowledgeQaGuidedQuestionBatchSize] 条。
  final List<List<KnowledgeQaGuidedQuestion>> batches;

  /// 当前展示的批次下标。
  final int currentIndex;

  /// 是否正在拉取下一批。
  final bool loading;

  /// 服务端已没有可换的新问题。
  final bool exhausted;

  /// 最近一次拉取下一批的失败原因（用于卡片底部的重试入口）。
  final KnowledgeQaFailure? failure;

  List<KnowledgeQaGuidedQuestion> get visibleQuestions {
    if (batches.isEmpty) return const <KnowledgeQaGuidedQuestion>[];
    final index = currentIndex.clamp(0, batches.length - 1);
    return batches[index];
  }

  bool get canGoPrevious => currentIndex > 0;

  KnowledgeQaGuidedQuestionsState copyWith({
    List<List<KnowledgeQaGuidedQuestion>>? batches,
    int? currentIndex,
    bool? loading,
    bool? exhausted,
    Object? failure = _unset,
  }) {
    return KnowledgeQaGuidedQuestionsState(
      batches: batches ?? this.batches,
      currentIndex: currentIndex ?? this.currentIndex,
      loading: loading ?? this.loading,
      exhausted: exhausted ?? this.exhausted,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as KnowledgeQaFailure?,
    );
  }

  static const Object _unset = Object();
}

final class KnowledgeQaGuidedQuestionsNotifier
    extends Notifier<KnowledgeQaGuidedQuestionsState> {
  /// 最多保留最近 10 批（50 条），够用户上下回看，又不会无限累积内存。
  static const int _maxRetainedBatches = 10;

  /// 每次重建（换宠物 / 重新拉配置）自增，用来丢弃过期请求的结果。
  int _generation = 0;
  RequestCancellation? _activeCancellation;

  KnowledgeQaRepository get _repository =>
      ref.read(knowledgeQaRepositoryProvider) ??
      ref.read(previewKnowledgeQaRepositoryProvider);

  @override
  KnowledgeQaGuidedQuestionsState build() {
    _generation++;
    _activeCancellation?.cancel();
    _activeCancellation = null;
    // 换宠物时重置滚动进度，避免把上一只宠物的问题续到新宠物下面。
    ref.watch(knowledgeQaSelectedPetIdProvider);
    // 先用本地 10 条问题做滚动效果；等这两屏都滑完，loadNext 才会调用接口。
    final seedQuestions = knowledgeQaGuidedQuestions
        .take(knowledgeQaGuidedQuestionBatchSize * 2)
        .toList(growable: false);
    if (seedQuestions.isEmpty) {
      return const KnowledgeQaGuidedQuestionsState();
    }
    final batches = <List<KnowledgeQaGuidedQuestion>>[];
    for (
      var start = 0;
      start < seedQuestions.length;
      start += knowledgeQaGuidedQuestionBatchSize
    ) {
      final end = start + knowledgeQaGuidedQuestionBatchSize;
      batches.add(
        List<KnowledgeQaGuidedQuestion>.unmodifiable(
          seedQuestions.sublist(
            start,
            end > seedQuestions.length ? seedQuestions.length : end,
          ),
        ),
      );
    }
    return KnowledgeQaGuidedQuestionsState(
      batches: List<List<KnowledgeQaGuidedQuestion>>.unmodifiable(batches),
    );
  }

  /// 向下滑：回看上一批（不发请求）。
  void previous() {
    if (!state.canGoPrevious) return;
    state = state.copyWith(currentIndex: state.currentIndex - 1, failure: null);
  }

  /// 向上滑：拉取下一批近期热度更高的问题并追加到可浏览批次末尾。
  ///
  /// 把当前正在展示的这一批 id 作为 `excludeIds` 发给服务端，并在客户端再去重
  /// 一次，避免下一批和眼前这一屏完全相同；若服务端返回空数组或只剩当前已展示
  /// 的问题，则标记没有更多内容。
  Future<void> loadNext() async {
    final current = state;
    if (current.batches.isEmpty) return;
    // 本地 10 条还没滑完：先在已有批次里向后翻一屏，不调用接口。
    if (current.currentIndex < current.batches.length - 1) {
      state = current.copyWith(
        currentIndex: current.currentIndex + 1,
        failure: null,
      );
      return;
    }
    if (current.loading || current.exhausted) return;
    final repository = _repository;
    final hotSource = switch (repository) {
      final KnowledgeQaHotQuestionSource source => source,
      _ => null,
    };
    if (hotSource == null) {
      state = current.copyWith(exhausted: true, failure: null);
      return;
    }
    final generation = _generation;
    final petId = ref.read(knowledgeQaSelectedPetIdProvider);
    final excludeIds = <String>{
      for (final question in current.visibleQuestions) question.id,
    };
    final baseIndex = current.currentIndex;
    final previousCancellation = _activeCancellation;
    final cancellation = RequestCancellation();
    _activeCancellation = cancellation;
    previousCancellation?.cancel();
    state = current.copyWith(loading: true, failure: null);
    final result = await hotSource.fetchHotGuidedQuestions(
      petId: petId,
      limit: knowledgeQaGuidedQuestionBatchSize,
      excludeIds: excludeIds.toList(growable: false),
      cancellation: cancellation,
    );
    if (!ref.mounted || generation != _generation || cancellation.isCancelled) {
      return;
    }
    if (identical(_activeCancellation, cancellation)) {
      _activeCancellation = null;
    }
    switch (result) {
      case KnowledgeQaSucceeded<List<KnowledgeQaGuidedQuestion>>(:final value):
        final fresh = value
            .where((question) => !excludeIds.contains(question.id))
            .take(knowledgeQaGuidedQuestionBatchSize)
            .toList(growable: false);
        if (fresh.isEmpty) {
          state = state.copyWith(loading: false, exhausted: true);
          return;
        }
        var batches = <List<KnowledgeQaGuidedQuestion>>[
          ...state.batches,
          List<KnowledgeQaGuidedQuestion>.unmodifiable(fresh),
        ];
        // 请求期间用户可能已经滑回上一批：这时只追加批次，不把用户强行带到末尾。
        var index = state.currentIndex == baseIndex
            ? batches.length - 1
            : state.currentIndex;
        if (batches.length > _maxRetainedBatches) {
          final overflow = batches.length - _maxRetainedBatches;
          batches = batches.sublist(overflow);
          index = (index - overflow).clamp(0, batches.length - 1);
        }
        state = state.copyWith(
          batches: List<List<KnowledgeQaGuidedQuestion>>.unmodifiable(batches),
          currentIndex: index,
          loading: false,
          failure: null,
        );
      case KnowledgeQaFailed<List<KnowledgeQaGuidedQuestion>>(:final failure):
        state = state.copyWith(loading: false, failure: failure);
    }
  }
}
