import '../auth/authenticated_api_client.dart';
import '../config/app_log.dart';
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';

/// 卡回看时间轴游标「品种走姿云端清单」网关契约。
///
/// 服务端把 115 组走姿（每组「动画 + 静止帧」两支 WebP）放在对象存储上，只下发
/// **清单**（`breedId` → 两支文件的 URL / 字节数 / sha256 / 帧参数），App 按需
/// 下载到本地缓存。契约见 `docs/卡回看时间轴-品种走姿上云-App对接提示词.md` §2：
/// - `GET /furball_home/pets/walk-progress`（整册一次返回，不分页）；
/// - 与其它 `/furball_home` 接口同一套 `Authorization: Bearer`；
/// - `ETag` 就是带引号的 `version`（命中即 `304`，沿用本地那份清单）。
///
/// **包内 230 个走姿 WebP 已从 `pubspec.yaml` 摘除（不进包）**，云端缓存是游标
/// 素材的唯一来源；清单里没有这个品种 / 下载或校验失败时游标本帧不画图（页面按
/// 「还没下好」处理），不回退包内素材。
final class PetWalkProgressApi implements PetWalkProgressManifestSource {
  const PetWalkProgressApi(this._client);

  /// 整册清单路径。
  static const manifestPath = '/furball_home/pets/walk-progress';

  /// 清单是「进页面就用」的短请求，沿用查询类接口超时。
  static const manifestTimeout = Duration(seconds: 20);

  final AuthenticatedApiClient _client;

  /// 拉整册清单；[etag] 非空时带上 `If-None-Match`（值就是上次存下的 `version`）。
  @override
  Future<PetWalkProgressManifestResult> fetchManifest({
    String? etag,
    RequestCancellation? cancellation,
  }) async {
    final version = etag?.trim() ?? '';
    try {
      final response = await _client.getJson(
        manifestPath,
        headers: version.isEmpty
            ? const <String, String>{}
            : <String, String>{'If-None-Match': '"$version"'},
        cancellation: cancellation,
        timeout: manifestTimeout,
      );
      return PetWalkProgressManifestLoaded(
        PetWalkProgressManifest.fromJson(response),
      );
    } on ApiException catch (error) {
      // 304 不是错误：清单没变，直接用本地存的那一份（调用方据此保留缓存）。
      if (error.failure case ApiServerFailure(statusCode: 304)) {
        return const PetWalkProgressManifestNotModified();
      }
      rethrow;
    }
  }
}

/// 拉清单的入口：生产走 [PetWalkProgressApi]（网关），测试注入受控替身。
abstract interface class PetWalkProgressManifestSource {
  Future<PetWalkProgressManifestResult> fetchManifest({
    String? etag,
    RequestCancellation? cancellation,
  });
}

/// 拉清单的结果：换到新清单，或「没变」（`304`）。
sealed class PetWalkProgressManifestResult {
  const PetWalkProgressManifestResult();
}

final class PetWalkProgressManifestLoaded
    extends PetWalkProgressManifestResult {
  const PetWalkProgressManifestLoaded(this.manifest);

  final PetWalkProgressManifest manifest;
}

/// 服务端回 `304`：本地那份清单仍然有效（调用方不得当成错误）。
final class PetWalkProgressManifestNotModified
    extends PetWalkProgressManifestResult {
  const PetWalkProgressManifestNotModified();
}

/// 一份清单：`version` + `breedId → 走姿两件素材`。
///
/// **某个 `breedId` 不在 [items] 里 = 这个品种暂时没有云端素材**，游标按
/// 「还没下好」处理（不画图），绝不拿别的品种顶上。
final class PetWalkProgressManifest {
  const PetWalkProgressManifest({required this.version, required this.items});

  static const empty = PetWalkProgressManifest(
    version: '',
    items: <String, PetWalkProgressItem>{},
  );

  /// 清单版本（持久化后同时当作下次请求的 `If-None-Match`；**不要解析成日期**）。
  final String version;

  /// `breedId` → 云端素材。
  final Map<String, PetWalkProgressItem> items;

  bool get isEmpty => items.isEmpty;

  PetWalkProgressItem? itemFor(String breedId) => items[breedId];

  /// 解析清单响应 / 本地存档（两者同一形状，便于原样回读）。
  ///
  /// 单条不合法（缺字段、非 https、sha256 不是 64 位小写十六进制、字节数非正、
  /// 帧参数不满足「走 = 有帧 / 停 = 0」）只**跳过这一条**并记日志，不让整册清单
  /// 作废：这个品种按「没有云端素材」处理，其余品种照常可用。
  factory PetWalkProgressManifest.fromJson(Map<String, Object?> json) {
    final reader = JsonReader(json);
    final version = reader.requiredString('version');
    final items = <String, PetWalkProgressItem>{};
    for (final raw in reader.objectList('items')) {
      final item = _parseItem(raw);
      if (item == null) continue;
      items[item.breedId] = item;
    }
    return PetWalkProgressManifest(
      version: version,
      items: Map<String, PetWalkProgressItem>.unmodifiable(items),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'version': version,
    'items': <Map<String, Object?>>[
      for (final item in items.values) item.toJson(),
    ],
  };
}

/// 一个 `breedId` 的云端素材：动画 [walk] + 静止帧 [idle]（两个都必填）。
final class PetWalkProgressItem {
  const PetWalkProgressItem({
    required this.breedId,
    required this.species,
    required this.stage,
    required this.displayName,
    required this.walk,
    required this.idle,
  });

  /// 与 `lib/src/data/pet_walk_progress_assets.dart` 里的 id 一一对应；
  /// **服务端不做中文匹配**，客户端只认这个键。
  final String breedId;

