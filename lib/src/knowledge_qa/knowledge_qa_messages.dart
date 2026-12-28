import '../config/app_config.dart';
import 'knowledge_qa_models.dart';
import 'knowledge_qa_preview_answers.dart';

/// 「问问毛球」知识问答全部用户可见文案（中英双语，禁止 UI 层硬编码）。
final class KnowledgeQaMessageCatalog {
  const KnowledgeQaMessageCatalog(this.language);

  const KnowledgeQaMessageCatalog.chinese() : language = AppLanguage.chinese;

  const KnowledgeQaMessageCatalog.english() : language = AppLanguage.english;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  /// 问答页顶部标题与入口的统一口径（原「问问毛球」，2026-09 统一为
  /// 「养宠问答」；[pageTitle] 与首页问问卡的胶囊标签都由它派生）。
  String get cardTitle => _english ? 'Pet Q&A' : '养宠问答';

  String get cardCta => _english ? 'Ask' : '去问问';

  /// 宠物卡右下角紧凑入口的短标签（44 宽列内放不下四字长名）。
  String get entryShortLabel => _english ? 'Ask' : '问问';

  /// 首页「问问毛球」入口卡的左上胶囊标签（对外口径用「养宠问答」，
  /// 与问答页自己的标题 [cardTitle] 解耦，改这里不影响页面标题）。
  String get entryPillLabel => _english ? 'Pet Q&A' : '养宠问答';

  /// 首页问答入口的 AI 标识。
  String get entryAiBadge => 'AI';

  /// 首页问答入口里的助手思考提示。
  String get entryThinkingLabel => _english ? 'Meiqiu is thinking…' : '煤球正在想…';

  String get entrySemanticLabel =>
      _english ? 'Open Pet Q&A AI assistant' : '打开养宠问答 AI 助手';

  /// 首页问问卡的历史副标题（当前卡片改为 AI 对话预览，不再渲染）。
  ///
  /// 语气对齐 App 的宠物 IP 口吻（毛球/毛孩子），不用「专业/权威」这类
  /// 商务措辞——养宠人想听的是「有人懂我家毛孩子」。
  String get entryPillCaption =>
      _english ? 'Meiqiu knows your furball' : '宠物的小疑问，煤球都懂';

  /// 首页问问卡：对话气泡里自动打字的示例问题（「输入 → 删除 → 换下一句」循环）。
  List<String> get entryTypingQuestions => _english
      ? const <String>[
          'My dog has soft stool, what should I do?',
          'How often should I wash the dog bed?',
          'What material is best for summer?',
        ]
      : const <String>['狗狗最近软便，怎么调理？', '狗窝多久洗一次？', '夏天睡什么材质？'];

  /// 首页问问卡：对话预览下方的建议问题（点击直接带着问题进问答页）。
  List<String> get entrySuggestionChips => _english
      ? const <String>['First cat checklist', 'Shedding too much?']
      : const <String>['第一次养猫买什么', '狗狗掉毛严重怎么办'];

  String get hotPrefix => _english ? 'Popular questions' : '大家都在问';

  String get pageTitle => cardTitle;

  String get historyTitle => _english ? 'History' : '历史问答';

  /// 历史分组里「今天 / 昨天」两个相对日期（其余日期走 [historyDayLabel]）。
  String get historyToday => _english ? 'Today' : '今天';

  String get historyYesterday => _english ? 'Yesterday' : '昨天';

  /// 历史分组 / 当天页的日期标题：同年 `M月D日`，跨年带年份。
  ///
  /// [now] 只在测试里注入（分组与标题都按「本地自然日」算，见
  /// `groupSessionsByDay`）。
  String historyDayLabel(DateTime day, {DateTime? now}) {
    final current = now ?? DateTime.now();
    if (day.year != current.year) {
      return _english
          ? '${_englishMonthLabel(day.month)} ${day.day}, ${day.year}'
          : '${day.year}年${day.month}月${day.day}日';
    }
    return _english
        ? '${_englishMonthLabel(day.month)} ${day.day}'
        : '${day.month}月${day.day}日';
  }

