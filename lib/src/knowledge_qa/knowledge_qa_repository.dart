import 'dart:async';
import 'dart:math' as math;

import '../config/app_config.dart';
import '../config/app_log.dart';
import '../first_use/first_use_repository.dart' show SecureUuidV7Generator;
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'knowledge_qa_api.dart';
import 'knowledge_qa_in_memory_store.dart';
import 'knowledge_qa_messages.dart';
import 'knowledge_qa_models.dart';
import 'knowledge_qa_sensitive_filter.dart';

/// 「问问毛球」知识问答数据源。
///
/// 契约状态：后端接口尚未上线，生产链路使用 [RemoteKnowledgeQaRepository]
/// 按规划契约实现；正式接口就绪前，`main.dart` 装配
/// [PreviewKnowledgeQaRepository]（mock 流式 + 内存会话），
/// 保证演示、UI 与测试全链路可用。
abstract interface class KnowledgeQaRepository {
  Future<KnowledgeQaResult<KnowledgeQaConfig>> fetchConfig({
    RequestCancellation? cancellation,
  });

  Future<KnowledgeQaResult<List<KnowledgeQaSessionSummary>>> fetchSessions({
    RequestCancellation? cancellation,
  });

  Future<KnowledgeQaResult<KnowledgeQaSessionDetail>> fetchSessionDetail({
    required String sessionId,
    RequestCancellation? cancellation,
  });

  /// 提问。[sessionId] 为空表示首次提问，服务端/模拟仓库会创建新会话。
  ///
  /// 失败事件只会出现在扣费前（失败不扣毛球）；流式事件序列为
  /// `sessionCreated? -> delta* -> done | failed`。
  Stream<KnowledgeQaAskEvent> ask({
    String? sessionId,
    required String content,
    KnowledgeQaPetContext? petContext,
    RequestCancellation? cancellation,
  });

  Future<KnowledgeQaResult<void>> deleteSession({
    required String sessionId,
    RequestCancellation? cancellation,
  });
}

/// 「按当前选中的宠物」拉配置的**可选能力**。
///
/// 为什么不直接把 petId 加成 [KnowledgeQaRepository.fetchConfig] 的参数：演示仓库与
/// 既有替身都不需要这个能力，加参数会逼所有实现者改签名（本工程禁止为测试改文件）。
/// 需要的调用方（问答配置 notifier）先 `is` 判断，实现了就走按宠物拉取，没实现就回落
/// 普通配置 —— 行为差异只在「服务端能不能按品种挑问题」这一层。
abstract interface class KnowledgeQaPetScopedConfigSource {
  /// 拉取问答页配置，并把 [petId] 交给服务端挑选「大家都在问」的问题。
  ///
  /// [petId] 为空时与服务端默认目录一致（等同 [KnowledgeQaRepository.fetchConfig]）。
  Future<KnowledgeQaResult<KnowledgeQaConfig>> fetchConfigForPet({
    String? petId,
    RequestCancellation? cancellation,
  });
}

/// 「滑动换一批」时按近期热度补充引导问题的可选能力。
///
/// 与 [KnowledgeQaPetScopedConfigSource] 一样做成可选能力：没有实现的后端/演示替身
/// 仍可正常工作，只是卡片提示「暂时没有更多热门问题了」。
abstract interface class KnowledgeQaHotQuestionSource {
  /// 取下一批热门引导问题，最多 [limit] 条。
  ///
  /// [excludeIds] 是客户端当前正在展示的问题 id，服务端应尽量排除，避免用户
  /// 滑到下一批时看到和眼前完全相同的内容；[petId] 仍用于按当前宠物筛选问题。
  Future<KnowledgeQaResult<List<KnowledgeQaGuidedQuestion>>>
  fetchHotGuidedQuestions({
    String? petId,
    int limit = 5,
    List<String> excludeIds = const <String>[],
    RequestCancellation? cancellation,
  });
}

