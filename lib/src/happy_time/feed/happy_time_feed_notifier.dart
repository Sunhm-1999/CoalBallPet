import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../happy_time_memory_models.dart';
import 'happy_time_feed_models.dart';
import 'happy_time_feed_repository.dart';

/// 当前快乐时光详情页的占位数据源；真实接口接入后覆盖这个 Provider。
final happyTimeFeedRepositoryProvider = Provider<HappyTimeFeedRepository>(
  (ref) => MockHappyTimeFeedRepository(),
);

/// 快乐时光详情页的异步状态；发布、编辑和删除先后都先走同一个数据源。
final happyTimeFeedProvider =
    AsyncNotifierProvider<HappyTimeFeedNotifier, HappyTimeFeed>(
      HappyTimeFeedNotifier.new,
    );

final class HappyTimeFeedNotifier extends AsyncNotifier<HappyTimeFeed> {
  HappyTimeFeedRepository get _repository =>
      ref.read(happyTimeFeedRepositoryProvider);

  @override
  Future<HappyTimeFeed> build() {
    return ref.watch(happyTimeFeedRepositoryProvider).fetchFeed();
  }

  Future<void> refresh() async {
    final next = await _repository.fetchFeed();
    state = AsyncData(next);
  }

  Future<void> publishText({
    required String petId,
    required String caption,
  }) async {
    final next = await _repository.publishText(petId: petId, caption: caption);
    state = AsyncData(next);
  }

  Future<void> publishMedia(HappyTimeMemoryDraft draft) async {
    final next = await _repository.publishMedia(draft);
    state = AsyncData(next);
  }

  Future<bool> updateCaption({
    required String entryId,
    required String caption,
  }) async {
    final next = await _repository.updateCaption(
      entryId: entryId,
      caption: caption,
    );
    if (next == null) return false;
    state = AsyncData(next);
    return true;
  }

  Future<bool> deleteEntry(String entryId) async {
    final next = await _repository.deleteEntry(entryId);
    if (next == null) return false;
    state = AsyncData(next);
    return true;
  }
}
