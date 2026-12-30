import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../config/app_log.dart';
import '../home/home_models.dart';
import 'care_archive_messages.dart';
import 'care_archive_models.dart';

/// 打开本地提醒时携带的深链数据：只负责「去哪个账号、哪只宠物、哪一天」。
final class CareNotificationLink {
  const CareNotificationLink({
    required this.accountId,
    required this.petId,
    required this.date,
    this.entryId,
    this.seriesId,
  });

  final String accountId;
  final String petId;
  final DateTime date;
  final String? entryId;
  final String? seriesId;

  String encode() => jsonEncode(<String, Object?>{
    'v': 1,
    'accountId': accountId,
    'petId': petId,
    'date': _dateKey(date),
    if (entryId != null) 'entryId': entryId,
    if (seriesId != null) 'seriesId': seriesId,
  });

  static CareNotificationLink? tryParse(String? payload) {
    if (payload == null || payload.trim().isEmpty) return null;
    try {
      final raw = jsonDecode(payload);
      if (raw is! Map) return null;
      final map = raw.cast<String, Object?>();
      if (map['v'] != 1) return null;
      final accountId = '${map['accountId'] ?? ''}'.trim();
      final petId = '${map['petId'] ?? ''}'.trim();
      final date = _parseDateKey('${map['date'] ?? ''}');
      if (accountId.isEmpty || date == null) return null;
      return CareNotificationLink(
        accountId: accountId,
        petId: petId,
        date: date,
        entryId: _nullableString(map['entryId']),
        seriesId: _nullableString(map['seriesId']),
      );
    } on Object {
      return null;
    }
  }
}

final class CareNotificationStatus {
  const CareNotificationStatus({
    required this.supported,
    required this.enabled,
    required this.exactAlarmsEnabled,
  });

  static const unsupported = CareNotificationStatus(
    supported: false,
    enabled: false,
    exactAlarmsEnabled: false,
  );
  static const unknown = CareNotificationStatus(
    supported: true,
    enabled: false,
    exactAlarmsEnabled: false,
  );

  final bool supported;
  final bool enabled;

  /// Android 的精确闹钟权限；iOS 没有这一权限，视为 true。
  final bool exactAlarmsEnabled;
}

/// 本地通知的工程边界：只通过这个服务调度 / 取消「照护日历」的通知。
///
/// - iOS 待排上限约 64 条：本实现最多保留最近 [maxPendingNotifications] 条；
///   启动、回到前台、每次数据变更后都会用最新数据重建这一批。
/// - Android 没有精确闹钟权限时退化为 `inexactAllowWhileIdle`，并在界面上明确提示
///   「可能延迟」，不假装到点必响。
/// - 重复系列按场次显式排程而不是系统重复触发器：每一场都可以独立修改或删除、
///   每月 31 日回退到月末、系列结束日期与「只改这一场及以后」的编辑范围都要求
///   每个场次可以有独立例外，系统重复触发器无法表达这些例外。
final class CareArchiveNotificationScheduler {
  CareArchiveNotificationScheduler(this._plugin);

  static const int maxPendingNotifications = 60;
  static const String channelId = 'pet_archive_calendar_reminders_v1';
  static const String _threadId = 'pet_archive_calendar_reminders';

  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _initializeFuture;
  Future<void> _syncQueue = Future<void>.value();
  void Function(CareNotificationLink link)? _onLinkTap;
  bool _initialized = false;

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// 初始化插件与 IANA 时区数据；只初始化一次。不会在初始化时主动弹权限框。
  Future<void> initialize({
    required void Function(CareNotificationLink link) onLinkTap,
  }) {
    _onLinkTap = onLinkTap;
    return _initializeFuture ??= _initializeOnce();
  }

