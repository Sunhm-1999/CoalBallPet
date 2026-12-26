import 'knowledge_qa_models.dart';

/// 问答内存会话语义。
///
/// Preview 数据源和本地 Ark Chat 数据源共用这份实现，保证会话列表、标题、
/// 消息顺序与删除行为一致。
final class KnowledgeQaInMemoryStore {
  final Map<String, KnowledgeQaSessionRecord> _sessions =
      <String, KnowledgeQaSessionRecord>{};
  int _sessionSeq = 0;
  int _messageSeq = 0;

  List<KnowledgeQaSessionSummary> summaries() {
    final sessions = _sessions.values.toList(growable: false)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return sessions.map((session) => session.summary()).toList(growable: false);
  }

  KnowledgeQaSessionDetail? detail(String sessionId) {
    return _sessions[sessionId]?.detail();
  }

  KnowledgeQaSessionRecord getOrCreate({
    String? sessionId,
    required String content,
    required DateTime now,
  }) {
    final existing = sessionId == null ? null : _sessions[sessionId];
    final session = existing ?? _createSession(content.trim(), now);
    final trimmed = content.trim();
    final last = session.messages.isEmpty
        ? null
        : session.messages.last.content;
    if (last != trimmed) {
      session.messages.add(
        KnowledgeQaMessage(
          messageId: 'msg-${++_messageSeq}',
          role: KnowledgeQaMessageRole.user,
          content: trimmed,
          createdAt: now,
        ),
      );
      session.updatedAt = now;
    }
    return session;
  }

  KnowledgeQaMessage addAssistantMessage({
    required KnowledgeQaSessionRecord session,
    required String content,
    required DateTime createdAt,
    bool isEmergency = false,
  }) {
    final message = KnowledgeQaMessage(
      messageId: 'msg-${++_messageSeq}',
      role: KnowledgeQaMessageRole.assistant,
      content: content,
      createdAt: createdAt,
      isEmergency: isEmergency,
    );
    session.messages.add(message);
    session.updatedAt = createdAt;
    return message;
  }

  void delete(String sessionId) {
    _sessions.remove(sessionId);
  }

  KnowledgeQaSessionRecord _createSession(String titleContent, DateTime now) {
    final title = titleContent.length > 20
        ? '${titleContent.substring(0, 20)}…'
        : titleContent;
    final session = KnowledgeQaSessionRecord(
      id: 'session-${++_sessionSeq}',
      title: title,
      createdAt: now,
      updatedAt: now,
      messages: <KnowledgeQaMessage>[],
    );
    _sessions[session.id] = session;
    return session;
  }
}

final class KnowledgeQaSessionRecord {
  KnowledgeQaSessionRecord({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.messages,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  DateTime updatedAt;
  final List<KnowledgeQaMessage> messages;

  KnowledgeQaSessionSummary summary() {
    return KnowledgeQaSessionSummary(
      sessionId: id,
      title: title,
      messageCount: messages.length,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  KnowledgeQaSessionDetail detail() {
    return KnowledgeQaSessionDetail(
      sessionId: id,
      title: title,
      messages: List<KnowledgeQaMessage>.of(messages),
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
