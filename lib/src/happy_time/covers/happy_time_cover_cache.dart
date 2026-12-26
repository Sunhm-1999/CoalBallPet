import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../config/app_log.dart';
import 'happy_time_cover_api.dart';
import 'happy_time_cover_models.dart';

/// 快乐时光品种封面的本地缓存。
///
/// 与 `PetAnimationCache` 同一套思路（清单持久化、按需下载、哈希文件名、LRU），
/// 但**独立目录 / 独立 prefs key / 独立接口**，不与帧动画或默认形象共用：
///
/// - 清单存 [SharedPreferences]（每物种一份 JSON，体积几十 KB）；
/// - 图片存 `ApplicationSupport/happy_time_covers/<species>/<setId>/<slot>-<sha8>.webp`；
/// - 命中磁盘就直接返回路径；缺图才下载；下载失败返回 null，调用方回退包内 6 张；
/// - 总量上限 [defaultMaxCacheBytes]（50 MB），超了按最近使用时间删最旧的。
final class HappyTimeCoverCache {
  HappyTimeCoverCache(
    this._api,
    this._preferences,
    this._directoryProvider, {
    DateTime Function()? now,
    int? maxCacheBytes,
  }) : _now = now ?? DateTime.now,
       _maxCacheBytes = maxCacheBytes ?? defaultMaxCacheBytes;

  static const String directoryName = 'happy_time_covers';

  /// 50 MB：72 套全量约 35 MB，正常可全缓存；仍留 LRU 防止以后扩充。
  static const int defaultMaxCacheBytes = 50 * 1024 * 1024;

  static const String _usagePrefsKey = 'happy_time_cover.usage.v1';

  static String manifestPrefsKey(String species) =>
      'happy_time_cover.manifest.v1.$species';

  final HappyTimeCoverApi _api;
  final Future<SharedPreferences> _preferences;
  final Future<Directory> Function() _directoryProvider;
  final DateTime Function() _now;
  final int _maxCacheBytes;

  final Map<String, HappyTimeCoverManifest> _manifests =
      <String, HappyTimeCoverManifest>{};
  final Map<String, Future<HappyTimeCoverManifest?>> _manifestTasks =
      <String, Future<HappyTimeCoverManifest?>>{};
  final Map<String, Future<String?>> _downloads = <String, Future<String?>>{};

  /// 已落盘、可直接渲染的套：`<species>|<setId>` → 3 个本地路径。
  ///
  /// 按**套**而不是按品种存：一套封面同时服务它的全部别名（如「英国短毛猫-银渐层」
  /// 与「银渐层」），切到同套的另一个别名时不必再算一遍。
  final Map<String, List<String>> _readySets = <String, List<String>>{};

  Directory? _directory;
  Map<String, int>? _usage;

  /// 是否已经拿到过任意一份清单（内存缓存命中）。
  ///
  /// 卡片用它区分两种「还没图」：清单都没到手（冷启动 / 离线）时继续显示包内兜底
  /// 图；清单已在手、只是这一套的图还在下载时改成中性占位，避免「先兜底图再品种图」
  /// 的错误品种过渡。
  bool get hasAnyManifest => _manifests.isNotEmpty;

  /// 解析某个品种的 3 张本地图片；任一张拿不到就返回 null（调用方回退包内图）。
  Future<List<String>?> imagesFor({
    required String breed,
    required String species,
  }) async {
    final normalizedSpecies = _normalizeSpecies(species);
    if (normalizedSpecies == null) return null;
    final trimmedBreed = breed.trim();
    if (trimmedBreed.isEmpty) return null;
    // 命中磁盘就同步返回，切宠物时第一帧就是对应品种，不再有一轮 await。
    final ready = tryImagesForSync(
      breed: trimmedBreed,
      species: normalizedSpecies,
    );
    if (ready != null) return ready;

    final manifest = await _manifestFor(normalizedSpecies);
    if (manifest == null) return null;
    final setId = manifest.resolveSetId(trimmedBreed);
    if (setId == null || setId.isEmpty) return null;
    final set = manifest.setFor(setId);
    if (set == null || set.images.length != 3) return null;

    final paths = <String>[];
    for (final image in set.images) {
      final path = await _ensureImage(set, image);
      if (path == null) return null;
      paths.add(path);
    }
    final frozen = List<String>.unmodifiable(paths);
    _readySets['$normalizedSpecies|$setId'] = frozen;
    return frozen;
  }

