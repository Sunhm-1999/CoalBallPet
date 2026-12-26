import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../config/app_log.dart';
import 'happy_time_memory_models.dart';

/// 快乐时光的本地长期存储。
///
/// 目录布局（应用文档目录下，按账号 userId 隔离）：
/// - `furball_happy_time_memories/users/<userId>/index.json`：回忆索引；
/// - `furball_happy_time_memories/users/<userId>/media/<memoryId>/<n>.jpg|mp4`：
///   已复制的媒体；
/// - 同目录下的 `cover.jpg`：视频封面。
///
/// 保存动作一定先复制媒体，再写索引。原始云回看地址过期、设备解绑或云回看
/// 退订都不会影响这里的内容；只有用户主动删除才会清理对应文件。
final class HappyTimeMemoryStore {
  HappyTimeMemoryStore({
    Future<Directory> Function()? directoryProvider,
    this.userScopeProvider,
    Future<Uint8List> Function(Uri uri)? mediaDownloader,
    Future<Uint8List> Function(String assetPath)? assetReader,
    DateTime Function()? now,
  }) : _directoryProvider = directoryProvider ?? _defaultDirectory,
       _mediaDownloader = mediaDownloader ?? _defaultMediaDownloader,
       _assetReader = assetReader ?? _defaultAssetReader,
       _now = now ?? DateTime.now;

  static const _indexFileName = 'index.json';
  static const _indexVersion = 1;
  static const _mediaDirectoryName = 'media';

  final Future<Directory> Function() _directoryProvider;
  final Future<String?> Function()? userScopeProvider;
  final Future<Uint8List> Function(Uri uri) _mediaDownloader;
  final Future<Uint8List> Function(String assetPath) _assetReader;
  final DateTime Function() _now;

  final List<HappyTimeMemory> _entries = <HappyTimeMemory>[];
  final Map<String, String> _legacyCaptions = <String, String>{};
  Directory? _root;
  Future<void>? _restoreFuture;
  Future<void> _indexWrites = Future<void>.value();
  bool _loadFailed = false;

  /// 索引存在但读取/解析失败时为 true；此时拒绝任何覆盖写，避免把旧记录
  /// 用一份空索引覆盖掉。
  bool get loadFailed => _loadFailed;

  /// 旧版只读成片后来补写的配文，按旧成片的 videoId 索引。
  ///
  /// 只在调用 [load] 后读取；旧成片视频本体仍在服务端，不改动原数据。
  Map<String, String> get legacyCaptions =>
      Map<String, String>.unmodifiable(_legacyCaptions);

  /// 读取已保存回忆（最新保存在前）；首次调用恢复本机索引。
  Future<List<HappyTimeMemory>> load() async {
    await _ensureLoaded();
    return List<HappyTimeMemory>.unmodifiable(_entries);
  }

  /// 把一条草稿复制进快乐时光自己的目录并写入索引。
  ///
  /// 任意源媒体不可读取、写盘失败或索引持久化失败都返回 `null`，不会留下
  /// 一条看起来保存成功但打开不了的空记录。
  Future<HappyTimeMemory?> save(HappyTimeMemoryDraft draft) async {
    if (!_isValidDraft(draft)) return null;
    try {
      return await _saveValidated(draft);
    } on Object catch (error) {
      appLog('Happy Time memory save failed: $error');
      return null;
    }
  }

  Future<HappyTimeMemory?> _saveValidated(HappyTimeMemoryDraft draft) async {
    await _ensureLoaded();
    if (_loadFailed) return null;
    final root = await _ensureDirectory();
    final id = _newMemoryId();
    final memoryDirectory = Directory('${root.path}/$_mediaDirectoryName/$id');
    try {
      await memoryDirectory.create(recursive: true);
      final media = <HappyTimeMemoryMedia>[];
      for (var index = 0; index < draft.media.length; index++) {
        final source = draft.media[index];
        final extension = source.kind == HappyTimeMemoryMediaKind.video
            ? 'mp4'
            : 'jpg';
        final fileName = '$index.$extension';
        final target = File('${memoryDirectory.path}/$fileName');
        await _materialize(source, target);
        var coverFile = '';
        if (source.kind == HappyTimeMemoryMediaKind.video) {
          final cover = File('${memoryDirectory.path}/$index.cover.jpg');
          if (await _materializeCover(source, cover)) {
            coverFile = '$_mediaDirectoryName/$id/$index.cover.jpg';
          }
        }
        media.add(
          HappyTimeMemoryMedia(
            id: '$id-$index',
            kind: source.kind,
            localPath: target.path,
            coverLocalPath: coverFile.isEmpty ? '' : '${root.path}/$coverFile',
            durationMs: source.durationMs,
          ),
        );
      }

      final saved = HappyTimeMemory(
        id: id,
        petId: draft.petId,
        petName: draft.petName,
        petImageAsset: draft.petImageAsset,
        caption: draft.caption.trim(),
        occurredAt: draft.occurredAt,
        savedAt: _now(),
        deviceName: draft.deviceName,
        media: media,
      );
      final previous = List<HappyTimeMemory>.of(_entries);
      _entries.insert(0, saved);
      if (!await _persistIndex(root)) {
        _entries
          ..clear()
          ..addAll(previous);
        await _deleteDirectory(memoryDirectory);
        return null;
      }
      return saved;
    } on Object catch (error) {
      appLog('Happy Time memory save failed: $error');
      _entries.removeWhere((entry) => entry.id == id);
      await _deleteDirectory(memoryDirectory);
      return null;
    }
  }

