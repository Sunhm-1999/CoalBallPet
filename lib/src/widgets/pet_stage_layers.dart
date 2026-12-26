// 宠物舞台的**绘制层**（与具体页面无关的那几个）：归一化画布几何、待机主体盒、
// 卡片边框溶解、舞台动作层、台词气泡。
//
// 为什么单独一份（AGENTS §56/§58）：同一套「把带归一化画布的宠物素材画在舞台地面线上」
// 的几何与绘制原先只写在 `home_dashboard.dart`（毛球小屋宠物卡）里；宠物专属形象整页
// （`pages/pet_spine_avatar_page.dart`）选中**品种形象**时要演的是**同一套**待机 A +
// 随机插播 B / C + 同一套气泡，于是这些层必须只有一份实现，两边共用：
//
// * 宠物卡：待机主体、品种舞台动作（走 / 跑 / 跳 / 转身 / 睡觉的进门动作、待机插播）；
// * 专属形象整页：品种形象那一档的待机 + 插播（`pet_breed_idle_stage.dart`）。
//
// ⚠ 这里**只搬绘制**，不搬业务状态机：播放进度、节拍器、台词池怎么选仍由各页面自己
// 决定（卡片那一套要照顾项圈事件 / 手势 / 持续姿态，专属形象那一套只需要待机与插播）。
//
// 几何口径的唯一来源仍是 `theme/pet_tokens.dart` 的 [PetSizes] 数字，本文件只做换算。

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../home/pet_idle_animations.dart';
import '../theme/pet_tokens.dart';
import 'home_image.dart';
import 'pet_sleep_nose_bubble.dart';
import 'pet_speech_bubble.dart';

/// 待机素材的画布像素高（生产口径 `PET_STAGE_SPEC`：脚底 0.940）。
///
/// 宠物舞台里所有「带归一化画布」的主体素材（待机 / 舞台动作 / 持续姿态）都按这
/// 一把尺子换算：一个画布像素 = 待机绘制高 ÷ 480 dp。
///
/// 地面线本身**不再是 0.940 这个比例乘绘制高**，而是常量
/// [PetSizes.homePetStageGroundRatio] × [PetSizes.homePetBodyWidth]
/// （见 [PetStageBox.of]）。
const double petStageIdleCanvasHeight = 480.0;

/// 整段舞台动作首尾的**交叉淡化**时长（毫秒）：动作素材裁掉了起手/收势的站姿，
/// 只留纯动作循环，所以动作首末帧跟待机的站立姿势对不上。首尾各叠这么一小段，
/// 让底下的常驻主体透出来完成交接；短到只够「化」掉一次硬切。
///
/// 卡片侧还有第二个用途：**进门动作（睡觉）就在这一刻把常驻底图换成该姿态的循环
/// 素材**（此时底图透明度正好是 0，换素材看不见），见 `home_dashboard.dart` 的
/// `_handleStageActionTick`。
const double petStageHandoffFadeMs = 160.0;

/// 宠物卡**左右边框**处的溶解带宽（逻辑像素）。
///
/// 走 / 跑的狗会走到卡片边缘、身体被卡片边界硬切（原本靠「贴边四分之一段淡出」遮住，
/// 代价是狗在半透明里横移 40~84dp，观感是「飘逸过去」）。2026-10-10 把位移淡出收紧
/// 到 8% 之后硬切就露出来了：狗的嘴/脸被卡片边切一条直线。
///
/// 所以改成**在边框这条带上溶解**：狗在卡片内部一律全不透明，只有跨过「边框内
/// [petCardEdgeFadeDp] dp」这一条带的像素才渐隐到 0。读起来是「狗走出卡片」，
/// 而不是「狗在移动中变透明」——两者都是渐隐，但前者只发生在边界、身体始终是实的。
const double petCardEdgeFadeDp = 26.0;

/// 台词气泡的**入场弹一下**时长（毫秒）：气泡从一个略小的尺寸弹到原尺寸，
/// 与狗起步的节奏对上（动作层的首尾交接淡化是 160ms，这里稍长一点，看得出「说」）。
const double petSpeechBubbleEntranceMs = 220.0;

/// 台词气泡的入场起始缩放（弹到 1.0）。
const double petSpeechBubbleEntranceScale = 0.86;

/// 品种待机动画 / 舞台动作素材的**解码宽度**（物理像素）。
///
/// 取的是「最大展示盒（③方框 160dp × 卡口径缩放，最大约 225dp）× 主流 DPR 2~3」
/// 的上限档：480 与素材原始画布同宽，等于不放大、只按需缩小，是宠物主体那几支
/// 动画一路在用的口径（`home_dashboard.dart` 的 `homePetIdleAnimationCacheWidth`
/// 与它同值同源）。
const int petStageIdleAnimationCacheWidth = 480;

/// 「按归一化画布铺盒」的**素材盒尺寸**（dp）：画布 × `idleDrawnHeight ÷ 480`。
///
/// 这是「待机 / 舞台动作 / 持续姿态共用同一把像素/dp 尺子」的**唯一实现**：
/// 宠物卡的 [PetStageBox.of] 与毛球小屋的宠物主体（`pages/pet_room_home_tab.dart`
/// 的 `_RoomPetBox`）都按它算盒——所以同一支素材在**屋里屋外**的狗体高逐像素相同
/// （卡口径 `PetSizes.homePetBodyWidth × cardBodyScale`）。
///
/// ⚠ 传进来的 [idleDrawnHeight] 必须是**卡口径**（`160 × cardBodyScale`）；家园
/// 原先那套手填 `bodyScale` 已不在渲染链上（见 `PetIdleAnimation.bodyScale`）。
({double width, double height}) petIdleBoxSize({
  required double canvasWidth,
  required double canvasHeight,
  required double idleDrawnHeight,
}) {
  // 「像素 → dp」的尺子就是待机画布高（480）：素材里狗体的像素高与待机一致，
  // 所以按它折算出来的狗大小、地面线都与待机逐像素对齐。
  final dpPerPixel = idleDrawnHeight / petStageIdleCanvasHeight;
  return (width: canvasWidth * dpPerPixel, height: canvasHeight * dpPerPixel);
}

