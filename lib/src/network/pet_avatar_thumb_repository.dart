// 宠物头像缩略图（地图 / 卡片大头针内嵌头像）的拉取、校验与本地缓存。
//
// # 它解决什么
//
// 大头针里的宠物头像此前取的是 `GET /users/home/pets` 的 `avatarUrl`：那是**识别
// 原图**（几百 KB ~ 几 MB），下载后整张解码再裁成 32dp 的圆；而且它是按请求现签的
// 短期地址，同一只宠物每次刷新都换一串 `q-sign-*`，按 URL 做键的缓存永远命不中。
//
// 现在统一走 `GET /furball_home/pets/{petId}/avatar/thumb?size=192`：只凭 petId
// 就能拿一张 ≤30KB 的方形缩略图 + 一个**只随头像内容变化**的 `version`。缓存键因此
// 变成 `(petId, version, size)`，与宠物列表、与签名轮换彻底解耦。
//
// # 落盘布局
//
// ```
// <support>/pet_avatar_thumbs/<petId>/
//   index.json                       # { "192": {version,file,bytes,contentType,savedAt,checkedAt} }
//   v-<version 前 16 位>-<size>.<ext>
// ```
//
// * **只落字节、不落 URL**：URL 会过期，下次要下载时用最新一次元数据里的现签地址；
// * `version` 变 ⇒ 文件名变，天然分代；旧文件靠配额淘汰，不单独删；
// * 命中判定必须同时满足：index 有该 size 的记录、文件存在、
//   且 `bytes == 0 || 文件长度 == bytes`（`bytes == 0` 只出现在系统默认头像）。
//
// # 请求纪律
//
// * 内存 / 磁盘命中：**直接返回，不发任何请求**；
// * 未命中：GET 元数据（**不带** `If-None-Match`，因为没有可复用的字节）
//   → 下载 `url` → 校验长度 → `.part` 原子 rename；
// * 命中但距上次校验 ≥ [revalidateAfter]：后台带 `If-None-Match` 复核一次
//   （通常 304，几百字节），**不阻塞**当前渲染；
// * 任何失败：不缓存、本次不重试、返回 null（调用方回退内置大头针）。
//
// 形态遵循 Riverpod：共享仓储由 `petAvatarThumbRepositoryProvider` 注入，不写模块级
// 单例；目录 / 下载器 / 时钟都可注入，测试用受控替身。本地缩略图缓存的范式（落盘
// 布局、`.part` 原子写、单飞、并发上限、LRU 配额）照
// `pet_avatar_thumbs` 自己的目录布局写一份更简单的。

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../app/in_flight_task.dart';
import '../auth/authenticated_api_client.dart';
import '../config/app_log.dart';
import 'api_client.dart';

/// 头像缩略图的下载器注入点：生产为现签 HTTPS 地址的裸 GET（**不带** Authorization）。
typedef PetAvatarThumbDownloader = Future<Uint8List> Function(Uri uri);

/// 生产下载器：地址已经是现签的绝对 HTTPS，直连对象存储。
Future<Uint8List> _defaultDownloader(Uri uri) async {
  final response = await http.get(uri);
  if (response.statusCode != 200) {
    throw HttpException('HTTP ${response.statusCode}', uri: uri);
  }
  return response.bodyBytes;
}

final class PetAvatarThumbRepository {
  PetAvatarThumbRepository(
    this._client, {
    Future<Directory> Function()? directoryProvider,
    PetAvatarThumbDownloader? downloader,
    DateTime Function()? now,
  }) : _directoryProvider = directoryProvider ?? defaultDirectory,
       _downloader = downloader ?? _defaultDownloader,
       _now = now ?? DateTime.now;

  /// 缓存目录名（应用私有 support 目录下的子目录）。
  static const String directoryName = 'pet_avatar_thumbs';

  /// 大头针请求的缩略图边长。大头针逻辑尺寸 32dp、最高 3x = 96px，
  /// 192 是给 2x 备用与更大的大头针留的余量。
  static const int defaultSize = 192;