  Future<void> _initializeOnce() async {
    if (!_supported) return;
    try {
      tz_data.initializeTimeZones();
      await _refreshLocalTimeZone();
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const ios = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      await _plugin.initialize(
        settings: const InitializationSettings(android: android, iOS: ios),
        onDidReceiveNotificationResponse: (response) {
          final link = CareNotificationLink.tryParse(response.payload);
          if (link != null) _onLinkTap?.call(link);
        },
      );
      _initialized = true;
      // 冷启动由通知拉起：initialize 之后才能读到 launch details。
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        final link = CareNotificationLink.tryParse(
          launch?.notificationResponse?.payload,
        );
        if (link != null) {
          scheduleMicrotask(() => _onLinkTap?.call(link));
        }
      }
    } on Object catch (error) {
      appLog('Care notification initialization failed: $error');
    }
  }

  Future<void> _refreshLocalTimeZone() async {
    try {
      final local = await FlutterTimezone.getLocalTimezone();
      final identifier = local.identifier.trim();
      if (identifier.isNotEmpty) {
        tz.setLocalLocation(tz.getLocation(identifier));
      }
    } on Object catch (error) {
      appLog('Care notification timezone refresh failed: $error');
      // 少数 ROM 返回的时区名不是 IANA 标识（或插件缺失）：按当前 UTC 偏移构造
      // 一个固定 Location，至少让本次排程使用设备当前的墙上时间；下次回到前台
      // 会再次尝试 IANA 时区并重排。
      try {
        final offset = DateTime.now().timeZoneOffset;
        tz.setLocalLocation(
          tz.Location('device_local', <int>[0], <int>[0], <tz.TimeZone>[
            tz.TimeZone(offset, isDst: false, abbreviation: 'LOCAL'),
          ]),
        );
      } on Object {
        // 保留 timezone 包当前的 local（UTC 兜底），不阻断其它排程。
      }
    }
  }

  Future<void> sync({
    required String accountId,
    required CareArchiveData data,
    required List<HomePet> pets,
    required PetArchiveCalendarMessages messages,
    DateTime? now,
  }) {
    final completer = Completer<void>();
    _syncQueue = _syncQueue.then((_) async {
      try {
        await _syncNow(
          accountId: accountId,
          data: data,
          pets: pets,
          messages: messages,
          now: now,
        );
        completer.complete();
      } on Object catch (error, stackTrace) {
        appLog('Care notification sync failed: $error');
        completer.completeError(error, stackTrace);
      }
    });
    // 队列本身不能因为某次同步失败而中断。
    _syncQueue = _syncQueue.catchError((Object _) {});
    return completer.future;
  }

  Future<void> _syncNow({
    required String accountId,
    required CareArchiveData data,
    required List<HomePet> pets,
    required PetArchiveCalendarMessages messages,
    DateTime? now,
  }) async {
    if (!_supported) return;
    await (_initializeFuture ?? Future<void>.value());
    if (!_initialized) return;
    await _refreshLocalTimeZone();
    await _plugin.cancelAllPendingNotifications();

    final current = (now ?? DateTime.now()).toLocal();
    final candidates = <_ReminderCandidate>[];
    for (final entry in data.entries) {
      if (!entry.remindersEnabled || entry.isRecord) {
        continue;
      }
      final base = entry.reminderBaseAt;
      if (base == null) continue;
      for (final offset in entry.reminderMinutesBefore) {
        if (offset < 0) continue;
        final remindAt = base.subtract(Duration(minutes: offset));
        if (remindAt.isAfter(current)) {
          candidates.add(
            _ReminderCandidate(
              entry: entry,
              offsetMinutes: offset,
              remindAt: remindAt,
            ),
          );
        }
      }
    }
    candidates.sort((a, b) {
      final byTime = a.remindAt.compareTo(b.remindAt);
      if (byTime != 0) return byTime;
      final byEntry = a.entry.id.compareTo(b.entry.id);
      if (byEntry != 0) return byEntry;
      return a.offsetMinutes.compareTo(b.offsetMinutes);
    });
    final limited = candidates.take(maxPendingNotifications).toList();
    if (limited.isEmpty) return;

    var exact = false;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      exact = await android?.canScheduleExactNotifications() ?? false;
      await android?.createNotificationChannel(
        AndroidNotificationChannel(
          channelId,
          messages.reminderTitle,
          description: messages.reminderChannelDescription,
          importance: Importance.high,
        ),
      );
    }
    final scheduleMode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    final petNames = <String, String>{
      for (final pet in pets) pet.petId: pet.name,
    };
    for (final candidate in limited) {
      final entry = candidate.entry;
      final date = entry.plannedDate;
      if (date == null) continue;
      final entryPets = <String>[
        for (final id in entry.petIds)
          if ((petNames[id] ?? '').trim().isNotEmpty) petNames[id]!.trim(),
      ];
      final petName = messages.joinNames(entryPets);
      final kindLabel = messages.entryTitle(entry);
      final when = messages.dateTimeFull(date, entry.plannedMinutes);
      final body = candidate.offsetMinutes == 0
          ? '$when · ${messages.reminderBodyAtTime}'
          : '${messages.reminderOffsetLabel(candidate.offsetMinutes)} · $when';
      final link = CareNotificationLink(
        accountId: accountId,
        petId: entry.petId,
        date: dateOnly(date),
        entryId: entry.id,
        seriesId: entry.seriesId,
      );
      try {
        await _plugin.zonedSchedule(
          id: _stableNotificationId(entry.id, candidate.offsetMinutes),
          title: messages.notificationTitle(
            petName.isEmpty ? messages.householdLabel : petName,
            kindLabel,
          ),
          body: body,
          scheduledDate: tz.TZDateTime.from(candidate.remindAt, tz.local),
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              channelId,
              messages.reminderTitle,
              channelDescription: messages.reminderChannelDescription,
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: const DarwinNotificationDetails(
              presentAlert: true,
              presentSound: true,
              presentBadge: false,
              threadIdentifier: _threadId,
            ),
          ),
          androidScheduleMode: scheduleMode,
          payload: link.encode(),
        );
      } on Object catch (error) {
        appLog('Care notification schedule failed (${entry.id}): $error');
      }
    }
  }

  Future<CareNotificationStatus> readStatus() async {
    if (!_supported) return CareNotificationStatus.unsupported;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        final enabled = await android?.areNotificationsEnabled() ?? false;
        final exact = await android?.canScheduleExactNotifications() ?? false;
        return CareNotificationStatus(
          supported: true,
          enabled: enabled,
          exactAlarmsEnabled: exact,
        );
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final options = await ios?.checkPermissions();
      return CareNotificationStatus(
        supported: true,
        enabled: options?.isEnabled ?? false,
        exactAlarmsEnabled: true,
      );
    } on Object catch (error) {
      appLog('Care notification permission read failed: $error');
      return CareNotificationStatus.unknown;
    }
  }

  Future<bool> requestNotificationPermission() async {
    if (!_supported) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        return await android?.requestNotificationsPermission() ?? false;
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(
            alert: true,
            badge: false,
            sound: true,
          ) ??
          false;
    } on Object catch (error) {
      appLog('Care notification permission request failed: $error');
      return false;
    }
  }

  Future<bool> requestExactAlarmPermission() async {
    if (!_supported || defaultTargetPlatform != TargetPlatform.android) {
      return true;
    }
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestExactAlarmsPermission();
      return await android?.canScheduleExactNotifications() ?? false;
    } on Object catch (error) {
      appLog('Care exact alarm permission request failed: $error');
      return false;
    }
  }

  Future<bool> openNotificationSettings() async {
    if (!_supported) return false;
    try {
      return await _plugin.openAppNotificationSettings() ?? false;
    } on Object catch (error) {
      appLog('Could not open notification settings: $error');
      return false;
    }
  }

  /// 退出登录 / 切换账号：移除本功能排下的全部本地通知（含已展示的）。
  Future<void> cancelAll() {
    if (!_supported) return Future<void>.value();
    final completer = Completer<void>();
    _syncQueue = _syncQueue.then((_) async {
      try {
        await _plugin.cancelAll();
      } on Object catch (error) {
        appLog('Care notification cancel-all failed: $error');
      }
      completer.complete();
    });
    _syncQueue = _syncQueue.catchError((Object _) {});
    return completer.future;
  }

  Future<void> cancelAllPending() {
    if (!_supported) return Future<void>.value();
    final completer = Completer<void>();
    _syncQueue = _syncQueue.then((_) async {
      try {
        await _plugin.cancelAllPendingNotifications();
      } on Object catch (error) {
        appLog('Care notification cancel-pending failed: $error');
      }
      completer.complete();
    });
    _syncQueue = _syncQueue.catchError((Object _) {});
    return completer.future;
  }
}

final class _ReminderCandidate {
  const _ReminderCandidate({
    required this.entry,
    required this.offsetMinutes,
    required this.remindAt,
  });

  final CareEntry entry;
  final int offsetMinutes;
  final DateTime remindAt;
}

int _stableNotificationId(String entryId, int offsetMinutes) {
  // 32 位有符号 Notification ID；用 FNV-1a 生成稳定值，重复保存不会多响。
  var hash = 0x811c9dc5;
  for (final unit in '$entryId|$offsetMinutes'.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return math.min(hash & 0x7fffffff, 0x7fffffff);
}

String _dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

DateTime? _parseDateKey(String value) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value.trim());
  if (match == null) return null;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  if (month < 1 || month > 12 || day < 1 || day > daysInMonth(year, month)) {
    return null;
  }
  return DateTime(year, month, day);
}

String? _nullableString(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
