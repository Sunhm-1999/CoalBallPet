import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/health_record_providers.dart';
import 'health_record_models.dart';
import 'health_record_store.dart';

/// 一只宠物的「记数据」本机状态：四项各自一组记录（按发生时刻倒序）。
///
/// [loading] 只在首次从 `shared_preferences` 恢复时为 true；详情页据此决定
/// 先显示进度骨架还是直接显示今天的记录。
final class HealthRecordState {
  const HealthRecordState({
    this.entries = const <HealthRecordKind, List<HealthRecordEntry>>{},
    this.loading = false,
  });

  final Map<HealthRecordKind, List<HealthRecordEntry>> entries;
  final bool loading;

  List<HealthRecordEntry> entriesOf(HealthRecordKind kind) =>
      entries[kind] ?? const <HealthRecordEntry>[];
}

/// 「记数据」的唯一状态：按**宠物**分档。
///
/// 与「每日必做」的区别：这里不连服务端、不参与毛球奖励结算，只把用户手动记的
/// 数值留在本机；记录成功没有任何弹窗 / 飞行动画，详情页的进度与列表直接刷新。
///
/// 分档键就是 `petId`（[healthRecordStateProvider] 的 family 参数）：换宠物时
/// 自动换成另一份记录，互不串档。
final class HealthRecordNotifier extends Notifier<HealthRecordState> {
  HealthRecordNotifier(this.petId);

  final String petId;

  bool _disposed = false;

  /// 落盘串行队列：两次快速记录不能出现「后写的先落盘、先写的后覆盖」，
  /// 否则本地缓存会少一笔。Store 在 build 时取一次，`dispose` 之后不再碰 `ref`。
  late final HealthRecordStore _store;
  Future<void> _writeQueue = Future<void>.value();

  @override
  HealthRecordState build() {
    ref.onDispose(() => _disposed = true);
    _store = ref.read(healthRecordStoreProvider);
    if (petId.isEmpty) return const HealthRecordState();
    // prefs 后置（§7.1）：首帧先给空态，本地缓存到达后原位写回；记录页不会
    // 因为等 prefs 而白屏。
    unawaited(_restore());
    return const HealthRecordState(loading: true);
  }

  Future<void> _restore() async {
    final loaded = await _store.load(petId);
    if (_disposed) return;
    // 恢复期间用户可能已经记了一笔（例如缓存读得慢）：把两边合并、按去重键去掉
    // 重复项，不能让恢复把刚记的那一笔覆盖掉。
    final merged = <HealthRecordKind, List<HealthRecordEntry>>{};
    for (final kind in HealthRecordKind.values) {
      final seen = <String>{};
      final items = <HealthRecordEntry>[];
      for (final entry in <HealthRecordEntry>[
        ...loaded[kind] ?? const <HealthRecordEntry>[],
        ...state.entriesOf(kind),
      ]) {
        if (!seen.add(entry.id)) continue;
        items.add(entry);
      }
      if (items.isEmpty) continue;
      items.sort((a, b) => b.at.compareTo(a.at));
      merged[kind] = List<HealthRecordEntry>.unmodifiable(items);
    }
    state = HealthRecordState(
      entries: Map<HealthRecordKind, List<HealthRecordEntry>>.unmodifiable(
        merged,
      ),
    );
  }

  /// 记下一笔（[amount] 已经是展示单位：步 / 克 / 毫升 / 小时）。
  ///
  /// 不设上限以外的业务限制：今天已经超过目标也可以继续记（进度条按 100% 显示，
  /// 今日合计仍报真实值）。落盘异步进行，失败不阻断 UI。
  void add(HealthRecordKind kind, double amount) {
    if (!amount.isFinite || amount <= 0) return;
    final now = ref.read(healthRecordClockProvider)();
    final entry = HealthRecordEntry(amount: amount, at: now);
    final merged = <HealthRecordKind, List<HealthRecordEntry>>{
      ...state.entries,
    };
    final items = <HealthRecordEntry>[...state.entriesOf(kind), entry]
      ..sort((a, b) => b.at.compareTo(a.at));
    merged[kind] = List<HealthRecordEntry>.unmodifiable(items);
    state = HealthRecordState(
      entries: Map<HealthRecordKind, List<HealthRecordEntry>>.unmodifiable(
        merged,
      ),
    );
    unawaited(_persist());
  }

  Future<void> _persist() {
    final snapshot = state.entries;
    _writeQueue = _writeQueue.then(
      (_) => _store.save(petId, snapshot),
      onError: (Object _) {},
    );
    return _writeQueue;
  }
}
