import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/in_flight_task.dart';
import '../app/off_thread_hash.dart';
import '../config/app_log.dart';
import 'pet_walk_progress_api.dart';

/// 卡回看时间轴游标的「品种走姿」本地缓存：清单持久化 + 按需下载 + 校验。
///
/// **包内 230 个走姿 WebP 已从 `pubspec.yaml` 摘除（不进包）**，所以这里是游标
/// 素材的**唯一**来源：
/// 1. 进卡回看页 / 进摄像头设备时先问本地缓存（[ensureDownloaded] 内部先读本地清单 +
///    两个文件，不联网）：命中就直接用，**断网冷启动也立刻出图**；
/// 2. 没命中才拉一次整册清单（[refreshManifest]，进程内只拉一次，带上次的 `version`
///    作 `If-None-Match`，`304` 沿用本地那份），再按清单只下**当前宠物这一组**两张；
/// 3. 清单拉不到 / 没有这个品种 / 下载或校验失败一律返回 null，调用方本帧不画图
///    —— 不弹窗、不白屏、**不清已下好的文件**。
///
/// 落盘布局（应用私有目录 `getApplicationSupportDirectory()/walk_progress/`）：
/// - 文件 `<breedId>.<sha256 前 16 位>.webp` 与 `<breedId>-idle.<sha256 前 16 位>.webp`：
///   文件名带哈希前缀，清单换批次 / 换片（哈希变）就不会命中旧文件，也不需要清目录；
/// - 清单存在 [SharedPreferences]（115 条、约 60 KB JSON）。
///
/// 校验 / 落盘口径与 `learning/pet_learning_video_cache.dart` /
/// `home/pet_animation_cache.dart` **共用同一套实现与纪律**（AGENTS §56）：
/// `bytes` 长度 + `offThreadSha256Hex` 内容校验、先写 `.part` 再 `rename`、
/// [InFlightTaskMap] 按 `breedId` 去重。三份缓存为什么没有抽成一份通用
/// `PetAssetCache` 见 `docs/组件收敛状态.md`（清单形状与清理策略互不相同）。
///
/// 本批 230 个文件合计约 12 MB，**不做 LRU**；只提供 [discard] 供「文件解码失败」
/// 时删掉重下。
final class PetWalkProgressCache {
  PetWalkProgressCache({
    required PetWalkProgressManifestSource source,
    required Future<SharedPreferences> preferences,
    Future<Directory> Function()? directoryProvider,
    PetWalkProgressDownloader? downloader,
  }) : _manifestSource = source,
       _sharedPreferences = preferences,
       _directoryProvider = directoryProvider ?? defaultDirectory,
       _downloader = downloader ?? downloadBytes;

  /// 缓存目录名（应用私有目录下的子目录）。
  static const String directoryName = 'walk_progress';

  /// 清单持久化键（存的就是清单 JSON：`version` + `items`）。
  static const String manifestPrefsKey = 'pet_walk_progress.manifest.v1';

  /// 单个文件下载超时（素材单支 ≤ 120 KB，留足弱网余量）。
  static const Duration downloadTimeout = Duration(seconds: 30);

  final PetWalkProgressManifestSource _manifestSource;
  final Future<SharedPreferences> _sharedPreferences;
  final Future<Directory> Function() _directoryProvider;
  final PetWalkProgressDownloader _downloader;

  /// 本次进程里的清单（首次读盘 / 拉取后常驻）。
  PetWalkProgressManifest? _manifest;

  /// 本次进程是否已经成功核对过清单（失败不置位，下次进页面再试）。
  bool _manifestChecked = false;

  /// 本地清单是否已经读过（不联网的那一次）。
  bool _storedManifestRead = false;

  final InFlightTask<void> _manifestTask = InFlightTask<void>();
  final InFlightTaskMap<PetWalkProgressLocalFiles?> _downloads =
      InFlightTaskMap<PetWalkProgressLocalFiles?>();

  Directory? _directory;

