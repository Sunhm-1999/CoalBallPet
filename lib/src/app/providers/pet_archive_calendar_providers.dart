import 'dart:async';
import 'dart:math';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../home/home_controller_notifier.dart';
import '../../home/home_models.dart';
import '../../pet_archive_calendar/care_archive_messages.dart';
import '../../pet_archive_calendar/care_archive_models.dart';
import '../../pet_archive_calendar/care_archive_notifications.dart';
import '../../pet_archive_calendar/care_archive_photo_store.dart';
import '../../pet_archive_calendar/care_archive_store.dart';
import '../../pet_archive_calendar/care_quick_types.dart';
import 'app_providers.dart';
import 'device_ui_providers.dart';
import 'infrastructure_providers.dart';
import 'navigation_providers.dart';
import 'profile_providers.dart';

enum CareArchivePhase { loading, ready, error }

enum CareCustomTypeEditResult {
  success,
  emptyName,
  nameTooLong,
  duplicateName,
  limitReached,
  notFound,
  failed,
}

final class CareArchiveState {
  const CareArchiveState({
    this.phase = CareArchivePhase.loading,
    this.data,
    this.error,
  });

  final CareArchivePhase phase;
  final CareArchiveData? data;
  final Object? error;

  static const initial = CareArchiveState();
  static const readyEmpty = CareArchiveState(phase: CareArchivePhase.ready);

  CareArchiveData get value => data ?? CareArchiveData.empty;
}

/// 当前登录账号；照护数据的所有本机键都以这个 id 作账号隔离。
///
/// 以本机安全会话存储里的 `userId` 为准（登录成功会立刻写入它），而不是仅看
/// `sessionStateProvider.profile`：本工程的登录页成功后不重建 SessionState，可能
/// 直到重新冷启动才有完整 profile。直接读会话存储才能保证「刚登录 / 重新登录」
/// 后仍然拿得到账号 id，也能在退出后马上变为 null。
final class CareArchiveAccountIdNotifier extends AsyncNotifier<String?> {
  @override
  Future<String?> build() async {
    // 只把 profile 当异常兜底（用 read 不建立依赖）：资料快照频繁变化时不应该
    // 让 account id 重新加载，否则打开中的表单会被一次无声的 loading 冲掉。
    final fallback = ref.read(resolvedUserProfileProvider)?.userId;
    final store = ref.watch(sessionStoreProvider);
    try {
      final session = await store.read();
      final userId = session?.userId.trim() ?? '';
      if (userId.isNotEmpty) return userId;
      return null;
    } on Object {
      // 平台会话通道偶发失败时，仅作为兜底使用内存里的资料快照；正常退出时
      // 会话存储会明确返回 null，不会回落到旧账号。
      return fallback;
    }
  }
}

final careArchiveAccountIdProvider =
    AsyncNotifierProvider<CareArchiveAccountIdNotifier, String?>(
      CareArchiveAccountIdNotifier.new,
    );

/// 照护功能共用的「当前宠物」。
///
/// 优先使用主 Tab 同步的 [profileSelectedPetProvider]（在任一页切宠都会写回它），
/// 其次首页快照，再退到宠物列表第一只；列表为空时返回 null。绝不回落到示例宠物。
final careCurrentPetProvider = Provider<HomePet?>((ref) {
  final pets = ref.watch(homePetsProvider);
  if (pets.isEmpty) return null;
  final selectedId = ref.watch(
    profileSelectedPetProvider.select((p) => p?.petId),
  );
  final handoffId = ref.watch(
    homePageStateProvider.select((state) => state.snapshot?.pet.petId),
  );
  for (final candidate in <String?>[selectedId, handoffId]) {
    if (candidate == null) continue;
    for (final pet in pets) {
      if (pet.petId == candidate) return pet;
    }
  }
  final handoff = ref.watch(
    homePageStateProvider.select((state) => state.snapshot?.pet),
  );
  if (handoff != null) {
    for (final pet in pets) {
      if (pet.petId == handoff.petId) return pet;
    }
  }
  return pets.first;
});

