import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../first_use/first_use_messages.dart';
import '../first_use/pet_profile_completion_messages.dart';
import '../home/home_models.dart';
import '../theme/pet_profile_completion_tokens.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_avatar_image.dart';
import '../widgets/pet_completion_pill_button.dart';
import '../widgets/profile_back_button.dart';

/// 「继续完善」第 5 步：按参考图排布的头像选择页。
///
/// 返回键 + 分段进度条 → 标题「选择头像」→ 圆形头像 → 「从相册选择 / 拍一张照」
/// 两枚描边胶囊 → 底部黑色「完成」胶囊。真实的选图、上传与保存仍由外层页面负责，
/// 这里只根据传入状态渲染并回调。
class PetProfileCompletionAvatarStep extends StatelessWidget {
  const PetProfileCompletionAvatarStep({
    required this.safeTop,
    required this.safeBottom,
    required this.messages,
    required this.currentStep,
    required this.stepCount,
    required this.species,
    required this.avatarPreview,
    required this.avatarUrl,
    required this.submitting,
    required this.pickingPhoto,
    required this.onBack,
    required this.onPickFromAlbum,
    required this.onTakePhoto,
    required this.onDone,
    super.key,
  });

  final double safeTop;
  final double safeBottom;
  final FirstUseMessageCatalog messages;
  final int currentStep;
  final int stepCount;
  final HomePetSpecies species;
  final Uint8List? avatarPreview;
  final String? avatarUrl;
  final bool submitting;
  final bool pickingPhoto;
  final VoidCallback onBack;
  final VoidCallback onPickFromAlbum;
  final VoidCallback onTakePhoto;
  final VoidCallback onDone;

  String get _fallbackAsset => switch (species) {
    HomePetSpecies.cat => PetAssets.petTypeCatPortrait,
    HomePetSpecies.dog ||
    HomePetSpecies.unknown => PetAssets.petTypeDogPortrait,
  };

