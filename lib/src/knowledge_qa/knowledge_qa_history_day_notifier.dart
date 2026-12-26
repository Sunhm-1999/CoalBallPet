import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/knowledge_qa_providers.dart';
import '../config/app_log.dart';
import 'knowledge_qa_models.dart';
import 'knowledge_qa_repository.dart';

/// 历史问答按**自然日**分组后的一天。
///
/// 用户口径（2026-10-12）：历史页按天分组，「每一天」是一组，组内按时间列出当天
/// 的每个会话；点进某一天看的是**只读**的当天全部记录。
final class KnowledgeQaDayGroup {
  const KnowledgeQaDayGroup({required this.day, required this.sessions});

  /// 当天零点（本地时间）。
  final DateTime day;

  /// 当天的会话摘要，按 [KnowledgeQaSessionSummary.updatedAt] **升序**（那一天从早到晚）。
  final List<KnowledgeQaSessionSummary> sessions;
}

/// 从历史「当天记录」页继续提问的一次路由请求。
///
/// 2026-11-23 用户口径：「点击历史问答进去后不能继续问，用户想要在历史问答继续问」。
/// 当天记录页底部的输入栏**不自己发起提问**，而是把「续哪段会话 + 问题原文」作为
/// 路由结果 pop 出去，由历史页继续往上 pop，最终回到原来那页养宠问答页载入会话并发问：
/// 这样既能续问，又不会重新出现 2026-10-12 反馈的「历史里点一条就叠一层问答页、
/// 要返回好几页」的栈叠层。
final class KnowledgeQaHistoryContinuation {
  const KnowledgeQaHistoryContinuation({
    required this.sessionId,
    required this.question,
  });

  /// 新问题要接续的会话 id：点日期组头进来是当天最后一段，点某条会话进来是那一条。
  final String sessionId;

  /// 用户在当天记录页输入栏里写下、待问答页发出的问题原文（已 trim）。
  final String question;
}

/// 把会话摘要按**本地自然日**归组。
///
/// - 天与天之间：**倒序**（最新的一天在最上，符合历史列表的阅读顺序）；
/// - 同一天内部：**升序**（用户口径「组内按时间列出当天的每个会话」）。
///
/// 纯函数：不依赖 Provider，便于聚焦测试直接钉分组口径。
List<KnowledgeQaDayGroup> groupSessionsByDay(
  List<KnowledgeQaSessionSummary> sessions,
) {
  final byDay = <DateTime, List<KnowledgeQaSessionSummary>>{};
  for (final session in sessions) {
    final local = session.updatedAt.toLocal();
    final day = DateTime(local.year, local.month, local.day);
    (byDay[day] ??= <KnowledgeQaSessionSummary>[]).add(session);
  }
  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return <KnowledgeQaDayGroup>[
    for (final day in days)
      KnowledgeQaDayGroup(
        day: day,
        sessions: List<KnowledgeQaSessionSummary>.unmodifiable(
          byDay[day]!..sort((a, b) => a.updatedAt.compareTo(b.updatedAt)),
        ),
      ),
  ];
}

/// 某一天的历史问答记录（**只读**）：当天各个会话的消息合并成一条按时间排序的流。
final class KnowledgeQaHistoryDayState {
  const KnowledgeQaHistoryDayState({
    this.messages = const <KnowledgeQaMessage>[],
    this.loading = false,
    this.loaded = false,
    this.failure,
  });

  /// 当天全部会话的消息，按 [KnowledgeQaMessage.createdAt] 升序。
  final List<KnowledgeQaMessage> messages;

  final bool loading;
  final bool loaded;
  final KnowledgeQaFailure? failure;
}

/// 当天记录的加载器：逐个拉当天会话的详情再合并。
///
/// 与历史列表同一条口径：失败不弹错误、由页面按空态展示，失败原因只进调试日志
/// （见 [KnowledgeQaSessionsNotifier.load] 的同款注释）。
final class KnowledgeQaHistoryDayNotifier
    extends Notifier<KnowledgeQaHistoryDayState> {
  /// 防过期写入：换天 / 页面销毁后到达的响应直接丢弃。
  int _generation = 0;

  KnowledgeQaRepository get _repository =>
      ref.read(knowledgeQaRepositoryProvider) ??
      ref.read(previewKnowledgeQaRepositoryProvider);

  @override
  KnowledgeQaHistoryDayState build() {
    ref.onDispose(() => _generation += 1);
    return const KnowledgeQaHistoryDayState();
  }

  Future<void> load(List<KnowledgeQaSessionSummary> sessions) async {
    if (state.loading) return;
    final generation = ++_generation;
    state = const KnowledgeQaHistoryDayState(loading: true);
    final merged = <KnowledgeQaMessage>[];
    KnowledgeQaFailure? firstFailure;
    for (final session in sessions) {
      final result = await _repository.fetchSessionDetail(
        sessionId: session.sessionId,
      );
      if (generation != _generation) return;
      switch (result) {
        case KnowledgeQaSucceeded<KnowledgeQaSessionDetail>(:final value):
          merged.addAll(value.messages);
        case KnowledgeQaFailed<KnowledgeQaSessionDetail>(:final failure):
          // 某个会话拉失败不影响其它会话：记下第一条失败，其余照常合并。
          firstFailure ??= failure;
      }
    }
    merged.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    if (firstFailure != null) {
      appLog('[knowledge_qa] 当天记录加载失败，按空态展示：${firstFailure.kind.name}');
    }
    state = KnowledgeQaHistoryDayState(
      messages: List<KnowledgeQaMessage>.unmodifiable(merged),
      loaded: true,
      failure: firstFailure,
    );
  }
}

/// 当天记录的状态：**autoDispose**——它是"某一天的页面"私有数据，随页面销毁而释放，
/// 不会像历史列表那样跨页面留存。
final knowledgeQaHistoryDayProvider =
    NotifierProvider.autoDispose<
      KnowledgeQaHistoryDayNotifier,
      KnowledgeQaHistoryDayState
    >(KnowledgeQaHistoryDayNotifier.new);
