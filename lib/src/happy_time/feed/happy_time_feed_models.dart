import '../happy_time_memory_models.dart';
import '../happy_time_models.dart';

/// 快乐时光详情页的一张图片。远端正式接口接入前，占位数据使用包内素材。
final class HappyTimeFeedImage {
  const HappyTimeFeedImage({this.assetPath, this.url, this.localPath});

  final String? assetPath;
  final String? url;
  final String? localPath;
}

/// 快乐时光详情页的完整展示快照。
///
/// 页面只依赖这份展示数据，不关心它来自占位实现还是后续的真实接口。
final class HappyTimeFeed {
  HappyTimeFeed({
    required this.cover,
    required List<HappyTimePetOption> pets,
    required List<HappyTimeTimelineEntry> entries,
  }) : pets = List<HappyTimePetOption>.unmodifiable(pets),
       entries = List<HappyTimeTimelineEntry>.unmodifiable(entries);

  final HappyTimeFeedImage? cover;
  final List<HappyTimePetOption> pets;
  final List<HappyTimeTimelineEntry> entries;
}
