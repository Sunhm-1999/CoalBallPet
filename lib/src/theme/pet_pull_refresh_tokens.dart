/// 「煤球下拉刷新」的几何、节奏与插画素材。
///
/// 素材是逐帧透明 WebP：下拉按进度选帧，松手扑出和完成收势由 `PetSeqFrameLayer`
/// 配合 `AnimationController` 从头播放。这里不依赖动画 WebP 的有限循环自动播放，
/// 因此每次刷新都能完整重播，也不会因 ImageCache 复用终态而退化成静帧。
abstract final class PetPullRefreshStyle {
  /// 下拉到位阈值（逻辑像素）。
  static const threshold = 76.0;

  /// 下拉一开始就露出的最小窗口高度。
  static const minimumHeight = 14.0;

  /// 下拉窗口可超过阈值的最大高度；到位后继续拉只增加留白，不再推进插画姿势。
  static const maximumHeight = 96.0;

  /// 刷新进行时保持的窗口高度。
  static const refreshHeight = 76.0;

  /// 插画高度与宽度；画布比例来自逐帧素材 320 × 378。
  static const illustrationHeight = 72.0;
  static const illustrationWidth = illustrationHeight * 320 / 378;

  /// 插画与文案的间距。
  static const labelGap = 9.0;

  /// 文案相对素材画布中心的垂直下移量：蹲伏姿势的猫身视觉中心在画布中心下方约 10dp。
  static const labelVerticalOffset = 10.0;

  /// 左右对称留白的单侧宽度。右侧放等宽空白，使文案本身而不是「猫 + 文案」整组居中。
  static const labelSideExtent = illustrationWidth + labelGap;

  /// 逐帧解码宽度。72dp 插画在 3x 屏约需 216px 高，192px 宽解码后约 227px 高。
  static const frameCacheWidth = 192;

  /// 下拉阶段：源片 1.75s → 3.71s 的完整 48 帧，按手指进度逐帧跟手。
  static const pullFrameCount = 48;

  /// 松手阶段：源片 3.75s → 4.71s 的 24 帧（约 864ms），落地后停在最后一帧。
  static const pounceFrameCount = 24;
  static const pouncePlaybackDuration = Duration(milliseconds: 864);

  /// 完成阶段：源片 6.38s → 7.63s 的 31 帧（约 868ms），坐好闭眼后停在最后一帧。
  static const completeFrameCount = 31;
  static const completionPlaybackDuration = Duration(milliseconds: 868);

  /// 刷新最短展示时间；网络先回来也会让煤球先完整落地。
  static const minimumRefreshDuration = Duration(milliseconds: 1050);

  /// 完成状态的总展览时长：动画约 868ms，末帧再停一会儿后收起。
  static const completionDuration = Duration(milliseconds: 1150);

  /// 「减少动态效果」时跳过扑出 / 完成动画，只保留落地与完成静帧。
  static const reducedMotionCompletionDuration = Duration(milliseconds: 650);

  static final pullFrames = _framePaths(
    'assets/pet_app/meiqiu-refresh-pull-',
    pullFrameCount,
  );
  static final pounceFrames = _framePaths(
    'assets/pet_app/meiqiu-refresh-pounce-',
    pounceFrameCount,
  );
  static final completeFrames = _framePaths(
    'assets/pet_app/meiqiu-refresh-complete-',
    completeFrameCount,
  );

  static List<String> _framePaths(String prefix, int count) =>
      List<String>.unmodifiable(<String>[
        for (var index = 1; index <= count; index++)
          '$prefix${index.toString().padLeft(2, '0')}.webp',
      ]);
}