  /// 已就绪的路径（纯同步，不读 prefs、不发请求、不建目录）。
  ///
  /// 前提是 [warmUp] 已经跑过（清单进内存、目录已解析）；否则返回 null，调用方按
  /// 「还没就绪」处理。文件只做 `existsSync`，不做 sha 校验（下载落盘时已校验）。
  List<String>? tryImagesForSync({
    required String breed,
    required String species,
  }) {
    final normalizedSpecies = _normalizeSpecies(species);
    if (normalizedSpecies == null) return null;
    final trimmedBreed = breed.trim();
    if (trimmedBreed.isEmpty) return null;
    final manifest = _manifests[normalizedSpecies];
    final directory = _directory;
    if (manifest == null || directory == null) return null;
    final setId = manifest.resolveSetId(trimmedBreed);
    if (setId == null || setId.isEmpty) return null;
    final set = manifest.setFor(setId);
    if (set == null || set.images.length != 3) return null;

    final readyKey = '$normalizedSpecies|$setId';
    final cached = _readySets[readyKey];
    if (cached != null && cached.every((path) => File(path).existsSync())) {
      return cached;
    }
    final paths = <String>[
      for (final image in set.images) _imagePath(directory, set, image),
    ];
    if (!paths.every((path) => File(path).existsSync())) {
      _readySets.remove(readyKey);
      return null;
    }
    final frozen = List<String>.unmodifiable(paths);
    _readySets[readyKey] = frozen;
    return frozen;
  }

  /// 预热：解析缓存目录 + 两份清单，并把**已经下载到磁盘**的套建成内存索引。
  ///
  /// 首页一挂上就调用（见 `happyTimeCoverCacheProvider`）。跑完之后切宠物只要目标
  /// 品种以前下载过，[tryImagesForSync] 在第一帧就能给出路径。
  Future<void> warmUp() async {
    try {
      final directory = await _cacheDirectory();
      for (final species in const <String>['dog', 'cat']) {
        final manifest = await _manifestFor(species);
        if (manifest == null) continue;
        for (final set in manifest.sets.values) {
          if (set.images.length != 3) continue;
          final readyKey = '$species|${set.setId}';
          if (_readySets.containsKey(readyKey)) continue;
          final paths = <String>[
            for (final image in set.images) _imagePath(directory, set, image),
          ];
          if (paths.every((path) => File(path).existsSync())) {
            _readySets[readyKey] = List<String>.unmodifiable(paths);
          }
        }
      }
    } on Object catch (error) {
      appLog('happy_time_cover warmup failed: $error');
    }
  }

  /// 后台预取若干品种的封面（串行，避免一次占满带宽）。
  ///
  /// 首页在拿到账户宠物列表后调用，把每只宠物的品种封面都先下好；这样切宠物时
  /// 目标套已经在磁盘上，卡片直接是对应品种，不会出现过渡。
  Future<void> prefetch(
    Iterable<({String breed, String species})> queries,
  ) async {
    for (final query in queries) {
      try {
        await imagesFor(breed: query.breed, species: query.species);
      } on Object catch (error) {
        appLog('happy_time_cover prefetch failed: $error');
      }
    }
  }

  /// 单张封面的落盘路径：`<cache>/<species>/<setId>/<slot>-<sha8>.webp`。
  String _imagePath(
    Directory directory,
    HappyTimeCoverSet set,
    HappyTimeCoverImage image,
  ) {
    final sha8 = image.sha256.length >= 8
        ? image.sha256.substring(0, 8)
        : image.sha256;
    return '${directory.path}/${set.species}/${set.setId}/'
        '${image.slot}-$sha8.webp';
  }

  Future<HappyTimeCoverManifest?> _manifestFor(String species) async {
    final cached = _manifests[species];
    final local = await _readLocalManifest(species);
    if (cached != null) return cached;
    if (local != null) {
      _manifests[species] = local;
      // 本地清单先出画面，后台静默刷新；失败保留本地。
      unawaited(_refreshManifest(species, local));
      return local;
    }
    final task = _manifestTasks[species];
    if (task != null) return task;
    final created = _refreshManifest(species, null);
    _manifestTasks[species] = created;
    try {
      return await created;
    } finally {
      _manifestTasks.remove(species);
    }
  }

  Future<HappyTimeCoverManifest?> _refreshManifest(
    String species,
    HappyTimeCoverManifest? local,
  ) async {
    try {
      final manifest = await _api.fetchManifest(
        species: species,
        etag: local?.version,
      );
      if (manifest == null) return local;
      final previous = _manifests[species];
      _manifests[species] = manifest;
      // 清单版本变了说明素材换过（文件名带 sha8）：旧索引里的路径可能是上一版的
      // 文件，必须清掉重新按新清单算，否则会把旧图当成新图同步命中。
      if (previous != null && previous.version != manifest.version) {
        _readySets.removeWhere((key, _) => key.startsWith('$species|'));
      }
      final prefs = await _preferences;
      await prefs.setString(
        manifestPrefsKey(species),
        jsonEncode(_manifestToJson(manifest)),
      );
      return manifest;
    } on Object catch (error) {
      appLog('happy_time_cover manifest failed: $error');
      return local;
    }
  }