/// 午夜自动刷新的「今天」：过期判断、生日年龄和月历的「今天」都按本地日历。
final careTodayProvider = Provider.autoDispose<DateTime>((ref) {
  final now = ref.watch(appClockProvider)().toLocal();
  final today = dateOnly(now);
  final tomorrow = DateTime(today.year, today.month, today.day + 1);
  final timer = Timer(tomorrow.difference(now), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return today;
});

final petArchiveCalendarMessagesProvider = Provider<PetArchiveCalendarMessages>(
  (ref) => PetArchiveCalendarMessages(ref.watch(appLanguageProvider)),
);

final careArchivePhotoStoreProvider = Provider<CareArchivePhotoStore>(
  (ref) => const CareArchivePhotoStore(),
);

final careArchiveStoreProvider = Provider<CareArchiveStore>(
  (ref) => CareArchiveStore(ref.watch(sharedPreferencesProvider)),
);

final localNotificationsPluginProvider =
    Provider<FlutterLocalNotificationsPlugin>(
      (ref) => FlutterLocalNotificationsPlugin(),
    );

final careArchiveNotificationSchedulerProvider =
    Provider<CareArchiveNotificationScheduler>(
      (ref) => CareArchiveNotificationScheduler(
        ref.watch(localNotificationsPluginProvider),
      ),
    );

final careNotificationStatusProvider =
    FutureProvider.autoDispose<CareNotificationStatus>((ref) async {
      return ref.watch(careArchiveNotificationSchedulerProvider).readStatus();
    });

/// 点击本地通知后暂存的深链；由应用外壳在登录 / 启动就绪后消费。
final class CareNotificationLinkNotifier
    extends Notifier<CareNotificationLink?> {
  @override
  CareNotificationLink? build() => null;

  void set(CareNotificationLink? link) => state = link;

  CareNotificationLink? take() {
    final current = state;
    state = null;
    return current;
  }
}

final careNotificationLinkProvider =
    NotifierProvider<CareNotificationLinkNotifier, CareNotificationLink?>(
      CareNotificationLinkNotifier.new,
    );

/// 账号级照护档案数据。一个账号一份，内部再按 petId 隔离。
final careArchiveProvider =
    NotifierProvider<CareArchiveNotifier, CareArchiveState>(
      CareArchiveNotifier.new,
    );

final class CareArchiveNotifier extends Notifier<CareArchiveState> {
  static final Random _idRandom = Random();

  String? _accountId;
  int _generation = 0;
  bool _disposed = false;
  Future<void>? _loadFuture;
  Future<void> _mutationQueue = Future<void>.value();

  DateTime get _now => ref.read(appClockProvider)().toLocal();

  @override
  CareArchiveState build() {
    final accountIdAsync = ref.watch(careArchiveAccountIdProvider);
    _generation += 1;
    _disposed = false;
    _loadFuture = null;
    _mutationQueue = Future<void>.value();
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
    });
    if (accountIdAsync.isLoading) {
      _accountId = null;
      return CareArchiveState.initial;
    }
    final accountId = accountIdAsync.value;
    _accountId = accountId;
    if (accountId == null || accountId.isEmpty) {
      return CareArchiveState.readyEmpty;
    }
    final generation = _generation;
    _loadFuture = _load(accountId, generation);
    return CareArchiveState.initial;
  }

  /// 从本机读入账号数据并补齐重复系列的近期场次。
  Future<void> _load(String accountId, int generation) async {
    try {
      final store = ref.read(careArchiveStoreProvider);
      var data = await store.load(accountId);
      if (!_isCurrent(accountId, generation)) return;
      final now = _now;
      final expanded = _expandSeries(
        data,
        now: now,
        through: _defaultSeriesHorizon(now),
      );
      data = expanded.data;
      if (expanded.changed) {
        await store.save(accountId, data);
        if (!_isCurrent(accountId, generation)) return;
      }
      state = CareArchiveState(phase: CareArchivePhase.ready, data: data);
      _triggerNotificationSync(accountId, data);
    } on Object catch (error) {
      if (!_isCurrent(accountId, generation)) return;
      state = CareArchiveState(phase: CareArchivePhase.error, error: error);
    }
  }

  Future<void> retry() {
    final accountId = _accountId;
    if (accountId == null || accountId.isEmpty) return Future<void>.value();
    final generation = ++_generation;
    state = CareArchiveState.initial;
    _loadFuture = _load(accountId, generation);
    return _loadFuture ?? Future<void>.value();
  }

  bool _isCurrent(String accountId, int generation) =>
      !_disposed && _accountId == accountId && _generation == generation;

  Future<CareArchiveData?> _awaitData(String accountId) async {
    if (_accountId != accountId) return null;
    if (state.phase == CareArchivePhase.loading) {
      final pending = _loadFuture;
      if (pending != null) {
        try {
          await pending;
        } on Object {
          // _load 已把错误写入 state，由下面的 phase 判断处理。
        }
      }
    }
    if (_accountId != accountId || state.phase != CareArchivePhase.ready) {
      return null;
    }
    return state.data ?? CareArchiveData.empty;
  }

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _mutationQueue = _mutationQueue.then((_) async {
      try {
        completer.complete(await action());
      } on Object catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    _mutationQueue = _mutationQueue.catchError((Object _) {});
    return completer.future;
  }

  /// 启动、回到前台：补排近期场次并按当前时区 / 系统时间重建通知。
  Future<void> onAppResumed() {
    final accountId = _accountId;
    if (accountId == null || accountId.isEmpty) return Future<void>.value();
    return _enqueue(() async {
      if (_accountId != accountId) return;
      final data = await _awaitData(accountId);
      if (data == null || _accountId != accountId) return;
      final now = _now;
      final expanded = _expandSeries(
        data,
        now: now,
        through: _defaultSeriesHorizon(now),
      );
      if (expanded.changed) {
        try {
          await ref
              .read(careArchiveStoreProvider)
              .save(accountId, expanded.data);
        } on Object {
          // 已有数据仍可显示；通知按当前内存数据重建。
        }
        if (_accountId != accountId) return;
        state = CareArchiveState(
          phase: CareArchivePhase.ready,
          data: expanded.data,
        );
        _triggerNotificationSync(accountId, expanded.data);
      } else {
        _triggerNotificationSync(accountId, data);
      }
    });
  }

  /// 月历翻到更远的月份时，按需补齐该月之前的未来场次。
  Future<void> ensureSeriesThrough(DateTime through) {
    final accountId = _accountId;
    if (accountId == null || accountId.isEmpty) return Future<void>.value();
    return _enqueue(() async {
      if (_accountId != accountId) return;
      final data = await _awaitData(accountId);
      if (data == null || _accountId != accountId) return;
      final now = _now;
      final expanded = _expandSeries(
        data,
        now: now,
        through: through,
        maxNewPerSeries: 1500,
      );
      if (!expanded.changed) return;
      await _commit(
        accountId,
        expanded.data,
        removedPhotoCandidates: const <String?>[],
      );
    });
  }

  Future<bool> createRecord({
    required String petId,
    required CareEntryType type,
    required DateTime actualDate,
    int? actualMinutes,
    required CareEntryDetails details,
  }) {
    final accountId = _accountId;
    if (accountId == null) return Future<bool>.value(false);
    return _enqueue(() async {
      final data = await _awaitData(accountId);
      if (data == null || _accountId != accountId) return false;
      final now = _now;
      final date = dateOnly(actualDate);
      if (date.isAfter(dateOnly(now))) return false;
      final entry = CareEntry(
        id: _newEntryId(),
        petId: petId,
        type: type,
        actualDate: date,
        actualMinutes: normalizeMinuteOfDay(actualMinutes),
        details: details,
        createdAt: now,
        updatedAt: now,
        completedAt: now,
      );
      return _commit(
        accountId,
        data.copyWith(entries: <CareEntry>[...data.entries, entry]),
        removedPhotoCandidates: const <String?>[],
      );
    });
  }

  /// 煤球小日子的快捷记录：内容 + 类型 + 日期时间 + 零到多只宠物。
  ///
  /// 过去日期写入实际发生日期；今天或以后写入计划日期。默认准时提醒，不创建重复系列。
  Future<bool> createCalendarEntry({
    required String title,
    required CareEntryType type,
    required DateTime date,
    int? minutes,
    required List<String> petIds,
    String? quickTypeId,
    String? quickTypeLabel,
  }) {
    final accountId = _accountId;
    final text = title.trim();
    if (accountId == null || text.isEmpty) return Future<bool>.value(false);
    final selectedPets = <String>[
      for (final raw in petIds)
        if (raw.trim().isNotEmpty) raw.trim(),
    ];
    return _enqueue(() async {
      final data = await _awaitData(accountId);
      if (data == null || _accountId != accountId) return false;
      final now = _now;
      final day = dateOnly(date);
      final isPast = day.isBefore(dateOnly(now));
      final normalizedMinutes = normalizeMinuteOfDay(minutes);
      final entry = CareEntry(
        id: _newEntryId(),
        petIds: selectedPets,
        type: type,
        plannedDate: isPast ? null : day,
        plannedMinutes: isPast ? null : normalizedMinutes,
        actualDate: isPast ? day : null,
        actualMinutes: isPast ? normalizedMinutes : null,
        details: CareEntryDetails(customTitle: text),
        remindersEnabled: true,
        reminderMinutesBefore: const <int>[0],
        quickTypeId: quickTypeId,
        quickTypeLabel: quickTypeLabel,
        createdAt: now,
        updatedAt: now,
        completedAt: isPast ? now : null,
      );
      return _commit(
        accountId,
        data.copyWith(entries: <CareEntry>[...data.entries, entry]),
        removedPhotoCandidates: const <String?>[],
      );
    });
  }

  Future<bool> createAppointment({
    required String petId,
    required CareEntryType type,
    required DateTime plannedDate,
    int? plannedMinutes,
    required CareEntryDetails details,
    required bool remindersEnabled,
    required List<int> reminderMinutesBefore,
    CareRecurrenceKind recurrence = CareRecurrenceKind.none,
    int intervalDays = 1,
    DateTime? recurrenceEndDate,
  }) {
    final accountId = _accountId;
    if (accountId == null) return Future<bool>.value(false);
    return _enqueue(() async {
      final data = await _awaitData(accountId);
      if (data == null || _accountId != accountId) return false;
      final now = _now;
      final today = dateOnly(now);
      final date = dateOnly(plannedDate);
      if (date.isBefore(today)) return false;
      final end = recurrenceEndDate == null
          ? null
          : dateOnly(recurrenceEndDate);
      if (end != null && end.isBefore(date)) return false;
      final minutes = normalizeMinuteOfDay(plannedMinutes);
      final reminders = _normalizeReminders(
        remindersEnabled,
        reminderMinutesBefore,
      );
      if (!recurrence.repeats) {
        final entry = CareEntry(
          id: _newEntryId(),
          petId: petId,
          type: type,
          plannedDate: date,
          plannedMinutes: minutes,
          details: details,
          remindersEnabled: reminders.enabled,
          reminderMinutesBefore: reminders.minutes,
          createdAt: now,
          updatedAt: now,
        );
        return _commit(
          accountId,
          data.copyWith(entries: <CareEntry>[...data.entries, entry]),
          removedPhotoCandidates: const <String?>[],
        );
      }
      if (recurrence == CareRecurrenceKind.everyNDays &&
          (intervalDays < 1 || intervalDays > 365)) {
        return false;
      }
      final series = CareSeries(
        id: _newSeriesId(),
        petId: petId,
        type: type,
        recurrence: recurrence,
        intervalDays: intervalDays.clamp(1, 365),
        anchorDate: date,
        anchorIndex: 0,
        nextIndex: 0,
        endDate: end,
        timeMinutes: minutes,
        details: details,
        remindersEnabled: reminders.enabled,
        reminderMinutesBefore: reminders.minutes,
        createdAt: now,
        updatedAt: now,
      );
      final withSeries = data.copyWith(
        series: <CareSeries>[...data.series, series],
      );
      final generated = _expandSeries(
        withSeries,
        now: now,
        through: _seriesHorizonFor(now, date),
      );
      return _commit(
        accountId,
        generated.data,
        removedPhotoCandidates: const <String?>[],
      );
    });
  }

  /// 编辑日程：内容、日期、起止时间、提醒、重复方式与关联宠物一次保存。
  ///
  /// 重复系列从当前这一场开始应用修改；把重复改回「不重复」会结束系列并移除
  /// 之后的场次。
  Future<bool> updateSchedule({
    required String entryId,
    required String content,
    required DateTime date,
    int? startMinutes,
    int? endMinutes,
    required List<String> petIds,
    required bool remindersEnabled,
    required List<int> reminderMinutesBefore,
    required CareRecurrenceKind recurrence,
    int intervalDays = 1,
    DateTime? recurrenceEndDate,
  }) {
    final accountId = _accountId;
    if (accountId == null) return Future<bool>.value(false);
    return _enqueue(() async {
      final data = await _awaitData(accountId);
      if (data == null || _accountId != accountId) return false;
      final entry = data.entryById(entryId);
      if (entry == null) return false;
      final text = content.trim();
      if (text.isEmpty) return false;
      final now = _now;
      final day = dateOnly(date);
      final minutes = normalizeMinuteOfDay(startMinutes);
      final end = normalizeMinuteOfDay(endMinutes);
      if (minutes != null && end != null && end < minutes) return false;
      final normalizedEnd = minutes == null ? null : end;
      final selectedPets = _normalizePetIds(petIds);
      final reminders = _normalizeReminders(
        remindersEnabled,
        reminderMinutesBefore,
      );
      final details = entry.details.copyWith(customTitle: text);
      final repeats = recurrence.repeats;
      if (repeats &&
          recurrence == CareRecurrenceKind.everyNDays &&
          (intervalDays < 1 || intervalDays > 365)) {
        return false;
      }
      final repeatEnd = repeats && recurrenceEndDate != null
          ? dateOnly(recurrenceEndDate)
          : null;
      if (repeatEnd != null && repeatEnd.isBefore(day)) return false;
      final interval = recurrence == CareRecurrenceKind.everyNDays
          ? intervalDays.clamp(1, 365)
          : 1;

      var updated = entry.copyWith(
        petIds: selectedPets,
        details: details,
        remindersEnabled: reminders.enabled,
        reminderMinutesBefore: reminders.minutes,
        endMinutes: normalizedEnd,
        updatedAt: now,
      );
      if (entry.plannedDate != null || entry.actualDate == null) {
        updated = updated.copyWith(plannedDate: day, plannedMinutes: minutes);
      }
      if (entry.actualDate != null) {
        updated = updated.copyWith(actualDate: day, actualMinutes: minutes);
      }

      final activeSeries = data.seriesById(entry.seriesId);
      final series = activeSeries != null && activeSeries.active
          ? activeSeries
          : null;
      if (series != null) {
        final anchorIndex = entry.seriesIndex;
        if (anchorIndex == null) return false;

        if (!repeats) {
          final kept = <CareEntry>[];
          final removedPhotos = <String?>[];
          for (final item in data.entries) {
            if (item.seriesId == series.id &&
                (item.seriesIndex ?? -1) > anchorIndex) {
              removedPhotos.add(item.details.photoPath);
              continue;
            }
            if (item.id == updated.id) {
              kept.add(updated.copyWith(seriesId: null, seriesIndex: null));
            } else {
              kept.add(item);
            }
          }
          final nextSeries = series.copyWith(
            active: false,
            endedAtIndex: anchorIndex,
            updatedAt: now,
          );
          final seriesList = <CareSeries>[
            for (final item in data.series)
              if (item.id == series.id) nextSeries else item,
          ];
          return _commit(
            accountId,
            data.copyWith(entries: kept, series: seriesList),
            removedPhotoCandidates: removedPhotos,
          );
        }

        var nextSeries = series.copyWith(
          petIds: selectedPets,
          recurrence: recurrence,
          intervalDays: interval,
          anchorDate: day,
          anchorIndex: anchorIndex,
          nextIndex: max(series.nextIndex, anchorIndex + 1),
          endDate: repeatEnd,
          timeMinutes: minutes,
          endMinutes: normalizedEnd,
          details: details,
          remindersEnabled: reminders.enabled,
          reminderMinutesBefore: reminders.minutes,
          updatedAt: now,
          active: true,
        );
        final nextEntries = <CareEntry>[];
        final oldPhotoPaths = <String?>[];
        int? firstRemovedIndex;
        for (final item in data.entries) {
          if (item.seriesId != series.id ||
              item.seriesIndex == null ||
              item.seriesIndex! < anchorIndex) {
            nextEntries.add(item);
            continue;
          }
          final index = item.seriesIndex!;
          oldPhotoPaths.add(item.details.photoPath);
          final nextDate = nextSeries.dateForIndex(index);
          if (nextSeries.endDate != null &&
              nextDate.isAfter(nextSeries.endDate!)) {
            if (firstRemovedIndex == null || index < firstRemovedIndex) {
              firstRemovedIndex = index;
            }
            continue;
          }
          final updatePlanned =
              item.plannedDate != null || item.actualDate == null;
          nextEntries.add(
            item.copyWith(
              petIds: selectedPets,
              plannedDate: updatePlanned ? nextDate : item.plannedDate,
              plannedMinutes: updatePlanned ? minutes : item.plannedMinutes,
              actualDate: item.actualDate != null ? nextDate : item.actualDate,
              actualMinutes: item.actualDate != null
                  ? minutes
                  : item.actualMinutes,
              endMinutes: normalizedEnd,
              details: details,
              remindersEnabled: reminders.enabled,
              reminderMinutesBefore: reminders.minutes,
              updatedAt: now,
            ),
          );
        }
        if (firstRemovedIndex != null) {
          nextSeries = nextSeries.copyWith(nextIndex: firstRemovedIndex);
        }
        oldPhotoPaths.add(series.details.photoPath);
        final seriesList = <CareSeries>[
          for (final item in data.series)
            if (item.id == series.id) nextSeries else item,
        ];
        final updatedData = data.copyWith(
          entries: nextEntries,
          series: seriesList,
        );
        final expanded = _expandSeries(
          updatedData,
          now: now,
          through: _seriesHorizonFor(now, day),
        );
        return _commit(
          accountId,
          expanded.data,
          removedPhotoCandidates: oldPhotoPaths,
        );
      }

      var detached = updated;
      if (entry.seriesId != null) {
        detached = detached.copyWith(seriesId: null, seriesIndex: null);
      }
      if (!repeats) {
        return _commit(
          accountId,
          _replaceEntry(data, detached),
          removedPhotoCandidates: <String?>[entry.details.photoPath],
        );
      }
      final newSeries = CareSeries(
        id: _newSeriesId(),
        petIds: selectedPets,
        type: entry.type,
        recurrence: recurrence,
        intervalDays: interval,
        anchorDate: day,
        anchorIndex: 0,
        // 当前事项已经是第 0 场，后续场次从第 1 场开始生成。
        nextIndex: 1,
        endDate: repeatEnd,
        timeMinutes: minutes,
        endMinutes: normalizedEnd,
        details: details,
        remindersEnabled: reminders.enabled,
        reminderMinutesBefore: reminders.minutes,
        createdAt: now,
        updatedAt: now,
      );
      detached = detached.copyWith(seriesId: newSeries.id, seriesIndex: 0);
      final nextData = data.copyWith(
        entries: <CareEntry>[
          for (final item in data.entries)
            if (item.id == detached.id) detached else item,
        ],
        series: <CareSeries>[
          for (final item in data.series)
            if (item.id == newSeries.id) newSeries else item,
        ],
      );
      final expanded = _expandSeries(
        nextData,
        now: now,
        through: _seriesHorizonFor(now, day),
      );
      return _commit(
        accountId,
        expanded.data,
        removedPhotoCandidates: <String?>[entry.details.photoPath],
      );
    });
  }

  /// 创建副本：复制当前这一场的内容、时间、提醒与关联宠物；仍在重复的日程会
  /// 连同重复规则一起复制成新系列。成功时返回新事项 id。
  Future<String?> duplicateSchedule(String entryId) {
    final accountId = _accountId;
    if (accountId == null) return Future<String?>.value(null);
    return _enqueue(() async {
      final data = await _awaitData(accountId);
      if (data == null || _accountId != accountId) return null;
      final entry = data.entryById(entryId);
      if (entry == null) return null;
      final date = entry.displayDate;
      if (date == null) return null;
      final day = dateOnly(date);
      final now = _now;
      final newEntryId = _newEntryId();
      final existingSeries = data.seriesById(entry.seriesId);
      final series =
          existingSeries != null &&
              existingSeries.active &&
              existingSeries.recurrence.repeats
          ? existingSeries
          : null;

      if (series != null) {
        final newSeries = CareSeries(
          id: _newSeriesId(),
          petIds: entry.petIds,
          type: entry.type,
          recurrence: series.recurrence,
          intervalDays: series.intervalDays,
          anchorDate: day,
          anchorIndex: 0,
          // 副本事项已经是第 0 场，后续场次从第 1 场开始生成。
          nextIndex: 1,
          endDate: series.endDate,
          timeMinutes: entry.displayMinutes,
          endMinutes: entry.endMinutes,
          details: entry.details,
          remindersEnabled: entry.remindersEnabled,
          reminderMinutesBefore: entry.reminderMinutesBefore,
          createdAt: now,
          updatedAt: now,
        );
        final copy = CareEntry(
          id: newEntryId,
          petIds: entry.petIds,
          type: entry.type,
          plannedDate: day,
          plannedMinutes: entry.displayMinutes,
          endMinutes: entry.endMinutes,
          seriesId: newSeries.id,
          seriesIndex: 0,
          details: entry.details,
          remindersEnabled: entry.remindersEnabled,
          reminderMinutesBefore: entry.reminderMinutesBefore,
          quickTypeId: entry.quickTypeId,
          quickTypeLabel: entry.quickTypeLabel,
          createdAt: now,
          updatedAt: now,
        );
        final nextData = data.copyWith(
          entries: <CareEntry>[...data.entries, copy],
          series: <CareSeries>[...data.series, newSeries],
        );
        final expanded = _expandSeries(
          nextData,
          now: now,
          through: _seriesHorizonFor(now, day),
        );
        final saved = await _commit(
          accountId,
          expanded.data,
          removedPhotoCandidates: const <String?>[],
        );
        return saved ? newEntryId : null;
      }

      final copy = CareEntry(
        id: newEntryId,
        petIds: entry.petIds,
        type: entry.type,
        plannedDate: day,
        plannedMinutes: entry.displayMinutes,
        endMinutes: entry.endMinutes,
        details: entry.details,
        remindersEnabled: entry.remindersEnabled,
        reminderMinutesBefore: entry.reminderMinutesBefore,
        quickTypeId: entry.quickTypeId,
        quickTypeLabel: entry.quickTypeLabel,
        createdAt: now,
        updatedAt: now,
      );
      final saved = await _commit(
        accountId,
        data.copyWith(entries: <CareEntry>[...data.entries, copy]),
        removedPhotoCandidates: const <String?>[],
      );
      return saved ? newEntryId : null;
    });
  }

  /// 删除日程：重复日程会连同重复规则和它的所有场次一起删除。
  Future<bool> deleteSchedule(String entryId) {
    final accountId = _accountId;
    if (accountId == null) return Future<bool>.value(false);
    return _enqueue(() async {
      final data = await _awaitData(accountId);
      if (data == null || _accountId != accountId) return false;
      final entry = data.entryById(entryId);
      if (entry == null) return false;
      final series = data.seriesById(entry.seriesId);
      if (series == null || !series.active) {
        return _commit(
          accountId,
          data.copyWith(
            entries: <CareEntry>[
              for (final item in data.entries)
                if (item.id != entry.id) item,
            ],
          ),
          removedPhotoCandidates: <String?>[entry.details.photoPath],
        );
      }
      final removedIds = <String>{entry.id};
      final removedPhotos = <String?>[
        entry.details.photoPath,
        series.details.photoPath,
      ];
      for (final item in data.entries) {
        if (item.seriesId == series.id) {
          removedIds.add(item.id);
          removedPhotos.add(item.details.photoPath);
        }
      }
      return _commit(
        accountId,
        data.copyWith(
          entries: <CareEntry>[
            for (final item in data.entries)
              if (!removedIds.contains(item.id)) item,
          ],
          series: <CareSeries>[
            for (final item in data.series)
              if (item.id != series.id) item,
          ],
        ),
        removedPhotoCandidates: removedPhotos,
      );
    });
  }

  Future<bool> setNeuter({
    required String petId,
    required CareNeuterStatus status,
    DateTime? date,
  }) {
    final accountId = _accountId;
    if (accountId == null) return Future<bool>.value(false);
    return _enqueue(() async {
      final data = await _awaitData(accountId);
      if (data == null || _accountId != accountId) return false;
      final today = dateOnly(_now);
      final nextDate = status == CareNeuterStatus.yes && date != null
          ? dateOnly(date)
          : null;
      if (nextDate != null && nextDate.isAfter(today)) return false;
      final neuters = Map<String, PetNeuterInfo>.of(data.neuters);
      if (status == CareNeuterStatus.unknown) {
        neuters.remove(petId);
      } else {
        neuters[petId] = PetNeuterInfo(status: status, date: nextDate);
      }
      return _commit(
        accountId,
        data.copyWith(neuters: neuters),
        removedPhotoCandidates: const <String?>[],
      );
    });
  }

  /// 删除宠物：清掉只关联它的记录、系列、绝育扩展字段和照片。
  ///
  /// 关联多只宠物的事项只移除这一只的关联，仍留给其他宠物或「家里的小事」。
  Future<bool> purgePet(String petId) {
    final accountId = _accountId;
    if (accountId == null) return Future<bool>.value(false);
    return _enqueue(() async {
      final data = await _awaitData(accountId);
      if (data == null || _accountId != accountId) return false;
      final next = data.copyWith(
        entries: <CareEntry>[
          for (final entry in data.entries)
            if (!entry.petIds.contains(petId))
              entry
            else if (entry.petIds.length > 1)
              entry.copyWith(
                petIds: <String>[
                  for (final id in entry.petIds)
                    if (id != petId) id,
                ],
              ),
        ],
        series: <CareSeries>[
          for (final series in data.series)
            if (!series.petIds.contains(petId))
              series
            else if (series.petIds.length > 1)
              series.copyWith(
                petIds: <String>[
                  for (final id in series.petIds)
                    if (id != petId) id,
                ],
              ),
        ],
        neuters: <String, PetNeuterInfo>{
          for (final item in data.neuters.entries)
            if (item.key != petId) item.key: item.value,
        },
      );
      final committed = await _commit(
        accountId,
        next,
        removedPhotoCandidates: const <String?>[],
      );
      if (committed) {
        await ref
            .read(careArchivePhotoStoreProvider)
            .deletePetDirectory(accountId, petId);
      }
      return committed;
    });
  }

  /// 账号注销：删除本账号的本机照护数据和照片，并重建通知。
  Future<void> purgeAccount(String accountId) async {
    final store = ref.read(careArchiveStoreProvider);
    final photoStore = ref.read(careArchivePhotoStoreProvider);
    await store.deleteAccount(accountId);
    await photoStore.deleteAccountDirectory(accountId);
    if (_accountId == accountId) {
      _generation += 1;
      state = CareArchiveState.readyEmpty;
    }
    await _syncNotifications(accountId, CareArchiveData.empty);
  }

  /// 应用外壳确认登录态之后调用：读出 / 补齐数据并按当前时区重排队列。
  Future<void> resyncNotifications() async {
    final accountId = _accountId;
    if (accountId == null) return;
    final data = await _awaitData(accountId);
    if (data == null || _accountId != accountId) return;
    await _syncNotifications(accountId, data);
  }

  /// 新建一个自定义类型；成功时返回新类型的 id。
  Future<({CareCustomTypeEditResult result, String? id})> addCustomType(
    String rawName,
  ) {
    final accountId = _accountId;
    if (accountId == null) {
      return Future.value((result: CareCustomTypeEditResult.failed, id: null));
    }
    return _enqueue(() async {
      final data = await _awaitData(accountId);
      if (data == null || _accountId != accountId) {
        return (result: CareCustomTypeEditResult.failed, id: null);
      }
      final messages = ref.read(petArchiveCalendarMessagesProvider);
      final name = rawName.trim();
      final validation = _validateCustomTypeName(
        name,
        messages: messages,
        customTypes: data.customTypes,
      );
      if (validation != null) return (result: validation, id: null);
      if (data.customTypes.length >= careQuickCustomTypeLimit) {
        return (result: CareCustomTypeEditResult.limitReached, id: null);
      }
      final id = _newId('ct');
      final saved = await _commit(
        accountId,
        data.copyWith(
          customTypes: <CareCustomType>[
            ...data.customTypes,
            CareCustomType(id: id, name: name),
          ],
        ),
        removedPhotoCandidates: const <String?>[],
      );
      return (
        result: saved
            ? CareCustomTypeEditResult.success
            : CareCustomTypeEditResult.failed,
        id: saved ? id : null,
      );
    });
  }

  /// 重命名自定义类型；引用它的快捷记录同步更新名称快照。
  Future<CareCustomTypeEditResult> renameCustomType(String id, String rawName) {
    final accountId = _accountId;
    if (accountId == null) {
      return Future.value(CareCustomTypeEditResult.failed);
    }
    return _enqueue(() async {
      final data = await _awaitData(accountId);
      if (data == null || _accountId != accountId) {
        return CareCustomTypeEditResult.failed;
      }
      CareCustomType? target;
      for (final type in data.customTypes) {
        if (type.id == id) {
          target = type;
          break;
        }
      }
      if (target == null) return CareCustomTypeEditResult.notFound;
      final messages = ref.read(petArchiveCalendarMessagesProvider);
      final name = rawName.trim();
      final validation = _validateCustomTypeName(
        name,
        messages: messages,
        customTypes: data.customTypes,
        ignoreId: id,
      );
      if (validation != null) return validation;
      if (target.name == name) return CareCustomTypeEditResult.success;
      final saved = await _commit(
        accountId,
        data.copyWith(
          customTypes: <CareCustomType>[
            for (final type in data.customTypes)
              if (type.id == id) type.copyWith(name: name) else type,
          ],
          entries: <CareEntry>[
            for (final entry in data.entries)
              if (entry.quickTypeId == id)
                entry.copyWith(quickTypeLabel: name)
              else
                entry,
          ],
        ),
        removedPhotoCandidates: const <String?>[],
      );
      return saved
          ? CareCustomTypeEditResult.success
          : CareCustomTypeEditResult.failed;
    });
  }

  /// 删除自定义类型；已保存事项保留类型名称快照。
  Future<CareCustomTypeEditResult> deleteCustomType(String id) {
    final accountId = _accountId;
    if (accountId == null) {
      return Future.value(CareCustomTypeEditResult.failed);
    }
    return _enqueue(() async {
      final data = await _awaitData(accountId);
      if (data == null || _accountId != accountId) {
        return CareCustomTypeEditResult.failed;
      }
      final exists = data.customTypes.any((type) => type.id == id);
      if (!exists) return CareCustomTypeEditResult.notFound;
      final saved = await _commit(
        accountId,
        data.copyWith(
          customTypes: <CareCustomType>[
            for (final type in data.customTypes)
              if (type.id != id) type,
          ],
        ),
        removedPhotoCandidates: const <String?>[],
      );
      return saved
          ? CareCustomTypeEditResult.success
          : CareCustomTypeEditResult.failed;
    });
  }

  Future<bool> _commit(
    String accountId,
    CareArchiveData next, {
    required Iterable<String?> removedPhotoCandidates,
  }) async {
    if (_accountId != accountId) return false;
    final photoStore = ref.read(careArchivePhotoStoreProvider);
    try {
      await ref.read(careArchiveStoreProvider).save(accountId, next);
    } on Object {
      return false;
    }
    if (_accountId != accountId) return false;
    state = CareArchiveState(phase: CareArchivePhase.ready, data: next);
    _triggerNotificationSync(accountId, next);
    _cleanupUnreferencedPhotos(photoStore, next, removedPhotoCandidates);
    return true;
  }

  void _cleanupUnreferencedPhotos(
    CareArchivePhotoStore photoStore,
    CareArchiveData data,
    Iterable<String?> candidates,
  ) {
    final referenced = <String>{
      for (final entry in data.entries)
        if (entry.details.photoPath case final path? when path.isNotEmpty) path,
      for (final series in data.series)
        if (series.details.photoPath case final path? when path.isNotEmpty)
          path,
    };
    for (final candidate in candidates.toSet()) {
      if (candidate == null ||
          candidate.isEmpty ||
          referenced.contains(candidate)) {
        continue;
      }
      unawaited(photoStore.deleteFile(candidate));
    }
  }

  void _triggerNotificationSync(String accountId, CareArchiveData data) {
    if (_disposed || _accountId != accountId) return;
    unawaited(_syncNotifications(accountId, data).catchError((Object _) {}));
  }

  Future<void> _syncNotifications(
    String accountId,
    CareArchiveData data,
  ) async {
    if (_disposed) return;
    final scheduler = ref.read(careArchiveNotificationSchedulerProvider);
    final messages = ref.read(petArchiveCalendarMessagesProvider);
    final pets = ref.read(homePageStateProvider).pets;
    await scheduler.sync(
      accountId: accountId,
      data: data,
      pets: pets,
      messages: messages,
    );
  }

  CareArchiveData _replaceEntry(CareArchiveData data, CareEntry next) {
    return data.copyWith(
      entries: <CareEntry>[
        for (final item in data.entries)
          if (item.id == next.id) next else item,
      ],
    );
  }

  String _newEntryId() => _newId('ce');
  String _newSeriesId() => _newId('cs');

  String _newId(String prefix) {
    final stamp = _now.microsecondsSinceEpoch.toRadixString(36);
    return '${prefix}_${stamp}_${_idRandom.nextInt(1 << 32).toRadixString(36)}';
  }

  ({bool enabled, List<int> minutes}) _normalizeReminders(
    bool enabled,
    List<int> minutes,
  ) {
    if (!enabled) return (enabled: false, minutes: const <int>[]);
    final unique = minutes.where((m) => m >= 0).toSet().toList()..sort();
    return (enabled: true, minutes: List<int>.unmodifiable(unique));
  }

  List<String> _normalizePetIds(Iterable<String> petIds) {
    final seen = <String>{};
    for (final raw in petIds) {
      final id = raw.trim();
      if (id.isNotEmpty) seen.add(id);
    }
    return List<String>.unmodifiable(seen);
  }
}

