import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/pet_vaccine_providers.dart';
import 'pet_vaccine_models.dart';

enum PetVaccinePhase { idle, loading, ready, error }

/// 一只宠物的疫苗本状态（按接种时刻倒序）。
final class PetVaccineRecordsState {
  const PetVaccineRecordsState({
    this.phase = PetVaccinePhase.idle,
    this.records = const <PetVaccineRecord>[],
    this.error,
  });

  static const initial = PetVaccineRecordsState();

  final PetVaccinePhase phase;

  /// 全部接种记录，最新在前（`records.first` 就是最近一次）。
  final List<PetVaccineRecord> records;

  final Object? error;

  /// 某一支疫苗的全部接种记录（最新在前）。
  List<PetVaccineRecord> historyFor(String vaccineKey) =>
      List<PetVaccineRecord>.unmodifiable(
        records.where((record) => record.vaccineKey == vaccineKey),
      );

  /// 某一支疫苗最近一次接种；没有记录返回 null。
  PetVaccineRecord? latestFor(String vaccineKey) {
    for (final record in records) {
      if (record.vaccineKey == vaccineKey) return record;
    }
    return null;
  }

  /// 最近一次接种（不限疫苗），护理笔记页顶部状态卡的「上次 X」用它。
  DateTime? get latestGivenAt =>
      records.isEmpty ? null : records.first.givenAtUtc;

  /// 清单里已经打过几针（记录里多出来的历史 key 不计入）。
  int recordedCountOf(Iterable<String> vaccineKeys) {
    final recorded = <String>{for (final record in records) record.vaccineKey};
    var count = 0;
    for (final key in vaccineKeys) {
      if (recorded.contains(key)) count += 1;
    }
    return count;
  }
}

/// 单只宠物的疫苗本（按 petId 分族，避免多宠物串档）。
///
/// 写入口径与护理记录一致：先改本地状态、再落盘，落盘失败回滚到写入前的快照，
/// 不假装成功（AGENTS §38）。
final class PetVaccineRecordsNotifier extends Notifier<PetVaccineRecordsState> {
  PetVaccineRecordsNotifier(this.petId);

  final String petId;
  bool _disposed = false;
  int _generation = 0;

  @override
  PetVaccineRecordsState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
    });
    return PetVaccineRecordsState.initial;
  }

  Future<void> load() async {
    if (petId.isEmpty) return;
    final generation = ++_generation;
    state = PetVaccineRecordsState(
      phase: PetVaccinePhase.loading,
      records: state.records,
    );
    try {
      final loaded = await ref.read(petVaccineRecordStoreProvider).load(petId);
      if (_disposed || generation != _generation) return;
      state = PetVaccineRecordsState(
        phase: PetVaccinePhase.ready,
        records: List<PetVaccineRecord>.unmodifiable(
          loaded.where((record) => record.petId == petId),
        ),
      );
    } on Object catch (error) {
      if (_disposed || generation != _generation) return;
      state = PetVaccineRecordsState(
        phase: PetVaccinePhase.error,
        records: state.records,
        error: error,
      );
    }
  }

  /// 记一次接种；[givenAt] 是用户选的本地时刻（当天记的传「现在」）。
  Future<bool> record({
    required String vaccineKey,
    required DateTime givenAt,
  }) async {
    if (petId.isEmpty || vaccineKey.isEmpty) return false;
    final record = PetVaccineRecord(
      petId: petId,
      vaccineKey: vaccineKey,
      givenAtUtc: givenAt.toUtc(),
    );
    return _write(<PetVaccineRecord>[
      for (final item in state.records)
        if (!item.isSameDose(record)) item,
      record,
    ], () => ref.read(petVaccineRecordStoreProvider).save(record));
  }

  /// 删除一条接种记录（记录弹层里「删除最近一条记录」）。
  Future<bool> remove(PetVaccineRecord record) async {
    if (petId.isEmpty) return false;
    return _write(<PetVaccineRecord>[
      for (final item in state.records)
        if (!item.isSameDose(record)) item,
    ], () => ref.read(petVaccineRecordStoreProvider).remove(record));
  }

  /// 乐观写入：先更新状态，写盘失败把状态回滚到快照。
  Future<bool> _write(
    List<PetVaccineRecord> next,
    Future<void> Function() persist,
  ) async {
    // 用户操作优先于仍在飞的本地恢复，避免旧快照稍后覆盖刚写入的状态。
    _generation += 1;
    final snapshot = state.records;
    next.sort((a, b) => b.givenAtUtc.compareTo(a.givenAtUtc));
    state = PetVaccineRecordsState(
      phase: PetVaccinePhase.ready,
      records: List<PetVaccineRecord>.unmodifiable(next),
    );
    try {
      await persist();
      return true;
    } on Object catch (error) {
      if (_disposed) return false;
      state = PetVaccineRecordsState(
        phase: PetVaccinePhase.error,
        records: snapshot,
        error: error,
      );
      return false;
    }
  }
}
