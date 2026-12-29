import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/feature_flags.dart';
import '../happy_time/covers/happy_time_cover_providers.dart';
import '../home/home_messages.dart';
import '../home/home_models.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'home_pet_identity_entry.dart';
import 'pet_pressable.dart';
import 'pet_stage_card.dart';
import 'photo_backdrop_carousel.dart';
import 'viewport_visibility.dart';
import 'word_blur_reveal_text.dart';

/// 首页宠物舞台卡。
///
/// 舞台卡体复用 [PetStageCard]；这里只组合主页特有的分享来源标签与身份证入口。
class HomePlayCard extends StatelessWidget {
  const HomePlayCard({
    required this.animationAsset,
    required this.stillAsset,
    required this.messages,
    this.sharedByDisplayName,
    this.needsProfileCompletion = false,
    this.onCompleteProfile,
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

  /// 「添加爱宠」极速建档后还没补齐五项资料。此时用底部 CTA 取代「身份证」入口。
  final bool needsProfileCompletion;

  /// 未完善档案的继续完善入口。
  final VoidCallback? onCompleteProfile;

  @override
  Widget build(BuildContext context) {
    final sharedOwner = sharedByDisplayName?.trim();
    final isShared = sharedOwner != null && sharedOwner.isNotEmpty;
    return PetStageCard(
      animationAsset: animationAsset,
      stillAsset: stillAsset,
      foreground: Stack(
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
          if (needsProfileCompletion && onCompleteProfile != null)
            Positioned(
              left: 14,
              right: 14,
              bottom: 14,
              child: Center(
                child: _HomeProfileCompletionEntry(
                  label: messages.incompleteProfileAction,
                  onTap: onCompleteProfile!,
                ),
              ),
            )
          else
            const Positioned(
              top: 0,
              right: 0,
              child: HomePetIdentityEntry(
                key: ValueKey('home-pet-identity-entry'),
              ),
            ),
        ],
      ),
    );
  }
}

class _HomeProfileCompletionEntry extends StatelessWidget {
  const _HomeProfileCompletionEntry({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      onTap: onTap,
      borderRadius: PetRadius.round,
      semanticLabel: label,
      clip: false,
      feedback: PetPressFeedback.none,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: PetSpacing.s4,
          vertical: PetSpacing.s2,
        ),
        decoration: BoxDecoration(
          color: PetColors.surface.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(PetRadius.round),
          border: Border.all(color: PetColors.surfaceBorder),
          boxShadow: PetShadows.xs,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                maxLines: 1,
                style: PetTypography.label.copyWith(
                  color: PetColors.text,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
              const SizedBox(width: PetSpacing.s1),
              const Icon(
                Icons.chevron_right_rounded,
                size: PetIconSize.small,
                color: PetColors.text,
              ),
            ],
          ),
        ),
      ),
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
    return ViewportVisibility(
      margin: PetMotion.wordBlurRevealEnterMargin,
      child: _Pressable(
        semanticLabel: messages.happyTimeOpenTodaySemantic,
        onTap: onTap,
        child: Container(
          key: const ValueKey('home-family-moment-card'),
          height: 226,
          clipBehavior: Clip.antiAlias,
          decoration: PetCardDecoration.face(color: const Color(0xFFD9D5D1)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _ConnectedFamilyMoment(
                messages: messages,
                species: species,
                breed: breed,
              ),
            ],
          ),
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
                  // 与卡片外框圆角一致，避免照片四角露出卡面底色。
                  borderRadius: PetRadius.card,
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
          // 去掉图标后标题直接靠左；保留 40dp 标题位，竖向位置与原来一致。
          child: SizedBox(
            height: 40,
            child: Align(
              alignment: Alignment.centerLeft,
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
          ),
        ),
        // 2026-11-11 用户口径（逐字）：「文案还是恢复原来的位置和大小吧」——回到
        // 卡片底部、20pt 主文案；颜色沿用上一轮要求的黑色 `PetColors.text`。
        Positioned(
          left: 19,
          right: 18,
          bottom: 20,
          child: WordBlurRevealText(
            text: messages.happyTimeMomentsPitch,
            segments: messages.happyTimeMomentsPitchSegments,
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