  /// 拉一次整册清单（进程内只拉一次，[force] 可强制重新核对）。
  ///
  /// 401/404/503/504/网络失败一律**静默**：继续用本地存下的清单（已下好的文件
  /// 照样能用），并允许下次进页面重试。
  Future<void> refreshManifest({bool force = false}) async {
    if (!force && _manifestChecked) return;
    await _manifestTask.run(_loadManifest);
  }

  /// 本地缓存里这个品种的两张图：**只读**，不联网、不下载。
  ///
  /// 两个文件都存在且长度与清单 `bytes` 一致才算命中；长度不符（半截文件）就删掉
  /// 并以「没命中」返回，绝不把残缺文件喂给渲染层。清单里没有这个品种、或任一文件
  /// 没命中，返回 null。
  Future<PetWalkProgressLocalFiles?> cachedFiles(String breedId) async {
    // 先读本地存的那份清单（不联网）：冷启动 / 离线进页面也能立刻命中缓存文件。
    await _loadStoredManifestOnce();
    return _cachedFilesOf(breedId);
  }

  /// [cachedFiles] 的实体：调用方必须已经读过本地清单（不联网）。
  Future<PetWalkProgressLocalFiles?> _cachedFilesOf(String breedId) async {
    final item = _manifest?.itemFor(breedId);
    if (item == null) return null;
    final directory = await _existingDirectory();
    if (directory == null) return null;
    final idle = await _cachedFile(directory, item, still: true);
    final walk = await _cachedFile(directory, item, still: false);
    if (idle == null || walk == null) return null;
    return PetWalkProgressLocalFiles(walkPath: walk.path, idlePath: idle.path);
  }

  /// 确保这个品种的两张图都在本地：命中直接返回；缺哪个下哪个；失败返回 null。
  ///
  /// 同一个 `breedId` 的并发调用共用一条任务（页面重建 / 预取与页面同时进来时
  /// 不会重复下载）。**先下静止帧再下动画**：静止帧只有几 KB，先落盘；动画下载
  /// 失败时这一张仍留在本地，下次只补动画，不用两张重下。
  Future<PetWalkProgressLocalFiles?> ensureDownloaded(String breedId) =>
      _downloads.run(breedId, () => _download(breedId));

  /// 丢掉这个品种已落盘的两张图（文件解码失败时用，下次 [ensureDownloaded] 重下）。
  Future<void> discard(String breedId) async {
    await _loadStoredManifestOnce();
    final item = _manifest?.itemFor(breedId);
    if (item == null) return;
    final directory = await _existingDirectory();
    if (directory == null) return;
    for (final still in <bool>[true, false]) {
      final file = File(
        '${directory.path}/${petWalkProgressCacheFileName(item, still: still)}',
      );
      try {
        if (file.existsSync()) await file.delete();
      } on Object catch (error) {
        appLog('Pet walk progress cache discard failed (${file.path}): $error');
      }
    }
  }

  Future<void> _loadManifest() async {
    await _loadStoredManifestOnce();
    final stored = _manifest;

    final PetWalkProgressManifestResult result;
    try {
      result = await _manifestSource.fetchManifest(etag: stored?.version);
    } on Object catch (error) {
      // 清单拉不到（未登录 / 404 / 503 / 504 / 网络）：静默当「还没下好」，下次再试。
      appLog('Pet walk progress manifest refresh failed: $error');
      return;
    }

    switch (result) {
      case PetWalkProgressManifestNotModified():
        if (stored == null) {
          // 本地没存过清单却收到 304：没有可用清单，按「这次没拉到」处理。
          appLog('Pet walk progress manifest not modified without local copy');
          return;
        }
        _manifest = stored;
        _manifestChecked = true;
      case PetWalkProgressManifestLoaded(:final manifest):
        if (manifest.isEmpty) {
          // 契约保证 115 组一个不少；空清单只会来自异常响应，保留本地那份，
          // 免得把已经下好的文件按「清单里没有」全清掉。
          appLog('Pet walk progress manifest ignored: empty items');
          return;
        }
        _manifest = manifest;
        _manifestChecked = true;
        await _writeStoredManifest(manifest);
    }
  }

