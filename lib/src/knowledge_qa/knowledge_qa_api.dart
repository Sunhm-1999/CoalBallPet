import '../auth/authenticated_api_client.dart';
import '../config/app_log.dart';
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'knowledge_qa_models.dart';

/// 「问问毛球」知识问答 service_gateway 契约客户端。
///
/// 接口契约（见 `codex/api/service_gateway_api.md`）：
/// - `GET  /coalballpet/knowledge_qa/config?petId=`：引导问题（按当前选中的宠物）
///   + 计费 + 钱包
/// - `GET  /coalballpet/knowledge_qa/guided_questions/hot`：按近期热度取下一批
///   引导问题（滑动换一批时调用，支持排除已展示问题）
/// - `GET  /coalballpet/knowledge_qa/sessions`：会话列表
/// - `GET  /coalballpet/knowledge_qa/sessions/{id}/messages`：会话消息
/// - `POST /coalballpet/knowledge_qa/messages`：提问（SSE 流式，
///   事件序列 `sessionCreated? -> delta* -> done`）
/// - `POST /coalballpet/knowledge_qa/sessions/{id}/delete`：删除会话
final class KnowledgeQaApi {
  const KnowledgeQaApi(this._client);

  final AuthenticatedApiClient _client;

  /// 提问接口的流式超时：服务端生成最长约 60 秒，这里取 90 秒同时约束
  /// 连接建立与每个事件之间的等待（每个事件到达都会重置计时）。
  static const askStreamTimeout = Duration(seconds: 90);

  static const configPath = '/coalballpet/knowledge_qa/config';
  static const hotGuidedQuestionsPath =
      '/coalballpet/knowledge_qa/guided_questions/hot';
  static const sessionsPath = '/coalballpet/knowledge_qa/sessions';
  static const messagesPath = '/coalballpet/knowledge_qa/messages';

  /// 拉取问答页配置。
  ///
  /// [petId] 是**首页当前选中的宠物**：服务端按它的物种与品种下发「大家都在问」的
  /// 问题列表。为空时不带该 query（服务端回落默认目录，与改造前行为一致）；
  /// 传了但服务端解析不出（宠物已删 / 无权访问 / 品种未收录）时同样回落默认目录，
  /// 不会让整个配置请求失败。
  Future<KnowledgeQaConfig> getConfig({
    String? petId,
    RequestCancellation? cancellation,
  }) async {
    final normalizedPetId = petId?.trim() ?? '';
    final response = await _client.getJson(
      configPath,
      query: <String, String>{
        if (normalizedPetId.isNotEmpty) 'petId': normalizedPetId,
      },
      cancellation: cancellation,
    );
    final reader = _KnowledgeQaJsonReader(response);
    final questions = reader
        .objectList('guidedQuestions')
        .map(_parseGuidedQuestion)
        .toList(growable: false);
    final quota = _KnowledgeQaJsonReader(reader.requiredObject('quota'));
    final pricing = _KnowledgeQaJsonReader(reader.requiredObject('pricing'));
    final wallet = _KnowledgeQaJsonReader(reader.requiredObject('wallet'));
    return KnowledgeQaConfig(
      guidedQuestions: questions,
      quota: KnowledgeQaQuota(
        // quota 字段在 protobuf 契约中是 int64，经 Gateway 编码为十进制字符串；
        // 免费额度为每用户终身累计（用尽后不再重置），契约不再返回重置时刻。
        // 同上：int64 的编码可能是字符串也可能是数字，只用于展示，容错读取。
        totalLimit: quota.intLoose('totalLimit') ?? 0,
        used: quota.intLoose('used') ?? 0,
        remaining: quota.intLoose('remaining') ?? 0,
      ),
      pricing: KnowledgeQaPricing(
        questionCost: pricing.requiredInt64('questionCost'),
      ),
      wallet: KnowledgeQaWallet(balance: wallet.requiredInt64('balance')),
      serverTime: reader.requiredUnixDateTime('serverTime'),
    );
  }