({CareArchiveData data, bool changed}) _expandSeries(
  CareArchiveData data, {
  required DateTime now,
  required DateTime through,
  int maxNewPerSeries = 366,
}) {
  final today = dateOnly(now);
  final horizon = dateOnly(through);
  final entries = List<CareEntry>.of(data.entries);
  final seriesList = List<CareSeries>.of(data.series);
  final existingIds = <String>{for (final entry in entries) entry.id};
  var changed = false;

  for (var index = 0; index < seriesList.length; index++) {
    var series = seriesList[index];
    if (!series.active || !series.recurrence.repeats) continue;
    var next = series.nextIndex;
    var added = 0;
    var scanned = 0;
    while (added < maxNewPerSeries && scanned < 10000) {
      scanned += 1;
      final occurrence = series.dateForIndex(next);
      final end = series.endDate;
      if ((end != null && occurrence.isAfter(end)) ||
          occurrence.isAfter(horizon)) {
        break;
      }
      final occurrenceIndex = next;
      next += 1;
      if (occurrence.isBefore(today)) {
        changed = true;
        continue;
      }
      final id = '${series.id}:$occurrenceIndex';
      if (!existingIds.add(id)) continue;
      entries.add(
        CareEntry(
          id: id,
          petIds: series.petIds,
          type: series.type,
          plannedDate: occurrence,
          plannedMinutes: series.timeMinutes,
          endMinutes: series.endMinutes,
          seriesId: series.id,
          seriesIndex: occurrenceIndex,
          details: series.details,
          remindersEnabled: series.remindersEnabled,
          reminderMinutesBefore: series.reminderMinutesBefore,
          createdAt: now,
          updatedAt: now,
        ),
      );
      added += 1;
      changed = true;
    }
    if (next != series.nextIndex) {
      series = series.copyWith(nextIndex: next, updatedAt: now);
      seriesList[index] = series;
      changed = true;
    }
  }
  if (!changed) return (data: data, changed: false);
  return (
    data: data.copyWith(entries: entries, series: seriesList),
    changed: true,
  );
}

