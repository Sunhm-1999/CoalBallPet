import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/providers/app_providers.dart';
import '../../config/app_log.dart';
import 'happy_time_cover_api.dart';
import 'happy_time_cover_cache.dart';

/// 公开清单请求用的 HTTP client（与登录态无关，随 Provider 释放）。
final happyTimeCoverHttpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

/// 快乐时光封面公开接口。
final happyTimeCoverApiProvider = Provider<HappyTimeCoverApi>((ref) {
  final baseUrl = ref.watch(appConfigProvider).gatewayBaseUrl.toString();
  return HappyTimeCoverApi(
    ref.watch(happyTimeCoverHttpClientProvider),
    baseUrl: baseUrl,
  );
});

/// 封面缓存实例（独立目录与 prefs key，不与帧动画共用）。
///
/// 同步创建：卡片切宠物时要能在**第一帧**用同步命中已落盘的封面
/// （[HappyTimeCoverCache.tryImagesForSync]），所以这里不能是 FutureProvider。
/// 创建后立刻 [HappyTimeCoverCache.warmUp]：解析目录、把两份清单读进内存，并把
/// 已下载的套建成索引，供同步命中。
final happyTimeCoverCacheProvider = Provider<HappyTimeCoverCache>((ref) {
  final cache = HappyTimeCoverCache(
    ref.watch(happyTimeCoverApiProvider),
    SharedPreferences.getInstance(),
    getApplicationSupportDirectory,
  );
  unawaited(cache.warmUp());
  return cache;
});

/// 品种封面查询：`species` 只取 `dog` / `cat`。
final class HappyTimeCoverQuery {
  const HappyTimeCoverQuery({required this.breed, required this.species});

  final String breed;
  final String species;

  @override
  bool operator ==(Object other) =>
      other is HappyTimeCoverQuery &&
      other.breed == breed &&
      other.species == species;

  @override
  int get hashCode => Object.hash(breed, species);
}

/// 当前品种的 3 张封面本地路径；拿不到（无清单 / 下载失败 / 无该品种）返回 null，
/// 页面继续用包内 6 张兜底图。
final happyTimeCoverImagesProvider =
    FutureProvider.family<List<String>?, HappyTimeCoverQuery>((
      ref,
      query,
    ) async {
      if (query.breed.trim().isEmpty) return null;
      try {
        final cache = ref.watch(happyTimeCoverCacheProvider);
        return await cache.imagesFor(
          breed: query.breed,
          species: query.species,
        );
      } on Object catch (error) {
        appLog('happy_time_cover resolve failed: $error');
        return null;
      }
    });