  /// 只修改配文；空串是合法值（用户可以把配文清空）。
  Future<bool> updateCaption(String id, String caption) async {
    await _ensureLoaded();
    if (_loadFailed) return false;
    final root = _root;
    if (root == null) return false;
    final index = _entries.indexWhere((entry) => entry.id == id);
    if (index < 0) return false;
    final previous = _entries[index];
    final next = previous.copyWithCaption(caption.trim());
    _entries[index] = next;
    if (!await _persistIndex(root)) {
      _entries[index] = previous;
      return false;
    }
    return true;
  }

  /// 用户主动删除一条本机回忆，同时清理它自己的媒体文件。
  Future<bool> delete(String id) async {
    await _ensureLoaded();
    if (_loadFailed) return false;
    final root = _root;
    if (root == null) return false;
    final index = _entries.indexWhere((entry) => entry.id == id);
    if (index < 0) return false;
    final removed = _entries.removeAt(index);
    if (!await _persistIndex(root)) {
      _entries.insert(index, removed);
      return false;
    }
    await _deleteDirectory(Directory('${root.path}/$_mediaDirectoryName/$id'));
    return true;
  }

  /// 给旧版只读成片补一段本地配文；旧成片本身仍由服务端保存。
  Future<bool> updateLegacyCaption(String videoId, String caption) async {
    await _ensureLoaded();
    if (_loadFailed) return false;
    final root = _root;
    if (root == null) return false;
    final hadPrevious = _legacyCaptions.containsKey(videoId);
    final previous = _legacyCaptions[videoId];
    _legacyCaptions[videoId] = caption.trim();
    if (!await _persistIndex(root)) {
      if (hadPrevious) {
        _legacyCaptions[videoId] = previous!;
      } else {
        _legacyCaptions.remove(videoId);
      }
      return false;
    }
    return true;
  }

  bool _isValidDraft(HappyTimeMemoryDraft draft) {
    final media = draft.media;
    if (media.isEmpty || media.length > 9) return false;
    final hasVideo = media.any(
      (item) => item.kind == HappyTimeMemoryMediaKind.video,
    );
    if (hasVideo) {
      return media.length == 1 && media.first.hasPlayableVideo;
    }
    for (final item in media) {
      final hasContent =
          (item.localPath?.trim().isNotEmpty ?? false) ||
          (item.assetPath?.trim().isNotEmpty ?? false) ||
          (item.remoteUrl?.trim().isNotEmpty ?? false);
      if (!hasContent) return false;
    }
    return true;
  }

  String _newMemoryId() {
    var value = _now().microsecondsSinceEpoch;
    while (_entries.any((entry) => entry.id == 'ht-$value')) {
      value += 1;
    }
    return 'ht-$value';
  }