  /// `DOG` / `CAT`（客户端不用它选素材，只作日志 / 排查）。
  final String species;

  /// `ADULT` / `YOUNG`（同上，实际档位由客户端 `-幼猫` 后缀决定）。
  final String stage;

  /// 展示名（只作日志 / 排查）。
  final String displayName;

  /// 循环动画 WebP（48 帧 × 83ms）。
  final PetWalkProgressFile walk;

  /// 静止帧 WebP（`frameCount: 0`、`frameMs: 0`）。
  final PetWalkProgressFile idle;

  Map<String, Object?> toJson() => <String, Object?>{
    'breedId': breedId,
    'species': species,
    'stage': stage,
    'displayName': displayName,
    'walk': walk.toJson(),
    'idle': idle.toJson(),
  };
}

/// 清单里的一支走姿文件：绝对 URL、字节数、sha256 与帧参数。
///
/// `bytes` / `frameCount` / `frameMs` 在清单里是**数字**（不是字符串，见契约字段
/// 口径），所以按 `num` 解析。
final class PetWalkProgressFile {
  const PetWalkProgressFile({
    required this.url,
    required this.bytes,
    required this.sha256,
    required this.contentType,
    required this.width,
    required this.height,
    required this.frameCount,
    required this.frameMs,
  });

  /// 绝对 https 地址（只用清单里的这一份，客户端不自己拼桶名 / 目录 / 文件名）。
  final String url;

  /// 文件字节数（校验下载结果与本地缓存是否完整）。
  final int bytes;

  /// 小写十六进制 sha256（64 位）。
  final String sha256;

  /// 固定 `image/webp`。
  final String contentType;

  final int width;
  final int height;

  /// `walk` = 48；`idle` = 0。
  final int frameCount;

  /// `walk` = 83；`idle` = 0。
  final int frameMs;

  /// 静止帧：清单里 `idle` 是 0 / 0；**不要断言 `frameCount == 1`**。
  bool get isStill => frameCount <= 1 || frameMs == 0;

  /// 缓存文件名里的哈希前缀（sha256 前 16 位）。
  String get hashPrefix => sha256.substring(0, 16);

  Map<String, Object?> toJson() => <String, Object?>{
    'url': url,
    'bytes': bytes,
    'sha256': sha256,
    'contentType': contentType,
    'width': width,
    'height': height,
    'frameCount': frameCount,
    'frameMs': frameMs,
  };
}

final RegExp _sha256Pattern = RegExp(r'^[0-9a-f]{64}$');

PetWalkProgressItem? _parseItem(Map<String, Object?> raw) {
  try {
    final reader = JsonReader(raw);
    final breedId = reader.requiredString('breedId');
    final walk = _parseFile(
      reader.requiredObject('walk'),
      breedId,
      'walk',
      still: false,
    );
    final idle = _parseFile(
      reader.requiredObject('idle'),
      breedId,
      'idle',
      still: true,
    );
    if (walk == null || idle == null) return null;
    return PetWalkProgressItem(
      breedId: breedId,
      species: reader.optionalString('species') ?? '',
      stage: reader.optionalString('stage') ?? '',
      displayName: reader.optionalString('displayName') ?? '',
      walk: walk,
      idle: idle,
    );
  } on FormatException catch (error) {
    appLog('Pet walk progress manifest item skipped: ${error.message}');
    return null;
  }
}

PetWalkProgressFile? _parseFile(
  Map<String, Object?> raw,
  String breedId,
  String slot, {
  required bool still,
}) {
  final label = '$breedId/$slot';
  try {
    final reader = JsonReader(raw);
    final url = reader.requiredString('url');
    final uri = Uri.tryParse(url);
    // 契约：绝对 https、不带签名与图片处理参数（不允许出现 `?`）。
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.hasQuery ||
        url.contains('?')) {
      appLog('Pet walk progress manifest item skipped: $label url invalid');
      return null;
    }
    final bytes = _numberOf(raw['bytes']);
    final width = _numberOf(raw['width']);
    final height = _numberOf(raw['height']);
    final frameCount = _numberOf(raw['frameCount']);
    final frameMs = _numberOf(raw['frameMs']);
    final sha256 = reader.requiredString('sha256').toLowerCase();
    final contentType = (reader.optionalString('contentType') ?? '')
        .split(';')
        .first
        .trim()
        .toLowerCase();
    if (bytes == null || bytes <= 0) {
      appLog('Pet walk progress manifest item skipped: $label bytes invalid');
      return null;
    }
    if (width == null ||
        height == null ||
        width <= 0 ||
        height <= 0 ||
        frameCount == null ||
        frameMs == null ||
        frameCount < 0 ||
        frameMs < 0) {
      appLog('Pet walk progress manifest item skipped: $label size invalid');
      return null;
    }
    if (!_sha256Pattern.hasMatch(sha256) || contentType != 'image/webp') {
      appLog(
        'Pet walk progress manifest item skipped: $label sha256/contentType invalid',
      );
      return null;
    }
    // 动画必须有帧与帧时长；静止帧必须是 0 帧 / 0ms（契约：不要断言 frameCount == 1）。
    if (still ? frameMs != 0 : (frameCount <= 0 || frameMs <= 0)) {
      appLog('Pet walk progress manifest item skipped: $label frames invalid');
      return null;
    }
    return PetWalkProgressFile(
      url: url,
      bytes: bytes,
      sha256: sha256,
      contentType: contentType,
      width: width,
      height: height,
      frameCount: frameCount,
      frameMs: frameMs,
    );
  } on FormatException catch (error) {
    appLog('Pet walk progress manifest item skipped: $label ${error.message}');
    return null;
  }
}

int? _numberOf(Object? value) => value is num ? value.toInt() : null;