  /// 只接受服务端支持的档位；其它值由服务端向上取档，客户端没必要试。
  static const Set<int> supportedSizes = <int>{64, 96, 192, 384};

  /// 单请求（元数据 / 图片）超时。
  static const Duration requestTimeout = Duration(seconds: 5);

  /// 命中后多久做一次 `If-None-Match` 复核（换头像可能发生在别的设备上）。
  static const Duration revalidateAfter = Duration(minutes: 5);

  /// 整个缓存目录上限（20MB）。
  static const int maxTotalBytes = 20 * 1024 * 1024;

  /// 整个缓存目录的文件数上限。
  static const int maxFiles = 200;

  /// 同时下载的最大数量（一屏最多 1~3 只项圈）。
  static const int maxConcurrentDownloads = 3;

  /// 内存里最多保留的缩略图张数（192 档约 20KB，24 张 ≈ 0.5MB）。
  static const int maxMemoryEntries = 24;

  final AuthenticatedApiClient _client;
  final Future<Directory> Function() _directoryProvider;
  final PetAvatarThumbDownloader _downloader;
  final DateTime Function() _now;

  /// `'<petId>|<size>' -> 字节`。LinkedHashMap 的插入序即 LRU 序。
  final Map<String, Uint8List> _memory = <String, Uint8List>{};

  /// `petId -> index.json` 的内存镜像（避免每次命中都读一次文件）。
  final Map<String, Map<String, _IndexEntry>> _indexes =
      <String, Map<String, _IndexEntry>>{};

  /// 同一 `(petId,size)` 同刻只发一条请求。
  final InFlightTaskMap<Uint8List?> _inFlight = InFlightTaskMap<Uint8List?>();

  final List<Completer<void>> _downloadWaiters = <Completer<void>>[];
  int _activeDownloads = 0;

  /// 取 [petId] 这一档缩略图的字节。
  ///
  /// 命中直接返回；未命中联网取。**任何失败返回 null**，调用方回退内置大头针，
  /// 不允许把它判成「宠物坏了」或阻塞地图渲染。
  Future<Uint8List?> bytesFor(String petId, {int size = defaultSize}) {
    final id = petId.trim();
    if (id.isEmpty) return Future<Uint8List?>.value();
    final target = supportedSizes.contains(size) ? size : defaultSize;
    final key = _memoryKey(id, target);
    final cached = _memory[key];
    if (cached != null) {
      _touchMemory(key, cached);
      _scheduleRevalidate(id, target);
      return Future<Uint8List?>.value(cached);
    }
    return _inFlight.run(key, () => _load(id, target));
  }

  /// 只读命中：不联网、不落盘，用于「先渲染再补」。
  Future<Uint8List?> cachedBytes(String petId, {int size = defaultSize}) async {
    final id = petId.trim();
    if (id.isEmpty) return null;
    final target = supportedSizes.contains(size) ? size : defaultSize;
    final key = _memoryKey(id, target);
    final cached = _memory[key];
    if (cached != null) return cached;
    try {
      final index = await _readIndex(id);
      final entry = index['$target'];
      if (entry == null) return null;
      final bytes = await _readCachedFile(id, entry);
      if (bytes == null) return null;
      _remember(key, bytes);
      return bytes;
    } on Object catch (error) {
      appLog('Pet avatar thumb cache lookup failed: $error');
      return null;
    }
  }

  /// 丢弃一只宠物的全部档位（换头像 / 删宠物）。
  Future<void> evictPet(String petId) async {
    final id = petId.trim();
    if (id.isEmpty) return;
    final prefix = '$id|';
    _memory.removeWhere((key, _) => key.startsWith(prefix));
    _indexes.remove(id);
    _inFlight.clear();
    try {
      final directory = await _petDirectory(id);
      if (directory.existsSync()) {
        await directory.delete(recursive: true);
      }
    } on Object catch (error) {
      appLog('Pet avatar thumb evict failed: $error');
    }
  }

