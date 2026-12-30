import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../theme/pet_archive_calendar_tokens.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import '../../widgets/pet_bottom_sheet_surface.dart';
import '../../widgets/pet_pressable.dart';
import '../care_archive_messages.dart';
import '../care_archive_models.dart';
import 'care_page_widgets.dart';

/// 健康记录发布页添加照片的来源。
enum CarePhotoSource { camera, album }

/// 选择照片来源：拍照 / 从相册选择。取消时返回 null。
Future<CarePhotoSource?> showCarePhotoSourceSheet(
  BuildContext context, {
  required PetArchiveCalendarMessages messages,
}) {
  return showModalBottomSheet<CarePhotoSource>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    builder: (sheetContext) {
      final bottom = MediaQuery.paddingOf(sheetContext).bottom;
      return SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: PetArchiveCalendarStyle.contentMaxWidth,
            ),
            child: PetBottomSheetSurface(
              padding: EdgeInsets.fromLTRB(
                PetArchiveCalendarStyle.pageGutter,
                PetArchiveCalendarStyle.smallGap,
                PetArchiveCalendarStyle.pageGutter,
                PetArchiveCalendarStyle.blockGap + bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SheetTitle(
                    title: messages.addPhoto,
                    onClose: () => Navigator.of(sheetContext).pop(),
                    closeLabel: messages.close,
                  ),
                  const SizedBox(height: PetArchiveCalendarStyle.smallGap),
                  _PhotoSourceTile(
                    icon: LucideIcons.camera,
                    label: messages.takePhoto,
                    onTap: () =>
                        Navigator.of(sheetContext).pop(CarePhotoSource.camera),
                  ),
                  const SizedBox(height: PetArchiveCalendarStyle.smallGap),
                  _PhotoSourceTile(
                    icon: LucideIcons.image,
                    label: messages.chooseFromAlbum,
                    onTap: () =>
                        Navigator.of(sheetContext).pop(CarePhotoSource.album),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// 选择照护类型：疫苗 / 驱虫 / 就医 / 用药 / 体重 / 洗护 / 其他。
Future<CareEntryType?> showCareEntryTypeSheet(
  BuildContext context, {
  required PetArchiveCalendarMessages messages,
}) {
  return showModalBottomSheet<CareEntryType>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    builder: (sheetContext) {
      final bottom = MediaQuery.paddingOf(sheetContext).bottom;
      return SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: PetBottomSheetSurface(
              padding: EdgeInsets.fromLTRB(
                PetArchiveCalendarStyle.pageGutter,
                PetArchiveCalendarStyle.smallGap,
                PetArchiveCalendarStyle.pageGutter,
                PetArchiveCalendarStyle.blockGap + bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SheetTitle(
                      title: messages.chooseTypeTitle,
                      onClose: () => Navigator.of(sheetContext).pop(),
                      closeLabel: messages.close,
                    ),
                    const SizedBox(height: PetArchiveCalendarStyle.smallGap),
                    Text(messages.chooseTypeHint, style: PetTypography.caption),
                    const SizedBox(height: PetArchiveCalendarStyle.blockGap),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final width =
                            (constraints.maxWidth -
                                PetArchiveCalendarStyle.smallGap) /
                            2;
                        return Wrap(
                          spacing: PetArchiveCalendarStyle.smallGap,
                          runSpacing: PetArchiveCalendarStyle.smallGap,
                          children: [
                            for (final type in CareEntryType.values)
                              SizedBox(
                                width: width,
                                child: _TypeTile(
                                  type: type,
                                  messages: messages,
                                  onTap: () =>
                                      Navigator.of(sheetContext).pop(type),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _SheetTitle extends StatelessWidget {
  const _SheetTitle({
    required this.title,
    required this.onClose,
    required this.closeLabel,
  });

  final String title;
  final VoidCallback onClose;
  final String closeLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: PetTypography.section)),
        Semantics(
          button: true,
          label: closeLabel,
          child: PetPressable(
            onTap: onClose,
            borderRadius: PetRadius.round,
            child: const SizedBox.square(
              dimension: PetArchiveCalendarStyle.touchTarget,
              child: Icon(
                LucideIcons.x,
                size: PetArchiveCalendarStyle.icon,
                color: PetColors.textSecondary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TypeTile extends StatelessWidget {
  const _TypeTile({
    required this.type,
    required this.messages,
    required this.onTap,
  });

  final CareEntryType type;
  final PetArchiveCalendarMessages messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: messages.typeLabel(type),
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetArchiveCalendarStyle.cardRadius,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: PetArchiveCalendarStyle.entryTileMinHeight,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: PetArchiveCalendarStyle.smallGap,
            vertical: PetArchiveCalendarStyle.smallGap,
          ),
          decoration: PetArchiveCalendarStyle.cardDecoration(),
          child: Row(
            children: [
              CareTypeBadge(type: type),
              const SizedBox(width: PetArchiveCalendarStyle.smallGap),
              Expanded(
                child: Text(
                  messages.typeLabel(type),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PetTypography.cardTitle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoSourceTile extends StatelessWidget {
  const _PhotoSourceTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetArchiveCalendarStyle.cardRadius,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: PetArchiveCalendarStyle.entryTileMinHeight,
          ),
          padding: PetArchiveCalendarStyle.compactCardPadding,
          decoration: PetArchiveCalendarStyle.cardDecoration(),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: PetArchiveCalendarStyle.tileAvatar,
                  height: PetArchiveCalendarStyle.tileAvatar,
                  decoration: BoxDecoration(
                    color: PetColors.peach,
                    borderRadius: BorderRadius.circular(PetRadius.sm),
                  ),
                  child: Icon(
                    icon,
                    size: PetArchiveCalendarStyle.icon,
                    color: PetColors.coralDeep,
                  ),
                ),
              ),
              const SizedBox(width: PetArchiveCalendarStyle.smallGap),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PetTypography.cardTitle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
