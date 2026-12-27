/// 「煤球下拉刷新」的几何、节奏与插画素材。
///
/// 所有素材共用 320 × 378 透明画布、同一落地点；下拉阶段用静态关键帧跟手，松手后
/// 只播放一段起跳、一段完成收势，落地等待时停在同一张静止帧上。
abstract final class PetPullRefreshStyle {
  /// 下拉到位阈值（逻辑像素）。
  static const threshold = 76.0;

  /// 下拉一开始就露出的最小窗口高度。
  static const minimumHeight = 14.0;

  /// 下拉窗口可超过阈值的最大高度；到位后继续拉只增加留白，不再推进插画姿势。
  static const maximumHeight = 96.0;

  /// 刷新进行时保持的窗口高度。
  static const refreshHeight = 76.0;

  /// 插画高度与宽度；画布比例来自素材 320 × 378。
  static const illustrationHeight = 72.0;
  static const illustrationWidth = illustrationHeight * 320 / 378;

  /// 起跳帧段：源片 24fps，24 帧 × 36ms = 864ms。留出首帧解码余量后切换为落地静止帧。
  static const pounceSettleDelay = Duration(milliseconds: 1000);

  /// 刷新最短展示时间；网络先回来也会让煤球先完整落地。
  static const minimumRefreshDuration = Duration(milliseconds: 1050);

  /// 完成帧段（爬起、坐好、闭眼）实际内容约 868ms，之后还有尾帧停留；
  /// 界面计时结束时换成同一张静止帧再收起。
  static const completionDuration = Duration(milliseconds: 1150);
  static const reducedMotionCompletionDuration = Duration(milliseconds: 650);

  static const pullFrames = <String>[
    'assets/pet_app/meiqiu-refresh-pull-01.webp',
    'assets/pet_app/meiqiu-refresh-pull-02.webp',
    'assets/pet_app/meiqiu-refresh-pull-03.webp',
    'assets/pet_app/meiqiu-refresh-pull-04.webp',
    'assets/pet_app/meiqiu-refresh-pull-05.webp',
    'assets/pet_app/meiqiu-refresh-pull-06.webp',
    'assets/pet_app/meiqiu-refresh-pull-07.webp',
    'assets/pet_app/meiqiu-refresh-pull-08.webp',
    'assets/pet_app/meiqiu-refresh-pull-09.webp',
    'assets/pet_app/meiqiu-refresh-pull-10.webp',
  ];

  /// 松手后一次性播放：起身 → 腾空 → 落地 → 趴低。
  static const pounce = 'assets/pet_app/meiqiu-refresh-pounce.webp';

  /// 落地后等待网络返回，以及刷新失败收起时使用。
  static const waiting = 'assets/pet_app/meiqiu-refresh-waiting.webp';

  /// 刷新成功后一次性播放：爬起 → 坐好 → 闭眼笑。
  static const complete = 'assets/pet_app/meiqiu-refresh-complete.webp';

  /// 「减少动态效果」时替代 [complete]，也给收起阶段做静止底图。
  static const completeStill =
      'assets/pet_app/meiqiu-refresh-complete-still.webp';
}
