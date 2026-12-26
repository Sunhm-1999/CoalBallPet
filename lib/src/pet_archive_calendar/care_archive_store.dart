import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'care_archive_codec.dart';
import 'care_archive_models.dart';

/// 照护数据的本机仓库：每个账号一个 JSON 键，账号内按 petId 分区。
///
/// 不接服务端、不做同步；退出登录保留本账号数据，只是取消本机通知；再次登录同一
/// 账号仍可看到。账号键始终由账号 id 参与，不会与另一个账号混在一起。
final class CareArchiveStore {
  const CareArchiveStore(this._preferences);

  final Future<SharedPreferences> _preferences;

  static const String keyPrefix = 'pet_archive_calendar.v1.';

  static String keyFor(String accountId) =>
      '$keyPrefix${Uri.encodeComponent(accountId)}';

  Future<CareArchiveData> load(String accountId) async {
    final prefs = await _preferences;
    final raw = prefs.getString(keyFor(accountId));
    if (raw == null || raw.trim().isEmpty) return CareArchiveData.empty;
    final decoded = jsonDecode(raw);
    return careArchiveDataFromJson(decoded);
  }

  Future<void> save(String accountId, CareArchiveData data) async {
    final prefs = await _preferences;
    final encoded = jsonEncode(careArchiveDataToJson(data));
    final ok = await prefs.setString(keyFor(accountId), encoded);
    if (!ok) {
      throw StateError('Could not write the pet archive calendar data.');
    }
  }

  Future<void> deleteAccount(String accountId) async {
    final prefs = await _preferences;
    await prefs.remove(keyFor(accountId));
  }
}
