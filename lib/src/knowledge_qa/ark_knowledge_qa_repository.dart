import 'dart:async';

import '../ark_chat/ark_chat_api.dart';
import '../config/app_config.dart';
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'knowledge_qa_in_memory_store.dart';
import 'knowledge_qa_messages.dart';
import 'knowledge_qa_models.dart';
import 'knowledge_qa_repository.dart';
import 'knowledge_qa_sensitive_filter.dart';

/// 通过本地/内网 Ark Chat 代理提供「问问毛球」回答。
///
/// 该数据源用于开发联调和私有部署：账号、计费、会话持久化仍由正式网关负责；
/// 只有显式配置 `ARK_CHAT_LOCAL_BASE_URL` 时才会启用，Ark API Key 不进入 App。
///
/// [language] 决定演示模板（急诊红线）与 system prompt 的语言：英文界面下
/// 模型收到的指令与用户看到的回答口径一致；缺省中文，缺省口径逐字不变。
final class ArkKnowledgeQaRepository implements KnowledgeQaRepository {
  ArkKnowledgeQaRepository(
    this._api, {
    this.totalFreeLimit = 3,
    this.language = AppLanguage.chinese,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       _messages = KnowledgeQaMessageCatalog(language);

  static const _maxContextMessages = 12;

  final ArkChatApi _api;
  final int totalFreeLimit;

  /// 当前界面语言；由装配方（`knowledge_qa_providers.dart`）按
  /// `appConfigProvider.language` 传入。
  final AppLanguage language;

  final DateTime Function() _now;
  final KnowledgeQaMessageCatalog _messages;
  final KnowledgeQaInMemoryStore _store = KnowledgeQaInMemoryStore();

  @override
  Future<KnowledgeQaResult<KnowledgeQaConfig>> fetchConfig({
    RequestCancellation? cancellation,
  }) async {
    // 本仓库（本地 Ark 代理直连）不实现 KnowledgeQaPetScopedConfigSource：引导问题
    // 目录固定，宠物档案只在提问时作为系统提示词的一部分下发（见 _systemPrompt）。
    return KnowledgeQaSucceeded<KnowledgeQaConfig>(
      KnowledgeQaConfig(
        guidedQuestions: knowledgeQaGuidedQuestions,
        quota: KnowledgeQaQuota(
          totalLimit: totalFreeLimit,
          used: 0,
          remaining: totalFreeLimit,
        ),
        pricing: const KnowledgeQaPricing(questionCost: 0),
        wallet: const KnowledgeQaWallet(balance: 0),
        serverTime: _now(),
      ),
    );
  }

  @override
  Future<KnowledgeQaResult<List<KnowledgeQaSessionSummary>>> fetchSessions({
    RequestCancellation? cancellation,
  }) async {
    return KnowledgeQaSucceeded<List<KnowledgeQaSessionSummary>>(
      _store.summaries(),
    );
  }

  @override
  Future<KnowledgeQaResult<KnowledgeQaSessionDetail>> fetchSessionDetail({
    required String sessionId,
    RequestCancellation? cancellation,
  }) async {
    final detail = _store.detail(sessionId);
    if (detail == null) {
      return const KnowledgeQaFailed<KnowledgeQaSessionDetail>(
        KnowledgeQaFailure(kind: KnowledgeQaFailureKind.notFound),
      );
    }
    return KnowledgeQaSucceeded<KnowledgeQaSessionDetail>(detail);
  }

  @override
  Stream<KnowledgeQaAskEvent> ask({
    String? sessionId,
    required String content,
    KnowledgeQaPetContext? petContext,
    RequestCancellation? cancellation,
  }) async* {
    final verdict = const KnowledgeQaSensitiveFilter().filter(content);
    if (verdict.isBlocked) {
      yield const KnowledgeQaAskFailedEvent(
        KnowledgeQaFailure(
          kind: KnowledgeQaFailureKind.sensitiveContent,
          serverCode: 'KNOWLEDGE_QA_SENSITIVE_CONTENT',
        ),
      );
      return;
    }

    final hadSession = sessionId != null && _store.detail(sessionId) != null;
    final now = _now();
    final session = _store.getOrCreate(
      sessionId: sessionId,
      content: content,
      now: now,
    );
    if (!hadSession) {
      yield KnowledgeQaSessionCreatedEvent(
        sessionId: session.id,
        title: session.title,
      );
    }

    if (verdict.isEmergency) {
      final emergency = _messages.previewEmergencyAnswer();
      yield KnowledgeQaDeltaEvent(emergency.answer);
      yield _doneEvent(
        session: session,
        content: emergency.answer,
        isEmergency: true,
      );
      return;
    }

    final answer = StringBuffer();
    try {
      await for (final delta in _api.streamText(
        messages: _contextMessages(session, petContext),
        cancellation: cancellation,
      )) {
        if (cancellation?.isCancelled ?? false) return;
        if (delta.isEmpty) continue;
        answer.write(delta);
        yield KnowledgeQaDeltaEvent(delta);
      }
    } on ApiException catch (error, stackTrace) {
      yield KnowledgeQaAskFailedEvent(
        mapApiFailureToKnowledgeQaFailure(error, stackTrace),
      );
      return;
    } on FormatException catch (error, stackTrace) {
      yield KnowledgeQaAskFailedEvent(
        KnowledgeQaFailure(
          kind: KnowledgeQaFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
      return;
    }

    if (answer.isEmpty) {
      yield const KnowledgeQaAskFailedEvent(
        KnowledgeQaFailure(kind: KnowledgeQaFailureKind.contract),
      );
      return;
    }
    yield _doneEvent(session: session, content: answer.toString());
  }

  @override
  Future<KnowledgeQaResult<void>> deleteSession({
    required String sessionId,
    RequestCancellation? cancellation,
  }) async {
    _store.delete(sessionId);
    return const KnowledgeQaSucceeded<void>(null);
  }

  KnowledgeQaDoneEvent _doneEvent({
    required KnowledgeQaSessionRecord session,
    required String content,
    bool isEmergency = false,
  }) {
    final message = _store.addAssistantMessage(
      session: session,
      content: content,
      createdAt: _now(),
      isEmergency: isEmergency,
    );
    return KnowledgeQaDoneEvent(
      message: message,
      chargedPoints: 0,
      balance: 0,
      totalUsed: 0,
      totalRemaining: totalFreeLimit,
      followUpQuestions: const <String>[],
    );
  }

  List<ArkChatMessage> _contextMessages(
    KnowledgeQaSessionRecord session,
    KnowledgeQaPetContext? petContext,
  ) {
    final messages = session.messages;
    final start = messages.length > _maxContextMessages
        ? messages.length - _maxContextMessages
        : 0;
    return <ArkChatMessage>[
      ArkChatMessage(
        role: ArkChatRole.system,
        content: _systemPrompt(petContext),
      ),
      for (final message in messages.skip(start))
        ArkChatMessage(
          role: switch (message.role) {
            KnowledgeQaMessageRole.user => ArkChatRole.user,
            KnowledgeQaMessageRole.assistant => ArkChatRole.assistant,
          },
          content: message.content,
        ),
    ];
  }

  String _systemPrompt(KnowledgeQaPetContext? petContext) {
    final english = language == AppLanguage.english;
    final details = <String>[];
    if (petContext?.name?.trim().isNotEmpty ?? false) {
      details.add(
        english
            ? 'Name: ${petContext!.name!.trim()}'
            : '名字：${petContext!.name!.trim()}',
      );
    }
    if (petContext != null && petContext.species.name != 'unknown') {
      details.add(
        english
            ? 'Species: ${petContext.species.name}'
            : '物种：${petContext.species.name}',
      );
    }
    if (petContext?.breed?.trim().isNotEmpty ?? false) {
      details.add(
        english
            ? 'Breed: ${petContext!.breed!.trim()}'
            : '品种：${petContext!.breed!.trim()}',
      );
    }
    if (petContext != null && petContext.sex.name != 'unknown') {
      details.add(
        english ? 'Sex: ${petContext.sex.name}' : '性别：${petContext.sex.name}',
      );
    }
    if (petContext?.ageYears != null) {
      details.add(
        english
            ? 'Age: ${petContext!.ageYears} years old'
            : '年龄：${petContext!.ageYears} 岁',
      );
    }
    if (english) {
      final petContextText = details.isEmpty
          ? ''
          : 'Current pet info: ${details.join(', ')}. ';
      return 'You are the pet health and care Q&A assistant for "Meiqiu Pet". '
          'Answers should be professional, concise and actionable, leading with what to watch, the risk boundaries and the next step. '
          '$petContextText'
          'When something looks like an emergency, suggest contacting a vet or an emergency clinic right away. Do not invent diagnoses or drug doses.';
    }
    final petContextText = details.isEmpty
        ? ''
        : '当前宠物信息：${details.join('，')}。';
    return '你是「煤球宠物」的宠物健康与养护问答助手。'
        '回答应专业、简洁、可执行，优先给出观察要点、风险边界和下一步建议。'
        '$petContextText'
        '遇到明显急症时先建议立即联系兽医或急诊。不要编造诊断或药品剂量。';
  }
}
