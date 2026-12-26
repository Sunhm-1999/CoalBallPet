/// 宠物翻译接口（`POST /pet/v1/translate`）的响应模型。
///
/// 字段与后端响应**逐项对应**，解析全程 null-safe：
/// * `category_zh` / `reject_reason` 缺失或为 `null` 时保留为 `null`；
/// * `moods` 缺失、为 `null` 或不是字符串数组时归一成空列表；
/// * `rejected = true` 时强制清空 `moods`，避免 UI 在重录提示旁再画情绪胶囊；
/// * `confidence_score` 统一钳到 0–100（后端已经是 int，这里只做防御）；
/// * `labels` 原样保留，不参与业务判断。
///
/// 解析**不因单个可选字段的类型漂移而抛错**：只有整个响应根不是对象时才会
/// 在 [ApiClient] 层失败。这样后端少给一个可选字段时，结果页最多少展示一行，
/// 不会把一次真实翻译误报成网络失败。
library;

/// 一条宠物语 → 人话的翻译结果。
final class TranslateResult {
  const TranslateResult({
    required this.requestId,
    required this.text,
    required this.description,
    required this.moods,
    required this.rejected,
    required this.labels,
    this.phrase,
    this.cluster,
    this.clusterZh,
    this.confidence,
    this.confidenceZh,
    this.category,
    this.categoryZh,
    this.confidenceScore,
    this.species,
    this.speciesZh,
    this.soundType,
    this.soundTypeZh,
    this.environment,
    this.humanVoice,
    this.arousal,
    this.valence,
    this.intent,
    this.intentZh,
    this.basis,
    this.rejectReason,
    this.durationSec,
    this.audioMd5,
  });

  /// 本次请求的唯一 id；后端保证与响应头 `X-Request-Id` 一致。
  ///
  /// 只用于日志 / 反馈排查，不展示给用户。缺失时为空串（不把整次成功判失败）。
  final String requestId;

  /// 翻译正文（中文第一人称）。UI 原样展示，不做改写。
  final String text;

  /// 描述 / 依据；空串表示后端没有给，UI 隐藏这一行。
  final String description;

  /// 情绪胶囊：0–2 个中文标签；`rejected = true` 时恒为空。
  final List<String> moods;

  /// 后端是否判定这次录音不适合翻译（环境吵 / 太远 / 没听清等）。
  final bool rejected;

  /// `labels` 原样保留（调试 / 二级信息），不参与分类判断。
  final Map<String, Object?> labels;

  /// 话术（二级信息）。**不用它推导分类**——分类只认 [categoryZh]。
  final String? phrase;

  /// 簇机器名（`play` 等），仅调试。
  final String? cluster;

  /// 簇中文名；按用户口径**不展示**，避免把簇名当分类。
  final String? clusterZh;

  /// 置信度机器档位（`high` / `mid` / `low`）。
  final String? confidence;

  /// 置信度中文档位（高 / 中 / 低），可用于文案。
  final String? confidenceZh;

  /// 分类机器名（`command` / `emotion`）。
  final String? category;

  /// 分类中文名（指令 / 情绪）；可能为 `null`，UI 此时隐藏标签。
  final String? categoryZh;

  /// 置信度百分比，0–100（不是 0–1）；可为 `null`。
  final int? confidenceScore;

  /// 物种机器名（`dog` / `cat`）。
  final String? species;

  /// 物种中文名（狗 / 猫）。
  final String? speciesZh;

  /// 叫声类型机器名 / 中文名。
  final String? soundType;
  final String? soundTypeZh;

  /// 环境 / 人声判定（后端给的中文串）。
  final String? environment;
  final String? humanVoice;

  /// 唤醒度 / 效价 / 意图（后端原始值）。
  final String? arousal;
  final String? valence;
  final String? intent;
  final String? intentZh;

  /// 判定依据（后端内部字段，如 `vocal_type` / `speech`），仅调试。
  final String? basis;

  /// 拒绝原因；`rejected = false` 时通常为 `null`。
  final String? rejectReason;

  /// 后端实际分析的音频时长（秒）。
  final double? durationSec;

  /// 服务端算出的音频 MD5（32 位 hex）；日志排查用，不展示给用户。
  final String? audioMd5;

  bool get hasText => text.trim().isNotEmpty;

  bool get hasDescription => description.trim().isNotEmpty;

