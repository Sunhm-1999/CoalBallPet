// 毛球摄像机「今日动态」演示数据（临时 mock）。
//
// service_gateway 尚未提供摄像机事件消息接口，这里按
// `html/maoqiuhome_online.html` 中 `.device-detail-layer` 的 camera 配置
// 先行实现 mock：HTML 消息结构为
// `[time, title, detail, avatarType, hasMedia]`，对应本文件的
// `(time, title, detail, avatar)` 记录；所有消息均带媒体缩略图。
//
// 接入真实接口后删除本文件，并改由 Remote repository 提供数据，
// 生产装配不允许回退到本 mock。
//
// 国际化口径（2026-10-08）：演示文案按语言建两份并列常量表（中文表逐字不变），
// 由 [cameraFeedMessagesForDate] 的 `language` 参数选表；`time` / `avatar` /
// `imageUrl` / `videoUrl` 是数据值，任何语言下都不变。

import '../config/app_config.dart';

/// 摄像机今日动态消息：时间、标题、描述、宠物头像类型（dog/cat）、
/// 抓图地址与云回看视频地址（有 videoUrl 时详情页直接播放视频）。
typedef CameraFeedMessage = ({
  String time,
  String title,
  String detail,
  String? avatar,
  String? imageUrl,
  String? videoUrl,
});

/// 今天的消息：与 HTML camera 配置保持一致。
const cameraFeedTodayMessages = <CameraFeedMessage>[
  (
    time: '10:18',
    title: '宠物出现了',
    detail: '',
    avatar: 'dog',
    imageUrl: null,
    videoUrl: _sampleVideoUrl,
  ),
  (
    time: '09:42',
    title: '宠物出现了',
    detail: '',
    avatar: 'cat',
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: '08:26',
    title: '宠物出现了',
    detail: '',
    avatar: 'dog',
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: '07:55',
    title: '宠物出现了',
    detail: '',
    avatar: 'dog',
    imageUrl: null,
    videoUrl: null,
  ),
];

/// 8 月 21 日演示消息（用户要求的演示日）。
const _aug21Messages = <CameraFeedMessage>[
  (
    time: '18:12',
    title: '宠物出现了',
    detail: '',
    avatar: 'dog',
    imageUrl: null,
    videoUrl: _sampleVideoUrl,
  ),
  (
    time: '15:47',
    title: '宠物出现了',
    detail: '',
    avatar: 'cat',
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: '12:03',
    title: '宠物出现了',
    detail: '',
    avatar: 'dog',
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: '09:26',
    title: '宠物出现了',
    detail: '',
    avatar: 'dog',
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: '07:18',
    title: '宠物出现了',
    detail: '',
    avatar: 'dog',
    imageUrl: null,
    videoUrl: null,
  ),
];

/// 演示用云回看视频地址（后续由服务端 `video_url` 下发替换）。
const String cloudPlaybackSampleVideoUrl =
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/'
    'ForBiggerBlazes.mp4';
const String _sampleVideoUrl = cloudPlaybackSampleVideoUrl;

/// 今天的消息的英文展示数据（与 [cameraFeedTodayMessages] 逐项对应）。
const cameraFeedTodayMessagesEn = <CameraFeedMessage>[
  (
    time: '10:18',
    title: 'Pet appeared',
    detail: '',
    avatar: 'dog',
    imageUrl: null,
    videoUrl: _sampleVideoUrl,
  ),
  (
    time: '09:42',
    title: 'Pet appeared',
    detail: '',
    avatar: 'cat',
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: '08:26',
    title: 'Pet appeared',
    detail: '',
    avatar: 'dog',
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: '07:55',
    title: 'Pet appeared',
    detail: '',
    avatar: 'dog',
    imageUrl: null,
    videoUrl: null,
  ),
];

/// 8 月 21 日演示消息的英文展示数据（与 [_aug21Messages] 逐项对应）。
const _aug21MessagesEn = <CameraFeedMessage>[
  (
    time: '18:12',
    title: 'Pet appeared',
    detail: '',
    avatar: 'dog',
    imageUrl: null,
    videoUrl: _sampleVideoUrl,
  ),
  (
    time: '15:47',
    title: 'Pet appeared',
    detail: '',
    avatar: 'cat',
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: '12:03',
    title: 'Pet appeared',
    detail: '',
    avatar: 'dog',
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: '09:26',
    title: 'Pet appeared',
    detail: '',
    avatar: 'dog',
    imageUrl: null,
    videoUrl: null,
  ),
  (
    time: '07:18',
    title: 'Pet appeared',
    detail: '',
    avatar: 'dog',
    imageUrl: null,
    videoUrl: null,
  ),
];

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// 返回某一天摄像机的「今日动态」消息；无数据时返回空列表（走空态）。
///
/// [language] 只影响演示文案；`time` / `avatar` / 链接等数据值不变。
List<CameraFeedMessage> cameraFeedMessagesForDate(
  DateTime day, {
  AppLanguage language = AppLanguage.chinese,
}) {
  final en = language == AppLanguage.english;
  final date = _dateOnly(day);
  if (date == _dateOnly(DateTime.now())) {
    return en ? cameraFeedTodayMessagesEn : cameraFeedTodayMessages;
  }
  if (date.month == 8 && date.day == 21) {
    return en ? _aug21MessagesEn : _aug21Messages;
  }
  return const [];
}

/// 该日期是否已有动态（mock 演示日即使落在未来也保持日历可选）。
bool cameraFeedHasMessages(DateTime day) =>
    cameraFeedMessagesForDate(day).isNotEmpty;
