import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/infrastructure_providers.dart'
    show sessionStoreProvider;
import 'happy_time_memory_models.dart';
import 'happy_time_memory_store.dart';

/// 快乐时光本机长期存储。
final happyTimeMemoryStoreProvider = Provider.autoDispose<HappyTimeMemoryStore>(
  (ref) {
    final sessionStore = ref.watch(sessionStoreProvider);
    return HappyTimeMemoryStore(
      // 私人回忆按账号隔离：同一台设备切换账号时不会看到上一账号的内容。
      // 真实用户 userId 是服务端规范 UUID；非字符仍做一次保守清洗，避免路径
      // 拼接问题。匿名兜底只在没有会话的预览/异常态出现。
      userScopeProvider: () async {
        try {
          return (await sessionStore.read())?.userId;
        } on Object {
          return null;
        }
      },
    );
  },
);

/// 本机已保存的快乐时光回忆；保存、改文字、删除后原地更新状态。
final happyTimeMemoriesProvider =
    AsyncNotifierProvider.autoDispose<
      HappyTimeMemoriesNotifier,
      List<HappyTimeMemory>
    >(HappyTimeMemoriesNotifier.new);

/// 旧版只读成片后来补写的配文；与时间流里服务端下发的旧标题合并展示。
final happyTimeLegacyCaptionsProvider =
    FutureProvider.autoDispose<Map<String, String>>((ref) async {
      final store = ref.watch(happyTimeMemoryStoreProvider);
      await store.load();
      if (store.loadFailed) {
        throw StateError('Happy Time memory index could not be read.');
      }
      return store.legacyCaptions;
    });

final class HappyTimeMemoriesNotifier
    extends AsyncNotifier<List<HappyTimeMemory>> {
  HappyTimeMemoryStore get _store => ref.read(happyTimeMemoryStoreProvider);

  @override
  Future<List<HappyTimeMemory>> build() async {
    final store = ref.watch(happyTimeMemoryStoreProvider);
    final entries = await store.load();
    if (store.loadFailed) {
      throw StateError('Happy Time memory index could not be read.');
    }
    return _sorted(entries);
  }

  Future<HappyTimeMemory?> save(HappyTimeMemoryDraft draft) async {
    final saved = await _store.save(draft);
    if (saved == null) return null;
    state = AsyncData(_sorted(await _store.load()));
    return saved;
  }

  Future<bool> updateCaption(String id, String caption) async {
    final updated = await _store.updateCaption(id, caption);
    if (!updated) return false;
    state = AsyncData(_sorted(await _store.load()));
    return true;
  }

  Future<bool> delete(String id) async {
    final deleted = await _store.delete(id);
    if (!deleted) return false;
    state = AsyncData(_sorted(await _store.load()));
    return true;
  }

  Future<void> refresh() async {
    final entries = await _store.load();
    state = AsyncData(_sorted(entries));
  }

  List<HappyTimeMemory> _sorted(List<HappyTimeMemory> source) {
    final entries = List<HappyTimeMemory>.of(source)
      ..sort((a, b) {
        final byOccurrence = b.occurredAt.compareTo(a.occurredAt);
        if (byOccurrence != 0) return byOccurrence;
        return b.savedAt.compareTo(a.savedAt);
      });
    return List<HappyTimeMemory>.unmodifiable(entries);
  }
}
