import '../config/app_config.dart';

/// 全局头像设置流程的文案。
///
/// 只收流程自己的操作与状态文案；选图权限、业务保存失败等仍由原有目录负责。
final class AvatarMessageCatalog {
  const AvatarMessageCatalog(this.language);

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  String get sourceTitle => _english ? 'Set profile photo' : '设置头像';
  String get sourceSubtitle => _english
      ? 'Choose a photo, then frame it inside the avatar area.'
      : '选择一张照片，再调整到头像框内。';
  String get albumAction => _english ? 'Choose from album' : '从相册选择';
  String get cameraAction => _english ? 'Take photo' : '拍照';
  String get cancelAction => _english ? 'Cancel' : '取消';

  String get editorTitle => _english ? 'Adjust photo' : '调整头像';
  String get rotateAction => _english ? 'Rotate' : '旋转';
  String get resetAction => _english ? 'Reset' : '还原';
  String get doneAction => _english ? 'Done' : '完成';

  String get preparing => _english ? 'Preparing your photo…' : '正在准备照片…';
  String get prepareFailed => _english
      ? 'Could not process this photo. Try again or choose another.'
      : '这张照片暂时无法处理，请重试或换一张。';
  String get retryAction => _english ? 'Try again' : '重试';
  String get exportFailed =>
      _english ? 'Could not create the avatar. Try again.' : '头像处理失败，请重试。';
  String get photoSelectionFailed =>
      _english ? 'Could not pick a photo. Try again.' : '照片选择失败，请重试。';

  String get cameraHint =>
      _english ? 'Keep the avatar inside the frame' : '将头像放在取景框内';
  String get useThisPhoto => _english ? 'Use this photo' : '使用这张照片';
  String get cropHint =>
      _english ? 'Drag to move the photo. Pinch to zoom.' : '拖动照片调整位置，双指放大缩小。';
}