  @override
  Widget build(BuildContext context) {
    final preview = avatarPreview;
    final networkUrl = avatarUrl?.trim();
    final hasNetworkPhoto = networkUrl != null && networkUrl.isNotEmpty;
    final hasPhoto = preview != null || hasNetworkPhoto;

    final Widget avatarImage;
    if (preview != null) {
      avatarImage = Image.memory(
        preview,
        key: const ValueKey('pet-completion-avatar-preview'),
        fit: BoxFit.cover,
        alignment: Alignment.center,
        cacheWidth: PetProfileCompletionVisuals.avatarDecodeWidth,
        gaplessPlayback: true,
      );
    } else if (hasNetworkPhoto) {
      avatarImage = PetAvatarImage(
        imageKey: const ValueKey('pet-completion-avatar-network'),
        asset: _fallbackAsset,
        networkUrl: networkUrl,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        decodeWidth: PetProfileCompletionVisuals.avatarDecodeWidth,
      );
    } else {
      avatarImage = Image.asset(
        _fallbackAsset,
        key: const ValueKey('pet-completion-avatar-fallback'),
        fit: BoxFit.contain,
        alignment: Alignment.center,
        cacheWidth: PetProfileCompletionVisuals.avatarDecodeWidth,
      );
    }

    final avatar = Semantics(
      image: true,
      label: messages.petAvatarPhotoSemantic,
      child: ExcludeSemantics(
        child: Container(
          key: const ValueKey('pet-completion-avatar-stage'),
          width: PetProfileCompletionVisuals.avatarSize,
          height: PetProfileCompletionVisuals.avatarSize,
          padding: EdgeInsets.all(
            hasPhoto ? 0 : PetProfileCompletionVisuals.avatarContentInset,
          ),
          decoration: BoxDecoration(
            gradient: PetProfileCompletionVisuals.avatarHaloGradient,
            shape: BoxShape.circle,
            border: Border.all(
              color: PetProfileCompletionVisuals.avatarBorder,
              width: PetProfileCompletionVisuals.avatarBorderWidth,
            ),
            boxShadow: PetProfileCompletionVisuals.avatarHaloShadow,
          ),
          child: ClipOval(child: avatarImage),
        ),
      ),
    );

    final sourceButtonsEnabled = !submitting && !pickingPhoto;
    const iconSize = PetProfileCompletionVisuals.buttonIconSize;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const RepaintBoundary(child: PetAppBackground()),
          Column(
            children: <Widget>[
              SizedBox(height: safeTop + PetSpacing.s2),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PetSizes.pageGutter,
                ),
                child: SizedBox(
                  height: PetSizes.touchTarget,
                  child: Row(
                    children: <Widget>[
                      ProfileBackButton(
                        key: const ValueKey('pet-completion-avatar-back'),
                        onPressed: onBack,
                        semanticLabel: messages.backSemantic,
                      ),
                      const SizedBox(width: PetSpacing.s3),
                      Expanded(
                        child: Semantics(
                          label: messages.petProfileCompletionStep(
                            currentStep + 1,
                            stepCount,
                            messages.petAvatarPickerTitle,
                          ),
                          child: ExcludeSemantics(
                            child: _AvatarStepProgress(
                              currentIndex: currentStep,
                              stepCount: stepCount,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: PetSpacing.s5),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PetSizes.pageGutter,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: Text(
                    messages.petAvatarPickerTitle,
                    key: const ValueKey('pet-completion-avatar-title'),
                    textAlign: TextAlign.start,
                    style: PetTypography.page,
                  ),
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            PetSizes.pageGutter,
                            PetSpacing.s6,
                            PetSizes.pageGutter,
                            PetSpacing.s4,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              avatar,
                              const SizedBox(height: PetSpacing.s8),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: PetProfileCompletionVisuals
                                      .sourceButtonMaxWidth,
                                ),
                                child: SizedBox(
                                  width: double.infinity,
                                  child: PetCompletionPillButton(
                                    key: const ValueKey(
                                      'pet-completion-avatar-album',
                                    ),
                                    label: messages.chooseFromAlbum,
                                    tone: PetCompletionPillTone.outlined,
                                    icon: MiuixIcon(
                                      vector: MiuixIcons.os4.album,
                                      tint: PetProfileCompletionVisuals
                                          .outlinedButtonInk,
                                      size: iconSize,
                                    ),
                                    onTap: sourceButtonsEnabled
                                        ? onPickFromAlbum
                                        : null,
                                  ),
                                ),
                              ),
                              const SizedBox(height: PetSpacing.s3),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: PetProfileCompletionVisuals
                                      .sourceButtonMaxWidth,
                                ),
                                child: SizedBox(
                                  width: double.infinity,
                                  child: PetCompletionPillButton(
                                    key: const ValueKey(
                                      'pet-completion-avatar-camera',
                                    ),
                                    label: messages.petAvatarTakePhotoAction,
                                    tone: PetCompletionPillTone.outlined,
                                    icon: const Icon(
                                      LucideIcons.camera,
                                      size: iconSize,
                                      color: PetProfileCompletionVisuals
                                          .outlinedButtonInk,
                                    ),
                                    onTap: sourceButtonsEnabled
                                        ? onTakePhoto
                                        : null,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  PetSizes.pageGutter,
                  PetSpacing.s3,
                  PetSizes.pageGutter,
                  PetSpacing.s4 + safeBottom,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth:
                          PetProfileCompletionVisuals.actionButtonMaxWidth,
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      child: PetCompletionPillButton(
                        key: const ValueKey('pet-completion-next'),
                        label: messages.doneAction,
                        onTap: submitting || pickingPhoto ? null : onDone,
                        loading: submitting,
                        loadingLabel: submitting ? messages.savingPet : null,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AvatarStepProgress extends StatelessWidget {
  const _AvatarStepProgress({
    required this.currentIndex,
    required this.stepCount,
  });

  final int currentIndex;
  final int stepCount;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (var index = 0; index < stepCount; index++) ...<Widget>[
          if (index > 0)
            const SizedBox(
              width: PetProfileCompletionVisuals.progressSegmentGap,
            ),
          Expanded(
            child: Container(
              height: PetProfileCompletionVisuals.progressTrackHeight,
              decoration: BoxDecoration(
                color: index <= currentIndex
                    ? PetProfileCompletionVisuals.progressActive
                    : PetProfileCompletionVisuals.progressInactive,
                borderRadius: BorderRadius.circular(PetRadius.xs2),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
