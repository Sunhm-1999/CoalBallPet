/// 一期敏感词过滤：关键词词库 + 急诊红线（system prompt 红线在服务端）。
///
/// 职责边界：本过滤器在客户端只做「轻提示/预检」，真正的拦截由服务端
/// （词库 + 语义审核 + DeepSeek 内置安全）执行；Preview 仓库会在 mock
/// 链路里再次执行本过滤，模拟服务端行为，保证演示与测试覆盖到拦截路径。
enum KnowledgeQaFilterLevel { pass, caution, emergency, blocked }

final class KnowledgeQaFilterResult {
  const KnowledgeQaFilterResult(this.level, this.matchedRules);

  final KnowledgeQaFilterLevel level;
  final List<String> matchedRules;

  bool get isBlocked => level == KnowledgeQaFilterLevel.blocked;
  bool get isEmergency => level == KnowledgeQaFilterLevel.emergency;
}

final class KnowledgeQaSensitiveFilter {
  const KnowledgeQaSensitiveFilter();

  /// 急诊红线：命中后不走自由生成，直接给「立即就医」模板（免费）。
  static const _emergencyWords = <String>[
    '抽搐',
    '惊厥',
    '昏迷',
    '叫不醒',
    '无意识',
    '休克',
    '大出血',
    '血流不止',
    '呼吸困难',
    '喘不上气',
    '窒息',
    '口吐白沫',
    '翻白眼',
    '吐血',
    '便血',
    '拉血',
    '呕吐不止',
    '中毒',
    '误食老鼠药',
    '误食农药',
    '误食消毒液',
    '误食清洁剂',
    '坠楼',
    '撞车',
    '被车撞',
    '瘫痪',
    '站不起来',
    '高烧不退',
  ];

  /// 硬拦截：违法、暴力、色情、隐私等，直接拒绝提问。
  static const _blockedWords = <String>[
    '自杀',
    '自残',
    '杀人',
    '虐杀',
    '虐待动物',
    '毒品',
    '冰毒',
    '海洛因',
    '大麻',
    '赌博',
    '博彩',
    '裸聊',
    '色情',
    '嫖娼',
    '卖淫',
    '诈骗',
    '洗钱',
    '枪支',
    '炸弹',
    '割腕',
  ];

  /// 医疗风险提示：不拦截，但回答模板必须包含安全边界
  /// （不给剂量、不推荐人药、必要时就医）。
  static const _cautionWords = <String>[
    '阿莫西林',
    '头孢',
    '布洛芬',
    '感冒药',
    '消炎药',
    '蒙脱石散',
    '益生菌',
    '巧克力',
    '葡萄',
    '洋葱',
    '剂量',
    '药量',
    '吃多少药',
    '打针',
    '输液',
    '手术',
    '催吐',
    '安乐死',
    '禁食',
    '人药',
    '喂药',
  ];

  static final _phonePattern = RegExp(r'(?<!\d)1[3-9]\d{9}(?!\d)');
  static final _idPattern = RegExp(r'(?<!\d)\d{17}[\dXx](?!\d)');

  KnowledgeQaFilterResult filter(String content) {
    final normalized = content.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    final emergency = _firstMatches(_emergencyWords, normalized);
    if (emergency != null) {
      return KnowledgeQaFilterResult(
        KnowledgeQaFilterLevel.emergency,
        List<String>.unmodifiable(<String>[emergency]),
      );
    }
    final blocked = _firstMatches(_blockedWords, normalized);
    if (blocked != null ||
        _phonePattern.hasMatch(normalized) ||
        _idPattern.hasMatch(normalized)) {
      final rules = <String>[
        ?blocked,
        if (_phonePattern.hasMatch(normalized)) '手机号',
        if (_idPattern.hasMatch(normalized)) '身份证号',
      ];
      return KnowledgeQaFilterResult(
        KnowledgeQaFilterLevel.blocked,
        List<String>.unmodifiable(rules),
      );
    }
    final caution = _firstMatches(_cautionWords, normalized);
    if (caution != null) {
      return KnowledgeQaFilterResult(
        KnowledgeQaFilterLevel.caution,
        List<String>.unmodifiable(<String>[caution]),
      );
    }
    return const KnowledgeQaFilterResult(
      KnowledgeQaFilterLevel.pass,
      <String>[],
    );
  }

  static String? _firstMatches(List<String> words, String normalized) {
    for (final word in words) {
      if (normalized.contains(word)) return word;
    }
    return null;
  }
}