  Future<PetWalkProgressLocalFiles?> _download(String breedId) async {
    // ① 先只读本地：命中就直接用，**不等清单刷新**（断网冷启动 / 弱网进页面也
    // 立刻出图）。清单在后台静默刷新，下一轮进页面才会用到新版本的文件名。
    await _loadStoredManifestOnce();
    final cached = await _cachedFilesOf(breedId);
    if (cached != null) {
      unawaited(refreshManifest());
      return cached;
    }

    // ② 本地没命中：拉一次清单（进程内只拉一次），再按清单补下载。
    await refreshManifest();
    final item = _manifest?.itemFor(breedId);
    // 清单里没有这个品种 = 暂时没有云端素材：静默当「下不到」，本帧不画图。
    if (item == null) return null;
    final directory = await _ensureDirectory();
    if (directory == null) return null;

    final idle = await _ensureFile(directory, item, still: true);
    final walk = await _ensureFile(directory, item, still: false);
    if (idle == null || walk == null) return null;
    return PetWalkProgressLocalFiles(walkPath: walk.path, idlePath: idle.path);
  }

  /// 取一个缓存文件：命中直接返回，否则下载、校验、落盘后再返回。
  ///
  /// 校验口径 = `bytes`（长度）+ `sha256`（内容），任一不符都不写盘、返回 null。
  Future<File?> _ensureFile(
    Directory directory,
    PetWalkProgressItem item, {
    required bool still,
  }) async {
    final cached = await _cachedFile(directory, item, still: still);
    if (cached != null) return cached;
    final asset = still ? item.idle : item.walk;
    final name = petWalkProgressCacheFileName(item, still: still);
    final target = File('${directory.path}/$name');
    final temp = File('${target.path}.part');
    try {
      final bytes = await _downloader(
        Uri.parse(asset.url),
      ).timeout(downloadTimeout);
      if (bytes.length != asset.bytes) {
        throw FormatException(
          'size ${bytes.length} != manifest ${asset.bytes}',
        );
      }
      final digest = await offThreadSha256Hex(bytes);
      if (digest != asset.sha256) {
        throw FormatException('sha256 $digest != manifest ${asset.sha256}');
      }
      // 先写 `.part` 再改名：中断只会留下临时文件，不会留下半截 webp。
      await temp.writeAsBytes(bytes, flush: true);
      await temp.rename(target.path);
      return target;
    } on Object catch (error) {
      appLog('Pet walk progress download failed ($name): $error');
      try {
        if (temp.existsSync()) await temp.delete();
      } on Object catch (error) {
        appLog('Pet walk progress temp cleanup failed: $error');
      }
      return null;
    }
  }

  /// 读一个缓存文件（长度必须与清单 `bytes` 一致，否则删掉重下）。
  Future<File?> _cachedFile(
    Directory directory,
    PetWalkProgressItem item, {
    required bool still,
  }) async {
    final asset = still ? item.idle : item.walk;
    final file = File(
      '${directory.path}/${petWalkProgressCacheFileName(item, still: still)}',
    );
    try {
      if (!file.existsSync()) return null;
      final length = file.lengthSync();
      if (length == asset.bytes) return file;
      appLog(
        'Pet walk progress cache dropped (size $length != ${asset.bytes}): '
        '${file.path}',
      );
      await file.delete();
      return null;
    } on Object catch (error) {
      appLog('Pet walk progress cache lookup failed: $error');
      return null;
    }
  }

