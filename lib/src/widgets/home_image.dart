// 首页图片与加载占位：宠物舞台、待机云图等共用。

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'home_dashboard_painters.dart';
import 'pet_animated_frame_pause.dart';

class HomeImage extends StatefulWidget {
  const HomeImage({
    required this.asset,
    required this.imageKey,
    required this.fit,
    required this.alignment,
    required this.cacheWidth,
    this.networkUrl,
    this.filePath,
    this.showFallback = true,
    this.allowAssetFallback = true,
    this.fallbackAsset,
    this.greyPlaceholder = false,
    this.placeholderWhileDecoding = false,
    this.pauseStillFilePath,
    this.pauseStillAsset,
    this.onFrameNumber,
    super.key,
  });

  final String asset;
  final String? networkUrl;

  /// 本地文件路径（云端下载并校验过的素材）。
  ///
  /// 优先于 [networkUrl] 与 [asset]：品种专属帧动画从云端下到本地后走这一条，
  /// **不再发网络请求**，素材也不必打进包。文件缺失或解码失败时回退 [asset]
  /// （与 [fallbackAsset] 同一降级语义），保证首页不出现破图——除非调用方显式关掉
  /// 回退（[allowAssetFallback] = false，联调「只走云端」用）。
  final String? filePath;

  /// 当前**显示到第几帧**（动画 WebP 每显示一帧回调一次；换素材时从头开始）。
  ///
  /// 引擎的 `Image.frameBuilder` 直接给这个序号（`widgets/image.dart`：每收到一帧
  /// `_frameNumber + 1`，换 provider 时归 `null`），所以它是**实测相位**——比按控制器
  /// 时间推算可靠（Flutter 播动画 WebP 时帧只能落在 vsync 上，文件里 42ms 的帧在
  /// 60Hz 上实际约 50ms，按时间推算会累积误差）。接地相调制用它当相位输入，见
  /// `home_dashboard.dart` 的 `_HomePetStageAction`。
  ///
  /// ⚠ 回调是在 `build` 里被调的：实现方**只许写一个 ValueNotifier / 普通字段**，
  /// 不许 setState（会撞「build 期间 markNeedsBuild」）。
  final ValueChanged<int>? onFrameNumber;

  final bool showFallback;

  /// 云端素材（[filePath]）缺失 / 解码失败时是否允许回退包内 [asset]。
  ///
  /// `false`：这一层**只认云端**——没有本地文件就出加载占位、文件读不出来也出占位，
  /// 不会被包内素材悄悄兜住（一眼看出云端这条链有没有通）。默认 `true`＝既有语义。
  final bool allowAssetFallback;

  /// [asset] 解码失败时的兜底素材（只对**本地素材**生效）。
  ///
  /// 网络图那条路早就自带「加载失败回退 [asset]」；本地素材（品种专属待机
  /// 动画这类）此前没有兜底，素材缺失会在首页直接出破图。为空时行为不变。
  final String? fallbackAsset;

  /// 加载占位是否用**灰色毛球阴影**档（[HomeImageLoadingPlaceholder.grey]）。
  ///
  /// 只管**颜色**：素材读不出来、又没有可回退的 [fallbackAsset] 时摆的那一枚，
  /// 以及（开了 [placeholderWhileDecoding] 时）解码等待期摆的那一枚。与
  /// [placeholderWhileDecoding] 分开，是因为「摆什么颜色」与「解码期要不要摆」
  /// 是两件事：宠物卡的动作层只需要前者——那里解码期一摆毛球就会在宠物身上闪一下。
  ///
  /// `true`（宠物卡上的宠物形象这几层）：灰色毛球，与专属形象灰剪影同色；
  /// `false`（默认）：原来那枚棕色毛球，其余页面的观感一个像素都不动。
  ///
  /// 用户口径 2026-11-27（毛球小屋-宠物卡）：「加载默认形象时会闪出一下萨摩耶的
  /// webp 图作为过渡，过渡时加载阶段的图应该是灰色的毛球阴影最好还有上下跳动的
  /// 效果」。
  final bool greyPlaceholder;

  /// 素材**还没解出第一帧**这段时间（本地素材解码中、云端那一支还在路上）是否摆
  /// 加载占位。
  ///
  /// `false`（默认，与改动前逐字一致）：这段什么都不画（画面上是空的，宠物身上
  /// 不会多出一枚毛球）——动作层 / 姿态层这些**叠在待机主体上**的图层要的就是这个，
  /// 否则每次起播那几帧都会在宠物身上闪一枚毛球。
  ///
  /// `true`：这段摆加载占位（颜色见 [greyPlaceholder]）。宠物卡的**待机主体**这一档
  /// 要它：本地素材解码中 / 云端那一支落盘后解码中都是"形象还没出来"的过渡期，摆灰
  /// 毛球比留一片空白更贴用户口径，「云端那一支读不出来 ⇒ 回退包内素材」那次换图
  /// 之间也不会闪一下空白。
  final bool placeholderWhileDecoding;