  /// 丢弃**所有宠物**的头像缩略图（账号注销成功后整目录清理）。
  ///
  /// 直接删 `<support>/pet_avatar_thumbs/` 根目录，而不是遍历已知 `petId`：注销后
  /// 历史 `petId` 可能已经不在宠物列表里，遍历列表必然漏清。内存镜像 / 索引 /
  /// 在飞槽位一并清空；在飞下载无法中断，但结果不再被后续调用复用。尽力而为：
  /// 失败只记日志。
  Future<void> clearAll() async {
    _memory.clear();
    _indexes.clear();
    _inFlight.clear();
    try {
      final root = await _directoryProvider();
      if (root.existsSync()) {
        await root.delete(recursive: true);
      }
    } on Object catch (error) {
      appLog('Pet avatar thumb clear all failed: $error');
    }
  }

  Future<Uint8List?> _load(String petId, int size) async {
    try {
      final index = await _readIndex(petId);
      final entry = index['$size'];
      if (entry != null) {
        final bytes = await _readCachedFile(petId, entry);
        if (bytes != null) {
          _remember(_memoryKey(petId, size), bytes);
          _maybeRevalidate(petId, size, index);
          return bytes;
        }
        // 记录还在但文件没了 / 长度对不上：删记录，按未命中重取。
        index.remove('$size');
        await _writeIndex(petId);
      }
      return await _downloadAndStore(petId, size);
    } on Object catch (error) {
      appLog('Pet avatar thumb unavailable ($petId/$size): $error');
      return null;
    }
  }

