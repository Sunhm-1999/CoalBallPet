import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../home/pet_animation_api.dart';
import '../../home/pet_animation_cache.dart';
import 'device_ui_providers.dart';
import 'infrastructure_providers.dart';

/// 宠物帧动画云端清单接口：整册口径（`GET /furball_home/pets/animations`）+
/// 单套口径（`GET /furball_home/pets/animations/{setId}`），与宠物接口同一套
/// `Authorization: Bearer`。契约见 `docs/宠物帧动画云端接入-后端需求.md` §6。
final petAnimationApiProvider = Provider<PetAnimationApi>(
  (ref) => PetAnimationApi(ref.watch(authenticatedApiClientProvider)),
);

/// 宠物帧动画本地缓存（清单持久化 + 按需下载 + sha256 校验 + LRU 清理）。
///
/// 全 App 一份：宠物卡每次进入只读这一份清单与同一个缓存目录，云端拉不到、
/// 下载失败、校验不过一律静默回退**包内内置素材**（`pet_idle_animations.dart`
/// 的本地注册表），不弹窗、不白屏。
/// 测试 / 预览用 `overrideWithValue` 注入受控缓存（目录、下载器、清单来源都可换）。
///
/// 构造参数 `singleSetSource` 与整册口径同一个 [PetAnimationApi]：渲染热路径先拉
/// **当前这一只的那一套**（~9 KB），整册（162 套 / 1.23 MB）只作兜底与后台刷新。
final petAnimationCacheProvider = Provider<PetAnimationCache>((ref) {
  final api = ref.watch(petAnimationApiProvider);
  return PetAnimationCache(
    source: api,
    singleSetSource: api,
    // prefs 后置：插件不可用时缓存退化为「没有缓存」，渲染层回退包内素材。
    preferences: ref.watch(sharedPreferencesProvider),
  );
});