  /// 看不见时（主 Tab 切走 / 被不透明路由盖住）改画的**静态首帧**本地文件路径。
  ///
  /// 与 [pauseStillAsset] 一起只服务「动图暂停」这一档：动画 WebP 由引擎自己按素材
  /// 帧率驱动，**不受 `TickerMode` 管**，页面看不见时仍会持续解码；给了静态首帧
  /// 就把动图换成它（详见 `pet_animated_frame_pause.dart`）。
  ///
  /// 两个都为空的调用点（动作层 / 姿态层这些**没有首帧**的图层）不暂停：那里没有
  /// 可换的静态图，换成占位反而会在切走 / 切回时闪一下。
  final String? pauseStillFilePath;

  /// 同上，包内静态首帧素材路径（云端首帧目录不可用时的兜底那一支）。
  final String? pauseStillAsset;

  final Key imageKey;
  final BoxFit fit;
  final Alignment alignment;
  final int cacheWidth;

  @override
  State<HomeImage> createState() => HomeImageState();
}

class HomeImageState extends State<HomeImage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _revealController;
  bool _reduceMotion = false;
  bool _revealScheduled = false;

  @override
  void initState() {
    super.initState();
    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion != reduceMotion) {
      _reduceMotion = reduceMotion;
      if (reduceMotion) _revealController.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant HomeImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.networkUrl != oldWidget.networkUrl ||
        widget.asset != oldWidget.asset ||
        widget.showFallback != oldWidget.showFallback ||
        widget.cacheWidth != oldWidget.cacheWidth) {
      _revealScheduled = false;
      _revealController.value = _reduceMotion ? 1 : 0;
    }
  }

  @override
  void dispose() {
    _revealController.dispose();
    super.dispose();
  }

  void _scheduleReveal() {
    if (_revealScheduled || !mounted) return;
    _revealScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_reduceMotion) {
        _revealController.value = 1;
      } else {
        unawaited(_revealController.forward(from: 0));
      }
    });
  }

  /// `Image` 的帧序号回调（见 [HomeImage.onFrameNumber]）。
  ///
  /// **在 `build` 里被调**：只把序号写进调用方给的 notifier，不 setState，也**原样返回
  /// child**——渲染结果与不挂这个 builder 时逐字相同。[HomeImage.onFrameNumber] 为空时
  /// 传 `null`，`Image` 拿到的参数与改动前完全一致。
  Widget _frameBuilder(
    BuildContext context,
    Widget child,
    int? frame,
    bool wasSynchronouslyLoaded,
  ) {
    if (frame != null) widget.onFrameNumber?.call(frame);
    return child;
  }

  ImageFrameBuilder? get _frameBuilderOrNull =>
      widget.onFrameNumber == null ? null : _frameBuilder;

  /// `Image` 的 `frameBuilder`：调用方要「解码等待期占位」
  /// （[HomeImage.placeholderWhileDecoding]）时，**还没解出第一帧**这段时间顶一枚
  /// 毛球（颜色见 [HomeImage.greyPlaceholder]）；不要这一档时逐字沿用改动前的参数
  /// （原来这段什么都不画，画面上是一片空白）。
  ImageFrameBuilder? get _loadingFrameBuilder {
    if (!widget.placeholderWhileDecoding) return _frameBuilderOrNull;
    return (context, child, frame, wasSynchronouslyLoaded) {
      if (frame != null) widget.onFrameNumber?.call(frame);
      return frame == null && !wasSynchronouslyLoaded
          ? _loadingPlaceholder()
          : child;
    };
  }

  /// 加载占位：灰色档见 [HomeImage.greyPlaceholder]，默认是原来那枚棕色毛球。
  ///
  /// [key] 只给「调用方要求占位顶着 [HomeImage.imageKey] 出现」的那几档（原来直接
  /// `HomeImageLoadingPlaceholder(key: widget.imageKey)` 的位置），键口径不变。
  Widget _loadingPlaceholder({Key? key}) =>
      HomeImageLoadingPlaceholder(key: key, grey: widget.greyPlaceholder);

  /// 本地素材（[asset]）的渲染：解码出第一帧之前摆加载占位（见
  /// [HomeImage.placeholderWhileDecoding]），解码失败时回退 [fallbackAsset]，递归一层
  /// 到底为止（兜底素材自己再失败就出占位，不再无限递归）。
  ///
  /// **没有 [fallbackAsset] 可退时也给加载占位**（2026-10-14）：品种舞台动作 / 持续姿态
  /// 这些层只有一个包内素材可退——注册表里那一支**已经整批上云并从包里下线**的品种
  /// （现网 141 套里 67 套）退无可退。此前这种情况 `errorBuilder` 是 `null`，引擎按
  /// 「读不出来」处理，画面上就是**一片空白**；改成占位后与「云端还没下好」的观感一致，
  /// 也不会把「素材缺失」这类内部状态伪装成正常画面。
  Widget _assetImage(String asset) {
    final fallback = widget.fallbackAsset;
    return Image.asset(
      asset,
      key: widget.imageKey,
      fit: widget.fit,
      alignment: widget.alignment,
      cacheWidth: widget.cacheWidth,
      frameBuilder: _loadingFrameBuilder,
      errorBuilder: (fallback == null || fallback == asset)
          ? (_, _, _) => _loadingPlaceholder()
          : (_, _, _) => _assetImage(fallback),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 看不见时改画静态首帧（见 `PetAnimatedFramePause`）：动图不归 `TickerMode` 管，
    // 不换就会在主 Tab 切走 / 被不透明路由盖住时一直按素材帧率解码。
    final pausedStill = _pausedStillLayer();
    if (pausedStill != null) {
      // 看不见时（主 Tab 切走 / 被二级页盖住 / App 退后台 / 滚到屏幕外很远）改画
      // 静态首帧。
      //
      // ⚠ 「按视口暂停」2026-11-23 回退过一次、2026-11-24 又按新口径恢复：余量现在
      // 是 `PetSizes.homePetCardPauseMargin`（240dp），换层只发生在卡片**完全离屏**
      // 处；卡片本身也由首页列表保活、不再销毁重建。两轮口径与真机证据见
      // `pet_animated_frame_pause.dart` 的类注释。
      return PetAnimatedFramePause(
        animated: _buildImageLayer(),
        still: pausedStill,
      );
    }
    return _buildImageLayer();
  }

  /// 暂停时改画的**静态首帧**（没有可换的首帧时返回 `null`＝这一档不暂停）。
  ///
  /// 取图顺序与动图本体一致：云端静态首帧文件优先，其次包内静态首帧素材；两级都读
  /// 不出来时退回本图层的既有兜底（[allowAssetFallback] 时回退 [asset]，否则占位），
  /// 所以暂停这一档**不会**比动图那一档更容易露出破图。
  Widget? _pausedStillLayer() {
    final stillPath = widget.pauseStillFilePath?.trim();
    final stillAsset = widget.pauseStillAsset?.trim();
    final hasPath = stillPath != null && stillPath.isNotEmpty;
    final hasAsset = stillAsset != null && stillAsset.isNotEmpty;
    if (!hasPath && !hasAsset) return null;
    final fallback = widget.allowAssetFallback
        ? _assetImage(widget.asset)
        : _loadingPlaceholder(key: widget.imageKey);
    if (hasPath) {
      return Image.file(
        File(stillPath),
        key: widget.imageKey,
        fit: widget.fit,
        alignment: widget.alignment,
        cacheWidth: widget.cacheWidth,
        errorBuilder: (_, _, _) =>
            hasAsset ? _pausedStillAssetImage(stillAsset, fallback) : fallback,
      );
    }
    return _pausedStillAssetImage(stillAsset!, fallback);
  }

  /// 包内静态首帧那一层（[pauseStillAsset]）：读不出来就退 [fallback]。
  ///
  /// 与 [_assetImage] 分开：这里画的是**静态首帧**，不挂解码期占位与帧序号回调
  /// （它没有动图帧序，也不该在暂停态再顶一枚毛球）。
  Widget _pausedStillAssetImage(String asset, Widget fallback) => Image.asset(
    asset,
    key: widget.imageKey,
    fit: widget.fit,
    alignment: widget.alignment,
    cacheWidth: widget.cacheWidth,
    errorBuilder: (_, _, _) => fallback,
  );

  /// 动图本体（暂停开关打开时就是这一层）。
  Widget _buildImageLayer() {
    final path = widget.filePath?.trim();
    if (path != null && path.isNotEmpty) {
      // 云端素材（已按清单 sha256 校验并落盘）：直接读本地文件，解码失败就回退
      // 包内 [asset]，语义与网络图「加载失败回退 asset」一致；关掉回退时（联调
      // 「只走云端」）出加载占位，不让包内素材把「云端这一支坏了」掩盖掉。
      return Image.file(
        File(path),
        key: widget.imageKey,
        fit: widget.fit,
        alignment: widget.alignment,
        cacheWidth: widget.cacheWidth,
        // 换 provider（动图 ↔ 静态首帧、卡片重建后重新挂载）时**保住上一帧**，不要
        // 先擦成空白再出新帧——那一帧空白在"滑回来"时就是一次肉眼可见的闪。
        // 同一函数的网络图那一档本来就开着 `gaplessPlayback`，文件这一档此前漏了。
        gaplessPlayback: true,
        frameBuilder: _loadingFrameBuilder,
        errorBuilder: (_, _, _) => widget.allowAssetFallback
            ? _assetImage(widget.asset)
            : _loadingPlaceholder(key: widget.imageKey),
      );
    }
    // 只认云端的图层：清单里声明了这一支（调用方据此关掉回退）但本地还没有文件时，
    // 停在加载占位，不回退包内素材。
    if (!widget.allowAssetFallback) {
      return _loadingPlaceholder(key: widget.imageKey);
    }
    final url = widget.networkUrl?.trim();
    if (url == null || url.isEmpty) {
      if (!widget.showFallback) {
        return _loadingPlaceholder(key: widget.imageKey);
      }
      return _assetImage(widget.asset);
    }
    final provider = ResizeImage.resizeIfNeeded(
      widget.cacheWidth,
      null,
      NetworkImage(url),
    );
    return AnimatedBuilder(
      animation: _revealController,
      builder: (context, child) {
        return Stack(
          fit: StackFit.expand,
          children: [
            if (_revealController.value < 1)
              Opacity(
                opacity: 1 - _revealController.value,
                child: _loadingPlaceholder(
                  key: const ValueKey('home-play-dog-loading-placeholder'),
                ),
              ),
            Opacity(opacity: _revealController.value, child: child),
          ],
        );
      },
      child: Image(
        key: widget.imageKey,
        image: provider,
        fit: widget.fit,
        alignment: widget.alignment,
        gaplessPlayback: true,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) {
            _scheduleReveal();
          }
          // 帧序号回调（接地相调制的实测相位）：只写 notifier，不影响渲染结果。
          if (frame != null) widget.onFrameNumber?.call(frame);
          return child;
        },
        errorBuilder: (_, _, _) {
          _scheduleReveal();
          return Image.asset(
            widget.asset,
            fit: widget.fit,
            alignment: widget.alignment,
            cacheWidth: widget.cacheWidth,
          );
        },
      ),
    );
  }
}