DateTime _defaultSeriesHorizon(DateTime now) =>
    DateTime(now.year, now.month, now.day + 366);

CareCustomTypeEditResult? _validateCustomTypeName(
  String name, {
  required PetArchiveCalendarMessages messages,
  required Iterable<CareCustomType> customTypes,
  String? ignoreId,
}) {
  if (name.isEmpty) return CareCustomTypeEditResult.emptyName;
  if (name.length > careQuickTypeNameMaxLength) {
    return CareCustomTypeEditResult.nameTooLong;
  }
  final normalized = name.toLowerCase();
  final reserved = <String>{
    messages.quickTypeNoneLabel,
    messages.quickTypeDateLabel,
    for (final id in careQuickBuiltinTypeIds) messages.quickTypeOptionLabel(id),
  };
  if (reserved.any((item) => item.trim().toLowerCase() == normalized)) {
    return CareCustomTypeEditResult.duplicateName;
  }
  for (final type in customTypes) {
    if (type.id == ignoreId) continue;
    if (type.name.trim().toLowerCase() == normalized) {
      return CareCustomTypeEditResult.duplicateName;
    }
  }
  return null;
}

/// 新建 / 编辑系列后，即使第一场在一年以后，也至少把它及之后一年内的场次
/// 物化出来，避免「系列已创建但日历上没有任何场次」。
DateTime _seriesHorizonFor(DateTime now, DateTime anchor) {
  final base = _defaultSeriesHorizon(now);
  if (!anchor.isAfter(base)) return base;
  return _defaultSeriesHorizon(anchor);
}
