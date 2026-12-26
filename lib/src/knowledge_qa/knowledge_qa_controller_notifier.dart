import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/knowledge_qa_providers.dart';
import '../network/api_transport_types.dart';
import 'knowledge_qa_models.dart';
import 'knowledge_qa_repository.dart';
import 'knowledge_qa_sensitive_filter.dart';

enum KnowledgeQaPhase { idle, loading, streaming, failed }

/// 一次扣费完成的一次性通知（页面负责同步共享钱包后清除）。
final class KnowledgeQaChargeNotice {
  const KnowledgeQaChargeNotice({
    required this.chargedPoints,
    required this.balance,
  });

  final int chargedPoints;
  final int balance;
}

/// 「问问毛球」问答页状态（单会话）。
final class KnowledgeQaState {
  const KnowledgeQaState({
    this.phase = KnowledgeQaPhase.idle,
    this.sessionId,
    this.sessionTitle,
    this.messages = const <KnowledgeQaMessage>[],
    this.streamingText = '',
    this.failure,
    this.sensitiveNotice,
    this.followUpQuestions = const <String>[],
    this.lastPendingContent,
    this.chargeNotice,
    this.answerCharges = const <String, KnowledgeQaAnswerCharge>{},
  });

  final KnowledgeQaPhase phase;
  final String? sessionId;
  final String? sessionTitle;
  final List<KnowledgeQaMessage> messages;
  final String streamingText;
  final KnowledgeQaFailure? failure;

  /// 本地轻提示命中的敏感问题原文（展示一次性提示后清空）。
  final String? sensitiveNotice;
  final List<String> followUpQuestions;

  /// 最近一次提问内容；流式中途失败时保留用于重试。
  final String? lastPendingContent;
  final KnowledgeQaChargeNotice? chargeNotice;

  /// 按消息 ID 记录每条 AI 回答的计费信息（历史会话回看时为空）。
  final Map<String, KnowledgeQaAnswerCharge> answerCharges;

  bool get isStreaming => phase == KnowledgeQaPhase.streaming;

  KnowledgeQaState copyWith({
    KnowledgeQaPhase? phase,
    Object? sessionId = _unset,
    Object? sessionTitle = _unset,
    List<KnowledgeQaMessage>? messages,
    String? streamingText,
    Object? failure = _unset,
    Object? sensitiveNotice = _unset,
    List<String>? followUpQuestions,
    Object? lastPendingContent = _unset,
    Object? chargeNotice = _unset,
    Map<String, KnowledgeQaAnswerCharge>? answerCharges,
  }) {
    return KnowledgeQaState(
      phase: phase ?? this.phase,
      sessionId: identical(sessionId, _unset)
          ? this.sessionId
          : sessionId as String?,
      sessionTitle: identical(sessionTitle, _unset)
          ? this.sessionTitle
          : sessionTitle as String?,
      messages: messages ?? this.messages,
      streamingText: streamingText ?? this.streamingText,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as KnowledgeQaFailure?,
      sensitiveNotice: identical(sensitiveNotice, _unset)
          ? this.sensitiveNotice
          : sensitiveNotice as String?,
      followUpQuestions: followUpQuestions ?? this.followUpQuestions,
      lastPendingContent: identical(lastPendingContent, _unset)
          ? this.lastPendingContent
          : lastPendingContent as String?,
      chargeNotice: identical(chargeNotice, _unset)
          ? this.chargeNotice
          : chargeNotice as KnowledgeQaChargeNotice?,
      answerCharges: answerCharges ?? this.answerCharges,
    );
  }

  static const Object _unset = Object();
}

/// 问答流式控制器：负责会话初始化、提问竞态防护、generation 防过期写入、
/// 敏感词预检、扣费前余额校验与失败重试。
final class KnowledgeQaControllerNotifier extends Notifier<KnowledgeQaState> {
  KnowledgeQaRepository get _repository =>
      ref.read(knowledgeQaRepositoryProvider) ??
      ref.read(previewKnowledgeQaRepositoryProvider);

  StreamSubscription<KnowledgeQaAskEvent>? _subscription;
  RequestCancellation? _cancellation;
  int _generation = 0;

  @override
  KnowledgeQaState build() {
    ref.onDispose(() {
      _generation += 1;
      _cancellation?.cancel();
      final subscription = _subscription;
      if (subscription != null) {
        unawaited(subscription.cancel());
      }
    });
    return const KnowledgeQaState();
  }