  /// 分类标签是否可展示：非空且不是字符串 `"null"`。
  bool get hasCategory =>
      categoryZh != null &&
      categoryZh!.trim().isNotEmpty &&
      categoryZh!.trim().toLowerCase() != 'null';

  /// 情绪胶囊是否可展示：未被拒绝且有内容。
  bool get hasMoods => !rejected && moods.isNotEmpty;

  /// 是否有可展示的置信度（百分比或中文档位任一即可）。
  bool get hasConfidence =>
      confidenceScore != null ||
      (confidenceZh != null && confidenceZh!.trim().isNotEmpty);

  /// `audio_md5` 是否是后端约定的 32 位 hex（日志自检用）。
  bool get hasValidAudioMd5 {
    final value = audioMd5;
    if (value == null) return false;
    return _audioMd5Pattern.hasMatch(value);
  }

  static final RegExp _audioMd5Pattern = RegExp(r'^[0-9a-fA-F]{32}$');

  /// 从接口 JSON 构造；兼容可能存在的 `{"data": {...}}` 外壳。
  factory TranslateResult.fromJson(Map<String, Object?> json) {
    final source = _unwrapData(json);
    final rejected = _bool(source['rejected']) ?? false;
    final rawScore = _int(source['confidence_score']);
    final score = rawScore?.clamp(0, 100).toInt();

    return TranslateResult(
      requestId: _string(source['request_id']),
      text: _string(source['text']),
      description: _string(source['description']),
      // rejected=true 时后端保证 moods 为空；客户端再兜一层，避免脏数据把
      // 「情绪胶囊」画在重录提示旁边。
      moods: rejected
          ? const <String>[]
          : List<String>.unmodifiable(_stringList(source['moods'])),
      rejected: rejected,
      labels: Map<String, Object?>.unmodifiable(_map(source['labels'])),
      phrase: _nullableString(source['phrase']),
      cluster: _nullableString(source['cluster']),
      clusterZh: _nullableString(source['cluster_zh']),
      confidence: _nullableString(source['confidence']),
      confidenceZh: _nullableDisplayString(source['confidence_zh']),
      category: _nullableString(source['category']),
      categoryZh: _nullableDisplayString(source['category_zh']),
      confidenceScore: score,
      species: _nullableString(source['species']),
      speciesZh: _nullableString(source['species_zh']),
      soundType: _nullableString(source['sound_type']),
      soundTypeZh: _nullableString(source['sound_type_zh']),
      environment: _nullableString(source['environment']),
      humanVoice: _nullableString(source['human_voice']),
      arousal: _nullableString(source['arousal']),
      valence: _nullableString(source['valence']),
      intent: _nullableString(source['intent']),
      intentZh: _nullableString(source['intent_zh']),
      basis: _nullableString(source['basis']),
      rejectReason: _nullableDisplayString(source['reject_reason']),
      durationSec: _double(source['duration_sec']),
      audioMd5: _nullableString(source['audio_md5']),
    );
  }
}

Map<String, Object?> _unwrapData(Map<String, Object?> json) {
  if (json['text'] != null) return json;
  final data = json['data'];
  if (data is Map) {
    final result = <String, Object?>{};
    for (final entry in data.entries) {
      final key = entry.key;
      if (key is String) result[key] = entry.value;
    }
    return result;
  }
  return json;
}

String _string(Object? value) => value is String ? value : '';

String? _nullableString(Object? value) {
  if (value is! String) return null;
  return value.trim().isEmpty ? null : value;
}

/// 展示用可选字符串：除空串外，把后端偶尔返回的字面量 `"null"` 也归一成 null，
/// 避免标签 / 置信度上真的画出「null」。
String? _nullableDisplayString(Object? value) {
  final text = _nullableString(value);
  if (text == null) return null;
  return text.trim().toLowerCase() == 'null' ? null : text;
}

bool? _bool(Object? value) => value is bool ? value : null;

int? _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

double? _double(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim());
  return null;
}

List<String> _stringList(Object? value) {
  if (value is! List) return const <String>[];
  final result = <String>[];
  for (final item in value) {
    if (item is! String) continue;
    final label = item.trim();
    if (label.isNotEmpty) result.add(label);
  }
  return result;
}

Map<String, Object?> _map(Object? value) {
  if (value is! Map) return const <String, Object?>{};
  final result = <String, Object?>{};
  for (final entry in value.entries) {
    final key = entry.key;
    if (key is String) result[key] = entry.value;
  }
  return result;
}
