import '../data/pet_sex.dart';
import '../home/home_models.dart';

/// 「问问毛球」知识问答引导问题分类。
enum KnowledgeQaGuidedCategory { health, feeding, behavior, encyclopedia }

/// 「大家都在问」每次最多展示 / 拉取的问题数。
const int knowledgeQaGuidedQuestionBatchSize = 5;

/// 服务端下发的引导问题（搜索高频宠物问题，可运营调整）。
final class KnowledgeQaGuidedQuestion {
  const KnowledgeQaGuidedQuestion({
    required this.id,
    required this.category,
    required this.question,
    this.questionEn,
  });

  final String id;
  final KnowledgeQaGuidedCategory category;

  /// 中文引导问题。
  final String question;

  /// 英文引导问题（可选；缺省时 UI 回退到中文问题）。
  final String? questionEn;
}

/// 每用户终身免费问答额度（用尽后不再重置，后续提问按单价扣毛球）。
final class KnowledgeQaQuota {
  const KnowledgeQaQuota({
    required this.totalLimit,
    required this.used,
    required this.remaining,
  });

  /// 服务端下发的每用户终身免费提问次数。
  final int totalLimit;

  /// 累计已用免费次数（普通提问成功计数，急诊不计入）。
  final int used;

  /// 累计剩余免费次数，不小于 0。
  final int remaining;
}

/// 问答单价（超出免费额度后每次扣除的毛球数）。
final class KnowledgeQaPricing {
  const KnowledgeQaPricing({required this.questionCost});

  final int questionCost;
}

/// 问答模块读取到的毛球钱包快照。
final class KnowledgeQaWallet {
  const KnowledgeQaWallet({required this.balance});

  final int balance;
}

/// 问答配置：引导问题 + 计费 + 钱包快照。
final class KnowledgeQaConfig {
  const KnowledgeQaConfig({
    required this.guidedQuestions,
    required this.quota,
    required this.pricing,
    required this.wallet,
    required this.serverTime,
  });

  final List<KnowledgeQaGuidedQuestion> guidedQuestions;
  final KnowledgeQaQuota quota;
  final KnowledgeQaPricing pricing;
  final KnowledgeQaWallet wallet;
  final DateTime serverTime;

  KnowledgeQaConfig copyWithQuotaWallet({
    required KnowledgeQaQuota quota,
    required KnowledgeQaWallet wallet,
  }) {
    return KnowledgeQaConfig(
      guidedQuestions: guidedQuestions,
      quota: quota,
      pricing: pricing,
      wallet: wallet,
      serverTime: serverTime,
    );
  }
}

enum KnowledgeQaMessageRole { user, assistant }

/// 单条 AI 回答对应的本次计费信息（用于回答底部展示「本次免费/消耗」）。
final class KnowledgeQaAnswerCharge {
  const KnowledgeQaAnswerCharge({
    required this.chargedPoints,
    required this.freeRemainingAfter,
  });

  /// 本次实际扣除的毛球（免费次数内为 0；急诊恒为 0）。
  final int chargedPoints;

  /// 本次回答后的剩余免费次数。
  final int freeRemainingAfter;
}

/// 单条问答消息。
final class KnowledgeQaMessage {
  const KnowledgeQaMessage({
    required this.messageId,
    required this.role,
    required this.content,
    required this.createdAt,
    this.isEmergency = false,
  });

  final String messageId;
  final KnowledgeQaMessageRole role;
  final String content;
  final DateTime createdAt;

  /// 急诊红线命中的强制「立即就医」卡片消息。
  final bool isEmergency;
}

/// 会话列表摘要。
final class KnowledgeQaSessionSummary {
  const KnowledgeQaSessionSummary({
    required this.sessionId,
    required this.title,
    required this.messageCount,
    required this.createdAt,
    required this.updatedAt,
  });

  final String sessionId;
  final String title;
  final int messageCount;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// 会话详情（历史消息）。
final class KnowledgeQaSessionDetail {
  KnowledgeQaSessionDetail({
    required this.sessionId,
    required this.title,
    required List<KnowledgeQaMessage> messages,
    required this.createdAt,
    required this.updatedAt,
  }) : messages = List<KnowledgeQaMessage>.unmodifiable(messages);