  Future<void> _materialize(
    HappyTimeMemoryMediaSource source,
    File target,
  ) async {
    final localPath = source.localPath?.trim() ?? '';
    if (localPath.isNotEmpty) {
      final file = File(localPath);
      if (!file.existsSync()) {
        throw FileSystemException('Source media is missing', localPath);
      }
      await file.copy(target.path);
      return;
    }
    final assetPath = source.assetPath?.trim() ?? '';
    if (assetPath.isNotEmpty) {
      await target.writeAsBytes(await _assetReader(assetPath), flush: true);
      return;
    }
    final remote = source.remoteUrl?.trim() ?? '';
    if (remote.isNotEmpty) {
      final uri = Uri.tryParse(remote);
      if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
        throw FormatException('Invalid source media URL: $remote');
      }
      await target.writeAsBytes(await _mediaDownloader(uri), flush: true);
      return;
    }
    throw StateError('No readable source media.');
  }

  Future<bool> _materializeCover(
    HappyTimeMemoryMediaSource source,
    File target,
  ) async {
    final localPath = source.thumbnailLocalPath?.trim() ?? '';
    if (localPath.isNotEmpty) {
      final file = File(localPath);
      if (!file.existsSync()) return false;
      try {
        await file.copy(target.path);
        return true;
      } on Object catch (error) {
        appLog('Happy Time cover copy failed: $error');
        return false;
      }
    }
    final remote = source.thumbnailUrl?.trim() ?? '';
    if (remote.isEmpty) return false;
    final uri = Uri.tryParse(remote);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return false;
    }
    try {
      await target.writeAsBytes(await _mediaDownloader(uri), flush: true);
      return true;
    } on Object catch (error) {
      appLog('Happy Time cover download failed: $error');
      return false;
    }
  }

  Future<void> _ensureLoaded() => _restoreFuture ??= _restore();

  Future<Directory> _ensureDirectory() async {
    final cached = _root;
    if (cached != null) return cached;
    final base = await _directoryProvider();
    final scope = await userScopeProvider?.call();
    final safeScope = scope?.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final root = Directory(
      '${base.path}/users/${safeScope == null || safeScope.isEmpty ? '_local' : safeScope}',
    );
    await root.create(recursive: true);
    _root = root;
    return root;
  }

  Future<void> _restore() async {
    _loadFailed = false;
    final Directory root;
    try {
      root = await _ensureDirectory();
    } on Object catch (error) {
      appLog('Happy Time directory unavailable: $error');
      _loadFailed = true;
      return;
    }
    final index = File('${root.path}/$_indexFileName');
    if (!index.existsSync()) return;
    final String raw;
    try {
      raw = await index.readAsString();
    } on Object catch (error) {
      appLog('Happy Time index read failed: $error');
      _loadFailed = true;
      return;
    }
    final List<Object?> rawEntries;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('index is not an object');
      }
      final list = decoded['memories'];
      if (list is! List) throw const FormatException('memories is not a list');
      rawEntries = list.cast<Object?>();
      final rawLegacyCaptions = decoded['legacyCaptions'];
      if (rawLegacyCaptions is Map) {
        for (final entry in rawLegacyCaptions.entries) {
          final key = entry.key;
          final value = entry.value;
          if (key is String && value is String) {
            _legacyCaptions[key] = value;
          }
        }
      }
    } on Object catch (error) {
      appLog('Happy Time index parse failed: $error');
      _loadFailed = true;
      return;
    }
    for (final rawEntry in rawEntries) {
      if (rawEntry is! Map) continue;
      try {
        final memory = _decodeMemory(
          rawEntry.cast<String, Object?>(),
          root.path,
        );
        if (memory != null) _entries.add(memory);
      } on Object catch (error) {
        appLog('Happy Time entry skipped: $error');
      }
    }
  }

  HappyTimeMemory? _decodeMemory(Map<String, Object?> source, String root) {
    final id = _requiredString(source, 'id');
    final petId = _requiredString(source, 'petId');
    final petName = _requiredString(source, 'petName');
    final petImageAsset = _stringOrEmpty(source['petImageAsset']);
    final occurredAt = _decodeDateTime(source['occurredAt']);
    final savedAt = _decodeDateTime(source['savedAt']);
    final caption = source['caption'];
    final deviceName = source['deviceName'];
    final rawMedia = source['media'];
    if (occurredAt == null ||
        savedAt == null ||
        caption is! String ||
        deviceName is! String ||
        rawMedia is! List) {
      return null;
    }
    final media = <HappyTimeMemoryMedia>[];
    for (final rawItem in rawMedia) {
      if (rawItem is! Map) continue;
      final item = rawItem.cast<String, Object?>();
      final mediaId = _requiredString(item, 'id');
      final kind = item['kind'] == HappyTimeMemoryMediaKind.video.name
          ? HappyTimeMemoryMediaKind.video
          : item['kind'] == HappyTimeMemoryMediaKind.photo.name
          ? HappyTimeMemoryMediaKind.photo
          : null;
      final relative = item['file'];
      final coverRelative = item['coverFile'];
      if (kind == null || relative is! String) continue;
      final localPath = _resolveExistingFile(root, relative);
      if (localPath == null) continue;
      final cover = coverRelative is String && coverRelative.trim().isNotEmpty
          ? _resolveExistingFile(root, coverRelative) ?? ''
          : '';
      final durationMs = item['durationMs'];
      media.add(
        HappyTimeMemoryMedia(
          id: mediaId,
          kind: kind,
          localPath: localPath,
          coverLocalPath: cover,
          durationMs: durationMs is int && durationMs > 0 ? durationMs : 0,
        ),
      );
    }
    if (media.isEmpty) return null;
    return HappyTimeMemory(
      id: id,
      petId: petId,
      petName: petName,
      petImageAsset: petImageAsset,
      caption: caption,
      occurredAt: occurredAt,
      savedAt: savedAt,
      deviceName: deviceName,
      media: media,
    );
  }

  String? _resolveExistingFile(String root, String relative) {
    if (relative.trim().isEmpty) return null;
    final path = '$root/$relative';
    return File(path).existsSync() ? path : null;
  }

  DateTime? _decodeDateTime(Object? raw) {
    if (raw is! String) return null;
    return DateTime.tryParse(raw)?.toLocal();
  }

  String _requiredString(Map<String, Object?> source, String key) {
    final value = source[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('$key must be a non-empty string.');
    }
    return value;
  }

  String _stringOrEmpty(Object? value) => value is String ? value : '';

  Future<bool> _persistIndex(Directory root) {
    final write = _indexWrites.then((_) => _writeIndex(root));
    _indexWrites = write.then<void>((_) {}, onError: (Object _) {});
    return write;
  }

  Future<bool> _writeIndex(Directory root) async {
    final payload = <String, Object?>{
      'version': _indexVersion,
      'memories': [
        for (final memory in _entries)
          <String, Object?>{
            'id': memory.id,
            'petId': memory.petId,
            'petName': memory.petName,
            'petImageAsset': memory.petImageAsset,
            'caption': memory.caption,
            'occurredAt': memory.occurredAt.toUtc().toIso8601String(),
            'savedAt': memory.savedAt.toUtc().toIso8601String(),
            'deviceName': memory.deviceName,
            'media': [
              for (final media in memory.media)
                <String, Object?>{
                  'id': media.id,
                  'kind': media.kind.name,
                  'file': _relativeToRoot(root.path, media.localPath),
                  if (media.coverLocalPath.isNotEmpty)
                    'coverFile': _relativeToRoot(
                      root.path,
                      media.coverLocalPath,
                    ),
                  'durationMs': media.durationMs,
                },
            ],
          },
      ],
      if (_legacyCaptions.isNotEmpty) 'legacyCaptions': _legacyCaptions,
    };
    final target = File('${root.path}/$_indexFileName');
    final temp = File('${target.path}.tmp');
    try {
      await temp.writeAsString(jsonEncode(payload), flush: true);
      // 同目录 rename 原子替换旧索引；不要先删旧文件，否则中途被杀会让
      // 整个回忆库只剩孤儿媒体文件。
      await temp.rename(target.path);
      return true;
    } on Object catch (error) {
      appLog('Happy Time index write failed: $error');
      if (temp.existsSync()) {
        try {
          await temp.delete();
        } on Object catch (_) {}
      }
      return false;
    }
  }

  String _relativeToRoot(String root, String path) {
    final prefix = '$root/';
    return path.startsWith(prefix) ? path.substring(prefix.length) : path;
  }

  Future<void> _deleteDirectory(Directory directory) async {
    if (!directory.existsSync()) return;
    try {
      await directory.delete(recursive: true);
    } on Object catch (error) {
      appLog('Happy Time media cleanup failed: $error');
    }
  }

  static Future<Directory> _defaultDirectory() async {
    final documents = await getApplicationDocumentsDirectory();
    return Directory('${documents.path}/furball_happy_time_memories');
  }

  static Future<Uint8List> _defaultAssetReader(String assetPath) async {
    final data = await rootBundle.load(assetPath);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  static Future<Uint8List> _defaultMediaDownloader(Uri uri) async {
    final response = await http.get(uri).timeout(const Duration(seconds: 60));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException('Media download failed: HTTP ${response.statusCode}');
    }
    final bytes = response.bodyBytes;
    if (bytes.isEmpty) throw const FormatException('Media download is empty.');
    return bytes;
  }
}
