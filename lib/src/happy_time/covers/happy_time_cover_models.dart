import 'dart:convert';

/// 快乐时光品种封面：一张图的元数据。
final class HappyTimeCoverImage {
  const HappyTimeCoverImage({
    required this.slot,
    required this.url,
    required this.width,
    required this.height,
    required this.bytes,
    required this.sha256,
  });

  final int slot;
  final String url;
  final int width;
  final int height;
  final int bytes;
  final String sha256;

  static HappyTimeCoverImage? fromJson(Map<String, Object?> json) {
    final slot = _asInt(json['slot']);
    final url = _asString(json['url']);
    final width = _asInt(json['width']);
    final height = _asInt(json['height']);
    final bytes = _asInt(json['bytes']);
    final sha256 = _asString(json['sha256']);
    if (slot == null || slot < 1 || slot > 3) return null;
    if (url == null || url.isEmpty) return null;
    if (width == null || height == null || bytes == null) return null;
    if (sha256 == null || sha256.length < 8) return null;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') return null;
    return HappyTimeCoverImage(
      slot: slot,
      url: url,
      width: width,
      height: height,
      bytes: bytes,
      sha256: sha256,
    );
  }
}

/// 快乐时光品种封面：一套 = 同一品种的 3 张。
final class HappyTimeCoverSet {
  const HappyTimeCoverSet({
    required this.setId,
    required this.species,
    required this.displayName,
    required this.aliases,
    required this.images,
  });

  final String setId;
  final String species;
  final String displayName;
  final List<String> aliases;

  /// 已按 `slot` 升序；`imagesFor` 只接受正好 3 张的套。
  final List<HappyTimeCoverImage> images;

  static HappyTimeCoverSet? fromJson(String setId, Map<String, Object?> json) {
    final imagesJson = json['images'];
    if (imagesJson is! List) return null;
    final images = <HappyTimeCoverImage>[];
    for (final item in imagesJson) {
      if (item is! Map) continue;
      final image = HappyTimeCoverImage.fromJson(
        item.map((key, value) => MapEntry('$key', value)),
      );
      if (image != null) images.add(image);
    }
    if (images.length != 3) return null;
    images.sort((a, b) => a.slot.compareTo(b.slot));
    if (images[0].slot != 1 || images[1].slot != 2 || images[2].slot != 3) {
      return null;
    }
    final aliasesJson = json['aliases'];
    final aliases = <String>[
      if (aliasesJson is List)
        for (final alias in aliasesJson)
          if (alias is String && alias.trim().isNotEmpty) alias,
    ];
    final species = _asString(json['species']) ?? '';
    if (species != 'dog' && species != 'cat') return null;
    return HappyTimeCoverSet(
      setId: setId,
      species: species,
      displayName: _asString(json['displayName']) ?? setId,
      aliases: List<String>.unmodifiable(aliases),
      images: List<HappyTimeCoverImage>.unmodifiable(images),
    );
  }
}

/// 快乐时光品种封面清单。
///
/// 只解析客户端用得到的字段；单套不合法（不是正好 3 张 / slug 为空）只跳过该套，
/// 不让整份清单作废——那个品种按「没有云端封面」处理，回退物种默认套。
final class HappyTimeCoverManifest {
  const HappyTimeCoverManifest({
    required this.version,
    required this.species,
    required this.defaultSetId,
    required this.defaultSetIds,
    required this.sets,
  });

  static const empty = HappyTimeCoverManifest(
    version: '',
    species: '',
    defaultSetId: '',
    defaultSetIds: <String, String>{},
    sets: <String, HappyTimeCoverSet>{},
  );

  final String version;
  final String species;

  /// 单物种清单里的物种默认套。
  final String defaultSetId;

  /// 合并清单（不传 species）里的两个默认套。
  final Map<String, String> defaultSetIds;

  final Map<String, HappyTimeCoverSet> sets;

  bool get isEmpty => sets.isEmpty;

  HappyTimeCoverSet? setFor(String setId) => sets[setId];

  /// 按「精确别名 → 去第一个后缀 → 物种默认」解析 setId。
  ///
  /// 猫的毛色写法必须显式登记在别名里（`英国短毛猫-金渐层` 去后缀会变成
  /// `英国短毛猫`，丢颜色），所以第 2 步只是兜底，不是主口径。
  String? resolveSetId(String breed) {
    final trimmed = breed.trim();
    if (trimmed.isEmpty) return null;
    final exact = _setIdForAlias(trimmed);
    if (exact != null) return exact;
    final separator = trimmed.indexOf(RegExp(r'[-－]'));
    if (separator > 0) {
      final base = trimmed.substring(0, separator).trim();
      if (base.isNotEmpty) {
        final withoutSuffix = _setIdForAlias(base);
        if (withoutSuffix != null) return withoutSuffix;
      }
    }
    final fallback = defaultSetId.isNotEmpty
        ? defaultSetId
        : (defaultSetIds[species] ?? '');
    return fallback.isEmpty ? null : fallback;
  }

  String? _setIdForAlias(String alias) {
    for (final set in sets.values) {
      if (set.aliases.contains(alias)) return set.setId;
    }
    return null;
  }

  /// 解析接口响应 / 本地存档（两者同一形状）。
  static HappyTimeCoverManifest? fromJson(Map<String, Object?> json) {
    final version = _asString(json['version']);
    if (version == null || version.isEmpty) return null;
    final setsJson = json['sets'];
    if (setsJson is! Map) return null;
    final sets = <String, HappyTimeCoverSet>{};
    for (final entry in setsJson.entries) {
      final setId = '${entry.key}'.trim();
      final value = entry.value;
      if (setId.isEmpty || value is! Map) continue;
      final set = HappyTimeCoverSet.fromJson(
        setId,
        value.map((key, value) => MapEntry('$key', value)),
      );
      if (set != null) sets[setId] = set;
    }
    if (sets.isEmpty) return null;
    final defaultSetIds = <String, String>{};
    final defaultsJson = json['defaultSetIds'];
    if (defaultsJson is Map) {
      for (final entry in defaultsJson.entries) {
        final value = entry.value;
        if (value is String && value.isNotEmpty) {
          defaultSetIds['${entry.key}'] = value;
        }
      }
    }
    return HappyTimeCoverManifest(
      version: version,
      species: _asString(json['species']) ?? '',
      defaultSetId: _asString(json['defaultSetId']) ?? '',
      defaultSetIds: Map<String, String>.unmodifiable(defaultSetIds),
      sets: Map<String, HappyTimeCoverSet>.unmodifiable(sets),
    );
  }

  static HappyTimeCoverManifest? decode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return HappyTimeCoverManifest.fromJson(
        decoded.map((key, value) => MapEntry('$key', value)),
      );
    } on Object {
      return null;
    }
  }
}

String? _asString(Object? value) {
  if (value is String) return value.trim();
  return null;
}

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}