  /// 进入页面 / 从历史切到某段会话时初始化：[sessionId] 为空表示新会话。
  ///
  /// 2026-11-23：历史恢复可继续提问后，本方法也会在页面存活期间被再次调用
  ///（从历史载入另一段会话）。切会话前必须先取消仍在跑的旧流，否则上一段会话的
  /// 增量会继续写进新会话的状态（`_generation` 只挡已发出的旧请求的回调，挡不住
  /// init 自己覆盖状态后旧订阅继续追加）。
  Future<void> init({String? sessionId}) async {
    if (sessionId == null) {
      _cancelActiveRequest();
      state = const KnowledgeQaState();
      return;
    }
    if (state.sessionId == sessionId && state.messages.isNotEmpty) return;
    _cancelActiveRequest();
    // 载入期间若又切了别的会话（或开始提问），这次响应必须丢弃：否则先到的旧详情
    // 会把后到的新会话状态覆盖掉。`_cancelActiveRequest` 刚把 generation 推进一位，
    // 这里记下它作为本次 init 的代号。
    final generation = _generation;
    state = KnowledgeQaState(
      phase: KnowledgeQaPhase.loading,
      sessionId: sessionId,
    );
    final result = await _repository.fetchSessionDetail(sessionId: sessionId);
    if (generation != _generation) return;
    switch (result) {
      case KnowledgeQaSucceeded<KnowledgeQaSessionDetail>(:final value):
        state = KnowledgeQaState(
          sessionId: value.sessionId,
          sessionTitle: value.title,
          messages: value.messages,
          // 历史会话不携带逐条计费信息，回答底部不展示计费标签。
        );
      case KnowledgeQaFailed<KnowledgeQaSessionDetail>(:final failure):
        state = KnowledgeQaState(
          phase: KnowledgeQaPhase.failed,
          sessionId: sessionId,
          failure: failure,
        );
    }
  }

  /// 取消当前仍在进行的提问（不改动已展示的消息）。
  ///
  /// 只解除订阅与取消令牌并让旧 `_generation` 失效；调用方负责随后写入新状态
  ///（切会话、重建空状态、用户主动停止都走这一份实现）。
  void _cancelActiveRequest() {
    _generation += 1;
    _cancellation?.cancel();
    final subscription = _subscription;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
    _cancellation = null;
    _subscription = null;
  }

  Future<void> ask(String rawContent) {
    return _send(rawContent, appendUserMessage: true);
  }

  /// 流式中途失败后重试最近一次提问。
  Future<void> retry() {
    final pending = state.lastPendingContent;
    if (pending == null || pending.isEmpty || state.isStreaming) {
      return Future<void>.value();
    }
    return _send(pending, appendUserMessage: false);
  }

  Future<void> _send(
    String rawContent, {
    required bool appendUserMessage,
  }) async {
    if (state.isStreaming) return;
    final content = rawContent.trim();
    if (content.isEmpty) return;

    // 本地轻提示预检（真正的拦截由服务端/模拟仓库执行）。
    final verdict = const KnowledgeQaSensitiveFilter().filter(content);
    if (verdict.isBlocked) {
      state = state.copyWith(
        failure: null,
        sensitiveNotice: content,
        followUpQuestions: const <String>[],
      );
      return;
    }

    _generation += 1;
    _cancellation?.cancel();
    _subscription?.cancel();
    final generation = _generation;
    final cancellation = RequestCancellation();
    _cancellation = cancellation;

    var messages = state.messages;
    if (appendUserMessage) {
      messages = <KnowledgeQaMessage>[
        ...messages,
        KnowledgeQaMessage(
          messageId: 'local-${DateTime.now().microsecondsSinceEpoch}',
          role: KnowledgeQaMessageRole.user,
          content: content,
          createdAt: DateTime.now(),
        ),
      ];
    }
    state = state.copyWith(
      phase: KnowledgeQaPhase.streaming,
      messages: List<KnowledgeQaMessage>.unmodifiable(messages),
      streamingText: '',
      failure: null,
      sensitiveNotice: null,
      followUpQuestions: const <String>[],
      lastPendingContent: content,
    );

    final petContext = ref.read(knowledgeQaPetContextProvider);
    final stream = _repository.ask(
      sessionId: state.sessionId,
      content: content,
      petContext: petContext,
      cancellation: cancellation,
    );
    _subscription = stream.listen(
      (event) {
        if (generation != _generation) return;
        _handleEvent(event);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (generation != _generation) return;
        state = state.copyWith(
          phase: KnowledgeQaPhase.failed,
          failure: KnowledgeQaFailure(
            kind: KnowledgeQaFailureKind.unknown,
            cause: error,
            stackTrace: stackTrace,
          ),
          streamingText: '',
        );
        _finishRequest();
      },
      onDone: () {
        if (generation != _generation) return;
        if (state.isStreaming) {
          state = state.copyWith(
            phase: KnowledgeQaPhase.idle,
            streamingText: '',
            followUpQuestions: const <String>[],
            lastPendingContent: null,
          );
        }
        _finishRequest();
      },
    );
  }

