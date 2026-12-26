/// 快乐时光二级页状态枚举。
enum HappyTimeVideoStatus { completed, generating }

/// 宠物切换/归属选项（来自首页当前家庭宠物）。
final class HappyTimePetOption {
  const HappyTimePetOption({
    required this.id,
    required this.name,
    required this.imageAsset,
    this.imageUrl,
  });

  final String id;
  final String name;

  /// 本地头像素材（头像缺失时的兜底）。
  final String imageAsset;

  /// 服务端头像地址（优先展示）。
  final String? imageUrl;
}

/// 云回看素材候选：只在“添加回忆”的选择页展示，素材本身最多保留 7 天。
final class HappyTimeMaterialClip {
  const HappyTimeMaterialClip({
    required this.id,
    required this.title,
    required this.meta,
    required this.duration,
    required this.imageAsset,
    this.imageUrl,
    this.capturedAt,
    this.videoUrl,
    this.localThumbnailPath,
    this.durationMs = 0,
    this.deviceName = '',
  });

  final String id;
  final String title;

  /// 例如「今天 14:38 · 客厅摄像头」。
  final String meta;

  /// 例如「12 秒」。
  final String duration;
  final String imageAsset;
  final String? imageUrl;

  /// 素材抓拍时间；日历与时间流排序使用。
  final DateTime? capturedAt;

  /// 素材视频地址（可能是短期签名地址，也可能已经是本地路径）。
  final String? videoUrl;

  /// 原生首帧 JPEG 本地缓存路径（如存在）。
  final String? localThumbnailPath;

  /// 素材真实时长（毫秒）；历史数据可能为 0。
  final int durationMs;

  /// 采集该素材的设备名称，例如「客厅摄像头」。
  final String deviceName;

  HappyTimeMaterialClip copyWith({
    String? imageUrl,
    String? localThumbnailPath,
  }) {
    return HappyTimeMaterialClip(
      id: id,
      title: title,
      meta: meta,
      duration: duration,
      imageAsset: imageAsset,
      imageUrl: imageUrl ?? this.imageUrl,
      capturedAt: capturedAt,
      videoUrl: videoUrl,
      localThumbnailPath: localThumbnailPath ?? this.localThumbnailPath,
      durationMs: durationMs,
      deviceName: deviceName,
    );
  }
}

/// 旧版本已经上传到服务端的成片；只读并入新时间流。
final class HappyTimeVideoFile {
  const HappyTimeVideoFile({
    required this.id,
    required this.title,
    required this.meta,
    required this.status,
    required this.imageAsset,
    this.duration = '0 秒',
    this.imageUrl,
    this.createdAt,
    this.videoUrl,
    this.localThumbnailPath,
    this.durationMs = 0,
  });

  final String id;
  final String title;

  /// 例如「今天 08:20 · 15 秒」。
  final String meta;
  final HappyTimeVideoStatus status;
  final String imageAsset;

  /// 时长展示文案，例如「15 秒」。
  final String duration;
  final String? imageUrl;

  /// 旧版成片创建时间；用于并入时间流排序。
  final DateTime? createdAt;

  /// 旧成片的服务端播放地址（可能需要带会话鉴权头）。
  final String? videoUrl;

  /// 旧版首帧 JPEG 路径（若历史数据存在）。
  final String? localThumbnailPath;

  /// 成品时长（毫秒）；旧记录可能为 0。
  final int durationMs;

  HappyTimeVideoFile copyWith({String? imageUrl, String? localThumbnailPath}) {
    return HappyTimeVideoFile(
      id: id,
      title: title,
      meta: meta,
      status: status,
      imageAsset: imageAsset,
      duration: duration,
      imageUrl: imageUrl ?? this.imageUrl,
      createdAt: createdAt,
      videoUrl: videoUrl,
      localThumbnailPath: localThumbnailPath ?? this.localThumbnailPath,
      durationMs: durationMs,
    );
  }
}

/// 快乐时光数据源返回：云回看素材 + 旧版成片。
final class HappyTimeLibrary {
  const HappyTimeLibrary({
    required this.materials,
    required this.videos,
    this.materialsFailed = false,
    this.videosFailed = false,
  });

  final List<HappyTimeMaterialClip> materials;
  final List<HappyTimeVideoFile> videos;

  /// 素材/旧成片是否独立加载失败；失败不影响另一侧成功数据。
  final bool materialsFailed;
  final bool videosFailed;
}

/// 只比较本地日期（年月日），忽略时刻。
bool happyTimeSameDay(DateTime? a, DateTime b) =>
    a != null && a.year == b.year && a.month == b.month && a.day == b.day;
