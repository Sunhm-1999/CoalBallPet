import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import 'pet_care_models.dart';

enum PetCareRecordsPhase { idle, loading, ready, error }

final class PetCareRecordsState {
  const PetCareRecordsState({
    this.phase = PetCareRecordsPhase.idle,
    this.records = const <String, PetCareRecord>{},
    this.histories = const <String, List<PetCareRecord>>{},
    this.error,
  });

  static const initial = PetCareRecordsState();

  final PetCareRecordsPhase phase;
  final Map<String, PetCareRecord> records;
  final Map<String, List<PetCareRecord>> histories;
  final Object? error;

  PetCareRecord? recordFor(String petId, PetCareKind kind) =>
      records[_recordKey(petId, kind)];

  /// 按时间倒序返回某只宠物某项护理的完整记录。
  List<PetCareRecord> historyFor(String petId, PetCareKind kind) =>
      histories[_recordKey(petId, kind)] ?? const <PetCareRecord>[];

  /// 某只宠物**所有护理项**的历史记录（按 [PetCareKind.values] 顺序拼接）。
  ///
  /// 手动记录日历要按天标出「这一天记过哪几项护理」，跨项目取的正是这一份；
  /// 单项历史仍走 [historyFor]（如洗澡记录页、护理详情 hero）。
  List<PetCareRecord> allHistoryFor(String petId) =>
      List<PetCareRecord>.unmodifiable(<PetCareRecord>[
        for (final kind in PetCareKind.values) ...historyFor(petId, kind),
      ]);
}

final class PetCareRecordsNotifier extends Notifier<PetCareRecordsState> {
  int _generation = 0;
  bool _disposed = false;

  @override
  PetCareRecordsState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
    });
    return PetCareRecordsState.initial;
  }

  Future<void> load(String petId) async {
    if (petId.isEmpty) return;
    final generation = ++_generation;
    state = PetCareRecordsState(
      phase: PetCareRecordsPhase.loading,
      records: state.records,
      histories: state.histories,
    );
    try {
      final loaded = await ref.read(petCareRecordStoreProvider)!.load(petId);
      if (_disposed || generation != _generation) return;
      final next = Map<String, PetCareRecord>.of(state.records);
      final nextHistories = Map<String, List<PetCareRecord>>.of(
        state.histories,
      );
      for (final kind in PetCareKind.values) {
        next.remove(_recordKey(petId, kind));
        nextHistories.remove(_recordKey(petId, kind));
      }
      final grouped = <PetCareKind, List<PetCareRecord>>{};
      for (final record in loaded) {
        if (record.petId != petId) continue;
        grouped.putIfAbsent(record.kind, () => <PetCareRecord>[]).add(record);
      }
      for (final entry in grouped.entries) {
        final history = _sortedHistory(entry.value);
        final key = _recordKey(petId, entry.key);
        nextHistories[key] = history;
        next[key] = history.first;
      }
      state = PetCareRecordsState(
        phase: PetCareRecordsPhase.ready,
        records: Map<String, PetCareRecord>.unmodifiable(next),
        histories: Map<String, List<PetCareRecord>>.unmodifiable(nextHistories),
      );
    } on Object catch (error) {
      if (_disposed || generation != _generation) return;
      state = PetCareRecordsState(
        phase: PetCareRecordsPhase.error,
        records: state.records,
        histories: state.histories,
        error: error,
      );
    }
  }

  Future<bool> record({
    required String petId,
    required PetCareKind kind,
    required DateTime occurredAt,
    required PetCareRecordSource source,
    String storeName = '',
    int? rating,
    String note = '',
  }) async {
    if (petId.isEmpty || _disposed) return false;
    // 用户主动记录优先于仍在飞的本地恢复，避免旧快照稍后覆盖刚写入的时间。
    final generation = ++_generation;
    final entry = PetCareRecord(
      petId: petId,
      kind: kind,
      occurredAtUtc: occurredAt.toUtc(),
      source: source,
      storeName: storeName,
      rating: rating,
      note: note,
    );
    try {
      await ref.read(petCareRecordStoreProvider)!.save(entry);
      if (_disposed || generation != _generation) return false;
      final next = Map<String, PetCareRecord>.of(state.records)
        ..[_recordKey(petId, kind)] = entry;
      final nextHistories = Map<String, List<PetCareRecord>>.of(
        state.histories,
      );
      nextHistories[_recordKey(petId, kind)] = _upsertHistory(
        state.historyFor(petId, kind),
        entry,
      );
      state = PetCareRecordsState(
        phase: PetCareRecordsPhase.ready,
        records: Map<String, PetCareRecord>.unmodifiable(next),
        histories: Map<String, List<PetCareRecord>>.unmodifiable(nextHistories),
      );
      return true;
    } on Object catch (error) {
      if (_disposed || generation != _generation) return false;
      state = PetCareRecordsState(
        phase: PetCareRecordsPhase.error,
        records: state.records,
        histories: state.histories,
        error: error,
      );
      return false;
    }
  }

  /// 给最近一次记录补一条体验评价（洗澡专用）。
  ///
  /// 没有已存在的记录、或记录类型不是 [PetCareKind.bath] 时不做任何事：
  /// 评价永远挂在真实发生过的那次服务上，不会凭空造一条记录。
  Future<void> rate({
    required String petId,
    required int rating,
    String note = '',
  }) async {
    if (petId.isEmpty) return;
    final existing = state.recordFor(petId, PetCareKind.bath);
    if (existing == null) return;
    final normalized = rating.clamp(1, 5);
    final entry = existing.copyWith(rating: normalized, note: note);
    final recordKey = _recordKey(petId, PetCareKind.bath);
    _generation += 1;
    final next = Map<String, PetCareRecord>.of(state.records)
      ..[recordKey] = entry;
    final nextHistories = Map<String, List<PetCareRecord>>.of(state.histories)
      ..[recordKey] = _upsertHistory(
        state.historyFor(petId, PetCareKind.bath),
        entry,
      );
    state = PetCareRecordsState(
      phase: PetCareRecordsPhase.ready,
      records: Map<String, PetCareRecord>.unmodifiable(next),
      histories: Map<String, List<PetCareRecord>>.unmodifiable(nextHistories),
    );
    try {
      await ref.read(petCareRecordStoreProvider)!.save(entry);
    } on Object catch (error) {
      state = PetCareRecordsState(
        phase: PetCareRecordsPhase.error,
        records: state.records,
        histories: state.histories,
        error: error,
      );
    }
  }
}

String _recordKey(String petId, PetCareKind kind) => '$petId:${kind.name}';

List<PetCareRecord> _sortedHistory(Iterable<PetCareRecord> records) {
  final sorted = List<PetCareRecord>.of(records)
    ..sort((a, b) => b.occurredAtUtc.compareTo(a.occurredAtUtc));
  return List<PetCareRecord>.unmodifiable(sorted);
}

List<PetCareRecord> _upsertHistory(
  Iterable<PetCareRecord> records,
  PetCareRecord entry,
) {
  final next = List<PetCareRecord>.of(records)
    ..removeWhere(
      (item) =>
          item.kind == entry.kind &&
          item.occurredAtUtc.isAtSameMomentAs(entry.occurredAtUtc),
    )
    ..add(entry);
  return _sortedHistory(next);
}