/// 宠物舞台里「按归一化画布画一份主体素材」的绘制盒（舞台本地坐标）。
///
/// 480 画布的素材退化成「盒高 = 待机绘制高、水平居中、底边贴舞台底」——也就是
/// 走 / 跑 / 待机原来的几何；画布更宽（640）或更高（跳跃 532）时，盒按**同一
/// 像素/dp 比**铺开（见 [petIdleBoxSize]），纵向再按 [groundLineRatio] 把地面线
/// 对齐到舞台地面线。
final class PetStageBox {
  const PetStageBox({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  factory PetStageBox.of({
    required double canvasWidth,
    required double canvasHeight,
    required double groundLineRatio,
    required double idleDrawnHeight,
    required double stageWidth,
    required double stageHeight,
  }) {
    final box = petIdleBoxSize(
      canvasWidth: canvasWidth,
      canvasHeight: canvasHeight,
      idleDrawnHeight: idleDrawnHeight,
    );
    final width = box.width;
    final height = box.height;
    // 舞台地面线（相对舞台顶）＝**常量锚点**（[PetSizes.homePetStageGroundRatio]）：
    // 脚底比舞台底边高 `(1 − 0.940) × 160 = 9.6dp`，**不再乘品种的绘制缩放**。
    // 统一前这里写的是 `(1 − 0.940) × idleDrawnHeight`，于是 bodyScale 1.0 的品种
    // 脚底线在 9.6dp、1.4 的品种在 13.44dp —— 全品种实测脚底线抖 5.75dp。
    final groundY =
        stageHeight -
        (1 - PetSizes.homePetStageGroundRatio) * PetSizes.homePetBodyWidth;
    return PetStageBox(
      left: (stageWidth - width) / 2,
      top: groundY - groundLineRatio * height,
      width: width,
      height: height,
    );
  }

  final double left;
  final double top;
  final double width;
  final double height;
}

/// 待机主体（品种专属待机动画 / 云端那一支 / 通用兜底）在舞台里的**绘制盒**。
///
/// 与「持续姿态底图」是同一套几何，也是「统一尺寸 + 统一地面线」的落点：
///
/// - **盒按素材画布宽高比铺开**（`canvasWidth × dpPerPixel`）：统一前待机走的是
///   「正方形 `contain` + 贴底」，`700×480` 的德牧幼犬被宽度限住、整只狗缩小 31%
///   （实际只画到 77.7dp），而它自己的走 / 跑按 480 宽的尺子画 108.7dp —— 同一只狗
///   待机 ↔ 走跑之间跳 40%。按画布宽高比铺盒后两者同一把尺子。
/// - **纵向按素材实测脚底比例**（[PetIdleAnimation.idleGroundRatio]）压在
///   [PetStageBox] 的**常量**地面线上：统一前是「贴底对齐」，素材自带的脚底行偏差
///   （0.942~0.950）被原样带出来；现在全品种脚踩在同一条水平线上。
class PetIdleBodyBox extends StatelessWidget {
  const PetIdleBodyBox({
    required this.canvasWidth,
    required this.canvasHeight,
    required this.groundLineRatio,
    required this.idleDrawnHeight,
    required this.child,
    super.key,
  });

  /// 素材画布尺寸（[PetIdleAnimation.canvasWidth] / `canvasHeight`）。
  final double canvasWidth;
  final double canvasHeight;

  /// 素材实测脚底行 ÷ 画布高（[PetIdleAnimation.idleGroundRatio]）。
  final double groundLineRatio;

  /// 该品种卡口径的**待机绘制高**（`160 × cardBodyScale`，也是像素/dp 尺子）。
  final double idleDrawnHeight;

  /// 真正那张图（包内 / 云端 / 静态首帧的组装逻辑留在调用方）。
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final box = PetStageBox.of(
          canvasWidth: canvasWidth,
          canvasHeight: canvasHeight,
          groundLineRatio: groundLineRatio,
          idleDrawnHeight: idleDrawnHeight,
          stageWidth: constraints.maxWidth,
          stageHeight: constraints.maxHeight,
        );
        return OverflowBox(
          // min 显式给 0（OverflowBox 的 min 默认取父约束的 min，舞台是紧约束）。
          minWidth: 0,
          minHeight: 0,
          maxWidth: double.infinity,
          maxHeight: double.infinity,
          alignment: Alignment.topLeft,
          child: Transform.translate(
            offset: Offset(box.left, box.top),
            child: SizedBox(width: box.width, height: box.height, child: child),
          ),
        );
      },
    );
  }
}

/// 卡片边框处的溶解蒙版：把 [child] 在左右各 [petCardEdgeFadeDp] dp 的带内渐隐。
///
/// [child] 的坐标系就是**卡片盒**（宽 = 卡片宽），所以渐变直接用 `centerLeft →
/// centerRight`、停点按带宽/卡片宽算，不需要再换算舞台坐标。
class PetCardEdgeDissolve extends StatelessWidget {
  const PetCardEdgeDissolve({
    required this.child,
    this.maskKey = const ValueKey('home-play-pet-card-edge-dissolve'),
    super.key,
  });

  final Widget child;

  /// 遮罩自身的 key（同一页可能有多个舞台时便于定位 / 断言）。
  final Key? maskKey;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width <= 0 || !width.isFinite) return child;
        final stop = (petCardEdgeFadeDp / width).clamp(0.0, 0.45);
        const transparent = Color(0x00FFFFFF);
        const opaque = Color(0xFFFFFFFF);
        return ShaderMask(
          key: maskKey,
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: const [transparent, opaque, opaque, transparent],
            stops: [0, stop, 1 - stop, 1],
          ).createShader(bounds),
          child: child,
        );
      },
    );
  }
}

