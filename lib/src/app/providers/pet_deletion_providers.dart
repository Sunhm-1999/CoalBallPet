import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../home/pet_local_cache_cleaner.dart';
import 'app_providers.dart';
import 'device_ui_providers.dart';
import 'infrastructure_providers.dart';

/// 删除宠物成功后的本地缓存清理器（全 App 一份）。
///
/// 依赖都在既有 Provider 上：`SharedPreferences`、头像字节缓存、
/// 设备→关联宠物缓存。页面只调
/// `purge(petId:, avatarUrl:)`，不自己拼 key / 删目录。
final petLocalCacheCleanerProvider = Provider<PetLocalCacheCleaner>((ref) {
  return PetLocalCacheCleaner(
    preferences: ref.watch(sharedPreferencesProvider),
    avatarBytesCache: ref.watch(petAvatarBytesCacheProvider),
    avatarThumbRepository: ref.watch(petAvatarThumbRepositoryProvider),
    collarAssociatedPetCache: ref.watch(collarAssociatedPetCacheProvider),
  );
});