  void _handleEvent(KnowledgeQaAskEvent event) {
    switch (event) {
      case KnowledgeQaSessionCreatedEvent(:final sessionId, :final title):
        state = state.copyWith(sessionId: sessionId, sessionTitle: title);
      case KnowledgeQaDeltaEvent(:final delta):
        state = state.copyWith(streamingText: '${state.streamingText}$delta');
      case KnowledgeQaDoneEvent(
        :final message,
        :final chargedPoints,
        :final balance,
        :final totalUsed,
        :final totalRemaining,
        :final followUpQuestions,
      ):
        // 回答完成：落定这条 AI 消息、追问建议与计费/额度信息。
        //
        // 这里**不再**比对「流式累积正文」与 `done.message.content` 以判断回答是否被
        // 服务端安全策略替换（2026-10-14 移除）：服务端已取消输出侧过滤与兜底替换，
        // 模型输出什么就下发什么，`done` 正文与流式正文只差一个服务端剔除的「追问：」
        // 段（契约见 `codex/api/service_gateway_api.md` §10.7）。以 `done` 正文为准，
        // 追问建议也只在 `done` 里下发。
        state = state.copyWith(
          phase: KnowledgeQaPhase.idle,
          messages: List<KnowledgeQaMessage>.unmodifiable(<KnowledgeQaMessage>[
            ...state.messages,
            message,
          ]),
          streamingText: '',
          followUpQuestions: List<String>.unmodifiable(followUpQuestions),
          lastPendingContent: null,
          chargeNotice: chargedPoints > 0
              ? KnowledgeQaChargeNotice(
                  chargedPoints: chargedPoints,
                  balance: balance,
                )
              : null,
        );
        ref
            .read(knowledgeQaConfigProvider.notifier)
            .applyAskResult(
              chargedPoints: chargedPoints,
              balance: balance,
              totalUsed: totalUsed,
              totalRemaining: totalRemaining,
            );
        state = state.copyWith(
          answerCharges: Map<String, KnowledgeQaAnswerCharge>.unmodifiable(
            <String, KnowledgeQaAnswerCharge>{
              ...state.answerCharges,
              message.messageId: KnowledgeQaAnswerCharge(
                chargedPoints: chargedPoints,
                freeRemainingAfter: totalRemaining,
              ),
            },
          ),
        );
        _finishRequest();
      case KnowledgeQaAskFailedEvent(:final failure):
        state = state.copyWith(
          phase: KnowledgeQaPhase.failed,
          failure: failure,
          streamingText: '',
          followUpQuestions: const <String>[],
        );
        _finishRequest();
    }
  }

  /// 用户主动停止生成（丢弃未完成的部分回答，不扣费）。
  void stopStreaming() {
    if (!state.isStreaming) return;
    _cancelActiveRequest();
    state = state.copyWith(
      phase: KnowledgeQaPhase.idle,
      streamingText: '',
      followUpQuestions: const <String>[],
    );
  }

  void clearSensitiveNotice() {
    if (state.sensitiveNotice == null) return;
    state = state.copyWith(sensitiveNotice: null);
  }

  void clearFailure() {
    if (state.failure == null) return;
    state = state.copyWith(failure: null, phase: KnowledgeQaPhase.idle);
  }

  void clearChargeNotice() {
    if (state.chargeNotice == null) return;
    state = state.copyWith(chargeNotice: null);
  }

  void _finishRequest() {
    final subscription = _subscription;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
    _subscription = null;
    _cancellation?.cancel();
    _cancellation = null;
  }
}