/// 「素材还没加载出来」的占位：一枚带绒尖的毛球 + 地面投影，**上下跳动**
/// （动效本身在画笔 [HomeImageFurBallPainter] 里：弹跳 + 落地挤压 + 绒尖摆动；
/// 系统开「减少动效」时停在静止相，见本 State 的 `_pulseController`）。
///
/// 两档颜色（[grey]）：
/// * 默认（棕）：原来那套「图片加载占位」的口径，与接入本参数之前逐像素一致；
/// * [grey] ＝ `true`：**灰色的毛球阴影** —— 宠物形象「还没加载出来」时摆的那一枚
///   （用户口径 2026-10-14：「卡片没加载出来形象的时候……就要一个灰色的毛球阴影
///   代表正在加载中」）。颜色与专属形象灰剪影同源（[PetColors.textTertiary] +
///   [PetColors.controlSoftShadow]），所以专属形象那一档的兜底毛球也是**同一个
///   widget**（见 `pet_spine_avatar_silhouette.dart` 的 `_furball`），不再各写一份。
class HomeImageLoadingPlaceholder extends StatefulWidget {
  const HomeImageLoadingPlaceholder({this.grey = false, super.key});

  /// 灰色档（宠物形象「正在加载」的灰色毛球阴影口径）；`false` ＝ 原来的棕色。
  ///
  /// 用户口径 2026-11-27（毛球小屋-宠物卡）：「加载默认形象时会闪出一下萨摩耶的
  /// webp 图作为过渡，过渡时加载阶段的图应该是灰色的毛球阴影最好还有上下跳动的
  /// 效果」。
  final bool grey;

  @override
  State<HomeImageLoadingPlaceholder> createState() =>
      HomeImageLoadingPlaceholderState();
}

class HomeImageLoadingPlaceholderState
    extends State<HomeImageLoadingPlaceholder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  bool _pulseStarted = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
      value: 0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulseController
        ..stop()
        ..value = 1;
      return;
    }
    if (!_pulseStarted) {
      _pulseStarted = true;
      unawaited(_pulseController.repeat());
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 两档只差颜色：几何（球心 0.5/0.58、半径 0.19·短边）、绒尖数量与弹跳相位
    // 全部共用同一支画笔，不另写第二份绘制。
    final painter = widget.grey
        ? HomeImageFurBallPainter(
            _pulseController,
            layerColor: PetColors.textTertiary,
            shapeColor: PetColors.textTertiary,
            shadowColor: PetColors.controlSoftShadow,
          )
        : HomeImageFurBallPainter(_pulseController);
    return SizedBox.expand(child: CustomPaint(painter: painter));
  }
}