  /// 未命中：取元数据 → 下载 → 校验 → 落盘。
  Future<Uint8List?> _downloadAndStore(String petId, int size) async {
    final meta = await _fetchMeta(petId, size);
    if (meta == null) return null;
    final uri = Uri.tryParse(meta.url.trim());
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
      return null;
    }
    final bytes = await _withDownloadSlot(
      () => _downloader(uri).timeout(requestTimeout),
    );
    if (bytes.isEmpty) return null;
    // `bytes == 0` 只出现在系统默认头像：那时服务端不下发长度，跳过校验。
    if (meta.bytes > 0 && bytes.length != meta.bytes) {
      appLog(
        'Pet avatar thumb size mismatch ($petId/$size): '
        '${bytes.length} != ${meta.bytes}',
      );
      return null;
    }
    final fileName = _fileNameFor(meta.version, size, meta.contentType);
    await _writeBytes(petId, fileName, bytes);
    final index = await _readIndex(petId);
    final now = _now().millisecondsSinceEpoch;
    index['$size'] = _IndexEntry(
      version: meta.version,
      file: fileName,
      bytes: meta.bytes,
      contentType: meta.contentType,
      savedAt: now,
      checkedAt: now,
    );
    await _writeIndex(petId);
    final key = _memoryKey(petId, size);
    _remember(key, bytes);
    unawaited(_enforceQuota());
    return bytes;
  }

  /// 取缩略图元数据；`null` = 304 未变更。
  ///
  /// 400（`size` 非法）时按契约**不传 size 重试一次**；仍失败按失败处理。
  Future<_ThumbMeta?> _fetchMeta(
    String petId,
    int size, {
    String? ifNoneMatch,
  }) async {
    final headers = ifNoneMatch == null || ifNoneMatch.isEmpty
        ? const <String, String>{}
        : <String, String>{'If-None-Match': '"$ifNoneMatch"'};
    final path = '/furball_home/pets/$petId/avatar/thumb';
    try {
      final json = await _client.getJson(
        path,
        query: <String, String>{'size': '$size'},
        headers: headers,
        timeout: requestTimeout,
      );
      return _ThumbMeta.fromJson(json);
    } on ApiException catch (error) {
      // 304 不是错误：本地那份继续用。
      if (error.failure case ApiServerFailure(statusCode: 304)) return null;
      if (error.failure case ApiServerFailure(statusCode: 400)) {
        return _fetchMetaWithoutSize(petId, headers: headers);
      }
      rethrow;
    }
  }

  Future<_ThumbMeta?> _fetchMetaWithoutSize(
    String petId, {
    required Map<String, String> headers,
  }) async {
    final json = await _client.getJson(
      '/furball_home/pets/$petId/avatar/thumb',
      headers: headers,
      timeout: requestTimeout,
    );
    return _ThumbMeta.fromJson(json);
  }

  /// 命中后按 [revalidateAfter] 节流复核一次；只更新缓存，不打断当前渲染。
  void _scheduleRevalidate(String petId, int size) {
    final index = _indexes[petId];
    if (index == null) return;
    _maybeRevalidate(petId, size, index);
  }

  void _maybeRevalidate(
    String petId,
    int size,
    Map<String, _IndexEntry> index,
  ) {
    final entry = index['$size'];
    if (entry == null || entry.version.isEmpty) return;
    final elapsed = _now().millisecondsSinceEpoch - entry.checkedAt;
    if (elapsed < revalidateAfter.inMilliseconds) return;
    // 先乐观写回，避免同一轮多个调用点各自发一条。
    entry.checkedAt = _now().millisecondsSinceEpoch;
    unawaited(_revalidate(petId, size, entry));
  }

  Future<void> _revalidate(String petId, int size, _IndexEntry entry) async {
    try {
      final meta = await _fetchMeta(petId, size, ifNoneMatch: entry.version);
      // 304：内容没变，只把 checkedAt 落盘。
      if (meta == null || meta.version == entry.version) {
        await _writeIndex(petId);
        return;
      }
      final uri = Uri.tryParse(meta.url.trim());
      if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
        return;
      }
      final bytes = await _withDownloadSlot(
        () => _downloader(uri).timeout(requestTimeout),
      );
      if (bytes.isEmpty) return;
      if (meta.bytes > 0 && bytes.length != meta.bytes) return;
      final fileName = _fileNameFor(meta.version, size, meta.contentType);
      await _writeBytes(petId, fileName, bytes);
      final index = await _readIndex(petId);
      final now = _now().millisecondsSinceEpoch;
      index['$size'] = _IndexEntry(
        version: meta.version,
        file: fileName,
        bytes: meta.bytes,
        contentType: meta.contentType,
        savedAt: now,
        checkedAt: now,
      );
      await _writeIndex(petId);
      _remember(_memoryKey(petId, size), bytes);
      unawaited(_enforceQuota());
    } on Object catch (error) {
      // 复核失败不影响已渲染的字节，下次进页面自然再试。
      appLog('Pet avatar thumb revalidate failed ($petId/$size): $error');
    }
  }

  Future<Uint8List?> _readCachedFile(String petId, _IndexEntry entry) async {
    try {
      // index.json 落在应用私有目录里，仍然挡住路径分隔符：
      // 一份被写坏的索引不该把读写带到缓存目录之外。
      if (entry.file.contains('/') || entry.file.contains(r'\')) return null;
      final directory = await _petDirectory(petId);
      final file = File('${directory.path}/${entry.file}');
      if (!file.existsSync()) return null;
      if (entry.bytes > 0 && file.lengthSync() != entry.bytes) {
        // 半截 / 旧内容：删掉重下，绝不拿它去画。
        await _deleteQuietly(file);
        return null;
      }
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      unawaited(_touch(file));
      return bytes;
    } on Object catch (error) {
      appLog('Pet avatar thumb read failed: $error');
      return null;
    }
  }

  Future<void> _writeBytes(
    String petId,
    String fileName,
    Uint8List bytes,
  ) async {
    final directory = await _petDirectory(petId);
    await directory.create(recursive: true);
    final file = File('${directory.path}/$fileName');
    final temp = File('${file.path}.part');
    await temp.writeAsBytes(bytes, flush: true);
    if (file.existsSync()) {
      if (file.lengthSync() == bytes.length) {
        await _deleteQuietly(temp);
        return;
      }
      await _deleteQuietly(file);
    }
    await temp.rename(file.path);
  }

  Future<Map<String, _IndexEntry>> _readIndex(String petId) async {
    final cached = _indexes[petId];
    if (cached != null) return cached;
    final index = <String, _IndexEntry>{};
    try {
      final directory = await _petDirectory(petId);
      final file = File('${directory.path}/index.json');
      if (file.existsSync()) {
        final raw = jsonDecode(await file.readAsString());
        if (raw is Map) {
          for (final entry in raw.entries) {
            final key = entry.key;
            if (key is! String) continue;
            final parsed = _IndexEntry.fromJson(entry.value);
            if (parsed != null) index[key] = parsed;
          }
        }
      }
    } on Object catch (error) {
      appLog('Pet avatar thumb index read failed: $error');
    }
    _indexes[petId] = index;
    return index;
  }

  Future<void> _writeIndex(String petId) async {
    final index = _indexes[petId];
    if (index == null) return;
    try {
      final directory = await _petDirectory(petId);
      await directory.create(recursive: true);
      final payload = <String, Object?>{
        for (final entry in index.entries) entry.key: entry.value.toJson(),
      };
      await File(
        '${directory.path}/index.json',
      ).writeAsString(jsonEncode(payload), flush: true);
    } on Object catch (error) {
      appLog('Pet avatar thumb index write failed: $error');
    }
  }

  Future<Directory> _petDirectory(String petId) async {
    final root = await _directoryProvider();
    return Directory('${root.path}/${_safePetIdPathSegment(petId)}');
  }

  void _remember(String key, Uint8List bytes) {
    _memory.remove(key);
    _memory[key] = bytes;
    while (_memory.length > maxMemoryEntries) {
      _memory.remove(_memory.keys.first);
    }
  }

  void _touchMemory(String key, Uint8List bytes) {
    if (!_memory.containsKey(key)) return;
    _memory.remove(key);
    _memory[key] = bytes;
  }

  String _memoryKey(String petId, int size) => '$petId|$size';

  String _fileNameFor(String version, int size, String contentType) {
    final digest = _versionDigest(version);
    return 'v-$digest-$size.${_extensionFor(contentType)}';
  }

  /// `sha256:<hex>` → 前 16 位小写十六进制；异常值退成 `unknown`。
  String _versionDigest(String version) {
    final trimmed = version.trim();
    final colon = trimmed.indexOf(':');
    final body = colon >= 0 ? trimmed.substring(colon + 1) : trimmed;
    final buffer = StringBuffer();
    for (var index = 0; index < body.length; index++) {
      final unit = body.codeUnitAt(index);
      final isDigit = unit >= 0x30 && unit <= 0x39;
      final isLower = unit >= 0x61 && unit <= 0x66;
      final isUpper = unit >= 0x41 && unit <= 0x46;
      if (isDigit || isLower || isUpper) buffer.writeCharCode(unit);
    }
    final hex = buffer.toString().toLowerCase();
    return hex.length >= 16 ? hex.substring(0, 16) : 'unknown';
  }

  String _extensionFor(String contentType) {
    final value = contentType.toLowerCase();
    if (value.contains('webp')) return 'webp';
    if (value.contains('png')) return 'png';
    return 'jpg';
  }

  /// 下载并发上限：拿不到槽位就排队（一屏最多 3 只项圈，实际很少排队）。
  Future<T> _withDownloadSlot<T>(Future<T> Function() task) async {
    if (_activeDownloads >= maxConcurrentDownloads) {
      final waiter = Completer<void>();
      _downloadWaiters.add(waiter);
      await waiter.future;
    } else {
      _activeDownloads += 1;
    }
    try {
      return await task();
    } finally {
      final waiter = _downloadWaiters.isEmpty
          ? null
          : _downloadWaiters.removeAt(0);
      if (waiter != null) {
        // 槽位直接转交给下一个等待者，`_activeDownloads` 不变。
        waiter.complete();
      } else {
        _activeDownloads -= 1;
      }
    }
  }

  /// 配额 / LRU：整个目录最多 [maxTotalBytes] 与 [maxFiles]。
  Future<void> _enforceQuota() async {
    try {
      final root = await _directoryProvider();
      if (!root.existsSync()) return;
      final files = <File>[];
      await for (final entity in root.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is! File) continue;
        if (entity.path.endsWith('.part')) continue;
        if (entity.path.endsWith('index.json')) continue;
        files.add(entity);
      }
      var total = 0;
      for (final file in files) {
        total += _fileSize(file);
      }
      if (files.length <= maxFiles && total <= maxTotalBytes) return;
      final byLastUse = List<File>.of(files)
        ..sort(
          (left, right) => _lastModified(left).compareTo(_lastModified(right)),
        );
      var count = byLastUse.length;
      for (final file in byLastUse) {
        if (total <= maxTotalBytes && count <= maxFiles) break;
        total -= _fileSize(file);
        count -= 1;
        await _deleteQuietly(file);
      }
    } on Object catch (error) {
      appLog('Pet avatar thumb quota cleanup failed: $error');
    }
  }

  int _fileSize(File file) {
    try {
      return file.lengthSync();
    } on Object {
      return 0;
    }
  }

  DateTime _lastModified(File file) {
    try {
      return file.lastModifiedSync();
    } on Object {
      return DateTime.fromMillisecondsSinceEpoch(0);
    }
  }

  Future<void> _deleteQuietly(File file) async {
    try {
      if (file.existsSync()) await file.delete();
    } on Object catch (error) {
      appLog('Pet avatar thumb delete failed (${file.path}): $error');
    }
  }

  Future<void> _touch(File file) async {
    try {
      await file.setLastModified(_now());
    } on Object {
      // LRU 时间戳失败不影响渲染。
    }
  }

  /// 生产缓存目录：应用私有 **support** 目录下的 `pet_avatar_thumbs/`。
  static Future<Directory> defaultDirectory() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}/$directoryName');
  }
}