  /// 取下一批「大家都在问」引导问题。
  ///
  /// 服务端按**近期热度**挑选问题，并尽量满足：
  /// - 只返回当前语言可展示的问题；
  /// - 不包含 `excludeIds` 中已经展示过的问题（`excludeIds` 以英文逗号拼接）；
  /// - 返回条数不超过 `limit`。
  ///
  /// 返回体与 config 的引导问题字段保持一致：`{"guidedQuestions": [...]}`，
  /// 每条问题仍是 `id / category / question / questionEn` 结构。服务端暂时没有
  /// 更多新问题时可返回空列表，客户端会展示「暂时没有更多热门问题了」。
  Future<List<KnowledgeQaGuidedQuestion>> getHotGuidedQuestions({
    String? petId,
    int limit = 5,
    List<String> excludeIds = const <String>[],
    RequestCancellation? cancellation,
  }) async {
    final normalizedPetId = petId?.trim() ?? '';
    final normalizedExcludeIds = excludeIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList(growable: false);
    final response = await _client.getJson(
      hotGuidedQuestionsPath,
      query: <String, String>{
        'limit': '$limit',
        if (normalizedPetId.isNotEmpty) 'petId': normalizedPetId,
        if (normalizedExcludeIds.isNotEmpty)
          'excludeIds': normalizedExcludeIds.join(','),
      },
      cancellation: cancellation,
    );
    final reader = _KnowledgeQaJsonReader(response);
    return reader
        .objectList('guidedQuestions')
        .map(_parseGuidedQuestion)
        .take(limit)
        .toList(growable: false);
  }

  Future<List<KnowledgeQaSessionSummary>> getSessions({
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      sessionsPath,
      query: <String, String>{'page': '$page', 'pageSize': '$pageSize'},
      cancellation: cancellation,
    );
    final reader = _KnowledgeQaJsonReader(response);
    // total 在 protobuf 契约中是 int64，经 Gateway 编码为十进制字符串。
    reader.requiredInt64('total');
    reader.requiredInt('page');
    reader.requiredInt('pageSize');
    return reader
        .objectList('sessions')
        .map(_parseSessionSummary)
        .toList(growable: false);
  }

  Future<KnowledgeQaSessionDetail> getSessionDetail({
    required String sessionId,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '$sessionsPath/${Uri.encodeComponent(sessionId)}/messages',
      cancellation: cancellation,
    );
    final reader = _KnowledgeQaJsonReader(response);
    return KnowledgeQaSessionDetail(
      sessionId: reader.requiredString('sessionId'),
      title: reader.requiredString('title'),
      messages: reader
          .objectList('messages')
          .map(_parseMessage)
          .toList(growable: false),
      createdAt: reader.requiredUnixDateTime('createdAt'),
      updatedAt: reader.requiredUnixDateTime('updatedAt'),
    );
  }