  final String sessionId;
  final String title;
  final List<KnowledgeQaMessage> messages;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// 注入问答上下文的宠物档案摘要（仅用于个性化措辞；
/// 生产链路服务端根据 [petId] 自行补齐品种/年龄/体重等字段）。
final class KnowledgeQaPetContext {
  const KnowledgeQaPetContext({
    this.petId,
    this.name,
    this.species = HomePetSpecies.unknown,
    this.breed,
    this.sex = PetSex.unknown,
    this.ageYears,
  });

  final String? petId;
  final String? name;
  final HomePetSpecies species;
  final String? breed;
  final PetSex sex;
  final int? ageYears;
}

enum KnowledgeQaFailureKind {
  unauthenticated,
  permissionDenied,
  notFound,
  validation,
  conflict,
  rateLimited,
  insufficientPoints,
  sensitiveContent,
  cancelled,
  timeout,
  connection,
  serviceUnavailable,
  unsupportedPlatform,
  contract,
  unknown,
}

final class KnowledgeQaFailure {
  const KnowledgeQaFailure({
    required this.kind,
    this.serverCode,
    this.cause,
    this.stackTrace,
  });

  final KnowledgeQaFailureKind kind;
  final String? serverCode;
  final Object? cause;
  final StackTrace? stackTrace;
}

sealed class KnowledgeQaResult<T> {
  const KnowledgeQaResult();
}

final class KnowledgeQaSucceeded<T> extends KnowledgeQaResult<T> {
  const KnowledgeQaSucceeded(this.value);

  final T value;
}

final class KnowledgeQaFailed<T> extends KnowledgeQaResult<T> {
  const KnowledgeQaFailed(this.failure);

  final KnowledgeQaFailure failure;
}

/// 一次提问的流式事件。
sealed class KnowledgeQaAskEvent {
  const KnowledgeQaAskEvent();
}

/// 服务端/模拟仓库为本次提问新建了会话（仅首次提问出现）。
final class KnowledgeQaSessionCreatedEvent extends KnowledgeQaAskEvent {
  const KnowledgeQaSessionCreatedEvent({
    required this.sessionId,
    required this.title,
  });

  final String sessionId;
  final String title;
}

/// 流式增量文本。
final class KnowledgeQaDeltaEvent extends KnowledgeQaAskEvent {
  const KnowledgeQaDeltaEvent(this.delta);

  final String delta;
}

/// 回答完成：携带最终消息与本次扣费/最新配额钱包。
final class KnowledgeQaDoneEvent extends KnowledgeQaAskEvent {
  const KnowledgeQaDoneEvent({
    required this.message,
    required this.chargedPoints,
    required this.balance,
    required this.totalUsed,
    required this.totalRemaining,
    required this.followUpQuestions,
  });

  final KnowledgeQaMessage message;

  /// 本次实际扣除的毛球（免费次数内为 0，急诊答案恒为 0）。
  final int chargedPoints;
  final int balance;

  /// 累计已用免费次数（本次计入后）。
  final int totalUsed;

  /// 累计剩余免费次数。
  final int totalRemaining;
  final List<String> followUpQuestions;
}

/// 提问失败（发生在扣费前；失败不扣毛球）。
final class KnowledgeQaAskFailedEvent extends KnowledgeQaAskEvent {
  const KnowledgeQaAskFailedEvent(this.failure);

  final KnowledgeQaFailure failure;
}

/// 非流式契约的一次问答结果（生产链路联调前的整段 JSON 响应；
/// 客户端将其转换为 [KnowledgeQaAskEvent] 事件序列）。
final class KnowledgeQaAskResult {
  const KnowledgeQaAskResult({
    required this.sessionId,
    required this.sessionTitle,
    required this.message,
    required this.chargedPoints,
    required this.balance,
    required this.totalUsed,
    required this.totalRemaining,
    required this.followUpQuestions,
  });

  final String sessionId;
  final String sessionTitle;
  final KnowledgeQaMessage message;
  final int chargedPoints;
  final int balance;
  final int totalUsed;
  final int totalRemaining;
  final List<String> followUpQuestions;
}