/// 把服务端 petId 安全地接到缓存目录后面，挡住路径分隔符与 `..`。
String _safePetIdPathSegment(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty ||
      trimmed.contains('/') ||
      trimmed.contains(r'\') ||
      trimmed == '.' ||
      trimmed == '..') {
    throw FormatException('unsafe pet avatar thumb cache path segment: $value');
  }
  return trimmed;
}

/// 一次元数据响应的客户端视图（只取客户端真的会用的字段）。
final class _ThumbMeta {
  const _ThumbMeta({
    required this.version,
    required this.url,
    required this.bytes,
    required this.contentType,
  });

  final String version;
  final String url;
  final int bytes;
  final String contentType;

  static _ThumbMeta? fromJson(Map<String, Object?> json) {
    final version = json['version'];
    final url = json['url'];
    if (version is! String || version.trim().isEmpty) return null;
    if (url is! String || url.trim().isEmpty) return null;
    final rawBytes = json['bytes'];
    final bytes = rawBytes is num ? rawBytes.toInt() : 0;
    final rawContentType = json['contentType'];
    return _ThumbMeta(
      version: version,
      url: url,
      bytes: bytes,
      contentType: rawContentType is String ? rawContentType : 'image/jpeg',
    );
  }
}

/// `index.json` 里的一档记录。
final class _IndexEntry {
  _IndexEntry({
    required this.version,
    required this.file,
    required this.bytes,
    required this.contentType,
    required this.savedAt,
    required this.checkedAt,
  });

  final String version;
  final String file;
  final int bytes;
  final String contentType;
  final int savedAt;
  int checkedAt;

  Map<String, Object?> toJson() => <String, Object?>{
    'version': version,
    'file': file,
    'bytes': bytes,
    'contentType': contentType,
    'savedAt': savedAt,
    'checkedAt': checkedAt,
  };

  static _IndexEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final version = raw['version'];
    final file = raw['file'];
    if (version is! String || file is! String) return null;
    if (version.trim().isEmpty || file.trim().isEmpty) return null;
    final rawBytes = raw['bytes'];
    final rawContentType = raw['contentType'];
    final rawSavedAt = raw['savedAt'];
    final rawCheckedAt = raw['checkedAt'];
    return _IndexEntry(
      version: version,
      file: file,
      bytes: rawBytes is num ? rawBytes.toInt() : 0,
      contentType: rawContentType is String ? rawContentType : 'image/jpeg',
      savedAt: rawSavedAt is num ? rawSavedAt.toInt() : 0,
      checkedAt: rawCheckedAt is num ? rawCheckedAt.toInt() : 0,
    );
  }
}
