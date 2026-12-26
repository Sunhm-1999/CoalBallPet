import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../app/in_flight_task.dart';

/// 宠物头像字节的共享缓存（按 URL 缓存 + 合并同一刻的在飞请求）。
///
/// 运动健康页与其内嵌地图、轨迹端点 marker 三处各自用裸 `http.get` 拉**同一个**
/// 头像 URL：其中「运动健康页 + 其地图子组件」在同一屏上同时发起，一次进入就是
/// 两次同样的请求；本缓存让同一刻只发一次，并在存活期内复用结果。
///
/// 形态遵循 Riverpod：共享缓存必须是 Provider 注入的实例（AGENTS §7/§9/§50，
/// 不得写成模块级全局单例）；调用方从 `petAvatarBytesCacheProvider` 取。
/// 失败/空一律返回 null，由调用方回退默认占位大头针。
/// 取字节的注入点：生产为裸 `http.get`，测试注入受控实现以锁定
/// 「同一刻只发一次」与「结果复用」两条契约。
typedef PetAvatarBytesFetcher = Future<http.Response> Function(Uri uri);

final class PetAvatarBytesCache {
  PetAvatarBytesCache({PetAvatarBytesFetcher? fetcher})
    : _fetcher = fetcher ?? _httpGet;

  /// 最多保留的头像条数：宠物头像体积小、数量有限，留一个上界避免长期累积。
  static const int _maxEntries = 8;

  final PetAvatarBytesFetcher _fetcher;

  final Map<String, Uint8List?> _bytes = <String, Uint8List?>{};
  final InFlightTaskMap<Uint8List?> _inFlight = InFlightTaskMap<Uint8List?>();

  static Future<http.Response> _httpGet(Uri uri) => http.get(uri);

  /// 取 [url] 的头像字节。
  ///
  /// 命中缓存直接返回；同刻并发调用共享同一在飞 Future；失败**不缓存**，
  /// 允许下次进入页面重试。
  Future<Uint8List?> load(
    String url, {
    Duration timeout = const Duration(seconds: 6),
  }) {
    if (url.isEmpty) return Future<Uint8List?>.value();
    if (_bytes.containsKey(url)) {
      return Future<Uint8List?>.value(_bytes[url]);
    }
    return _inFlight.run(url, () => _fetch(url, timeout));
  }

  /// 丢弃某个头像 URL 已缓存的字节（宠物删除后清理；在飞结果也一并作废）。
  void evictUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return;
    _bytes.remove(trimmed);
    _inFlight.clear();
  }

  /// 清空全部头像字节与在飞槽位（账号注销成功后清理）。
  ///
  /// 与 [evictUrl] 同一语义，只是不用再知道 URL：本地缓存按 URL 分档，账号注销
  /// 后所有条目都属于旧账号。在飞请求无法中断，完成后其槽位已不在表里。
  void clear() {
    _bytes.clear();
    _inFlight.clear();
  }

  Future<Uint8List?> _fetch(String url, Duration timeout) async {
    try {
      final response = await _fetcher(Uri.parse(url)).timeout(timeout);
      final bytes = response.statusCode == 200 && response.bodyBytes.isNotEmpty
          ? response.bodyBytes
          : null;
      if (bytes == null) return null;
      _bytes[url] = bytes;
      while (_bytes.length > _maxEntries) {
        _bytes.remove(_bytes.keys.first);
      }
      return bytes;
    } on Object {
      return null;
    }
  }
}
