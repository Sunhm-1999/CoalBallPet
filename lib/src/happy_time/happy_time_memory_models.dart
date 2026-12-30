/// 快乐时光里一条长期保存的回忆的媒体类型。
enum HappyTimeMemoryMediaKind { photo, video }

/// 可被用户选入快乐时光的一条设备素材。
///
/// 只描述“从哪里取得这一刻”和展示所需的封面信息；保存时由
/// [HappyTimeMemoryStore] 复制成本地文件，不依赖这些短期地址继续有效。
final class HappyTimeMemoryMediaSource {
  const HappyTimeMemoryMediaSource({
    required this.sourceId,
    required this.kind,
    required this.capturedAt,
    this.localPath,
    this.assetPath,
    this.remoteUrl,
    this.thumbnailLocalPath,
    this.thumbnailUrl,
    this.thumbnailAssetPath,
    this.durationMs = 0,
    this.deviceName = '',
  });

  /// 来源内部的稳定标识，只用于选择态和清单键，不对外展示。
  final String sourceId;

  final HappyTimeMemoryMediaKind kind;

  /// 原画面的发生时刻，决定保存后的时间流位置。
  final DateTime capturedAt;

  /// 可在本机直接读取的原始图片或视频文件。
  final String? localPath;

  /// 包内演示素材；生产设备素材不用这一项。
  final String? assetPath;

  /// 图片地址或视频地址；保存时下载并落盘。
  final String? remoteUrl;

  /// 视频封面的本地文件。
  final String? thumbnailLocalPath;

  /// 视频封面的网络地址。
  final String? thumbnailUrl;

  /// 视频封面的包内兜底图（仅展示，不当作真实封面落盘）。
  final String? thumbnailAssetPath;

  final int durationMs;

  /// 例如“客厅摄像头”；来源没有设备名时为空。
  final String deviceName;

  bool get hasPlayableVideo =>
      kind == HappyTimeMemoryMediaKind.video &&
      ((localPath?.trim().isNotEmpty ?? false) ||
          (assetPath?.trim().isNotEmpty ?? false) ||
          (remoteUrl?.trim().isNotEmpty ?? false));
}

/// 一条待保存的回忆草稿。
final class HappyTimeMemoryDraft {
  HappyTimeMemoryDraft({
    required this.petId,
    required this.petName,
    required this.petImageAsset,
    required this.caption,
    required List<HappyTimeMemoryMediaSource> media,
  }) : media = List<HappyTimeMemoryMediaSource>.unmodifiable(media);

  final String petId;
  final String petName;

  /// 保存时宠物的本地兜底头像；展示时仍优先取当前宠物资料中的最新头像。
  final String petImageAsset;

  final String caption;
  final List<HappyTimeMemoryMediaSource> media;

  /// 多条图片按最近一次发生时间落位，保证时间流没有“回到过去”的跳变。
  DateTime get occurredAt {
    var latest = media.first.capturedAt;
    for (final item in media.skip(1)) {
      if (item.capturedAt.isAfter(latest)) latest = item.capturedAt;
    }
    return latest;
  }

  String get deviceName {
    for (final item in media) {
      if (item.deviceName.trim().isNotEmpty) return item.deviceName.trim();
    }
    return '';
  }
}

/// 已落盘的一条媒体。
final class HappyTimeMemoryMedia {
  const HappyTimeMemoryMedia({
    required this.id,
    required this.kind,
    required this.localPath,
    this.coverLocalPath = '',
    this.durationMs = 0,
  });

  final String id;
  final HappyTimeMemoryMediaKind kind;

  /// 已解析的本地绝对路径；iOS 容器路径变化时由存储层按相对路径重新解析。
  final String localPath;

  /// 视频专属封面；照片为空。
  final String coverLocalPath;

  final int durationMs;
}

/// 已保存到本机快乐时光的一条私人回忆。
final class HappyTimeMemory {
  HappyTimeMemory({
    required this.id,
    required this.petId,
    required this.petName,
    required this.petImageAsset,
    required this.caption,
    required this.occurredAt,
    required this.savedAt,
    required this.deviceName,
    required List<HappyTimeMemoryMedia> media,
  }) : media = List<HappyTimeMemoryMedia>.unmodifiable(media);

  final String id;
  final String petId;
  final String petName;
  final String petImageAsset;
  final String caption;
  final DateTime occurredAt;
  final DateTime savedAt;
  final String deviceName;
  final List<HappyTimeMemoryMedia> media;

  bool get isVideo =>
      media.length == 1 && media.first.kind == HappyTimeMemoryMediaKind.video;

  /// 只更新展示文案，供“编辑文字”使用。
  HappyTimeMemory copyWithCaption(String value) {
    return HappyTimeMemory(
      id: id,
      petId: petId,
      petName: petName,
      petImageAsset: petImageAsset,
      caption: value,
      occurredAt: occurredAt,
      savedAt: savedAt,
      deviceName: deviceName,
      media: media,
    );
  }
}

/// 时间流里的一条展示数据。
///
/// 它既可以来自本机保存的 [HappyTimeMemory]，也可以来自旧版本已经上传到
/// 服务端的成片视频。旧成片不复制一遍，只以只读方式并入时间流。
final class HappyTimeTimelineEntry {
  HappyTimeTimelineEntry({
    required this.id,
    required this.isLegacy,
    required this.petId,
    required this.petName,
    required this.petImageAsset,
    required this.caption,
    required this.occurredAt,
    required this.deviceName,
    required List<HappyTimeTimelineMedia> media,
    this.petImageUrl,
    this.localMemoryId,
    this.legacyVideoId,
    this.savedAt,
  }) : media = List<HappyTimeTimelineMedia>.unmodifiable(media);

  final String id;
  final bool isLegacy;

  /// 本地回忆的 id；旧版服务端成片为空，不能据此执行删除。
  final String? localMemoryId;

  /// 旧版服务端成片的 id；用于本地保存用户后来补充的配文。
  final String? legacyVideoId;

  final String petId;
  final String petName;
  final String petImageAsset;
  final String? petImageUrl;
  final String caption;
  final DateTime occurredAt;
  final DateTime? savedAt;
  final String deviceName;
  final List<HappyTimeTimelineMedia> media;
}

/// 时间流媒体项。本地文件优先，旧成片才可能只有网络地址。
final class HappyTimeTimelineMedia {
  const HappyTimeTimelineMedia({
    required this.id,
    required this.kind,
    required this.localPath,
    this.assetPath = '',
    this.remoteUrl = '',
    this.coverLocalPath = '',
    this.coverUrl = '',
    this.coverAsset = '',
    this.durationMs = 0,
  });

  final String id;
  final HappyTimeMemoryMediaKind kind;
  final String localPath;
  final String assetPath;
  final String remoteUrl;
  final String coverLocalPath;
  final String coverUrl;
  final String coverAsset;
  final int durationMs;
}

/// 视频时长小标签：`0:15` / `1:02:03`。
String happyTimeDurationLabel(int durationMs) {
  final totalSeconds = durationMs <= 0 ? 0 : durationMs ~/ 1000;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}
