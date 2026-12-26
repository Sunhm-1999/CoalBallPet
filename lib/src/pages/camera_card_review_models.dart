// 存储卡回看 / 云回看页面共享模型。
//
// 两种模式的列表都只展示**真实数据**：
// * 卡回看事件行来自设备直查接口（`device/camera_record_*`）；
// * 云回看事件行包装平台事件存储里的一条真实事件（`device/camera_event_*`）。
// 这里不再保留任何本地演示事件（旧 `localPlaybackEventsFor` 伪随机数据已删除）。

import '../device/camera_event_models.dart';

/// 事件列表通用行模型（卡回看真实事件与云回看真实事件共用）。
abstract interface class PlaybackEventRow {
  String get id;
  DateTime get time;
  String get title;

  /// 抓图地址；为空时渲染占位图。
  String get imageUrl;
}

/// 云回看事件行：包装一条平台事件存储的真实事件。
///
/// 云回看列表此前用本地伪随机演示数据（时间/标题/条数都是算出来的），点一下
/// 只改内存里的高亮、没有任何真实视频可播，表现为「点了没反应」。现在统一走
/// `GET /furball_home/devices/events`（`withCover=true`）：封面用事件抓图，
/// 播放用云存视频短期签名地址。
final class CloudPlaybackEvent implements PlaybackEventRow {
  const CloudPlaybackEvent({required this.event, required this.title});

  /// 平台事件存储中的原始事件（时间、抓图、云存视频都取自它）。
  final CameraEvent event;

  /// 展示标题：优先全能 AI 分析标题，其次命中的关注项名称，最后兜底文案。
  @override
  final String title;

  @override
  String get id => '${event.eventId}';

  @override
  DateTime get time => event.startUtc.toLocal();

  @override
  String get imageUrl => event.imageUrl;

  /// 该事件是否有可播放的云存视频：服务端置位且带访问地址才算可播，
  /// 避免只渲染一个点了没反应的播放键。
  bool get hasVideo {
    final url = event.videoUrl.trim();
    return event.hasVideo && url.isNotEmpty;
  }

  /// 云存视频短期签名地址；不可播时为空串。
  String get videoUrl => hasVideo ? event.videoUrl.trim() : '';
}

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String twoDigits(int value) => value.toString().padLeft(2, '0');