/// 宠物舞台上的「品种舞台动作」图层（现网哈士奇「走两步 / 跑两步 / 跳一下」、
/// 通用犬 / 通用猫 / 各犬种的**待机插播**变体）。
///
/// 只做一件事：把进度 [progress] 翻译成**位移 + 镜像 + 淡出淡入**，宠物主体换
/// 成动作自己的素材（原地循环动画 WebP，见 [PetStageAction]）。素材和待机素材
/// 是同画布同归一化口径（狗体高 0.857 / 脚底 0.940），所以状态切换时狗的**大小
/// 与地面线完全不动**，只有位移在变。
///
/// 分四段（时长由 [PetStageAction] 给出；多来回时这套时序**每个来回复用一次**）：
/// 1. **出门**：向左匀速平移，末尾淡出——「跑过卡片左缘」；匀速是跑动该有的
///    节奏，不加缓动曲线。
/// 2. **停顿**：停在画面外（完全透明），看不到狗。快跑动作给零时长。
/// 3. **回程**：**水平镜像**成朝右，从画面外匀速跑回原位并淡入。
/// 4. **转身**：站回原位，scaleX 从 −1 走到 +1（经过 0 的经典 2D 转身像），把
///    朝向翻回待机的侧身站姿——不翻的话交回待机的一瞬间会硬翻面，也接不上
///    下一个来回的「朝左跑」。
///
/// 原地的**一次性动作**（跳跃、待机插播）只有一段零位移的路线、没有淡出淡入也没有
/// 转身，一个来回就是素材播一遍；跑几遍由 `PetStageAction.laps` 定（跳跃连跳两下），
/// 整段播完就交回待机，不会一直跳。
///
/// 末帧停在动作素材的站立姿势（与待机首帧同一姿势），所以交回待机时不跳姿势；
/// 淡出淡入避免「贴边被切一半」的硬边。
class PetStageActionLayer extends StatelessWidget {
  const PetStageActionLayer({
    required this.action,
    required this.progress,
    required this.halfSpan,
    required this.idleDrawnHeight,
    required this.stageWidth,
    required this.stageHeight,
    this.stageScale = 1.0,
    required this.line,
    this.speechAnchor,
    this.cloudFilePath,
    this.allowAssetFallback = true,
    this.greyPlaceholder = false,
    this.materialFrame,
    this.onFramePainted,
    this.keyPrefix = 'home-play-pet-stage-action',
    this.bubbleKey = const ValueKey('home-play-pet-speech-bubble'),
    super.key,
  });

  final PetStageAction action;

  /// 这一遍动作素材**当前显示到第几帧**（渲染层从 `Image.frameBuilder` 拿到、
  /// 调用方按起播那一刻归零）。
  ///
  /// 接地相调制要用它当**实测相位**：Flutter 播动画 WebP 时帧只能落在 vsync 上
  /// （文件里 42ms 的帧在 60Hz 上实际 50ms），按控制器时间推算相位会累积误差，
  /// 而帧序号是引擎直接给的、不会跑偏。`null`＝这条动作不做相位调制。
  ///
  /// 用 [ValueNotifier] 而不是 setState：动作层本来就每帧从控制器重建（60fps），
  /// 读一下 `.value` 就够，不需要为 24Hz 的换帧再触发一次整卡重建。
  final ValueNotifier<int>? materialFrame;

  /// 这一遍的素材**第一次被画出来**时回调一次（引擎给的第一帧；拿不到素材、解码
  /// 失败时永远不回调）。
  ///
  /// 用途只有一个：调用方据此决定「什么时候可以起播」——素材还没画出来就先别起播，
  /// 否则动作层会先亮起一片空白/占位，看起来像整块在**刷新**（专属形象整页的品种
  /// 形象那一档用它把插播的起播推迟到素材真的画出来那一刻，见 `PetBreedIdleStage`）。
  ///
  /// ⚠ 回调是在 **build 里**被调的（同 [materialFrame]）：实现方只许写普通字段或
  /// [ValueNotifier]，**不许 setState**（会撞「build 期间 markNeedsBuild」）。
  final VoidCallback? onFramePainted;

  /// 这一遍用的**云端素材**（已按清单 sha256 校验并落盘的本地文件）；为空时用包内
  /// [PetStageAction.animation]，文件读不出来时 [HomeImage] 也会回退到它。
  final String? cloudFilePath;

  /// 拿不到云端那一支时是否回退包内素材；`false`（联调「只走云端」）＝出加载占位。
  final bool allowAssetFallback;

  /// 加载占位是否用**灰色毛球阴影**档（见 [HomeImageLoadingPlaceholder.grey]）。
  ///
  /// 宠物卡上的动作层与待机主体摆的是**同一枚**灰毛球（用户口径 2026-11-27：
  /// 形象加载期间不该抖出通用立绘，只该有灰色毛球）；专属形象整页 / 建档页立绘
  /// 走默认的棕色档，观感不变。
  final bool greyPlaceholder;

  /// 整段动作进度（0..1 覆盖 `PetStageAction.total`）。
  final Animation<double> progress;

  /// 一把尺子的长度（逻辑像素）：**原位到卡片左/右缘**的距离，也就是
  /// `PetStageLeg` 坐标里「1」对应多少 dp。宠物舞台在卡片里水平居中，所以左右两
  /// 缘对称、共用这一个值。
  final double halfSpan;

  /// 动作素材的绘制盒**所在舞台**的尺寸（逻辑像素）。
  ///
  /// 地面线要按待机素材的脚底位置（[PetIdleAnimation.idleGroundRatio] × 待机绘制高）
  /// 对齐，绘制盒又要水平居中在舞台上，所以这两项必须显式知道，不能只靠父级紧约束。
  final double stageWidth;
  final double stageHeight;

