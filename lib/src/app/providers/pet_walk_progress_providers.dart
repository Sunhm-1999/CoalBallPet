import 'dart:async';
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/pet_walk_progress_assets.dart';
import '../../home/home_controller_notifier.dart';
import '../../walk_progress/pet_walk_progress_api.dart';
import '../../walk_progress/pet_walk_progress_cache.dart';
import 'device_ui_providers.dart';
import 'infrastructure_providers.dart';
import 'navigation_providers.dart';

/// 卡回看时间轴游标的「品种走姿」云端清单接口
/// （`GET /furball_home/pets/walk-progress`，与其它 `/furball_home` 接口同一套
/// `Authorization: Bearer`）。契约见
/// `docs/卡回看时间轴-品种走姿上云-App对接提示词.md` §2。
final petWalkProgressApiProvider = Provider<PetWalkProgressApi>(
  (ref) => PetWalkProgressApi(ref.watch(authenticatedApiClientProvider)),
);

/// 走姿素材本地缓存（清单持久化 + 按需下载 + bytes/sha256 校验）。
///
/// 全 App 一份：进卡回看页只读这一份清单与同一个缓存目录。**包内 230 个走姿 WebP
/// 已从包里下线**，所以它也是游标素材的唯一来源；拿不到时游标本帧不画图（不弹窗、
/// 不白屏），不做包内兜底。
final petWalkProgressCacheProvider = Provider<PetWalkProgressCache>((ref) {
  return PetWalkProgressCache(
    source: ref.watch(petWalkProgressApiProvider),
    // prefs 后置：插件不可用时缓存退化为「没有缓存」，游标按「还没下好」处理。
    preferences: ref.watch(sharedPreferencesProvider),
  );
});

/// 当前宠物在卡回看时间轴上使用的走姿 `breedId`（云端清单的键）。
///
/// 品种名 → id 的唯一口径仍是 `data/pet_walk_progress_assets.dart` 的映射表；
/// 幼猫档判定与页面原实现逐字一致（档案年龄 < 1 **且** 是当前宠物，才优先
/// `-幼猫` 档）。
final petWalkProgressBreedIdProvider = Provider<String>((ref) {
  final navPet = ref.watch(navPetProvider);
  final homePet = ref.watch(
    homePageStateProvider.select((s) => s.snapshot?.pet),
  );
  final ageYears = homePet?.ageYears;
  final youngPet =
      homePet != null &&
      homePet.petId == navPet.petId &&
      ageYears != null &&
      ageYears < 1;
  return petWalkProgressBreedId(navPet.meta, young: youngPet);
});

/// 游标当前该用的两张图（已下载并校验过的本地文件）；还没下好 / 没有这个品种 /
/// 下载或校验失败都是 null（页面本帧不画图）。
final petWalkProgressCursorProvider = FutureProvider.autoDispose
    .family<PetWalkProgressCursor?, String>((ref, breedId) async {
      final cache = ref.watch(petWalkProgressCacheProvider);
      final files = await cache.ensureDownloaded(breedId);
      if (files == null) return null;
      return PetWalkProgressCursor(
        walk: FileImage(File(files.walkPath)),
        idle: FileImage(File(files.idlePath)),
      );
    });

/// 游标两张图（都是本地文件解码）。
final class PetWalkProgressCursor {
  const PetWalkProgressCursor({required this.walk, required this.idle});

  /// 循环动画（时间轴在动时用）。
  final ImageProvider walk;

  /// 静止帧（时间轴不动 / 系统「减少动效」时用）。
  final ImageProvider idle;
}

/// 提前把当前宠物那一组走姿素材拉到本地（**进入摄像头设备 / 带摄像头的设备详情页**
/// 时调用，回看页游标因此大概率已经就绪）。
///
/// 只下当前宠物这一组两张（约 60~140 KB），不预取全部 115 组；失败静默——
/// 真正要用时 [petWalkProgressCursorProvider] 会再走一次（清单进程内只拉一次、
/// 下载按 `breedId` 去重，重复调用不会重复下载）。
void prefetchPetWalkProgress(WidgetRef ref) {
  final breedId = ref.read(petWalkProgressBreedIdProvider);
  final cache = ref.read(petWalkProgressCacheProvider);
  unawaited(cache.ensureDownloaded(breedId));
}