  /// 提问（SSE 流式）：事件序列 `sessionCreated? -> delta* -> done`；
  /// 服务端在扣费前失败时返回非 200 JSON（抛 [ApiException]），
  /// 流已开始后失败时发送 `error` 事件（同样抛 [ApiException]，带服务端错误码）。
  Stream<KnowledgeQaAskEvent> askMessage({
    String? sessionId,
    required String content,
    String? petId,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async* {
    final events = await _client.postEventStream(
      messagesPath,
      <String, Object?>{
        'content': content,
        'idempotencyKey': idempotencyKey,
        if (sessionId != null && sessionId.isNotEmpty) 'sessionId': sessionId,
        if (petId != null && petId.isNotEmpty) 'petId': petId,
      },
      headers: const <String, String>{'accept': 'text/event-stream'},
      cancellation: cancellation,
      timeout: askStreamTimeout,
    );
    await for (final event in events) {
      try {
        final parsed = _parseAskEvent(event);
        if (parsed != null) yield parsed;
      } on FormatException catch (error) {
        // 单条事件不符合预期（服务端空 delta、新增字段等）只跳过，不让整条回答作废；
        // 终态 `done` 失败仍然抛出，避免把"没有回答"当成成功。
        if (event['type'] == 'done') rethrow;
        if (appLogEnabled) appLog('[qa-sse-skip] ${error.message}');
      }
    }
  }

  /// 解析一条 SSE 事件；未知事件类型**跳过**（不抛），字段缺失按默认值兜底。
  ///
  /// 流式回答对"多一个事件/少一个展示字段"必须是宽容的：以前这里任何一处不符合
  /// 预期都会抛 FormatException，整条回答就被判成「服务响应异常，请稍后再试」
  /// （用户 2026-09-23：`createdAt` 服务端下发数字、旧代码只认字符串）。
  static KnowledgeQaAskEvent? _parseAskEvent(Map<String, Object?> source) {
    final reader = _KnowledgeQaJsonReader(source);
    switch (reader.optionalString('type') ?? '') {
      case 'sessionCreated':
        return KnowledgeQaSessionCreatedEvent(
          sessionId: reader.optionalString('sessionId') ?? '',
          title: reader.optionalString('title') ?? '',
        );
      case 'delta':
        final delta = reader.optionalString('delta') ?? '';
        // 服务端会发空 delta（收尾/心跳）：跳过即可，不能因此让整条回答失败
        // （用户 2026-09-23：正是这里报 "delta must be a non-empty string."）。
        if (delta.trim().isEmpty) return null;
        return KnowledgeQaDeltaEvent(delta);
      case 'done':
        return KnowledgeQaDoneEvent(
          message: _parseMessage(reader.requiredObject('message')),
          // 计费/额度字段：编码可能是数字也可能是十进制字符串，且额度用尽/新会话时
          // 服务端可能不下发 —— 一律容错，避免整条回答解析失败（用户 2026-09-23）。
          chargedPoints: reader.intLoose('chargedPoints') ?? 0,
          balance: reader.intLoose('balance') ?? 0,
          totalUsed: reader.intLoose('totalUsed') ?? 0,
          totalRemaining: reader.intLoose('totalRemaining') ?? 0,
          followUpQuestions: reader.stringList('followUpQuestions'),
        );
      case 'error':
        // 流中途失败（发生在扣费前，不扣毛球）；携带服务端稳定错误码。
        throw ApiException(
          ApiServerFailure(
            statusCode: 200,
            code: reader.optionalString('code') ?? 'KNOWLEDGE_QA_STREAM_ERROR',
          ),
        );
      default:
        // 未知事件（心跳、用量等）：跳过，不影响已经拿到的回答。
        return null;
    }
  }

  Future<void> deleteSession({
    required String sessionId,
    RequestCancellation? cancellation,
  }) async {
    await _client.postJson(
      '$sessionsPath/${Uri.encodeComponent(sessionId)}/delete',
      const <String, Object?>{},
      cancellation: cancellation,
    );
  }

  static KnowledgeQaGuidedQuestion _parseGuidedQuestion(
    Map<String, Object?> source,
  ) {
    final reader = _KnowledgeQaJsonReader(source);
    return KnowledgeQaGuidedQuestion(
      id: reader.requiredString('id'),
      category: _category(reader.requiredString('category')),
      question: reader.requiredString('question'),
      questionEn: reader.optionalString('questionEn'),
    );
  }

  static KnowledgeQaSessionSummary _parseSessionSummary(
    Map<String, Object?> source,
  ) {
    final reader = _KnowledgeQaJsonReader(source);
    return KnowledgeQaSessionSummary(
      sessionId: reader.requiredString('sessionId'),
      title: reader.requiredString('title'),
      // messageCount 在 protobuf 契约中是 int64，经 Gateway 编码为十进制字符串。
      messageCount: reader.requiredInt64('messageCount'),
      createdAt: reader.requiredUnixDateTime('createdAt'),
      updatedAt: reader.requiredUnixDateTime('updatedAt'),
    );
  }

  static KnowledgeQaMessage _parseMessage(Map<String, Object?> source) {
    final reader = _KnowledgeQaJsonReader(source);
    return KnowledgeQaMessage(
      // messageId / role / createdAt 只用于展示与排序：容错，缺失时兜底；
      // 正文 content 仍严格，避免把空回答当成正常回答（用户 2026-09-23）。
      messageId: reader.optionalString('messageId') ?? '',
      role: _roleLoose(reader.optionalString('role')),
      content: reader.requiredString('content'),
      createdAt:
          reader.unixDateTimeLoose('createdAt') ?? DateTime.now().toUtc(),
      isEmergency: reader.optionalBool('isEmergency') ?? false,
    );
  }

  static KnowledgeQaGuidedCategory _category(String value) {
    return switch (value) {
      'health' => KnowledgeQaGuidedCategory.health,
      'feeding' => KnowledgeQaGuidedCategory.feeding,
      'behavior' => KnowledgeQaGuidedCategory.behavior,
      'encyclopedia' => KnowledgeQaGuidedCategory.encyclopedia,
      // 服务端新增分类时不能整条失败：回落通用分类即可（用户 2026-09-23）。
      _ => KnowledgeQaGuidedCategory.encyclopedia,
    };
  }

  /// 角色容错：未知/缺失时按 assistant 处理（只影响气泡左右）。
  static KnowledgeQaMessageRole _roleLoose(String? value) {
    if (value == 'user') return KnowledgeQaMessageRole.user;
    return KnowledgeQaMessageRole.assistant;
  }
}

final class _KnowledgeQaJsonReader {
  const _KnowledgeQaJsonReader(this.source);

  final Map<String, Object?> source;

  Map<String, Object?> requiredObject(String key) {
    final value = source[key];
    if (value is! Map) throw FormatException('$key must be an object.');
    return value.cast<String, Object?>();
  }

  /// 对象列表：缺失/非列表/坏元素一律跳过（只保留能解析的项）。
  List<Map<String, Object?>> objectList(String key) {
    final value = source[key];
    if (value is! List) return const <Map<String, Object?>>[];
    return value
        .whereType<Map>()
        .map((item) => item.cast<String, Object?>())
        .toList(growable: false);
  }

  String requiredString(String key) {
    final value = source[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('$key must be a non-empty string.');
    }
    return value;
  }

  String? optionalString(String key) {
    final value = source[key];
    if (value == null) return null;
    if (value is! String) throw FormatException('$key must be a string.');
    return value.isEmpty ? null : value;
  }

  /// 数字字段：Gateway 对 int64 的编码不统一（同一接口里既有十进制字符串、也有数字），
  /// 两种都接受；真正解析不出才抛（用户 2026-09-23：只认一种会让整条回答作废）。
  int requiredInt(String key) {
    final parsed = _intOf(source[key]);
    if (parsed == null) throw FormatException('$key must be an integer.');
    return parsed;
  }

  static int? _intOf(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  /// 容错读数字（**仅用于展示类字段**）：Gateway 对 int64 的编码并不统一
  /// （同一个接口里有的给十进制字符串、有的给数字），而 `requiredInt` 只认数字、
  /// `requiredInt64` 只认字符串 —— 一旦编码与预期不符，整条回答就会被判成
  /// 「服务响应异常，请稍后再试」。计费/额度这类字段读不到时回落默认值即可。
  int? intLoose(String key) {
    final value = source[key];
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  int requiredInt64(String key) {
    final parsed = _intOf(source[key]);
    if (parsed == null) throw FormatException('$key must be an int64.');
    return parsed;
  }

  bool? optionalBool(String key) {
    final value = source[key];
    if (value == null) return null;
    if (value is! bool) throw FormatException('$key must be a boolean.');
    return value;
  }

  /// 字符串列表：缺失/为 null/不是列表/元素不是字符串都容错（返回能用的部分）。
  ///
  /// 这类字段（`followUpQuestions`、`guidedQuestions` 等）只用于展示，服务端省略或
  /// 换形状都不该让整条回答作废（用户 2026-09-23：`followUpQuestions must be a list.`）。
  List<String> stringList(String key) {
    final value = source[key];
    if (value == null) return const <String>[];
    if (value is String) {
      return value.trim().isEmpty ? const <String>[] : <String>[value];
    }
    if (value is! List) return const <String>[];
    return value
        .whereType<String>()
        .where((item) => item.trim().isNotEmpty)
        .toList(growable: false);
  }

  /// 容错读 Unix 毫秒时间：字符串/数字都接受，读不到返回 null（展示类字段用）。
  DateTime? unixDateTimeLoose(String key) {
    final value = source[key];
    final milliseconds = switch (value) {
      int v => v,
      String v => int.tryParse(v.trim()),
      _ => null,
    };
    if (milliseconds == null || milliseconds < 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
  }

  /// Unix 毫秒时间：服务端有时下发数字（`1790155394185`）、有时下发字符串，两者都接受。
  DateTime requiredUnixDateTime(String key) {
    final milliseconds = _intOf(source[key]);
    if (milliseconds == null || milliseconds < 0) {
      throw FormatException('$key must be a Unix milliseconds value.');
    }
    return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
  }
}