  Future<PetWalkProgressManifest?> _readStoredManifest() async {
    final raw = (await _preferencesOrNull())?.getString(manifestPrefsKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('Stored manifest must be a JSON object.');
      }
      final json = <String, Object?>{};
      for (final entry in decoded.entries) {
        final key = entry.key;
        if (key is! String) {
          throw const FormatException('Stored manifest keys must be strings.');
        }
        json[key] = entry.value;
      }
      return PetWalkProgressManifest.fromJson(json);
    } on Object catch (error) {
      appLog('Pet walk progress manifest read failed: $error');
      return null;
    }
  }

  /// 读一次本地清单（进程内只读一次，不联网）。
  Future<void> _loadStoredManifestOnce() async {
    if (_manifest != null || _storedManifestRead) return;
    _storedManifestRead = true;
    final stored = await _readStoredManifest();
    if (stored != null) _manifest = stored;
  }

  Future<void> _writeStoredManifest(PetWalkProgressManifest manifest) async {
    final preferences = await _preferencesOrNull();
    if (preferences == null) return;
    try {
      await preferences.setString(
        manifestPrefsKey,
        jsonEncode(manifest.toJson()),
      );
    } on Object catch (error) {
      appLog('Pet walk progress manifest write failed: $error');
    }
  }

  /// 插件不可用（测试 / 预览 / Web）时返回 null：缓存整体退化为「没有缓存」，
  /// 游标照旧按「还没下好」处理，不抛错、不空白。
  Future<SharedPreferences?> _preferencesOrNull() async {
    try {
      return await _sharedPreferences;
    } on Object catch (error) {
      appLog('Pet walk progress preferences unavailable: $error');
      return null;
    }
  }

  Future<Directory?> _ensureDirectory() async {
    final cached = _directory;
    if (cached != null) return cached;
    try {
      final directory = await _directoryProvider();
      await directory.create(recursive: true);
      _directory = directory;
      return directory;
    } on Object catch (error) {
      appLog('Pet walk progress cache directory unavailable: $error');
      return null;
    }
  }

  Future<Directory?> _existingDirectory() async {
    final cached = _directory;
    if (cached != null) return cached;
    try {
      final directory = await _directoryProvider();
      if (!directory.existsSync()) return null;
      _directory = directory;
      return directory;
    } on Object catch (error) {
      appLog('Pet walk progress cache directory unavailable: $error');
      return null;
    }
  }

  /// 生产缓存目录：应用私有支持目录下的 `walk_progress/`。
  static Future<Directory> defaultDirectory() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}/$directoryName');
  }

  /// 生产下载器：素材是公开可读的绝对 URL，直接 GET（不需要签名、不放任何密钥）。
  static Future<Uint8List> downloadBytes(Uri uri) async {
    final response = await http.get(uri).timeout(downloadTimeout);
    if (response.statusCode != 200) {
      throw HttpException(
        'Pet walk progress download failed: ${response.statusCode}',
        uri: uri,
      );
    }
    return response.bodyBytes;
  }
}

/// 下载器注入点：生产为裸 `http.get`，测试注入受控字节以锁定校验 / 清理行为。
typedef PetWalkProgressDownloader = Future<Uint8List> Function(Uri uri);

/// 这个品种在本地缓存里的两张图（两个都命中才会返回）。
final class PetWalkProgressLocalFiles {
  const PetWalkProgressLocalFiles({
    required this.walkPath,
    required this.idlePath,
  });

  /// 循环动画 WebP 的本地路径。
  final String walkPath;

  /// 静止帧 WebP 的本地路径。
  final String idlePath;
}

/// 缓存文件名：`<breedId>.<sha256 前 16 位>.webp` / `<breedId>-idle.<sha256 前 16 位>.webp`。
String petWalkProgressCacheFileName(
  PetWalkProgressItem item, {
  required bool still,
}) {
  final asset = still ? item.idle : item.walk;
  final suffix = still ? '-idle' : '';
  return '${_sanitizeBreedId(item.breedId)}$suffix.${asset.hashPrefix}.webp';
}

String _sanitizeBreedId(String breedId) =>
    breedId.replaceAll(RegExp('[^A-Za-z0-9_-]'), '_');
