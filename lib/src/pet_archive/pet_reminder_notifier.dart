import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/infrastructure_providers.dart';
import '../app/providers/pet_archive_providers.dart';
import '../pet_care/pet_care_models.dart';
import 'pet_reminder_models.dart';

enum PetReminderPhase { idle, loading, ready, error }

final class PetReminderState {
  const PetReminderState({
    this.phase = PetReminderPhase.idle,
    this.reminders = const <PetReminder>[],
    this.error,
  });

  static const initial = PetReminderState();

  final PetReminderPhase phase;
  final List<PetReminder> reminders;
  final Object? error;

  /// 「陪他成长」待办提醒的合计口径（已按时间排序）。
  ///
  /// 页面按分类消费的是 [pinnedOfGroup]；本 getter 保留整体口径，用于
  /// 「这只宠物还有没有待办提醒」这类整体判断。
  List<PetReminder> get pinned {
    final items = reminders.where((item) => item.showsOnTaskCenter).toList()
      ..sort(compareMemoReminders);
    return List<PetReminder>.unmodifiable(items);
  }

  /// 某个提醒分组在「备忘录」上的那张纸：**没打勾**的待办在前，**今天打过勾**的
  /// 在后（打勾不立刻消失，留一行勾到今天结束）。
  ///
  /// 「陪他成长」页当前只让动作学习消费课程类提醒；护理类提醒仍保留在档案
  /// 提醒日历中，不由本页日常护理分类展示。
  List<PetReminder> memoOfGroup(PetReminderGroup group, DateTime now) {
    final pending = <PetReminder>[];
    final ticked = <PetReminder>[];
    for (final item in reminders) {
      if (item.kind.group != group) continue;
      if (item.showsOnTaskCenter) {
        pending.add(item);
      } else if (item.pinned && item.isTickedOn(now)) {
        ticked.add(item);
      }
    }
    pending.sort(compareMemoReminders);
    ticked.sort(compareMemoReminders);
    return List<PetReminder>.unmodifiable(<PetReminder>[...pending, ...ticked]);
  }

  /// 「日常护理」护理项卡片上的预约信息：护理类**未办**提醒按护理项归位
  /// （映射见 [careCardKindOfReminder]），同一护理项只留**最早到期**的一条
  /// ——卡片上只有一个位置放一行预约信息。
  ///
  /// 用户口径 2026-09-18：备忘录那张纸不做，提醒改挂到护理项卡片上；
  /// 疫苗 / 体检 / 手写待办在护理项里没有对应卡片，不进这张表。
  Map<PetCareKind, PetReminder> careCardBookings() {
    final ordered = reminders.where((item) => item.showsOnTaskCenter).toList()
      ..sort(comparePetReminders);
    final result = <PetCareKind, PetReminder>{};
    for (final item in ordered) {
      final kind = careCardKindOfReminder(item);
      if (kind == null) continue;
      result.putIfAbsent(kind, () => item);
    }
    return Map<PetCareKind, PetReminder>.unmodifiable(result);
  }

  /// 某一天（自然日）的提醒，含已完成（日历留痕），不含已取消。
  List<PetReminder> onDay(DateTime day) {
    final items =
        reminders
            .where(
              (item) =>
                  item.status != PetReminderStatus.cancelled &&
                  item.isOnCalendarDay(day),
            )
            .toList()
          ..sort(comparePetReminders);
    return List<PetReminder>.unmodifiable(items);
  }

  /// 有提醒（未取消）的自然日集合，供日历打点。
  Set<int> get markedDayKeys => <int>{
    for (final item in reminders)
      if (item.status != PetReminderStatus.cancelled) _dayKey(item.scheduledAt),
  };

  bool isMarked(DateTime day) => markedDayKeys.contains(_dayKey(day.toLocal()));

  PetReminder? byId(String reminderId) {
    for (final item in reminders) {
      if (item.reminderId == reminderId) return item;
    }
    return null;
  }
}

int _dayKey(DateTime day) => day.year * 10000 + day.month * 100 + day.day;

/// 单只宠物的提醒清单。
///
/// 与 `PetLearningNotifier` 同族：按 `petId` 分族，避免多宠物串档；
/// 写入采用「先改本地状态、再落盘」的乐观口径，落盘失败回滚到写入前的快照，
/// 不假装成功（AGENTS §38）。
final class PetReminderNotifier extends Notifier<PetReminderState> {
  PetReminderNotifier(this.petId);

