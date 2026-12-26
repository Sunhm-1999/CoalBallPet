import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'pet_reminder_models.dart';

/// 宠物提醒的持久化端口。
///
/// 与 `PetCareRecordStore` 同族：本地先跑通（`SharedPreferences`），
/// 后端提醒接口就绪后只替换实现，页面与 Notifier 不动。
abstract interface class PetReminderStore {
  /// 读取该宠物的全部提醒（含已完成与已取消，用于日历留痕与幂等去重）。
  Future<List<PetReminder>> load(String petId);

  /// 写入或覆盖一条提醒（按 `reminderId` 幂等）。
  Future<void> save(PetReminder reminder);

  /// 删除一条提醒（仅测试与「彻底移除」用；用户取消走 `status`）。
  Future<void> remove(String petId, String reminderId);
}

final class SharedPreferencesPetReminderStore implements PetReminderStore {
  const SharedPreferencesPetReminderStore(this._preferences);

  final Future<SharedPreferences> _preferences;

  static String _key(String petId) =>
      'pet_reminders.v1.${Uri.encodeComponent(petId)}';

  @override
  Future<List<PetReminder>> load(String petId) async {
    final raw = (await _preferences).getString(_key(petId));
    if (raw == null || raw.isEmpty) return const <PetReminder>[];
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      // 损坏的本机记录按「没有提醒」处理，不让一条坏 JSON 卡住整个档案页。
      return const <PetReminder>[];
    }
    if (decoded is! List) return const <PetReminder>[];
    final reminders = <PetReminder>[];
    for (final item in decoded.whereType<Map>()) {
      final reminder = PetReminder.fromJson(Map<String, Object?>.from(item));
      if (reminder != null) reminders.add(reminder);
    }
    return List<PetReminder>.unmodifiable(reminders);
  }

  @override
  Future<void> save(PetReminder reminder) async {
    final preferences = await _preferences;
    final current = await load(reminder.petId);
    final next = <PetReminder>[
      for (final item in current)
        if (item.reminderId != reminder.reminderId) item,
      reminder,
    ];
    await _write(preferences, reminder.petId, next);
  }

  @override
  Future<void> remove(String petId, String reminderId) async {
    final preferences = await _preferences;
    final current = await load(petId);
    final next = <PetReminder>[
      for (final item in current)
        if (item.reminderId != reminderId) item,
    ];
    await _write(preferences, petId, next);
  }

  Future<void> _write(
    SharedPreferences preferences,
    String petId,
    List<PetReminder> reminders,
  ) async {
    final saved = await preferences.setString(
      _key(petId),
      jsonEncode(<Object?>[for (final item in reminders) item.toJson()]),
    );
    if (!saved) throw StateError('Persistence failed');
  }
}

/// 内存实现：测试注入用，不触碰 `SharedPreferences`。
final class InMemoryPetReminderStore implements PetReminderStore {
  InMemoryPetReminderStore([List<PetReminder> initial = const <PetReminder>[]])
    : _items = <PetReminder>[...initial];

  final List<PetReminder> _items;

  @override
  Future<List<PetReminder>> load(String petId) async =>
      List<PetReminder>.unmodifiable(
        _items.where((item) => item.petId == petId),
      );

  @override
  Future<void> save(PetReminder reminder) async {
    _items
      ..removeWhere((item) => item.reminderId == reminder.reminderId)
      ..add(reminder);
  }

  @override
  Future<void> remove(String petId, String reminderId) async {
    _items.removeWhere(
      (item) => item.petId == petId && item.reminderId == reminderId,
    );
  }
}
