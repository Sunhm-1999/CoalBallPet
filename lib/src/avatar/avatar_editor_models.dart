/// 头像取景框的形状。
///
/// 只影响编辑器的遮罩和业务展示；最终保存的图片始终是 1:1 正方形。
enum AvatarEditorShape { circle, roundedSquare }

/// 头像照片的来源。
enum AvatarPhotoSource { album, camera }

/// 头像编辑器限制。
abstract final class AvatarEditorLimits {
  /// 编辑用照片的最长边，避免大图解码占满内存。
  static const maxInputEdge = 2048;

  /// 输出头像的最长边。
  static const maxOutputEdge = 1080;

  static const prepareJpegQuality = 92;
  static const outputJpegQuality = 88;
  static const minZoom = 1.0;
  static const maxZoom = 5.0;
}
