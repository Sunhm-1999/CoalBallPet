import '../config/app_config.dart';

/// 实时音视频（WebRTC 共享画面 / 通话状态 / 房间提示）的用户可见文案。
///
/// 与其余目录同构：按语言切分，全部文案集中在此，页面不散落硬编码（AGENTS §27）。
final class WebRtcMessageCatalog {
  const WebRtcMessageCatalog(this.language);

  const WebRtcMessageCatalog.chinese() : language = AppLanguage.chinese;

  const WebRtcMessageCatalog.english() : language = AppLanguage.english;

  final AppLanguage language;
}
