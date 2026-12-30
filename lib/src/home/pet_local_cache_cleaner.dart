import 'package:flutter/painting.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/providers/session_providers.dart';
import '../config/app_log.dart';
import '../health_record/health_record_store.dart';
import '../network/pet_avatar_bytes_cache.dart';
import '../network/pet_avatar_thumb_repository.dart';
import 'collar_associated_pet_cache.dart';
import 'pet_age_stage_store.dart';

/// 旧版本双击点赞的 shared_preferences 键前缀，仅用于清理历史残留数据。
const _legacyLikePrefsPrefix = 'home_pet_like_';

/// 删除宠物成功后清理该 `petId` 专属的本地数据。
///
/// 清理范围**只限这一只宠物**：
/// * `SharedPreferences` 里按 `petId` 分档的档案 / 护理 / 提醒 / 疫苗 /
///   点赞 / 每日计划 / 年龄阶段等键；
/// * 内存里的头像字节 / 图片缓存、设备→关联宠物；
///
/// **不删**品种级 / 全局共享素材（`pet_animations` 按 setId、`walk_progress` 按
/// 品种），也不删订单 / 支付 / 对账数据。
///
/// 所有清理都是**尽力而为**：单个键 / 目录失败只记日志，不把删除接口的成功
/// 改写成失败。服务端删除是权威动作，本地清理只是收尾。
final class PetLocalCacheCleaner {
  const PetLocalCacheCleaner({
    required this.preferences,
    this.avatarBytesCache,
    this.avatarThumbRepository,
    this.collarAssociatedPetCache,
  });

  final Future<SharedPreferences> preferences;
  final PetAvatarBytesCache? avatarBytesCache;
  final PetAvatarThumbRepository? avatarThumbRepository;
  final CollarAssociatedPetCache? collarAssociatedPetCache;

  /// 清理 [petId] 的本地专属数据。[avatarUrl] 用于退掉头像图片缓存。
  Future<void> purge({required String petId, String? avatarUrl}) async {
    final id = petId.trim();
    if (id.isEmpty) return;

    // 内存缓存先清：后续文件 / prefs 失败也不会让界面继续读到旧头像。
    collarAssociatedPetCache?.evictPet(id);
    avatarBytesCache?.evictUrl(avatarUrl ?? '');
    await avatarThumbRepository?.evictPet(id);

    try {
      final prefs = await preferences;
      await _removePrefsKeys(prefs, id);
    } on Object catch (error) {
      appLog('Pet local cache prefs purge failed ($id): $error');
    }

    await _evictAvatarImages(avatarUrl);
  }

  /// 宠物级键前缀：只要以它开头，整条 key 都属于某只宠物（含已不在列表里的历史
  /// `petId`）。
  ///
  /// `pet_daily_plan.` 同时覆盖 `pet_daily_plan.migrated.v1.` 与按
  /// `<账号>/<petId>` 分档的每日计划；`home_pet_like_` 同时覆盖日键 / 连赞键。
  static const List<String> _petScopedKeyPrefixes = <String>[
    HealthRecordStore.keyPrefix,
    petAgeStageKeyPrefix,
    'pet_reminders.v1.',
    'pet_vaccine_records.',
    'pet_care_record.',
    _legacyLikePrefsPrefix,
    'home_pet_interaction_day_',
    'pet_daily_plan.',
  ];

  /// 账号注销成功后清理**这个账号**的全部本地宠物数据。
  ///
  /// 与 [purge] 的区别：注销不是「删一只宠物」，宠物列表会先被 `/auth` 路由重置，
  /// 事后拿不到旧 `petId`，所以这里：
  /// * 当前列表里的宠物先走一遍 [purge]（内存态 + 当前文件 + prefs 都覆盖）；
  /// * 再按前缀扫描 SharedPreferences，清掉**所有**宠物级 key（包括历史 `petId`）；
  /// * 最后删掉整个宠物缓存根目录 / 内存缓存 / 账号级键。
  ///
  /// **不碰**品种 / 全局素材与设备级偏好（隐私同意、语言、主题、其它账号的桶），
  /// 也不做 `SharedPreferences.clear()`。
  ///
  /// 所有步骤逐个兜底：任一项失败只记日志，不影响其余清理，也不把异常抛给调用方。
  Future<void> purgeAllForAccount({
    String? accountPhone,
    Iterable<({String petId, String? avatarUrl})> currentPets = const [],
  }) async {
    final avatarUrls = <String>[];
    final seen = <String>{};
    for (final pet in currentPets) {
      final id = pet.petId.trim();
      if (id.isEmpty || !seen.add(id)) continue;
      final avatarUrl = pet.avatarUrl?.trim() ?? '';
      if (avatarUrl.isNotEmpty) avatarUrls.add(avatarUrl);
      try {
        await purge(petId: id, avatarUrl: pet.avatarUrl);
      } on Object catch (error) {
        appLog('Account local purge pet failed ($id): $error');
      }
    }

    try {
      final prefs = await preferences;
      await _removeAllPetScopedPrefs(prefs);
      await _removeAccountPrefs(prefs);
    } on Object catch (error) {
      appLog('Account local purge prefs failed: $error');
    }

    await _clearAllCaches();
    await _clearFlutterImageCache(avatarUrls);
  }