  Future<HappyTimeCoverManifest?> _readLocalManifest(String species) async {
    try {
      final prefs = await _preferences;
      final raw = prefs.getString(manifestPrefsKey(species));
      if (raw == null || raw.isEmpty) return null;
      return HappyTimeCoverManifest.decode(raw);
    } on Object {
      return null;
    }
  }

  Future<String?> _ensureImage(
    HappyTimeCoverSet set,
    HappyTimeCoverImage image,
  ) async {
    final directory = await _cacheDirectory();
    final file = File(_imagePath(directory, set, image));
    if (file.existsSync()) {
      if (file.lengthSync() == image.bytes) {
        _touch(file.path);
        return file.path;
      }
      await file.delete();
    }
    final inFlight = _downloads[file.path];
    if (inFlight != null) return inFlight;
    final task = _download(file, image);
    _downloads[file.path] = task;
    try {
      return await task;
    } finally {
      _downloads.remove(file.path);
    }
  }

  Future<String?> _download(File file, HappyTimeCoverImage image) async {
    try {
      final bytes = await _api.download(image.url);
      final digest = sha256.convert(bytes).toString();
      if (digest != image.sha256) {
        appLog('happy_time_cover sha mismatch: ${file.path}');
        return null;
      }
      await file.parent.create(recursive: true);
      final part = File('${file.path}.part');
      await part.writeAsBytes(bytes, flush: true);
      await part.rename(file.path);
      _touch(file.path);
      unawaited(_prune());
      return file.path;
    } on Object catch (error) {
      appLog('happy_time_cover download failed: $error');
      return null;
    }
  }

  Future<Directory> _cacheDirectory() async {
    final cached = _directory;
    if (cached != null) return cached;
    final support = await _directoryProvider();
    final directory = Directory('${support.path}/$directoryName');
    if (!directory.existsSync()) {
      directory.createSync(recursive: true);
    }
    _directory = directory;
    return directory;
  }

  void _touch(String path) {
    final usage = _usage ??= <String, int>{};
    usage[path] = _now().millisecondsSinceEpoch;
    unawaited(_saveUsage());
  }

  Future<void> _saveUsage() async {
    try {
      final prefs = await _preferences;
      await prefs.setString(_usagePrefsKey, jsonEncode(_usage ?? const {}));
    } on Object {
      // 使用时间只影响 LRU，写失败不影响图片可用性。
    }
  }

  Future<void> _prune() async {
    try {
      final directory = await _cacheDirectory();
      if (!directory.existsSync()) return;
      final usage = _usage ??= await _readUsage();
      final files = <File>[];
      var total = 0;
      for (final entity in directory.listSync(recursive: true)) {
        if (entity is! File) continue;
        if (entity.path.endsWith('.part')) continue;
        files.add(entity);
        total += entity.lengthSync();
      }
      if (total <= _maxCacheBytes) return;
      files.sort((a, b) {
        final aTime =
            usage[a.path] ?? a.lastModifiedSync().millisecondsSinceEpoch;
        final bTime =
            usage[b.path] ?? b.lastModifiedSync().millisecondsSinceEpoch;
        return aTime.compareTo(bTime);
      });
      for (final file in files) {
        if (total <= _maxCacheBytes) break;
        final size = file.lengthSync();
        try {
          file.deleteSync();
          total -= size;
          usage.remove(file.path);
        } on Object {
          // 删不掉就下次再清。
        }
      }
      unawaited(_saveUsage());
    } on Object {
      // LRU 失败不影响本次展示。
    }
  }

  Future<Map<String, int>> _readUsage() async {
    try {
      final prefs = await _preferences;
      final raw = prefs.getString(_usagePrefsKey);
      if (raw == null || raw.isEmpty) return <String, int>{};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, int>{};
      final result = <String, int>{};
      for (final entry in decoded.entries) {
        final value = entry.value;
        if (value is int) result['${entry.key}'] = value;
      }
      return result;
    } on Object {
      return <String, int>{};
    }
  }

  static String? _normalizeSpecies(String species) {
    final value = species.trim().toLowerCase();
    return value == 'dog' || value == 'cat' ? value : null;
  }

  static Map<String, Object?> _manifestToJson(HappyTimeCoverManifest manifest) {
    return <String, Object?>{
      'version': manifest.version,
      'species': manifest.species,
      'defaultSetId': manifest.defaultSetId,
      'defaultSetIds': manifest.defaultSetIds,
      'sets': <String, Object?>{
        for (final entry in manifest.sets.entries)
          entry.key: <String, Object?>{
            'setId': entry.value.setId,
            'species': entry.value.species,
            'displayName': entry.value.displayName,
            'aliases': entry.value.aliases,
            'images': <Map<String, Object?>>[
              for (final image in entry.value.images)
                <String, Object?>{
                  'slot': image.slot,
                  'url': image.url,
                  'width': image.width,
                  'height': image.height,
                  'bytes': image.bytes,
                  'sha256': image.sha256,
                },
            ],
          },
      },
    };
  }
}