/// 按契约实现的后端仓库（后端接口就绪后切换使用）。
final class RemoteKnowledgeQaRepository
    implements
        KnowledgeQaRepository,
        KnowledgeQaPetScopedConfigSource,
        KnowledgeQaHotQuestionSource {
  RemoteKnowledgeQaRepository(
    this._api, {
    String Function()? idempotencyKeyGenerator,
  }) : _idempotencyKeyGenerator =
           idempotencyKeyGenerator ?? SecureUuidV7Generator().generate;

  final KnowledgeQaApi _api;
  final String Function() _idempotencyKeyGenerator;

  @override
  Future<KnowledgeQaResult<KnowledgeQaConfig>> fetchConfig({
    RequestCancellation? cancellation,
  }) async {
    return fetchConfigForPet(cancellation: cancellation);
  }

  /// 按当前选中的宠物拉配置：把 [petId] 交给服务端挑「大家都在问」的问题列表。
  ///
  /// 服务端对 petId 的处理是「尽力而为」：为空、格式非法、宠物不存在、无权访问或
  /// 品种没收录时都回落默认目录，不会让整个配置请求失败（契约见
  /// `codex/api/service_gateway_api.md` 10.1）。
  @override
  Future<KnowledgeQaResult<KnowledgeQaConfig>> fetchConfigForPet({
    String? petId,
    RequestCancellation? cancellation,
  }) async {
    try {
      final config = await _api.getConfig(
        petId: petId,
        cancellation: cancellation,
      );
      return KnowledgeQaSucceeded<KnowledgeQaConfig>(config);
    } on ApiException catch (error, stackTrace) {
      return KnowledgeQaFailed<KnowledgeQaConfig>(
        mapApiFailureToKnowledgeQaFailure(error, stackTrace),
      );
    } on FormatException catch (error, stackTrace) {
      // 只在契约解析失败时打印一行字段级原因（不刷屏，便于线上定位）。
      if (appLogEnabled) appLog('[qa-contract] ${error.message}');
      return KnowledgeQaFailed<KnowledgeQaConfig>(
        KnowledgeQaFailure(
          kind: KnowledgeQaFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  @override
  Future<KnowledgeQaResult<List<KnowledgeQaGuidedQuestion>>>
  fetchHotGuidedQuestions({
    String? petId,
    int limit = 5,
    List<String> excludeIds = const <String>[],
    RequestCancellation? cancellation,
  }) async {
    try {
      final questions = await _api.getHotGuidedQuestions(
        petId: petId,
        limit: limit,
        excludeIds: excludeIds,
        cancellation: cancellation,
      );
      return KnowledgeQaSucceeded<List<KnowledgeQaGuidedQuestion>>(questions);
    } on ApiException catch (error, stackTrace) {
      return KnowledgeQaFailed<List<KnowledgeQaGuidedQuestion>>(
        mapApiFailureToKnowledgeQaFailure(error, stackTrace),
      );
    } on FormatException catch (error, stackTrace) {
      if (appLogEnabled) appLog('[qa-contract] ${error.message}');
      return KnowledgeQaFailed<List<KnowledgeQaGuidedQuestion>>(
        KnowledgeQaFailure(
          kind: KnowledgeQaFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  @override
  Future<KnowledgeQaResult<List<KnowledgeQaSessionSummary>>> fetchSessions({
    RequestCancellation? cancellation,
  }) async {
    try {
      final sessions = await _api.getSessions(cancellation: cancellation);
      return KnowledgeQaSucceeded<List<KnowledgeQaSessionSummary>>(sessions);
    } on ApiException catch (error, stackTrace) {
      return KnowledgeQaFailed<List<KnowledgeQaSessionSummary>>(
        mapApiFailureToKnowledgeQaFailure(error, stackTrace),
      );
    } on FormatException catch (error, stackTrace) {
      // 只在契约解析失败时打印一行字段级原因（不刷屏，便于线上定位）。
      if (appLogEnabled) appLog('[qa-contract] ${error.message}');
      return KnowledgeQaFailed<List<KnowledgeQaSessionSummary>>(
        KnowledgeQaFailure(
          kind: KnowledgeQaFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  @override
  Future<KnowledgeQaResult<KnowledgeQaSessionDetail>> fetchSessionDetail({
    required String sessionId,
    RequestCancellation? cancellation,
  }) async {
    try {
      final detail = await _api.getSessionDetail(
        sessionId: sessionId,
        cancellation: cancellation,
      );
      return KnowledgeQaSucceeded<KnowledgeQaSessionDetail>(detail);
    } on ApiException catch (error, stackTrace) {
      return KnowledgeQaFailed<KnowledgeQaSessionDetail>(
        mapApiFailureToKnowledgeQaFailure(error, stackTrace),
      );
    } on FormatException catch (error, stackTrace) {
      // 只在契约解析失败时打印一行字段级原因（不刷屏，便于线上定位）。
      if (appLogEnabled) appLog('[qa-contract] ${error.message}');
      return KnowledgeQaFailed<KnowledgeQaSessionDetail>(
        KnowledgeQaFailure(
          kind: KnowledgeQaFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  @override
  Stream<KnowledgeQaAskEvent> ask({
    String? sessionId,
    required String content,
    KnowledgeQaPetContext? petContext,
    RequestCancellation? cancellation,
  }) async* {
    try {
      // SSE 流式事件序列与接口契约一致：sessionCreated? -> delta* -> done；
      // 扣费前失败（非 200 或流内 error 事件）统一映射为失败事件。
      await for (final event in _api.askMessage(
        sessionId: sessionId,
        content: content,
        petId: petContext?.petId,
        idempotencyKey: _idempotencyKeyGenerator(),
        cancellation: cancellation,
      )) {
        if (cancellation?.isCancelled ?? false) return;
        yield event;
      }
    } on ApiException catch (error, stackTrace) {
      yield KnowledgeQaAskFailedEvent(
        mapApiFailureToKnowledgeQaFailure(error, stackTrace),
      );
    } on FormatException catch (error, stackTrace) {
      // 只在契约解析失败时打印一行字段级原因（不刷屏，便于线上定位）。
      if (appLogEnabled) appLog('[qa-contract] ${error.message}');
      yield KnowledgeQaAskFailedEvent(
        KnowledgeQaFailure(
          kind: KnowledgeQaFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  @override
  Future<KnowledgeQaResult<void>> deleteSession({
    required String sessionId,
    RequestCancellation? cancellation,
  }) async {
    try {
      await _api.deleteSession(
        sessionId: sessionId,
        cancellation: cancellation,
      );
      return const KnowledgeQaSucceeded<void>(null);
    } on ApiException catch (error, stackTrace) {
      return KnowledgeQaFailed<void>(
        mapApiFailureToKnowledgeQaFailure(error, stackTrace),
      );
    } on FormatException catch (error, stackTrace) {
      // 只在契约解析失败时打印一行字段级原因（不刷屏，便于线上定位）。
      if (appLogEnabled) appLog('[qa-contract] ${error.message}');
      return KnowledgeQaFailed<void>(
        KnowledgeQaFailure(
          kind: KnowledgeQaFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }
}

KnowledgeQaFailure mapApiFailureToKnowledgeQaFailure(
  ApiException error,
  StackTrace stackTrace,
) {
  final failure = error.failure;
  return switch (failure) {
    ApiCancelledFailure() => KnowledgeQaFailure(
      kind: KnowledgeQaFailureKind.cancelled,
      cause: error,
      stackTrace: stackTrace,
    ),
    ApiTimeoutFailure() => KnowledgeQaFailure(
      kind: KnowledgeQaFailureKind.timeout,
      cause: error,
      stackTrace: stackTrace,
    ),
    ApiConnectionFailure() => KnowledgeQaFailure(
      kind: KnowledgeQaFailureKind.connection,
      cause: error,
      stackTrace: stackTrace,
    ),
    ApiUnsupportedFailure() => KnowledgeQaFailure(
      kind: KnowledgeQaFailureKind.unsupportedPlatform,
      cause: error,
      stackTrace: stackTrace,
    ),
    ApiServerFailure(:final statusCode, :final code) => _mapServerFailure(
      statusCode,
      code,
      error,
      stackTrace,
    ),
    ApiContractFailure() => KnowledgeQaFailure(
      kind: KnowledgeQaFailureKind.contract,
      cause: error,
      stackTrace: stackTrace,
    ),
  };
}

KnowledgeQaFailure _mapServerFailure(
  int statusCode,
  String? code,
  ApiException error,
  StackTrace stackTrace,
) {
  final kind = switch ((statusCode, code)) {
    (401, _) => KnowledgeQaFailureKind.unauthenticated,
    (403, _) => KnowledgeQaFailureKind.permissionDenied,
    (404, _) => KnowledgeQaFailureKind.notFound,
    (412, 'ORDER_INSUFFICIENT_POINTS') =>
      KnowledgeQaFailureKind.insufficientPoints,
    (429, _) => KnowledgeQaFailureKind.rateLimited,
    (400, 'KNOWLEDGE_QA_SENSITIVE_CONTENT') =>
      KnowledgeQaFailureKind.sensitiveContent,
    // 流中途失败（SSE error 事件）按稳定错误码识别，不依赖 HTTP 状态。
    (_, 'KNOWLEDGE_QA_DEPENDENCY_FAILED') =>
      KnowledgeQaFailureKind.serviceUnavailable,
    (503, _) => KnowledgeQaFailureKind.serviceUnavailable,
    (504, _) => KnowledgeQaFailureKind.timeout,
    (400, _) => KnowledgeQaFailureKind.validation,
    (409, _) => KnowledgeQaFailureKind.conflict,
    _ => KnowledgeQaFailureKind.unknown,
  };
  return KnowledgeQaFailure(
    kind: kind,
    serverCode: code,
    cause: error,
    stackTrace: stackTrace,
  );
}

/// Preview（mock）仓库：内存会话 + 模拟流式回答 + 计费/配额状态。
///
/// 免费额度与生产契约一致按用户终身累计（用尽后不再重置）；通过 Provider
/// 单例缓存，App 生命周期内会话与余额保持连续。
const knowledgeQaGuidedQuestions = <KnowledgeQaGuidedQuestion>[
  KnowledgeQaGuidedQuestion(
    id: 'hot-1',
    category: KnowledgeQaGuidedCategory.encyclopedia,
    question: '冬天流浪猫狗怎么安全过冬？遇到流浪猫该怎么帮？',
    questionEn:
        'How can stray cats and dogs stay safe through winter? How can I help a stray cat?',
  ),
  KnowledgeQaGuidedQuestion(
    id: 'hot-2',
    category: KnowledgeQaGuidedCategory.encyclopedia,
    question: '过年带宠物回家或寄养要注意什么？',
    questionEn:
        'What should I watch out for when taking my pet home for the holiday or boarding it?',
  ),
  KnowledgeQaGuidedQuestion(
    id: 'hot-3',
    category: KnowledgeQaGuidedCategory.behavior,
    question: '猫咪剪指甲、出门、搬家应激怎么缓解？脱敏训练怎么做？',
    questionEn:
        'How can I reduce stress when trimming a cat’s nails, going out or moving? How does desensitization training work?',
  ),
  KnowledgeQaGuidedQuestion(
    id: 'hot-4',
    category: KnowledgeQaGuidedCategory.feeding,
    question: '猫咪一天伙食费多少算正常？鲜食和猫粮怎么搭配？',
    questionEn:
        'What’s a normal daily food budget for a cat? How should I combine fresh food and kibble?',
  ),
  KnowledgeQaGuidedQuestion(
    id: 'hot-5',
    category: KnowledgeQaGuidedCategory.behavior,
    question: '狗狗吠叫、扑人、拆家怎么纠正？',
    questionEn:
        'How can I stop a dog from barking, jumping on people or destroying things?',
  ),
  KnowledgeQaGuidedQuestion(
    id: 'hot-6',
    category: KnowledgeQaGuidedCategory.health,
    question: '猫咪拉肚子怎么办？',
    questionEn: 'What should I do if my cat has diarrhea?',
  ),
  KnowledgeQaGuidedQuestion(
    id: 'hot-7',
    category: KnowledgeQaGuidedCategory.health,
    question: '狗狗呕吐了是怎么回事？',
    questionEn: 'Why is my dog vomiting?',
  ),
  KnowledgeQaGuidedQuestion(
    id: 'hot-8',
    category: KnowledgeQaGuidedCategory.behavior,
    question: '狗狗各种叫声是什么意思？',
    questionEn: 'What do different dog barks mean?',
  ),
  KnowledgeQaGuidedQuestion(
    id: 'hot-9',
    category: KnowledgeQaGuidedCategory.feeding,
    question: '猫咪可以喝牛奶吗？',
    questionEn: 'Can cats drink milk?',
  ),
  KnowledgeQaGuidedQuestion(
    id: 'hot-10',
    category: KnowledgeQaGuidedCategory.encyclopedia,
    question: '新手养猫需要准备什么？',
    questionEn: 'What should I prepare for a first-time cat owner?',
  ),
];

final class PreviewKnowledgeQaRepository
    implements KnowledgeQaRepository, KnowledgeQaHotQuestionSource {
  PreviewKnowledgeQaRepository({
    this.totalFreeLimit = 3,
    this.questionCost = 15,
    this.initialBalance = 1280,
    this.streamDelay = const Duration(milliseconds: 24),
    this.chunkSize = 10,
    this.language = AppLanguage.chinese,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       _balance = initialBalance;

  /// 每用户终身免费提问次数（默认 3，与生产配置默认值一致）。
  final int totalFreeLimit;
  final int questionCost;
  final int initialBalance;
  final Duration streamDelay;
  final int chunkSize;

  /// 演示问答的语言：由装配方（`knowledge_qa_providers.dart`）按
  /// `appConfigProvider.language` 传入；缺省中文，既有调用点与测试语义不变。
  final AppLanguage language;

  /// 演示模板的语言入口（模板正文体量大，本体在
  /// `knowledge_qa_preview_answers.dart`，见该文件说明）。
  KnowledgeQaMessageCatalog get _messages =>
      KnowledgeQaMessageCatalog(language);

  final DateTime Function() _now;

  final KnowledgeQaInMemoryStore _store = KnowledgeQaInMemoryStore();
  int _balance;

  /// 累计已用免费次数（普通提问成功计数，急诊不计入）。
  int _used = 0;

  int get _remaining => math.max(0, totalFreeLimit - _used);

  @override
  Future<KnowledgeQaResult<KnowledgeQaConfig>> fetchConfig({
    RequestCancellation? cancellation,
  }) async {
    // petId 在演示仓库里有意义地忽略：这里没有真实宠物档案，固定目录就是真实行为，
    // 不能凭 petId 编造一套「品种问题」（会让人误以为服务端已经按品种下发）。
    final now = _now();
    return KnowledgeQaSucceeded<KnowledgeQaConfig>(
      KnowledgeQaConfig(
        // 首屏最多展示 5 条；后续批次由「滑动换一批」按需补充。
        guidedQuestions: knowledgeQaGuidedQuestions
            .take(knowledgeQaGuidedQuestionBatchSize)
            .toList(growable: false),
        quota: KnowledgeQaQuota(
          totalLimit: totalFreeLimit,
          used: _used,
          remaining: _remaining,
        ),
        pricing: KnowledgeQaPricing(questionCost: questionCost),
        wallet: KnowledgeQaWallet(balance: _balance),
        serverTime: now,
      ),
    );
  }

  @override
  Future<KnowledgeQaResult<List<KnowledgeQaGuidedQuestion>>>
  fetchHotGuidedQuestions({
    String? petId,
    int limit = knowledgeQaGuidedQuestionBatchSize,
    List<String> excludeIds = const <String>[],
    RequestCancellation? cancellation,
  }) async {
    final excluded = excludeIds.toSet();
    final unseen = knowledgeQaGuidedQuestions
        .where((question) => !excluded.contains(question.id))
        .take(limit)
        .toList(growable: false);
    // 演示数据只有 10 条：全部看过一轮后从头循环，保证滚动时始终有新一批可展示；
    // 正式接口由服务端按热度返回，客户端不会做这个兜底循环。
    final batch = unseen.isNotEmpty
        ? unseen
        : knowledgeQaGuidedQuestions.take(limit).toList(growable: false);
    return KnowledgeQaSucceeded<List<KnowledgeQaGuidedQuestion>>(batch);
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
  }) {
    final controller = StreamController<KnowledgeQaAskEvent>();
    // 模拟服务端词库 + 急诊红线（生产由服务端执行）。
    final verdict = const KnowledgeQaSensitiveFilter().filter(content);
    if (verdict.isBlocked) {
      controller.add(
        const KnowledgeQaAskFailedEvent(
          KnowledgeQaFailure(
            kind: KnowledgeQaFailureKind.sensitiveContent,
            serverCode: 'KNOWLEDGE_QA_SENSITIVE_CONTENT',
          ),
        ),
      );
      unawaited(controller.close());
      return controller.stream;
    }

    final isEmergency = verdict.isEmergency;
    final remaining = _remaining;
    if (!isEmergency && remaining <= 0 && _balance < questionCost) {
      controller.add(
        const KnowledgeQaAskFailedEvent(
          KnowledgeQaFailure(
            kind: KnowledgeQaFailureKind.insufficientPoints,
            serverCode: 'ORDER_INSUFFICIENT_POINTS',
          ),
        ),
      );
      unawaited(controller.close());
      return controller.stream;
    }

    final now = _now();
    final session = _store.getOrCreate(
      sessionId: sessionId,
      content: content,
      now: now,
    );
    final mock = isEmergency
        ? _messages.previewEmergencyAnswer()
        : _messages.previewAnswerFor(content, petContext);
    final charged = isEmergency || remaining > 0 ? 0 : questionCost;
    final balanceAfter = isEmergency ? _balance : _balance - charged;
    final usedAfter = isEmergency ? _used : _used + 1;
    final remainingAfter = isEmergency ? remaining : math.max(0, remaining - 1);
    _balance = balanceAfter;
    _used = usedAfter;

    final message = _store.addAssistantMessage(
      session: session,
      content: mock.answer,
      createdAt: _now(),
      isEmergency: isEmergency,
    );

    controller.add(
      KnowledgeQaSessionCreatedEvent(
        sessionId: session.id,
        title: session.title,
      ),
    );

    var offset = 0;
    Timer? timer;
    void emitChunk() {
      if (controller.isClosed) return;
      if (cancellation?.isCancelled ?? false) {
        timer?.cancel();
        unawaited(controller.close());
        return;
      }
      if (offset >= mock.answer.length) {
        timer?.cancel();
        controller.add(
          KnowledgeQaDoneEvent(
            message: message,
            chargedPoints: charged,
            balance: balanceAfter,
            totalUsed: usedAfter,
            totalRemaining: remainingAfter,
            followUpQuestions: mock.followUps,
          ),
        );
        unawaited(controller.close());
        return;
      }
      final end = math.min(offset + chunkSize, mock.answer.length);
      controller.add(KnowledgeQaDeltaEvent(mock.answer.substring(offset, end)));
      offset = end;
    }

    emitChunk();
    if (!controller.isClosed) {
      timer = Timer.periodic(streamDelay, (_) => emitChunk());
    }
    cancellation?.addListener(() {
      timer?.cancel();
      if (!controller.isClosed) unawaited(controller.close());
    });
    return controller.stream;
  }

  @override
  Future<KnowledgeQaResult<void>> deleteSession({
    required String sessionId,
    RequestCancellation? cancellation,
  }) async {
    _store.delete(sessionId);
    return const KnowledgeQaSucceeded<void>(null);
  }
}