  /// 历史分组组头 / 当天页标题：今天 / 昨天 / 具体日期。
  String historyDayTitle(DateTime day, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final target = DateTime(day.year, day.month, day.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return historyToday;
    if (diff == 1) return historyYesterday;
    return historyDayLabel(target, now: current);
  }

  static const List<String> _englishMonths = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String _englishMonthLabel(int month) =>
      _englishMonths[(month - 1).clamp(0, 11)];

  String get historyEntryLabel => _english ? 'History' : '历史记录';

  /// 历史「当天记录」页底部输入栏上方的提示：这次提问会接在哪一段会话之后。
  ///
  /// 2026-11-23：历史里恢复可继续提问后，当天记录页合并了当天多段会话，
  /// 必须明确告诉用户当前续的是哪一段（点组头进来是当天最后一段，点某条会话
  /// 进来就是那一条），避免「在 A 的记录里打字、答案却接在 B 后面」。
  String historyContinueHint(String title) =>
      _english ? 'Continue: $title' : '继续提问 · $title';

  String get emptyTitle => _english ? 'What would you like to ask?' : '想聊点什么？';

  String get emptySubtitle => _english
      ? 'Ask about pet health, feeding, behavior or encyclopedia knowledge'
      : '宠物健康、喂养、行为与百科知识，随问随答';

  String get inputHint => _english ? 'Ask me anything' : '输入你的问题';

  String get sendLabel => _english ? 'Send' : '发送';

  String get stopLabel => _english ? 'Stop' : '停止';

  String answerFreeWithRemaining(int remaining) =>
      _english ? 'Free · $remaining left' : '本次免费 · 还能免费 $remaining 次';

  String get answerFreeExhausted =>
      _english ? 'Free · free quota used up' : '本次免费 · 免费额度已用完';

  String answerCharged(int points) =>
      _english ? 'Used $points Furballs' : '本次消耗 $points 毛球';

  /// 单条 AI 回答底部的生成来源提示（与计费提示同区，逐条声明内容由 AI 生成）。
  String get answerAiGeneratedNotice => _english
      ? 'This answer is AI-generated and for reference only'
      : '本次对话由AI生成，仅供参考';

  String get retryLabel => _english ? 'Retry' : '重试';

  String costHint(int cost) =>
      _english ? 'This question costs $cost Furballs' : '本次将消耗 $cost 毛球';

  String get insufficientTitle => _english ? 'Not enough Furballs' : '毛球不足';

  String insufficientBody(int cost, int balance) => _english
      ? 'Your free questions are used up and the balance ($balance) is below $cost. Top up to keep asking.'
      : '免费次数已用完，当前余额 $balance 不足 $cost 毛球，先充值再继续问吧';

  String get goRechargeLabel => _english ? 'Top up' : '去充值';

  String get laterLabel => _english ? 'Later' : '稍后再说';

  String get sensitiveBlockedHint => _english
      ? "Let's skip that and try a different question"
      : '这个问题先跳过吧，换个问法试试';

  String get disclaimer =>
      _english ? 'AI answers are for reference only' : 'AI 回答仅供参考';

  String get emergencyTitle => _english ? 'Seek veterinary care now' : '需要立即就医';

  String get historyEmpty => _english
      ? 'No Q&A history yet. Ask your first question!'
      : '还没有问答记录，去问第一个问题吧';

  String messageCount(int count) => _english ? '$count messages' : '$count 条消息';

  String get deleteTitle =>
      _english ? 'Delete this conversation?' : '删除这条问答记录？';

  String get deleteBody => _english
      ? 'The conversation cannot be restored after deletion.'
      : '删除后无法恢复';

  String get deleteLabel => _english ? 'Delete' : '删除';

  String get cancelLabel => _english ? 'Cancel' : '取消';

  /// 二级页顶栏统一返回按钮的无障碍标签（英文环境不回落中文「返回」）。
  String get backLabel => _english ? 'Back' : '返回';

  String get copiedToast => _english ? 'Copied' : '已复制';

  String presentFailure(KnowledgeQaFailure failure) {
    if (failure.serverCode == 'KNOWLEDGE_QA_SENSITIVE_CONTENT') {
      return _english
          ? "Let's skip that and try a different question"
          : '这个问题先跳过吧，换个问法试试';
    }
    // 引用宠物档案失败与会话不存在分开提示，避免误导为问答记录丢失。
    if (failure.serverCode == 'USER_PET_NOT_FOUND') {
      return _english
          ? 'The pet was not found. Refresh and try again'
          : '宠物不存在或已删除，请刷新后重试';
    }
    if (failure.serverCode == 'USER_PET_ACCESS_DENIED') {
      return _english
          ? 'You do not have access to this pet'
          : '当前账号无权访问该宠物，请切换宠物后再提问';
    }
    return switch (failure.kind) {
      KnowledgeQaFailureKind.unauthenticated =>
        _english ? 'Your session has expired. Sign in again' : '登录状态已失效，请重新登录',
      KnowledgeQaFailureKind.permissionDenied =>
        _english ? 'You cannot use this feature' : '当前账号暂无法使用知识问答',
      KnowledgeQaFailureKind.notFound =>
        _english ? 'This conversation is no longer available' : '这条问答记录不存在',
      KnowledgeQaFailureKind.validation =>
        _english ? 'The question could not be processed' : '问题格式异常，请换个问法',
      KnowledgeQaFailureKind.conflict =>
        _english ? 'The data changed. Refresh and try again' : '数据状态已变化，请刷新后重试',
      KnowledgeQaFailureKind.rateLimited =>
        _english ? 'Too many requests. Try again later' : '提问太频繁了，稍后再试',
      KnowledgeQaFailureKind.insufficientPoints =>
        _english
            ? 'Not enough Furballs. Top up and try again'
            : '毛球不足，请先充值后再提问',
      KnowledgeQaFailureKind.sensitiveContent =>
        _english
            ? "Let's skip that and try a different question"
            : '这个问题先跳过吧，换个问法试试',
      KnowledgeQaFailureKind.cancelled => '',
      KnowledgeQaFailureKind.timeout =>
        _english ? 'The request timed out. Try again' : '回答超时了，请重试',
      KnowledgeQaFailureKind.connection =>
        _english ? 'Unable to connect. Check your network' : '网络连接失败，请检查网络后重试',
      KnowledgeQaFailureKind.serviceUnavailable =>
        _english ? 'The service is temporarily unavailable' : '服务暂时不可用，请稍后再试',
      KnowledgeQaFailureKind.unsupportedPlatform =>
        _english
            ? 'This feature is unavailable on this platform'
            : '当前平台暂不支持此功能',
      KnowledgeQaFailureKind.contract =>
        _english
            ? 'The service response could not be processed'
            : '服务响应异常，请稍后再试',
      KnowledgeQaFailureKind.unknown =>
        _english ? 'Something went wrong. Try again' : '加载失败，请稍后重试',
    };
  }

  // ---------------------------------------------------------------------------
  // 演示（preview / mock）问答内容。
  //
  // 模板正文体量大（每条回答 4-5 段），按 SPEC §2.3「常量数据表」口径留在
  // [KnowledgeQaPreviewAnswers]：中文表原样不动 + 并列英文表 + 按语言选表。
  // 本目录只做**语言入口**，让持有目录的调用方不必自己判断语言。
  // ---------------------------------------------------------------------------

  /// 演示数据源的问答回答（按当前语言取模板库）。
  ({String answer, List<String> followUps}) previewAnswerFor(
    String question,
    KnowledgeQaPetContext? pet,
  ) {
    return KnowledgeQaPreviewAnswers.answerFor(
      question,
      pet,
      language: language,
    );
  }

  /// 演示数据源的急诊红线模板（按当前语言取模板库）。
  ({String answer, List<String> followUps}) previewEmergencyAnswer() {
    return KnowledgeQaPreviewAnswers.emergency(language: language);
  }
}