  final String petId;
  bool _disposed = false;
  int _generation = 0;

  @override
  PetReminderState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
    });
    return PetReminderState.initial;
  }

  Future<void> load() async {
    if (petId.isEmpty) return;
    final generation = ++_generation;
    state = PetReminderState(
      phase: PetReminderPhase.loading,
      reminders: state.reminders,
    );
    try {
      final loaded = await ref.read(petReminderStoreProvider).load(petId);
      if (_disposed || generation != _generation) return;
      state = PetReminderState(
        phase: PetReminderPhase.ready,
        reminders: List<PetReminder>.unmodifiable(
          loaded.where((item) => item.petId == petId),
        ),
      );
    } on Object catch (error) {
      if (_disposed || generation != _generation) return;
      state = PetReminderState(
        phase: PetReminderPhase.error,
        reminders: state.reminders,
        error: error,
      );
    }
  }

  /// 排一条提醒：同一业务实体重复排期时**覆盖**原提醒（幂等键见
  /// [reminderIdFor]），并把状态复位回 [PetReminderStatus.pending]。
  Future<bool> schedule({
    required PetReminderKind kind,
    required DateTime scheduledAt,
    String subject = '',
    String storeName = '',
    bool pinned = true,
    int nowMs = 0,
  }) {
    if (petId.isEmpty) return Future<bool>.value(false);
    final previous = state.byId(
      reminderIdFor(petId: petId, kind: kind, subject: subject),
    );
    return _write(
      PetReminder(
        reminderId: reminderIdFor(petId: petId, kind: kind, subject: subject),
        petId: petId,
        kind: kind,
        scheduledAt: scheduledAt,
        subject: subject,
        storeName: storeName.isEmpty ? (previous?.storeName ?? '') : storeName,
        // 改期不该丢掉自己写过的标题与手动置顶。
        title: previous?.title ?? '',
        pinned: pinned,
        status: PetReminderStatus.pending,
        pinnedAtMs: previous?.pinnedAtMs ?? 0,
        // 首次排期记下创建时刻用于稳定排序；改期时保留原创建时刻。
        createdAtMs: switch (previous?.createdAtMs) {
          final int value when value > 0 => value,
          _ => nowMs,
        },
      ),
    );
  }

  /// 切换置顶：只影响「陪他成长」页是否展示，不改提醒本身。
  Future<bool> setPinned(PetReminder reminder, {required bool pinned}) {
    if (reminder.pinned == pinned) return Future<bool>.value(true);
    return _write(reminder.copyWith(pinned: pinned));
  }

  /// 整条改写（备忘录编辑弹层的「编辑」、行内「置顶 / 取消置顶」都走这里）。
  ///
  /// 与 [schedule] 的区别：这里不重算幂等键、不动创建时刻，调用方把要改的字段
  /// 在 [PetReminder] 上改好后整体交进来。
  Future<bool> update(PetReminder reminder) => _write(reminder);

  /// 打勾（去洗过 / 上过课 / 打过针）：记下打勾时刻，这一条当天仍留在备忘录上
  /// 显示为已勾，第二天才落下去。
  Future<bool> complete(PetReminder reminder) {
    final now = ref.read(appClockProvider)();
    return _write(
      reminder.copyWith(
        status: PetReminderStatus.done,
        doneAtMs: now.millisecondsSinceEpoch,
      ),
    );
  }

  /// 取消提醒（不再提醒）；记录保留在日历留痕里，不参与置顶。
  Future<bool> cancel(PetReminder reminder) =>
      _write(reminder.copyWith(status: PetReminderStatus.cancelled));

  Future<bool> _write(PetReminder reminder) async {
    // 用户操作优先于仍在飞的本地恢复，避免旧快照稍后覆盖刚写入的状态。
    _generation += 1;
    final snapshot = state.reminders;
    final next = <PetReminder>[
      for (final item in snapshot)
        if (item.reminderId != reminder.reminderId) item,
      reminder,
    ]..sort(comparePetReminders);
    state = PetReminderState(
      phase: PetReminderPhase.ready,
      reminders: List<PetReminder>.unmodifiable(next),
    );
    try {
      await ref.read(petReminderStoreProvider).save(reminder);
      return true;
    } on Object catch (error) {
      if (_disposed) return false;
      state = PetReminderState(
        phase: PetReminderPhase.error,
        reminders: snapshot,
        error: error,
      );
      return false;
    }
  }
}