  /// 删掉所有宠物级 key。
  Future<void> _removeAllPetScopedPrefs(SharedPreferences prefs) async {
    final keys = prefs.getKeys().toList(growable: false);
    for (final key in keys) {
      if (!_petScopedKeyPrefixes.any(key.startsWith)) {
        continue;
      }
      await _removePrefsKeyQuietly(prefs, key);
    }
  }

  /// 删掉账号级本地数据。
  Future<void> _removeAccountPrefs(SharedPreferences prefs) async {
    await _removePrefsKeyQuietly(prefs, accountPhonePrefsKey);
  }

  Future<void> _removePrefsKeyQuietly(
    SharedPreferences prefs,
    String key,
  ) async {
    if (!prefs.containsKey(key)) return;
    try {
      await prefs.remove(key);
    } on Object catch (error) {
      appLog('Account local purge remove key failed ($key): $error');
    }
  }

  /// 整体清空宠物级缓存目录与内存缓存（不遍历 petId）。
  Future<void> _clearAllCaches() async {
    try {
      await avatarThumbRepository?.clearAll();
    } on Object catch (error) {
      appLog('Account local purge avatar thumb cache failed: $error');
    }
    try {
      avatarBytesCache?.clear();
    } on Object catch (error) {
      appLog('Account local purge avatar bytes cache failed: $error');
    }
    try {
      collarAssociatedPetCache?.clear();
    } on Object catch (error) {
      appLog('Account local purge collar cache failed: $error');
    }
  }

  /// 退掉当前宠物的头像图片缓存后，兜底清空 Flutter 全局图片缓存。
  Future<void> _clearFlutterImageCache(Iterable<String> avatarUrls) async {
    for (final url in avatarUrls) {
      await _evictAvatarImages(url);
    }
    try {
      final imageCache = PaintingBinding.instance.imageCache;
      imageCache.clear();
      imageCache.clearLiveImages();
    } on Object catch (error) {
      appLog('Account local purge image cache failed: $error');
    }
  }

  Future<void> _removePrefsKeys(SharedPreferences prefs, String petId) async {
    final encodedPetId = Uri.encodeComponent(petId);
    final exactKeys = <String>{
      '${HealthRecordStore.keyPrefix}$petId',
      '$petAgeStageKeyPrefix$petId',
      'pet_reminders.v1.$encodedPetId',
      'pet_vaccine_records.$encodedPetId',
    };

    final carePrefix = 'pet_care_record.$encodedPetId.';
    for (final key in prefs.getKeys().toList(growable: false)) {
      final delete =
          exactKeys.contains(key) ||
          key.startsWith(carePrefix) ||
          // 点赞统计 / 日键 / 连赞 / 离线队列都带 petId 后缀。
          (key.startsWith(_legacyLikePrefsPrefix) && key.endsWith(petId)) ||
          (key.startsWith('home_pet_interaction_day_') &&
              key.endsWith('_$petId')) ||
          // 每日计划 scope = `<账号>/<petId>`。
          (key.startsWith('pet_daily_plan.') && key.endsWith('/$petId'));
      if (!delete) continue;
      try {
        await prefs.remove(key);
      } on Object catch (error) {
        appLog('Pet local cache remove key failed ($key): $error');
      }
    }
  }

  /// 退掉头像的 Flutter 图片缓存（含展示侧常用的几个 `ResizeImage` 解码档）。
  Future<void> _evictAvatarImages(String? avatarUrl) async {
    final url = avatarUrl?.trim() ?? '';
    if (url.isEmpty) return;
    try {
      await NetworkImage(url).evict();
      for (final width in const <int>[96, 102, 104, 108, 128, 184, 192, 216]) {
        await ResizeImage.resizeIfNeeded(
          width,
          null,
          NetworkImage(url),
        ).evict();
      }
    } on Object catch (error) {
      appLog('Pet local cache avatar evict failed: $error');
    }
  }
}