  /// **待机素材在舞台里的实际绘制高**（逻辑像素）：方画布 contain 进舞台后
  /// 就是舞台宽。动作层按与待机同一个**像素/dp 比**（[idleDrawnHeight] ÷
  /// 画布高 480）放大绘制盒，所以动作素材的画布高换了也不会改狗的大小。
  final double idleDrawnHeight;

  /// 这一遍要说的那句台词（为空＝这一遍不说话）。
  ///
  /// 由调用方在**起播那一刻**从 `PetStageAction.speechLines` 里抽好传进来：播放期间
  /// 必须固定，不能在 build 里抽，否则每帧重建都会换一句话。
  final String? line;

  /// 这一遍气泡的**锚点**（由调用方在起播那一刻解析好：动作自带就用它自己的，动作没带
  /// 就按 `petSpeechSpecFor` 按物种退回该物种的通用语录）。为空＝这一遍不说话、不画气泡。
  ///
  /// 不直接读 [PetStageAction.speechAnchor]：那个字段只表示「动作**自带**了锚点」。
  final PetStageSpeechAnchor? speechAnchor;

  /// 舞台整体套着的**等比缩放**（卡片那边是情绪微姿态）。
  ///
  /// 台词气泡按它换算「缩放后有没有被卡片切到」；狗那一层不受影响（它本来就画在
  /// 缩放里，位置与命中区都没变）。
  final double stageScale;

  /// 内层动画 / 位移 / 镜像那几个 key 的前缀（不同页面各一套，避免混淆）。
  final String keyPrefix;

  /// 台词气泡的 key。
  final Key bubbleKey;

