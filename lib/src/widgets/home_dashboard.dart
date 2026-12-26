import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/feature_flags.dart';
import '../happy_time/covers/happy_time_cover_providers.dart';
import '../home/home_messages.dart';
import '../home/home_models.dart';
import '../theme/pet_home_liquid_glass_tokens.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
export 'home_image.dart';
import 'home_card_frame.dart';
import 'home_liquid_glass_rim.dart';
import 'home_pet_identity_entry.dart';
import 'pet_animated_frame_pause.dart';
import 'pet_sticker_icon.dart';
import 'photo_backdrop_carousel.dart';
import 'soft_edge_feather.dart';
import 'viewport_visibility.dart';

/// 首页宠物舞台卡。
///
/// 整张玻璃卡与首页其它卡片左右对齐、高 280dp；猫狗默认动画铺满整张卡。
class HomePlayCard extends StatelessWidget {
  const HomePlayCard({
    required this.animationAsset,
    required this.stillAsset,
    required this.messages,
    this.sharedByDisplayName,
    this.frosted = false,
    this.edgeStyle = HomeCardEdgeStyle.frostedGlass,
    this.liquidGlass,
    super.key,
  });

  /// 当前物种对应的默认循环动画。
  final String animationAsset;

  /// [animationAsset] 的静态首帧：解码前、减少动效及离屏暂停时显示。
  final String stillAsset;

  /// 卡片文案目录（语言注入）。
  final HomeMessageCatalog messages;

  /// 分享卡片来源；非空时展示来源标签。
  final String? sharedByDisplayName;

  /// 毛球小屋卡片毛玻璃：开启时沿卡片圆角叠加羽化柔边。
  final bool frosted;

  /// 毛玻璃开启时使用的边缘风格。
  final HomeCardEdgeStyle edgeStyle;

  /// 全局标准液态玻璃边框材质；非空时走共享的液态玻璃边框分支。
  final HomeLiquidGlassMaterial? liquidGlass;

