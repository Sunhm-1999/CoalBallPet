import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../first_use/first_use_messages.dart';
import '../first_use/pet_profile_completion_messages.dart';
import '../home/home_pet_display.dart';
import '../home/home_models.dart';
import '../theme/pet_profile_completion_tokens.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_avatar_image.dart';
import '../widgets/pet_completion_pill_button.dart';
import '../widgets/pet_profile_completion_avatar_image.dart';

/// 「继续完善」头像步骤的**中间内容区**：大圆头像 + 两枚描边胶囊按钮。
///
/// 页头、步骤条、背景与底部主按钮仍由 `PetProfileCompletionPage` 的原有表单壳
/// 负责；这里只负责参考图里的三个内容组件。
/// 没有照片时画当前品种的品种头像，并让头部完整居中显示。
class PetProfileCompletionAvatarPicker extends StatelessWidget {
  const PetProfileCompletionAvatarPicker({
    required this.messages,
    required this.species,
    this.breed,
    required this.avatarPreview,
    required this.avatarUrl,
    required this.enabled,
    required this.onPickFromAlbum,
    required this.onTakePhoto,
    super.key,
  });

  final FirstUseMessageCatalog messages;
  final HomePetSpecies species;
  final String? breed;
  final Uint8List? avatarPreview;
  final String? avatarUrl;
  final bool enabled;
  final VoidCallback onPickFromAlbum;
  final VoidCallback onTakePhoto;

  String get _fallbackAsset => homePetAvatarFallbackAsset(breed, species);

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
      avatarImage = PetProfileCompletionAvatarImage(
        asset: _fallbackAsset,
        imageKey: const ValueKey('pet-completion-avatar-fallback'),
        decodeWidth: PetProfileCompletionVisuals.avatarDecodeWidth,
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

    const iconSize = PetProfileCompletionVisuals.buttonIconSize;
    const sourceButton = PetCompletionPillTone.outlined;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        avatar,
        const SizedBox(height: PetSpacing.s8),
        ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: PetProfileCompletionVisuals.sourceButtonMaxWidth,
          ),
          child: SizedBox(
            width: double.infinity,
            child: PetCompletionPillButton(
              key: const ValueKey('pet-completion-avatar-album'),
              label: messages.chooseFromAlbum,
              tone: sourceButton,
              icon: MiuixIcon(
                vector: MiuixIcons.os4.album,
                tint: PetProfileCompletionVisuals.outlinedButtonInk,
                size: iconSize,
              ),
              onTap: enabled ? onPickFromAlbum : null,
            ),
          ),
        ),
        const SizedBox(height: PetSpacing.s3),
        ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: PetProfileCompletionVisuals.sourceButtonMaxWidth,
          ),
          child: SizedBox(
            width: double.infinity,
            child: PetCompletionPillButton(
              key: const ValueKey('pet-completion-avatar-camera'),
              label: messages.petAvatarTakePhotoAction,
              tone: sourceButton,
              icon: const Icon(
                LucideIcons.camera,
                size: iconSize,
                color: PetProfileCompletionVisuals.outlinedButtonInk,
              ),
              onTap: enabled ? onTakePhoto : null,
            ),
          ),
        ),
      ],
    );
  }
}