  @override
  Widget build(BuildContext context) {
    // 品种舞台动作**不再有骨骼支路**（三支包内骨骼素材已删除），绘制盒一律按帧动画
    // 自己的画布 / 地面线算——与骨骼接入前逐字相同。
    final box = PetStageBox.of(
      canvasWidth: action.canvasWidth.toDouble(),
      canvasHeight: action.canvasHeight.toDouble(),
      groundLineRatio: action.groundLineRatio,
      idleDrawnHeight: idleDrawnHeight,
      stageWidth: stageWidth,
      stageHeight: stageHeight,
    );
    return AnimatedBuilder(
      animation: progress,
      builder: (context, child) {
        // 接地相调制的两个输入：**实测相位**（帧序号）与「接地相的倍率」1/k。
        // 1/k = 素材自己蹬地的速度 ÷ 屏幕速度；k ≤ 1（本来就踩实）时给 1、不做调制。
        final stanceMultiplier = _stanceSpeedMultiplier();
        final motion = action.route.sample(
          progress.value,
          materialFrame: materialFrame?.value,
          stanceSpeedMultiplier: stanceMultiplier,
        );
        final elapsed = motion.elapsedUs;
        final totalUs = action.total.inMicroseconds;
        final dx = motion.position * halfSpan;
        final scaleX = motion.scaleX;
        final opacity = motion.opacity;
        final turning = motion.turning;
        // 睡泡（睡着时鼻子上的透明圆泡）：只有登记了 `sleepBubble` 的进门动作才画，
        // 从 `sleepBubbleStart`（趴定那一刻）起冒出来；直径按动作画布的像素/dp 尺子
        // 换算（与姿态层 `_HomePetPoseBody` 同一个口径）。睡下这段动作没有水平位移、
        // 也不镜像（`legs` 0→0），所以气泡跟着狗那一层走不会偏。
        final sleepBubble = action.sleepBubble;
        final canvasToDp = box.height / action.canvasHeight;
        final sleepBubbleDiameter =
            PetSleepBubbleSpec.diameterCanvas * canvasToDp;
        final sleepBubbleBox = PetSleepNoseBubble.boxSizeFor(
          sleepBubbleDiameter,
        );
        // 贴边淡出淡入 × 首尾交叉淡化：动作素材裁掉了起手/收势的站姿，
        // 只留纯动作循环（跑动中不再闪回站姿），所以动作的首末帧是**动作
        // 姿势**、跟待机的站立姿势对不上，直接切会「啪」一下。首尾各叠
        // 一小段淡化，让底下的待机主体透出来完成交接。
        final shownOpacity =
            opacity *
            PetStageActionLayer.handoffEnvelope(
              // 入参单位是**毫秒**：这里 elapsed / totalUs 都是微秒，要换算。
              elapsed / 1000,
              totalUs / 1000,
            );
        final dog = Transform.translate(
          key: ValueKey('$keyPrefix-shift'),
          offset: Offset(dx, 0),
          child: Transform.scale(
            key: ValueKey('$keyPrefix-scale'),
            scaleX: scaleX,
            alignment: Alignment.bottomCenter,
            child: Opacity(
              opacity: shownOpacity,
              // 动作素材的画布通常比待机**宽**（动作的横向幅度天然大于纵向，方画布
              // 装不下奔跑时伸出的前腿与甩起的尾巴），跳跃素材还比待机**高**（顶点
              // 远高于站姿）。但 `BoxFit.contain` 是按宽度定缩放的——直接 contain
              // 会把狗缩小三分之一。这里改成**按同一像素/dp 比放大绘制盒**：盒高 =
              // 画布高 × 待机绘制高 ÷ 待机画布高，盒宽按同一比例，于是狗的大小与
              // 站位和待机逐像素一致；纵向再由 [PetStageAction.groundLineRatio] 把
              // 地面线对齐。
              //
              // ⚠️ 必须用 [OverflowBox] 把绘制盒**撑出舞台**：`Align` 只是把约束
              // 放松（loosen），`SizedBox` 仍然会 `enforce` 父约束，宽 213.3 会被
              // 夹到舞台宽 160 —— 盒变成 160×160 的方形，`BoxFit.fill` 就把
              // 640×480 的动作素材**横向压扁 25%**（实测待机站姿宽 130.7dp、动作
              // 只剩 100.0dp，高度倒是一样，所以看起来是「被挤压」不是「变小」）。
              // OverflowBox 给子项无界约束，盒按真实宽高比铺开；狗本体宽约 133dp
              // 仍小于舞台宽 160dp，只是透明边距溢出，交由舞台内层 `Clip.none` 画。
              child: OverflowBox(
                // min 也必须显式给 0：OverflowBox 的 min 默认取**父约束的 min**，
                // 而舞台是 Positioned.fill 给的紧约束（min = 160×188），只放开 max
                // 的话绘制盒会被垫高到 188（高就不是「待机的绘制高」了）。
                minWidth: 0,
                minHeight: 0,
                maxWidth: double.infinity,
                maxHeight: double.infinity,
                // 左上角对齐舞台左上角，再自己平移到「水平居中 + 地面线对齐」的
                // 位置：不能用 `bottomCenter`（＝绘制盒底边贴舞台底边）——跳跃那种
                // 向上加高的画布会被整条抬高，狗就飘起来了。
                alignment: Alignment.topLeft,
                child: Transform.translate(
                  offset: Offset(box.left, box.top),
                  child: SizedBox(
                    width: box.width,
                    height: box.height,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: PetStageActionLayer._edgeFades(
                            fades: action.edgeFades,
                            // 帧动画支路（2026-10-13 起是**唯一**支路：品种舞台动作的骨骼
                            // 素材已整批删除）。
                            keyPrefix: keyPrefix,
                            child: HomeImage(
                              asset: action.animation,
                              filePath: cloudFilePath,
                              allowAssetFallback: allowAssetFallback,
                              greyPlaceholder: greyPlaceholder,
                              imageKey: ValueKey('$keyPrefix-image'),
                              // 盒子的宽高比与画布完全一致，fill 等于等比铺满。
                              fit: BoxFit.fill,
                              alignment: Alignment.bottomCenter,
                              cacheWidth: action.canvasWidth,
                              // 接地相调制的**实测相位**：只在这条动作登记了接地相剖面时
                              // 才挂回调（其余动作连 frameBuilder 都不挂，构建结果与改动前
                              // 逐字相同）。
                              onFrameNumber:
                                  action.gaitProfile == null &&
                                      onFramePainted == null
                                  ? null
                                  : (frame) {
                                      onFramePainted?.call();
                                      if (action.gaitProfile == null) return;
                                      final notifier = materialFrame;
                                      if (notifier != null) {
                                        notifier.value = frame;
                                      }
                                    },
                            ),
                          ),
                        ),
                        if (sleepBubble != null &&
                            elapsed >= action.sleepBubbleStart.inMicroseconds)
                          Positioned(
                            left:
                                sleepBubble.x * canvasToDp - sleepBubbleBox / 2,
                            top:
                                sleepBubble.y * canvasToDp - sleepBubbleBox / 2,
                            width: sleepBubbleBox,
                            height: sleepBubbleBox,
                            child: PetSleepNoseBubble(
                              diameter: sleepBubbleDiameter,
                              period: action.sleepBubblePeriod,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final anchorSpec = speechAnchor;
        final speechLine = line;
        // 影子 + 狗（舞台本地坐标）→ 套一层**卡片边框溶解**：舞台在卡片里水平居中，
        // 所以卡片盒在舞台坐标里就是 `[舞台中心 − halfSpan, 舞台中心 + halfSpan]`。
        // 把这一组挪进「卡片盒」那一层再包蒙版（盒内再挪回舞台坐标，几何不变），
        // 这样狗在卡片内部一律全不透明、只有压到边框带的像素才渐隐——见
        // [petCardEdgeFadeDp] 的说明。
        final cardLeft = stageWidth / 2 - halfSpan;
        final cardWidth = halfSpan * 2;
        // ⚠ 外层必须 `SizedBox.expand`：这一层要么当 [PetStageActionLayer] 的根（拿到
        // 舞台的**紧约束**），要么当「气泡 + 狗」那个 Stack 的**非定位子项**（拿到松约束）
        // ——松约束下只放定位子项的 Stack 会缩成 0×0，几何就飘了。
        Widget petLayers() => SizedBox.expand(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: cardLeft,
                top: 0,
                width: cardWidth,
                height: stageHeight,
                child: PetCardEdgeDissolve(
                  maskKey: ValueKey('$keyPrefix-card-edge-dissolve'),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: -cardLeft,
                        top: 0,
                        width: stageWidth,
                        height: stageHeight,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [Positioned.fill(child: dog)],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
        // 无台词的动作（多数）：只有狗一层。
        if (anchorSpec == null || speechLine == null) {
          return petLayers();
        }
        // 气泡台词：矢量底（见 `widgets/pet_speech_bubble.dart`）+ 运行时文字。
        //
        // 锚点是**尾巴尖**在舞台本地坐标里的位置：先按素材画布 → 舞台 dp 换算，
        // 再套与狗**同一套**镜像（绕舞台水平中心）与平移；纵向再叠上狗头在素材
        // 里的起伏（[petSpeechAnchorLift]），让气泡跟着狗头上下、又不越过卡片顶部
        // 的安全线。气泡整体铺在锚点**之上**，所以本体天然落在狗头顶之上。
        // ⚠ **只有「跳」跟头走**（[PetStageAction.speechAnchorSteady]）：用户口径
        // 2026-10-19「只有跳这个动作需要气泡随着猫头上下浮动。走、跑、转身、睡觉是不
        // 需要的」，所以其余动作纵向全程钉在锚点下限 `y`（＝全片最高头位 − 4.5），
        // 只有跳跃仍按逐帧轨迹跟着猫头腾空。
        // 台词锚点的「像素 → dp」尺子**钉在帧动画那把待机尺子上**，不跟绘制盒走：
        // `speechAnchor`（以及它带的逐帧 `lift`）是按**帧动画素材的画布**量的像素坐标，
        // 换算口径必须与"当前是谁在画"无关。
        final dpPerPixel = idleDrawnHeight / petStageIdleCanvasHeight;
        final headLift = action.speechAnchorSteady
            ? action.steadySpeechLift(anchorSpec)
            : petSpeechAnchorLift(anchorSpec, elapsed, action.gaitDuration);
        // 跳跃：气泡**不跟头**，竖向钉在站姿头位、横向让到宠物头侧（用户口径 2026-10-19
        // 「跳跃时气泡不动的话，放到左侧或者右侧」）。让位量按「本体近端离头部中心
        // `jumpSideHeadGap`」反解到**尾尖**（未镜像时本体铺向右，镜像时铺向左）。
        final sideGap = action.id == 'jump'
            ? PetSpeechBubbleSpec.jumpSideHeadGap
            : 0.0;
        final sideShift = sideGap <= 0
            ? 0.0
            : (scaleX < 0
                  ? -(sideGap + PetSpeechBubbleSpec.tailTipFromRight)
                  : sideGap + PetSpeechBubbleSpec.tailTipOffset);
        final anchor = Offset(
          stageWidth / 2 +
              scaleX * (box.left + anchorSpec.x * dpPerPixel - stageWidth / 2) +
              dx +
              sideShift,
          box.top + headLift * dpPerPixel,
        );
        // 卡片左右边界（舞台本地坐标；舞台在卡片里水平居中，所以卡片半宽 = halfSpan）。
        final cardBounds = Rect.fromLTRB(
          -(halfSpan - stageWidth / 2),
          0,
          halfSpan + stageWidth / 2,
          stageHeight,
        );
        // 用 Stack 把狗那一层**按原样**摆回去（Positioned.fill 给的紧约束与没有气泡
        // 时直接给 [PetStageActionLayer] 的完全一致），气泡是定位子项、不参与布局，
        // 所以狗的几何、命中区、既有测试断言都不动。
        return Stack(
          clipBehavior: Clip.none,
          children: [
            petLayers(),
            PetStageSpeechBubble(
              key: bubbleKey,
              line: speechLine,
              anchor: anchor,
              // 狗**朝右**（渲染侧镜像）时气泡向左铺、朝左时向右铺：气泡钉在
              // 狗头之上，铺向狗身后那一侧才有地方。
              mirrored: scaleX < 0,
              cardBounds: cardBounds,
              stageWidth: stageWidth,
              // 舞台整体套着的等比缩放：气泡按**缩放后**的几何判断会不会出卡边。
              stageScale: stageScale,
              entrance: (elapsed / petSpeechBubbleEntranceMs).clamp(0.0, 1.0),
              // 气泡比狗**先消失**：贴边那一段狗是渐隐的，气泡线性跟着走的话，
              // 狗还剩一半的时候它还挺清楚，读起来像「气泡在追狗」。转身段
              // 直接收掉：那一瞬 scaleX 在翻，气泡的铺开方向会跟着跳。
              opacity: turning ? 0.0 : shownOpacity * shownOpacity,
            ),
          ],
        );
      },
    );
  }

  /// 「接地相的屏幕速度倍率」= `1 / k`（k ＝滑步比）。
  ///
  /// ```
  /// v(画布 px/s) = halfSpan(dp) × 3 ÷ stepDuration(s) ÷ cardBodyScale
  /// k            = v ÷ groundSpeedPxPerSecond        （见 PetStageAction.slideRatio）
  /// ```
  ///
  /// `cardBodyScale` 由**待机绘制高**反推：`idleDrawnHeight = 160 × cardBodyScale`
  /// （宠物形象帧动画区固定 160dp 见 `theme/pet_tokens.dart`）。没实测 g 的动作
  /// 返回 1（＝不做调制，与改动前逐字相同）。
  double _stanceSpeedMultiplier() {
    final bodyScale = idleDrawnHeight / PetSizes.homePetBodyWidth;
    if (bodyScale <= 0) return 1;
    return action.stanceSpeedMultiplierFor(
      bodyScale: bodyScale,
      halfSpanDp: halfSpan,
    );
  }

  /// 素材被源片画面硬截断的那几条边上的**淡出**（见 [PetStageEdgeFade]）。
  /// 握手的人手被源片右缘切齐、摸头的人手上缘切齐，直接贴进卡片都会看到
  /// 一条硬切口；这里每条边套一层 `dstIn` 遮罩，把它渐隐掉。多条边就是叠几层
  /// （现网最多 1 条）。**没有声明淡出的动作（绝大多数）原样返回**，不额外套遮罩。
  static Widget _edgeFades({
    required List<PetStageEdgeFade> fades,
    required String keyPrefix,
    required Widget child,
  }) {
    var result = child;
    for (final fade in fades) {
      const transparent = Color(0x00FFFFFF);
      const opaque = Color(0xFFFFFFFF);
      result = ShaderMask(
        key: ValueKey('$keyPrefix-edge-fade-${fade.edge.name}'),
        blendMode: BlendMode.dstIn,
        shaderCallback: (bounds) => switch (fade.edge) {
          // 右缘：左边不透明，到 `to` 全透明（`from < to`）。
          PetStageFadeEdge.right => LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [opaque, opaque, transparent],
            stops: [0, fade.from, fade.to],
          ).createShader(bounds),
          // 顶缘：`to` 以上全透明，到 `from` 变成不透明（`to < from`）——
          // 手臂从上方渐显着伸下来。
          PetStageFadeEdge.top => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [transparent, transparent, opaque],
            stops: [0, fade.to, fade.from],
          ).createShader(bounds),
          // 底缘：`from` 以上不透明，到 `to` 全透明（`from < to`）——是顶缘的
          // 镜像，手臂往画面下缘渐隐着缩回去。
          PetStageFadeEdge.bottom => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [opaque, opaque, transparent],
            stops: [0, fade.from, fade.to],
          ).createShader(bounds),
        },
        child: result,
      );
    }
    return result;
  }

  /// 动作层整体透明度的**包络**：首 [petStageHandoffFadeMs] 从 0 升到 1，
  /// 末 [petStageHandoffFadeMs] 从 1 降回 0，中间恒为 1。
  ///
  /// 底下那层待机主体的透明度取 `1 − 本值`，于是只有动作头尾看得见它——动作进行
  /// 中它是全透明的，不会在狗跑到边缘淡出时留一个「待机狗还在正中」的鬼影。
  static double handoffEnvelope(double elapsedMs, double totalMs) {
    if (totalMs <= 0) return 1;
    if (elapsedMs < petStageHandoffFadeMs) {
      return (elapsedMs / petStageHandoffFadeMs).clamp(0.0, 1.0);
    }
    final left = totalMs - elapsedMs;
    if (left < petStageHandoffFadeMs) {
      return (left / petStageHandoffFadeMs).clamp(0.0, 1.0);
    }
    return 1;
  }
}

/// 尾巴尖在素材一个循环里的**纵向位置**（画布像素）：按
/// [PetStageAction.gaitDuration]（素材一遍的时长）等分采样、首尾相接，这里按当前
/// 进度取相邻两点线性插值，再与下限取 `max`。
///
/// 为什么要有它：气泡钉在**狗头之上**，而狗头在动作里是动的——跳跃要深蹲再腾空、
/// 转身时姿势整个换掉、睡觉会一路躺下（头顶从画布 y=40 掉到 251）。不跟着走，气泡
/// 就会死死钉在半空、跟狗脱开；跟着走又可能越过卡片顶部那条安全线（爱心徽标 /
/// 签到胶囊不让位），所以取 `max(下限, 轨迹插值)`。
///
/// ⚠ **只有「跳」走这里**：其余动作（走 / 跑 / 转身 / 睡觉 / 待机插播……）的头部
/// 起伏只是步态或姿势本身，跟上去像在抖，渲染侧一律纵向钉死（用户口径 2026-10-19
/// 「只有跳这个动作需要气泡随着猫头上下浮动」），见
/// [PetStageAction.speechAnchorSteady] 与 [PetStageAction.steadySpeechLift]。
double petSpeechAnchorLift(
  PetStageSpeechAnchor anchor,
  double elapsedUs,
  Duration gaitDuration,
) {
  final track = anchor.lift;
  if (track.isEmpty) return anchor.y;
  final cycleUs = gaitDuration.inMicroseconds.toDouble();
  if (cycleUs <= 0) return math.max(anchor.y, track.first);
  // 素材是**无限循环**的，所以相位要折进「当前这一遍」；`elapsed` 单位是微秒。
  final phase = (elapsedUs % cycleUs) / cycleUs;
  final position = phase * track.length;
  final index = position.floor() % track.length;
  final fraction = position - position.floorToDouble();
  final next = track[(index + 1) % track.length];
  final value = track[index] * (1 - fraction) + next * fraction;
  return math.max(anchor.y, value);
}

/// 舞台动作的**台词气泡**（见 [PetStageSpeechAnchor]）：矢量底 + 运行时文字，
/// 摆在**狗头顶之上**，尾巴尖指向头顶。
///
/// 只负责「摆在哪、多大、多透明」：
/// - 位置由 [anchor]（尾巴尖的舞台本地坐标，已含狗的平移与镜像）反推：气泡左端
///   恒在尾巴尖左侧 [PetSpeechBubbleSpec.tailTipOffset]（尾巴尖横向与气泡宽度无关）；
///   纵向则整体铺在锚点**之上**（`top = anchor.dy − 总高`），
///   所以气泡本体天然落在狗头顶之上、不压宠物；
/// - **任何情况下都不许压狗头**（用户 2026-10-08 口径）：纵向永远钉在锚点之上、
///   横向只按宠物朝向铺开，不给任何界面元素让位；
/// - 尺寸全部挂在待机狗体的尺子上（见 [PetSpeechBubbleSpec]），换屏宽不变；
/// - **图形镜像、文字正读**：朝右时只把底图按 `mirrored` 画到右端（底里没有字），
///   文字是它的兄弟节点、不参与翻转。
///
/// 它整层 `IgnorePointer`：气泡盖在狗头顶上方，但不能抢走点狗头这些既有手势
/// （舞台的手势层排在这一层之上）。
class PetStageSpeechBubble extends StatefulWidget {
  const PetStageSpeechBubble({
    required this.line,
    required this.anchor,
    required this.mirrored,
    required this.cardBounds,
    required this.stageWidth,
    required this.stageScale,
    required this.entrance,
    required this.opacity,
    this.bubbleScale = 1,
    super.key,
  });

  /// 这一遍要说的那句话。
  final String line;

  /// **尾巴尖**在舞台本地坐标里的位置（已含狗的平移与镜像）。气泡整体铺在它之上、
  /// 左端恒在它左侧 [PetSpeechBubbleSpec.tailTipOffset] 处。
  final Offset anchor;

  /// 气泡**朝哪一侧铺开**：`true` = 尾巴在右、本体铺向左（宠物朝右时用它）。
  ///
  /// 这就是最终方向（不再为界面元素翻转）：气泡可以盖住卡片上的按钮，反过来不让位。
  final bool mirrored;

  /// 卡片左右边界（舞台本地坐标，**未**套等比缩放）：气泡不许越出去。
  final Rect cardBounds;

  /// 舞台宽（逻辑像素）：镜像时按**右端**定位，需要它换算 `Positioned.right`。
  final double stageWidth;

  /// 舞台整体套着的**等比缩放**（卡片那边是情绪微姿态）。
  ///
  /// 气泡是画在这层缩放**里面**的，所以「有没有出卡边」要按缩放后的位置算——
  /// 绕舞台底边中心的 1.04 倍缩放，能把靠边的气泡推出卡片约 7dp。
  final double stageScale;

  /// 入场进度（0..1，前 [petSpeechBubbleEntranceMs] 毫秒走完）。
  final double entrance;

  /// 整层透明度（随狗淡出）。
  final double opacity;

  /// 气泡整枚（框体 / 字号 / 描边 / 尾巴）的**等比放大倍数**，默认 1。
  ///
  /// 钉锚点那套几何（`top = 锚点 − 总高`、左端 = 锚点 − 尾尖偏移）全部按本值同步
  /// 换算，所以放大后**尾尖仍落在锚点（狗头顶）上**、不会悬空或压到狗头。
  /// 小屋「你回来啦」由调用方给一个 > 1 的值（见 `PetRoomEntryStyle.welcomeBubbleScale`）。
  final double bubbleScale;

  @override
  State<PetStageSpeechBubble> createState() => _PetStageSpeechBubbleState();
}

class _PetStageSpeechBubbleState extends State<PetStageSpeechBubble> {
  @override
  Widget build(BuildContext context) {
    final bubbleScale = widget.bubbleScale > 0 ? widget.bubbleScale : 1.0;
    final totalHeight = PetSpeechBubbleSpec.totalHeight * bubbleScale;
    final tailFromRight = PetSpeechBubbleSpec.tailTipFromRight * bubbleScale;
    // 气泡钉在锚点上的**那一端**：尾巴尖离该端恒为 tailTipOffset（未镜像）/
    // tailFromRight（镜像），与气泡宽度无关——尾巴的横向位置由 `PetSpeechBubbleSpec`
    // 的尾尖偏移单独给，不跟本体宽度联动。未镜像按左端定位；镜像按右端定位，
    // 两种都不需要先知道气泡宽度。
    // 纵向＝`锚点 − 总高`，**全程恒定**：气泡本体铺在锚点（素材轮廓最高点＝狗头顶）
    // 之上，任何情况下都不往下、不横向让位。
    final top = widget.anchor.dy - totalHeight;
    // 卡片左右内缘在**缩放后**的坐标 → 折回舞台本地坐标：气泡整体套着那层
    // 缩放，所以「不出卡边」这条要在缩放后的坐标系里成立。
    final scale = widget.stageScale <= 0 ? 1.0 : widget.stageScale;
    final centerX = widget.cardBounds.center.dx;
    final safeLeft = centerX + (widget.cardBounds.left + 2 - centerX) / scale;
    final safeRight = centerX + (widget.cardBounds.right - 2 - centerX) / scale;
    // 尾巴尖钉住锚点时气泡的左右端：未镜像＝本体从锚点**往右**铺（左端 = 锚点 −
    // 尾尖偏移），镜像＝本体**往左**铺（右端 = 锚点 + 尾尖偏移）。两端的换算都与
    // 气泡宽度无关——尾巴的横向位置由尾尖偏移单独给，不跟本体宽度联动。
    final anchoredLeft = math.max(
      widget.anchor.dx - PetSpeechBubbleSpec.tailTipOffset * bubbleScale,
      safeLeft,
    );
    final anchoredRight = widget.anchor.dx + tailFromRight;
    // 铺开方向**只看宠物朝向**（`mirrored`），不为任何界面元素让位。
    //
    // 用户口径（2026-10-08）：气泡是**最上层**，可以盖住卡片上的签到胶囊等按钮，
    // 遮挡不算问题；反过来，让位会造成两个不能接受的后果——
    //   ① 旧做法遇到右上角签到区**往下让**，气泡正好落到**狗头上**（而且狗走姿起伏时
    //      会在「头顶之上」与「狗头上」两个位置之间来回跳）；
    //   ② 横向「换一侧铺」会把可用宽度压给护理提醒那类占满右半边的卡片，FittedBox
    //      于是把气泡**连文字一起等比缩小**（气泡、字号都不许变小）。
    // 所以这里只剩「钉在锚点上、按宠物朝向铺开、到卡片内缘为止」这一条规则。
    final left = widget.mirrored ? safeLeft : anchoredLeft;
    final rightEdge = widget.mirrored
        ? math.min(anchoredRight, safeRight)
        : anchoredRight;
    final rightInset = widget.stageWidth - rightEdge;
    // 能铺多宽：到卡片那一侧的内缘再留 2dp（贴边收掉那套是「一被切就开始收」）。
    final available = widget.mirrored ? rightEdge - safeLeft : safeRight - left;
    // 系统「减少动效」：不起弹，直接到位（属装饰性入场，不是用户点按的内容）。
    final entranceScale = MediaQuery.disableAnimationsOf(context)
        ? 1.0
        : petSpeechBubbleEntranceScale +
              (1 - petSpeechBubbleEntranceScale) *
                  Curves.easeOutCubic.transform(
                    widget.entrance.clamp(0.0, 1.0),
                  );

    final content = PetSpeechBubble(
      line: widget.line,
      // 图形镜像跟着**铺开方向**走（不是跟着宠物朝向）：往左铺时尾巴在气泡右端，
      // 尾巴尖才落在锚点上。文字是兄弟节点，不受翻转影响。
      mirrored: widget.mirrored,
      scale: bubbleScale,
    );

    return Positioned(
      left: widget.mirrored ? null : left,
      right: widget.mirrored ? rightInset : null,
      top: top,
      child: IgnorePointer(
        child: Opacity(
          opacity: widget.opacity.clamp(0.0, 1.0),
          child: Transform.scale(
            // 绕**尾巴那一侧的下角**缩放：起弹时尾巴尖不离开头顶。
            alignment: widget.mirrored
                ? Alignment.bottomRight
                : Alignment.bottomLeft,
            scale: entranceScale,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: math.max(
                  available,
                  PetSpeechBubbleSpec.minWidth * bubbleScale,
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                // 缩放时贴住**尾巴那一侧**，尾巴尖才不会离开头顶。
                alignment: widget.mirrored
                    ? Alignment.topRight
                    : Alignment.topLeft,
                child: Semantics(
                  label: widget.line,
                  child: ExcludeSemantics(child: content),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