  @override
  Widget build(BuildContext context) {
    final sharedOwner = sharedByDisplayName?.trim();
    final isShared = sharedOwner != null && sharedOwner.isNotEmpty;
    return RepaintBoundary(
      child: HomeCardFrame(
        height: PetSizes.homePetStageCardHeight,
        key: const ValueKey('home-play-card'),
        style: frosted ? edgeStyle : HomeCardEdgeStyle.plain,
        liquidGlass: liquidGlass,
        radius: 28,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF3F6FF), Color(0xFFF8FAFC), Color(0xFFE5F1ED)],
          stops: [0, 0.48, 1],
        ),
        auroraColors: PetColors.homePetCardAuroraColors,
        glassAuroraAlpha: PetColors.homePetCardAuroraAlpha,
        glassSurfaceOpacity: PetColors.homePetCardSurfaceOpacity,
        rimHighlight: PetColors.homePetCardRimHighlight,
        rimInnerEdge: PetColors.homePetCardRimInnerEdge,
        rimCornerBloom: PetColors.homePetCardRimCornerBloom,
        rimBorderWidth: PetColors.homePetCardRimBorderWidth,
        outlineColor: PetColors.homePetCardOutline,
        outlineWidth: 1,
        plainBorder: Border.all(color: PetColors.surface),
        paperLayers: 2,
        stackFit: StackFit.expand,
        background: _buildStageImage(context),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (isShared)
              Positioned(
                key: const ValueKey('home-shared-pet-source'),
                top: 15,
                left: 15,
                child: Container(
                  width: 116,
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xDBFFFFFF),
                    border: Border.all(color: const Color(0xE0FFFFFF)),
                    borderRadius: BorderRadius.circular(9),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0C0F172A),
                        offset: Offset(0, 5),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      messages.sharedPetTitle(sharedOwner),
                      maxLines: 1,
                      softWrap: false,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: Color(0xFF527C75),
                        fontSize: PetTextSize.caption,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ),
                ),
              ),
            const Positioned(
              top: 0,
              right: 0,
              child: HomePetIdentityEntry(
                key: ValueKey('home-pet-identity-entry'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 全幅舞台画面；减少动效、解码等待、离屏与退后台时只保留同一支素材的首帧。
  Widget _buildStageImage(BuildContext context) {
    final still = Image.asset(
      stillAsset,
      key: const ValueKey('home-play-pet-still'),
      fit: BoxFit.cover,
      alignment: Alignment.center,
      excludeFromSemantics: true,
    );
    if (MediaQuery.disableAnimationsOf(context)) return still;

    final animated = Image.asset(
      animationAsset,
      key: const ValueKey('home-play-pet-animated'),
      fit: BoxFit.cover,
      alignment: Alignment.center,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (frame == null && !wasSynchronouslyLoaded) return still;
        return child;
      },
      errorBuilder: (_, _, _) => still,
    );
    return ViewportVisibility(
      margin: PetSizes.homePetCardPauseMargin,
      child: PetAnimatedFramePause(animated: animated, still: still),
    );
  }
}

class HomeFamilyMomentCard extends StatelessWidget {
  const HomeFamilyMomentCard({
    required this.onTap,
    this.messages = const HomeMessageCatalog.chinese(),
    this.species = HomePetSpecies.unknown,
    this.breed = '',
    super.key,
  });

  final HomeMessageCatalog messages;
  final HomePetSpecies species;

  /// 当前宠物的**成年规范品种**（`petBreedCanonicalName` 的结果），用于解析云端
  /// 品种封面；空串表示不解析，直接用包内 6 张。
  final String breed;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _Pressable(
      semanticLabel: messages.happyTimeOpenTodaySemantic,
      onTap: onTap,
      child: Container(
        key: const ValueKey('home-family-moment-card'),
        height: 226,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFFD9D5D1),
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
              color: Color(0x370F172A),
              offset: Offset(0, 20),
              blurRadius: 46,
            ),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _ConnectedFamilyMoment(
              messages: messages,
              species: species,
              breed: breed,
            ),
            // 柔边颜色跟随首页纯白底：默认的暖白（canvas）会在白底上留下一圈
            // 看得见的暖色晕。
            const Positioned.fill(
              child: SoftEdgeFeather(radius: 30, color: PetColors.homeCanvas),
            ),
            // 2026-11-11 用户口径（逐字）：「稍微偏玻璃效果」——照片卡重新挂回
            // 首页共享的液态玻璃高光边（`HomeLiquidGlassRim`，与其它模块卡
            // 同一条），照片本身仍保留减轻后的压图蒙版，不再叠磨砂面。
            const Positioned.fill(
              child: HomeLiquidGlassRim(
                key: ValueKey('home-family-moment-rim'),
                radius: 30,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 快乐时光卡的底图来源。
enum _HappyTimePhotoSource {
  /// 云端品种封面（磁盘文件）。
  cover,

  /// 包内兜底图（清单不可用 / 没有该品种封面时）。
  bundled,

  /// 目标品种封面还在下载：不铺照片（露出卡片自身底色），不下发别的品种的照片。
  pending,
}

class _ConnectedFamilyMoment extends StatelessWidget {
  const _ConnectedFamilyMoment({
    required this.messages,
    required this.species,
    required this.breed,
  });

  final HomeMessageCatalog messages;
  final HomePetSpecies species;
  final String breed;

  @override
  Widget build(BuildContext context) {
    final fallbackPhotos = homeHappyTimePhotosFor(species);
    if (!debugShowHappyTimeBreedCovers || breed.trim().isEmpty) {
      return _buildBody(context, fallbackPhotos, _HappyTimePhotoSource.bundled);
    }
    final coverSpecies = species == HomePetSpecies.dog ? 'dog' : 'cat';
    return Consumer(
      builder: (context, ref, _) {
        final cache = ref.watch(happyTimeCoverCacheProvider);
        // 先走同步命中：以前下载过的品种在切宠物的第一帧就是对应品种的封面。
        final ready = cache.tryImagesForSync(
          breed: breed,
          species: coverSpecies,
        );
        final coverState = ref.watch(
          happyTimeCoverImagesProvider(
            HappyTimeCoverQuery(breed: breed, species: coverSpecies),
          ),
        );
        final coverPhotos = ready ?? coverState.asData?.value;
        if (coverPhotos != null && coverPhotos.length == 3) {
          return _buildBody(context, coverPhotos, _HappyTimePhotoSource.cover);
        }
        // 清单已到手、只是这一套的图还在下载：用中性占位，不拿包内兜底图顶上，
        // 否则会先闪一张别的品种（萨摩耶）再切到目标品种。
        // 清单都没到手（冷启动 / 离线）时仍用包内兜底图，保证卡片不是空白。
        final pending = cache.hasAnyManifest && coverState.isLoading;
        return _buildBody(
          context,
          pending ? const <String>[] : fallbackPhotos,
          pending
              ? _HappyTimePhotoSource.pending
              : _HappyTimePhotoSource.bundled,
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    List<String> photos,
    _HappyTimePhotoSource source,
  ) {
    final showPhoto = source != _HappyTimePhotoSource.pending;
    return Stack(
      fit: StackFit.expand,
      children: [
        SizedBox.expand(
          key: const ValueKey('home-family-photo'),
          child: showPhoto
              ? PhotoBackdropCarousel(
                  assets: photos,
                  borderRadius: 30,
                  // 品种封面（猫 1:1 / 狗 3:2）比卡片（约 1.7:1）窄，满铺只能裁上下：
                  // 顶部对齐保住 HEAD（2026-11-13 用户口径：「狸花猫的头被盖住了
                  // 一半……最好能把猫头全部展示出来」），居中会把猫头顶削掉 20%。
                  alignment: source == _HappyTimePhotoSource.cover
                      ? Alignment.topCenter
                      : Alignment.center,
                  // 包内兜底图只有猫组第 1 张需要保头，其余保持居中，别把底部内容
                  // 白白裁掉（用户口径：「另外两张不变」）。
                  alignments: source == _HappyTimePhotoSource.bundled
                      ? homeHappyTimePhotoAlignmentsFor(species)
                      : null,
                  imageProviderFor: source == _HappyTimePhotoSource.cover
                      ? (source) => FileImage(File(source))
                      : null,
                  overlayBuilder: (context, index, reduceMotion) => <Widget>[
                    // 左侧与底部浅色渐变，保证深色文案在照片上依然可读。
                    // 2026-11-11 用户口径「卡片入口的图片的白色蒙版太重了，图片都看不清了」
                    // ——左侧峰值 60%、中段 15%、底部 20%，照片主体透出来。
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: <Color>[
                            Color(0x99FFFFFF),
                            Color(0x26FFFFFF),
                            Color(0x00FFFFFF),
                          ],
                          stops: <double>[0, 0.55, 1],
                        ),
                      ),
                    ),
                    const Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 92,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: <Color>[
                              Color(0x33FFFFFF),
                              Color(0x00FFFFFF),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 26,
                      right: 20,
                      child: PhotoCarouselDots(
                        count: photos.length,
                        index: index,
                        reduceMotion: reduceMotion,
                      ),
                    ),
                  ],
                )
              : const SizedBox.shrink(),
        ),
        Positioned(
          top: 14,
          left: 18,
          right: 18,
          child: Row(
            children: [
              const PetStickerIcon(
                PetAssets.happyTimeEntryIcon,
                key: ValueKey('home-family-moment-entry-icon'),
                size: 40,
              ),
              const SizedBox(width: PetSpacing.s1),
              Flexible(
                child: Text(
                  messages.happyTimeTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: Color(0xFF463A35),
                    fontSize: PetTextSize.section,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
            ],
          ),
        ),
        // 2026-11-11 用户口径（逐字）：「文案还是恢复原来的位置和大小吧」——回到
        // 卡片底部、20pt 主文案；颜色沿用上一轮要求的黑色 `PetColors.text`。
        Positioned(
          left: 19,
          right: 18,
          bottom: 20,
          child: Text(
            messages.happyTimeMomentsPitch,
            maxLines: 2,
            overflow: TextOverflow.clip,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.pageTitle,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

/// 快乐时光满铺照片卡按物种取底图：狗狗用狗狗组，其余（含未知）
/// 回退猫咪组。照片卡使用这份素材清单（见 [PetAssets.homeHappyTime*Photos]），
/// 新增素材只改 token。
List<String> homeHappyTimePhotosFor(HomePetSpecies species) =>
    species == HomePetSpecies.dog
    ? PetAssets.homeHappyTimeDogPhotos
    : PetAssets.homeHappyTimeCatPhotos;

/// 包内兜底图的**逐张**裁切基准（与 [homeHappyTimePhotosFor] 一一对应）。
///
/// 只有猫组第 1 张的头顶贴着画面上沿（卡片约 1.7:1，居中裁切会把耳朵切平），给它
/// 一个略微上移的基准 `Alignment(0, -0.75)`：头顶刚好露出、又不像纯顶部对齐那样
/// 把胸口和爪子一起裁掉；其余 5 张居中裁切的构图本来就完整，保持居中——2026-11-13
/// 用户口径：「只有第一张猫头的稍微做一下处理，另外两张不变」。
List<Alignment> homeHappyTimePhotoAlignmentsFor(HomePetSpecies species) =>
    species == HomePetSpecies.dog
    ? const <Alignment>[Alignment.center, Alignment.center, Alignment.center]
    : const <Alignment>[
        Alignment(0, -0.75),
        Alignment.center,
        Alignment.center,
      ];

// /// 宠物卡左上角点赞徽标：白色胶囊 + 珊瑚心形 + 计数，计数用 FittedBox
// /// 收缩，避免长数字撑破布局；红心与数量下方追加细进度条，表达累计爱心
// /// 到下一等级的进度（满级为满条）。爱心使用 Material 圆润心形图标
// /// [LucideIcons.heart]，不重复手绘贝塞尔路径。
// class _PetLikeBadge extends StatelessWidget {
//   const _PetLikeBadge({
//     required this.count,
//     required this.levelProgress,
//     this.frozen = false,
//     this.frozenLabel = '',
//     this.messages = const HomeMessageCatalog.chinese(),
//   });
//
//   /// 卡片文案目录（语言注入）；不传时回落中文，保持既有默认口径。
//   final HomeMessageCatalog messages;
//
//   final int count;
//   final double levelProgress;
//   final bool frozen;
//   final String frozenLabel;
//
//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       padding: const EdgeInsets.fromLTRB(
//         _likeBadgePaddingLeft,
//         _likeBadgePaddingTop,
//         _likeBadgePaddingLeft,
//         _likeBadgePaddingTop,
//       ),
//       decoration: BoxDecoration(
//         color: const Color(0xDBFFFFFF),
//         border: Border.all(color: const Color(0xE0FFFFFF)),
//         borderRadius: BorderRadius.circular(12),
//         boxShadow: const [
//           BoxShadow(
//             color: Color(0x0C0F172A),
//             offset: Offset(0, 5),
//             blurRadius: 12,
//           ),
//         ],
//       ),
//       child: IntrinsicWidth(
//         child: Column(
//           mainAxisSize: MainAxisSize.min,
//           crossAxisAlignment: CrossAxisAlignment.stretch,
//           children: [
//             Row(
//               mainAxisSize: MainAxisSize.min,
//               children: [
//                 const ComicIcon(
//                   LucideIcons.heart,
//                   size: _likeBadgeIconSize,
//                   color: PetColors.likeHeart,
//                 ),
//                 const SizedBox(width: 4),
//                 FittedBox(
//                   fit: BoxFit.scaleDown,
//                   child: Text(
//                     '$count',
//                     maxLines: 1,
//                     softWrap: false,
//                     textScaler: PetType.fixedTextScaler,
//                     style: const TextStyle(
//                       color: PetColors.likeHeart,
//                       fontSize: _homeCss12FontSize,
//                       height: 1.4,
//                       fontWeight: FontWeight.w700,
//                     ),
//                   ),
//                 ),
//                 if (frozen) ...[
//                   const SizedBox(width: 6),
//                   Container(
//                     width: 1,
//                     height: 12,
//                     color: PetColors.info.withValues(alpha: 0.25),
//                   ),
//                   const SizedBox(width: 6),
//                   const ComicIcon(
//                     LucideIcons.snowflake,
//                     size: 13,
//                     color: PetColors.info,
//                   ),
//                   const SizedBox(width: 3),
//                   FittedBox(
//                     fit: BoxFit.scaleDown,
//                     child: Text(
//                       frozenLabel.isEmpty
//                           ? messages.frozenBadgeLabel
//                           : frozenLabel,
//                       maxLines: 1,
//                       softWrap: false,
//                       textScaler: PetType.fixedTextScaler,
//                       style: const TextStyle(
//                         color: PetColors.info,
//                         fontSize: PetType.micro,
//                         height: 1.2,
//                         fontWeight: FontWeight.w700,
//                       ),
//                     ),
//                   ),
//                 ],
//               ],
//             ),
//             const SizedBox(height: 5),
//             ClipRRect(
//               borderRadius: BorderRadius.circular(PetRadius.round),
//               child: LinearProgressIndicator(
//                 value: levelProgress.clamp(0.0, 1.0),
//                 minHeight: 5,
//                 backgroundColor: PetColors.peach,
//                 color: PetColors.coral,
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }

// /// 一次「互动爱心值」的飞心：爱心从宠物身上（[from]）起飞，沿一条上抛弧线飞到
// /// 左上角爱心档案徽标里的那颗心（[to]），途中带一个「+1」，抵达即回调
// /// [onCompleted] 自清理。
// ///
// /// 与 [_PetLikeBurst]（双击点赞在落点原地爆开）的分工：这条是**有方向的位移**，
// /// 要把「爱心值进了爱心档案」这件事讲清楚——用户点一下互动动作（摸头 / 握手 /
// /// 撸狗 / 舔屏）时，爱心起点就是狗身上；数字涨没涨看左上角徽标。
// ///
// /// 观感分四段：起手弹一下（缩放 0→1，easeOutBack）→ 弧线飞行 → 抵达前收小并
// /// 淡出 → 徽标自己的计数弹一下（`_likePopScale`，由点赞链路刷新 count 触发）。
// /// 整段只重绘本层（内层 RepaintBoundary）。
// class _PetHeartFlight extends StatefulWidget {
//   const _PetHeartFlight({
//     required this.from,
//     required this.to,
//     required this.onCompleted,
//     super.key,
//   });
//
//   /// 起飞点（卡片局部坐标）：宠物绘制框的中心。
//   final Offset from;
//
//   /// 落点（卡片局部坐标）：爱心档案徽标里那颗心形的中心。
//   final Offset to;
//
//   final VoidCallback onCompleted;
//
//   @override
//   State<_PetHeartFlight> createState() => _PetHeartFlightState();
// }
//
// class _PetHeartFlightState extends State<_PetHeartFlight>
//     with SingleTickerProviderStateMixin {
//   /// 一遍飞心时长（毫秒）。比双击爆发（900ms）略短：这是「值到账」的提示，
//   /// 不该比动作本身还抢戏。
//   static const _duration = Duration(milliseconds: 780);
//
//   /// 起手「弹出来」占的比例。
//   static const _popEnd = 0.18;
//
//   /// 抵达前开始收小、淡出的比例。
//   static const _settleStart = 0.82;
//
//   /// 「+1」相对爱心中心的偏移（dp）：右上方，不挡住爱心。
//   static const _plusOffset = Offset(7, -26);
//
//   late final AnimationController _controller;
//   late final Animation<double> _progress;
//   bool _completed = false;
//
//   @override
//   void initState() {
//     super.initState();
//     _controller = AnimationController(vsync: this, duration: _duration)
//       ..addStatusListener(_handleStatus);
//     // 位移用 easeInOutCubic：起步与落点都收着，中段最快，像被「吸」进徽标。
//     _progress = CurvedAnimation(
//       parent: _controller,
//       curve: Curves.easeInOutCubic,
//     );
//     unawaited(_controller.forward());
//   }
//
//   void _handleStatus(AnimationStatus status) {
//     if (status != AnimationStatus.completed || _completed || !mounted) return;
//     _completed = true;
//     widget.onCompleted();
//   }
//
//   @override
//   void dispose() {
//     _controller
//       ..removeStatusListener(_handleStatus)
//       ..dispose();
//     super.dispose();
//   }
//
//   /// 二次贝塞尔：控制点在起点上方偏内，于是轨迹先「抬起来」再甩向徽标，
//   /// 不是一条生硬的直线。
//   Offset _pointAt(double t) {
//     final from = widget.from;
//     final to = widget.to;
//     final control = Offset(
//       from.dx + (to.dx - from.dx) * 0.12,
//       from.dy + (to.dy - from.dy) * 0.78,
//     );
//     final u = 1 - t;
//     return Offset(
//       u * u * from.dx + 2 * u * t * control.dx + t * t * to.dx,
//       u * u * from.dy + 2 * u * t * control.dy + t * t * to.dy,
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return RepaintBoundary(
//       child: AnimatedBuilder(
//         animation: _controller,
//         builder: (context, child) {
//           final raw = _controller.value;
//           final t = _progress.value;
//           final center = _pointAt(t);
//           final scale = raw < _popEnd
//               ? 0.3 + 0.7 * Curves.easeOutBack.transform(raw / _popEnd)
//               : raw < _settleStart
//               ? 1.0
//               : 1.0 -
//                     0.45 *
//                         Curves.easeIn.transform(
//                           (raw - _settleStart) / (1 - _settleStart),
//                         );
//           final opacity = raw < 0.08
//               ? raw / 0.08
//               : raw > _settleStart
//               ? 1 -
//                     Curves.easeIn.transform(
//                       (raw - _settleStart) / (1 - _settleStart),
//                     )
//               : 1.0;
//           // 飞行途中轻轻摆一下：纯位移看着像贴纸平移，加一点角度更像「飘过去」。
//           final rotation = math.sin(t * math.pi * 2) * 0.10;
//           return Stack(
//             clipBehavior: Clip.none,
//             children: [
//               Positioned(
//                 left: center.dx - _likeBadgeIconSize,
//                 top: center.dy - _likeBadgeIconSize,
//                 child: Opacity(
//                   opacity: opacity.clamp(0.0, 1.0),
//                   child: Transform.rotate(
//                     angle: rotation,
//                     child: Transform.scale(
//                       scale: scale,
//                       child: const SizedBox(
//                         width: _likeBadgeIconSize * 2,
//                         height: _likeBadgeIconSize * 2,
//                         child: Center(
//                           child: ComicIcon(
//                             LucideIcons.heart,
//                             size: 30,
//                             color: PetColors.likeHeart,
//                             shadows: [
//                               Shadow(
//                                 color: PetColors.likeHeartSoft,
//                                 blurRadius: 10,
//                               ),
//                               Shadow(color: PetColors.onCoral, blurRadius: 3),
//                             ],
//                           ),
//                         ),
//                       ),
//                     ),
//                   ),
//                 ),
//               ),
//               Positioned(
//                 left: center.dx + _plusOffset.dx,
//                 top: center.dy + _plusOffset.dy,
//                 child: Opacity(
//                   opacity: (opacity * 1.15).clamp(0.0, 1.0),
//                   child: const Text(
//                     '+1',
//                     maxLines: 1,
//                     softWrap: false,
//                     textScaler: PetType.fixedTextScaler,
//                     style: TextStyle(
//                       color: PetColors.likeHeart,
//                       fontSize: PetType.body,
//                       fontWeight: FontWeight.w700,
//                       shadows: [
//                         Shadow(color: PetColors.onCoral, blurRadius: 4),
//                         Shadow(color: PetColors.onCoral, blurRadius: 8),
//                       ],
//                     ),
//                   ),
//                 ),
//               ),
//             ],
//           );
//         },
//       ),
//     );
//   }
// }
//
// /// 一次双击点赞的完整动画：主心形弹性放大 → 上浮 + 轻微摇摆 + 淡出，
// /// 同时迸发 6 颗珊瑚/蜂蜜金小爱心粒子，播完回调 [onCompleted] 自清理。
// class _PetLikeBurst extends StatefulWidget {
//   const _PetLikeBurst({
//     required this.position,
//     required this.seed,
//     required this.onCompleted,
//     super.key,
//   });
//
//   final Offset position;
//   final int seed;
//   final VoidCallback onCompleted;
//
//   @override
//   State<_PetLikeBurst> createState() => _PetLikeBurstState();
// }
//
// class _PetLikeBurstState extends State<_PetLikeBurst>
//     with SingleTickerProviderStateMixin {
//   static const _duration = Duration(milliseconds: 900);
//
//   late final AnimationController _controller;
//   bool _completed = false;
//
//   @override
//   void initState() {
//     super.initState();
//     _controller = AnimationController(vsync: this, duration: _duration)
//       ..addStatusListener(_handleStatus);
//     unawaited(_controller.forward());
//   }
//
//   void _handleStatus(AnimationStatus status) {
//     if (status != AnimationStatus.completed || _completed || !mounted) return;
//     _completed = true;
//     widget.onCompleted();
//   }
//
//   @override
//   void dispose() {
//     _controller
//       ..removeStatusListener(_handleStatus)
//       ..dispose();
//     super.dispose();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return CustomPaint(
//       painter: _PetLikeBurstPainter(
//         animation: _controller,
//         position: widget.position,
//         seed: widget.seed,
//       ),
//     );
//   }
// }
//
// class _PetLikeBurstPainter extends CustomPainter {
//   _PetLikeBurstPainter({
//     required this.animation,
//     required this.position,
//     required this.seed,
//   }) : super(repaint: animation);
//
//   final Animation<double> animation;
//   final Offset position;
//   final int seed;
//
//   static const _popEnd = 0.2;
//   static const _floatStart = 0.14;
//   static const _floatEnd = 0.88;
//   static const _fadeStart = 0.68;
//   static const _particleCount = 6;
//
//   @override
//   void paint(Canvas canvas, Size size) {
//     final t = animation.value;
//     final center = position;
//
//     final pop = (t / _popEnd).clamp(0.0, 1.0);
//     final scale = t < _popEnd
//         ? 0.2 + 0.92 * Curves.easeOutBack.transform(pop)
//         : 1.12 -
//               0.12 *
//                   Curves.easeOut.transform(
//                     ((t - _popEnd) / (1 - _popEnd)).clamp(0.0, 1.0),
//                   );
//     final float = ((t - _floatStart) / (_floatEnd - _floatStart)).clamp(
//       0.0,
//       1.0,
//     );
//     final floatCurve = Curves.easeOut.transform(float);
//     final drift = math.sin(t * math.pi * 3) * 7 * floatCurve;
//     final dy = -88 * floatCurve;
//     final opacity = t < 0.08
//         ? t / 0.08
//         : (t > _fadeStart ? 1 - (t - _fadeStart) / (1 - _fadeStart) : 1.0);
//     final rotation = math.sin(t * math.pi * 2.2) * 0.07 * floatCurve;
//
//     final heartPath = _petLikeHeartPath().shift(const Offset(-12, -19.5));
//     canvas.save();
//     canvas.translate(center.dx + drift, center.dy + dy);
//     canvas.rotate(rotation);
//     canvas.scale(scale);
//     canvas.drawPath(
//       heartPath.shift(const Offset(0, 1.6)),
//       Paint()
//         ..color = PetColors.likeHeartSoft.withValues(alpha: opacity * 0.9)
//         ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
//     );
//     canvas.drawPath(
//       heartPath,
//       Paint()..color = PetColors.likeHeart.withValues(alpha: opacity),
//     );
//     canvas.drawPath(
//       heartPath,
//       Paint()
//         ..color = Colors.white.withValues(alpha: opacity)
//         ..style = PaintingStyle.stroke
//         ..strokeWidth = 1.6
//         ..strokeJoin = StrokeJoin.round,
//     );
//     canvas.restore();
//
//     final particlePop = ((t - 0.02) / 0.5).clamp(0.0, 1.0);
//     final particleCurve = Curves.easeOutCubic.transform(particlePop);
//     final particleFade = t < 0.15
//         ? t / 0.15
//         : (t > 0.55 ? 1 - (t - 0.55) / 0.45 : 1.0);
//     for (var index = 0; index < _particleCount; index++) {
//       final angle =
//           math.pi * 2 / _particleCount * index + _seedUnit(index + 1) * 0.7;
//       final radius = 26 + 26 * particleCurve;
//       final particleCenter =
//           center + Offset(math.cos(angle), math.sin(angle)) * radius;
//       final size = 5.0 + 4.0 * _seedUnit(index + 7);
//       final color = index.isEven ? PetColors.honey : PetColors.likeHeart;
//       final alpha = particleFade * (0.75 + 0.25 * _seedUnit(index + 3));
//       canvas.save();
//       canvas.translate(particleCenter.dx, particleCenter.dy + dy * 0.35);
//       canvas.scale(size / 24);
//       canvas.drawPath(
//         heartPath,
//         Paint()..color = color.withValues(alpha: alpha.clamp(0.0, 1.0)),
//       );
//       canvas.restore();
//     }
//   }
//
//   double _seedUnit(int salt) {
//     final value = math.sin(seed * 12.9898 + salt * 78.233) * 43758.5453;
//     return value - value.floorToDouble();
//   }
//
//   @override
//   bool shouldRepaint(covariant _PetLikeBurstPainter oldDelegate) {
//     return oldDelegate.animation != animation ||
//         oldDelegate.position != position ||
//         oldDelegate.seed != seed;
//   }
// }
//
// /// 点赞心形路径（24 单位坐标系，中心在 (12, 24)）。
// Path _petLikeHeartPath() {
//   return Path()
//     ..moveTo(12, 24)
//     ..cubicTo(10.5, 22.8, 6.5, 20.3, 6.5, 17)
//     ..cubicTo(6.5, 15, 10.5, 15, 12, 17)
//     ..cubicTo(13.5, 15, 17.5, 15, 17.5, 17)
//     ..cubicTo(17.5, 20.3, 13.5, 22.8, 12, 24)
//     ..close();
// }

class _Pressable extends StatefulWidget {
  const _Pressable({
    required this.semanticLabel,
    required this.onTap,
    required this.child,
  });

  final String semanticLabel;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.985 : 1,
          duration: PetMotion.instant,
          child: widget.child,
        ),
      ),
    );
  }
}
