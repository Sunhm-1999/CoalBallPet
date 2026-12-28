import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/avatar_editor_tokens.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/pet_chevron.dart';
import '../widgets/pet_pressable.dart';
import 'avatar_editor_models.dart';
import 'avatar_messages.dart';

/// 打开全局头像来源选择层。
Future<AvatarPhotoSource?> showAvatarSourceSheet({
  required BuildContext context,
  required AvatarMessageCatalog messages,
}) {
  return showModalBottomSheet<AvatarPhotoSource>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: AvatarEditorTokens.transparent,
    barrierColor: AvatarSourceSheetTokens.barrier,
    builder: (sheetContext) {
      return _AvatarSourceSheet(messages: messages);
    },
  );
}

class _AvatarSourceSheet extends StatelessWidget {
  const _AvatarSourceSheet({required this.messages});

  final AvatarMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AvatarSourceSheetTokens.background,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AvatarSourceSheetTokens.radius),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: AvatarSourceSheetTokens.padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: AvatarSourceSheetTokens.handleSize.width,
                  height: AvatarSourceSheetTokens.handleSize.height,
                  decoration: BoxDecoration(
                    color: AvatarSourceSheetTokens.handleColor,
                    borderRadius: BorderRadius.circular(PetRadius.round),
                  ),
                ),
              ),
              const SizedBox(height: AvatarSourceSheetTokens.handleBottom),
              Text(
                messages.sourceTitle,
                textAlign: TextAlign.center,
                style: PetTypography.pageTitle.copyWith(color: PetColors.text),
              ),
              const SizedBox(height: AvatarSourceSheetTokens.subtitleGap),
              Text(
                messages.sourceSubtitle,
                textAlign: TextAlign.center,
                style: PetTypography.body.copyWith(
                  color: PetColors.textSecondary,
                ),
              ),
              const SizedBox(height: AvatarSourceSheetTokens.optionsTop),
              _SourceOption(
                key: const ValueKey('avatar-source-album'),
                label: messages.albumAction,
                icon: MiuixIcon(
                  vector: MiuixIcons.os4.album,
                  tint: AvatarSourceSheetTokens.optionIconInk,
                  size: AvatarSourceSheetTokens.optionIconSize,
                ),
                onTap: () => Navigator.of(context).pop(AvatarPhotoSource.album),
              ),
              const SizedBox(height: AvatarSourceSheetTokens.optionGap),
              _SourceOption(
                key: const ValueKey('avatar-source-camera'),
                label: messages.cameraAction,
                icon: const Icon(
                  LucideIcons.camera,
                  color: AvatarSourceSheetTokens.optionIconInk,
                  size: AvatarSourceSheetTokens.optionIconSize,
                ),
                onTap: () =>
                    Navigator.of(context).pop(AvatarPhotoSource.camera),
              ),
              const SizedBox(height: AvatarSourceSheetTokens.cancelGap),
              PetPressable(
                key: const ValueKey('avatar-source-cancel'),
                onTap: () => Navigator.of(context).pop(),
                borderRadius: AvatarSourceSheetTokens.cancelRadius,
                semanticLabel: messages.cancelAction,
                child: SizedBox(
                  height: AvatarSourceSheetTokens.cancelHeight,
                  child: Center(
                    child: Text(
                      messages.cancelAction,
                      style: PetTypography.button.copyWith(
                        color: AvatarSourceSheetTokens.cancelInk,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceOption extends StatelessWidget {
  const _SourceOption({
    required this.label,
    required this.icon,
    required this.onTap,
    super.key,
  });

  final String label;
  final Widget icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      onTap: onTap,
      borderRadius: AvatarSourceSheetTokens.optionRadius,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: AvatarSourceSheetTokens.optionMinHeight,
        ),
        padding: AvatarSourceSheetTokens.optionPadding,
        decoration: BoxDecoration(
          color: AvatarSourceSheetTokens.optionFill,
          borderRadius: BorderRadius.circular(
            AvatarSourceSheetTokens.optionRadius,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: AvatarSourceSheetTokens.optionIconPlateSize,
              height: AvatarSourceSheetTokens.optionIconPlateSize,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AvatarSourceSheetTokens.optionIconPlateFill,
                shape: BoxShape.circle,
              ),
              child: icon,
            ),
            const SizedBox(width: AvatarSourceSheetTokens.optionIconGap),
            Expanded(
              child: Text(
                label,
                style: PetTypography.bodyLarge.copyWith(color: PetColors.text),
              ),
            ),
            const SizedBox.square(
              dimension: AvatarSourceSheetTokens.optionChevronSize,
              child: PetChevron(),
            ),
          ],
        ),
      ),
    );
  }
}
