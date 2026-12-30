import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/back_arrow.dart';
import '../widgets/pet_avatar_image.dart';
import 'happy_time_memory_models.dart';
import 'happy_time_messages.dart';
import 'happy_time_widgets.dart';

/// 快乐时光 V1 的紧凑顶栏（朋友圈式 52dp）。
///
/// 返回键沿用全 App 统一的 [BackArrowIcon]；标题居中；右侧最多一个 44dp 动作。
/// 顶栏本身透明，露出页面插画底，白色内容从顶栏之下开始。
class HappyTimeTopbar extends StatelessWidget {
  const HappyTimeTopbar({
    required this.title,
    required this.messages,
    required this.onBack,
    this.trailing,
    super.key,
  });

  final String title;
  final HappyTimeMessageCatalog messages;
  final VoidCallback onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: HappyTimeMomentsStyle.topbarSideInset,
      ),
      child: SizedBox(
        height: HappyTimeMomentsStyle.topbarHeight,
        child: Row(
          children: [
            SizedBox(
              width: PetSizes.touchTarget,
              height: HappyTimeMomentsStyle.topbarHeight,
              child: Semantics(
                button: true,
                label: messages.backLabel,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onBack,
                  child: const Center(child: BackArrowIcon()),
                ),
              ),
            ),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: HappyTimeMomentsStyle.navTitleText,
              ),
            ),
            SizedBox(
              width: PetSizes.touchTarget,
              height: HappyTimeMomentsStyle.topbarHeight,
              child: trailing == null ? null : Center(child: trailing),
            ),
          ],
        ),
      ),
    );
  }
}

enum _MomentMenuAction { editCaption, delete }

/// 朋友圈式的一条快乐时光记录。
///
/// 左侧方形头像，右侧昵称、可选配文、媒体、时间/来源。没有外框卡片；相邻记录
/// 用留白和细线分隔。媒体点击由外层打开全屏查看页。
class HappyTimeMomentTile extends StatelessWidget {
  const HappyTimeMomentTile({
    required this.entry,
    required this.messages,
    required this.now,
    required this.onOpenMedia,
    this.onEditCaption,
    this.onDelete,
    super.key,
  });

  final HappyTimeTimelineEntry entry;
  final HappyTimeMessageCatalog messages;
  final DateTime now;
  final ValueChanged<int> onOpenMedia;
  final VoidCallback? onEditCaption;
  final VoidCallback? onDelete;

  bool get _canManage => onEditCaption != null || onDelete != null;

  String get _authorName {
    if (entry.isLegacy) return messages.legacyAuthorName;
    final value = entry.petName.trim();
    return value.isEmpty ? messages.legacyAuthorName : value;
  }

  String get _footerText {
    final buffer = StringBuffer(
      messages.momentTimeLabel(entry.occurredAt, now),
    );
    if (entry.deviceName.trim().isNotEmpty) {
      buffer
        ..write(' · ')
        ..write(messages.fromDeviceLabel(entry.deviceName.trim()));
    }
    if (entry.isLegacy) {
      buffer
        ..write(' · ')
        ..write(messages.legacyEntryLabel);
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final caption = entry.caption.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _MomentAuthorAvatar(entry: entry, messages: messages),
            const SizedBox(width: HappyTimeMomentsStyle.avatarGap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _authorName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HappyTimeMomentsStyle.nameText,
                  ),
                  if (caption.isNotEmpty) ...[
                    const SizedBox(height: HappyTimeMomentsStyle.bodyGap),
                    Text(caption, style: HappyTimeMomentsStyle.bodyText),
                  ],
                  const SizedBox(height: HappyTimeMomentsStyle.imageTopGap),
                  _MomentMedia(
                    entry: entry,
                    messages: messages,
                    onOpen: onOpenMedia,
                  ),
                  const SizedBox(height: HappyTimeMomentsStyle.footerGap),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          _footerText,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: HappyTimeMomentsStyle.timeText,
                        ),
                      ),
                      if (_canManage)
                        _MomentMenuButton(
                          messages: messages,
                          canEdit: onEditCaption != null,
                          canDelete: onDelete != null,
                          onEdit: onEditCaption,
                          onDelete: onDelete,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MomentAuthorAvatar extends StatelessWidget {
  const _MomentAuthorAvatar({required this.entry, required this.messages});

  final HappyTimeTimelineEntry entry;
  final HappyTimeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    if (entry.isLegacy) {
      return const _AvatarFallback(icon: LucideIcons.circlePlay);
    }
    final asset = entry.petImageAsset.trim().isEmpty
        ? PetAssets.petSamoyed
        : entry.petImageAsset;
    return ClipRRect(
      borderRadius: BorderRadius.circular(HappyTimeMomentsStyle.avatarRadius),
      child: SizedBox.square(
        dimension: HappyTimeMomentsStyle.avatarSize,
        child: PetAvatarImage(
          asset: asset,
          networkUrl: entry.petImageUrl,
          imageKey: ValueKey<String>('happy-time-avatar-${entry.id}'),
          fit: BoxFit.cover,
          alignment: Alignment.center,
          decodeWidth: HappyTimeMomentsStyle.avatarDecodeWidth,
        ),
      ),
    );
  }
}

class _AvatarFallback extends StatelessWidget {
  const _AvatarFallback({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: HappyTimeMomentsStyle.avatarSize,
      height: HappyTimeMomentsStyle.avatarSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: HappyTimeMomentsStyle.avatarFallbackFill,
        borderRadius: BorderRadius.circular(HappyTimeMomentsStyle.avatarRadius),
      ),
      child: Icon(
        icon,
        size: HappyTimeMomentsStyle.avatarFallbackSize,
        color: HappyTimeMomentsStyle.avatarFallbackIcon,
      ),
    );
  }
}

class _MomentMenuButton extends StatelessWidget {
  const _MomentMenuButton({
    required this.messages,
    required this.canEdit,
    required this.canDelete,
    required this.onEdit,
    required this.onDelete,
  });

  final HappyTimeMessageCatalog messages;
  final bool canEdit;
  final bool canDelete;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_MomentMenuAction>(
      key: const ValueKey('happy-time-memory-menu'),
      tooltip: messages.moreActionsLabel,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(
        minWidth: HappyTimeMomentsStyle.moreButtonExtent,
        minHeight: HappyTimeMomentsStyle.moreButtonExtent,
      ),
      icon: const Icon(
        LucideIcons.ellipsis,
        size: HappyTimeMomentsStyle.moreIconSize,
        color: HappyTimeMomentsStyle.inkTertiary,
      ),
      onSelected: (action) {
        switch (action) {
          case _MomentMenuAction.editCaption:
            onEdit?.call();
          case _MomentMenuAction.delete:
            onDelete?.call();
        }
      },
      itemBuilder: (context) => [
        if (canEdit)
          PopupMenuItem<_MomentMenuAction>(
            value: _MomentMenuAction.editCaption,
            child: Text(messages.editCaptionAction),
          ),
        if (canDelete)
          PopupMenuItem<_MomentMenuAction>(
            value: _MomentMenuAction.delete,
            child: Text(messages.deleteAction),
          ),
      ],
    );
  }
}

class _MomentMedia extends StatelessWidget {
  const _MomentMedia({
    required this.entry,
    required this.messages,
    required this.onOpen,
  });

  final HappyTimeTimelineEntry entry;
  final HappyTimeMessageCatalog messages;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    final media = entry.media;
    if (media.isEmpty) return const SizedBox.shrink();
    if (media.length > 1) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final cellSize = (constraints.maxWidth - _photoGridGap * 2) / 3;
          final decodeWidth =
              (cellSize * MediaQuery.devicePixelRatioOf(context)).round();
          return Wrap(
            spacing: _photoGridGap,
            runSpacing: _photoGridGap,
            children: [
              for (var index = 0; index < media.length; index++)
                SizedBox.square(
                  dimension: cellSize,
                  child: _MediaFrame(
                    key: ValueKey('happy-time-media-${entry.id}-$index'),
                    radius: HappyTimeMomentsStyle.imageRadius,
                    semanticsLabel: messages.mediaOpenSemantics(
                      entry.petName,
                      index + 1,
                      media.length,
                    ),
                    onTap: () => onOpen(index),
                    child: _photo(
                      context,
                      media[index],
                      decodeWidth: decodeWidth,
                    ),
                  ),
                ),
            ],
          );
        },
      );
    }

    final item = media.first;
    if (item.kind == HappyTimeMemoryMediaKind.video) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final decodeWidth =
              (constraints.maxWidth * MediaQuery.devicePixelRatioOf(context))
                  .round();
          return _MediaFrame(
            key: ValueKey('happy-time-media-${entry.id}-0'),
            radius: HappyTimeMomentsStyle.imageRadius,
            semanticsLabel: messages.videoOpenSemantics(_authorLabel()),
            onTap: () => onOpen(0),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _videoCover(context, item, decodeWidth: decodeWidth),
                  const Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: PetColors.mediaPlayBadgeScrim,
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox.square(
                        dimension: 48,
                        child: Icon(
                          LucideIcons.play,
                          size: 32,
                          color: MediaViewerColors.viewerText,
                        ),
                      ),
                    ),
                  ),
                  if (item.durationMs > 0)
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: _DurationBadge(
                        label: happyTimeDurationLabel(item.durationMs),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(constraints.maxWidth * 0.68, 248.0);
        final decodeWidth = (width * MediaQuery.devicePixelRatioOf(context))
            .round();
        return Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: width,
            child: AspectRatio(
              aspectRatio: 1,
              child: _MediaFrame(
                key: ValueKey('happy-time-media-${entry.id}-0'),
                radius: HappyTimeMomentsStyle.imageRadius,
                semanticsLabel: messages.mediaOpenSemantics(
                  entry.petName,
                  1,
                  1,
                ),
                onTap: () => onOpen(0),
                child: _photo(context, item, decodeWidth: decodeWidth),
              ),
            ),
          ),
        );
      },
    );
  }

  String _authorLabel() {
    if (entry.isLegacy) return messages.legacyAuthorName;
    return entry.petName.trim().isEmpty
        ? messages.legacyAuthorName
        : entry.petName.trim();
  }

  Widget _photo(
    BuildContext context,
    HappyTimeTimelineMedia media, {
    required int decodeWidth,
  }) {
    return _TimelineImage(media: media, decodeWidth: decodeWidth);
  }

  Widget _videoCover(
    BuildContext context,
    HappyTimeTimelineMedia media, {
    required int decodeWidth,
  }) {
    return _TimelineImage(
      media: media,
      decodeWidth: decodeWidth,
      useCover: true,
    );
  }
}

const double _photoGridGap = 3;

class _TimelineImage extends StatelessWidget {
  const _TimelineImage({
    required this.media,
    required this.decodeWidth,
    this.useCover = false,
  });

  final HappyTimeTimelineMedia media;
  final int decodeWidth;
  final bool useCover;

  @override
  Widget build(BuildContext context) {
    final localPath = useCover ? media.coverLocalPath : media.localPath;
    final url = useCover ? media.coverUrl : media.remoteUrl;
    final legacyAsset = useCover && media.coverAsset.isNotEmpty
        ? media.coverAsset
        : PetAssets.petSamoyed;
    final asset = !useCover && media.assetPath.trim().isNotEmpty
        ? media.assetPath
        : legacyAsset;
    return HappyTimeImage(
      asset: asset,
      url: url.trim().isEmpty ? null : url,
      localPath: localPath.trim().isEmpty ? null : localPath,
      fit: BoxFit.cover,
      cacheWidth: decodeWidth,
    );
  }
}

class _MediaFrame extends StatelessWidget {
  const _MediaFrame({
    required this.child,
    required this.radius,
    required this.semanticsLabel,
    required this.onTap,
    super.key,
  });

  final Widget child;
  final double radius;
  final String semanticsLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: child,
        ),
      ),
    );
  }
}

class _DurationBadge extends StatelessWidget {
  const _DurationBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: MediaViewerColors.videoBadgeBackground,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        child: Text(
          label,
          style: const TextStyle(
            color: MediaViewerColors.videoBadgeText,
            fontSize: PetTextSize.micro,
            height: PetTextHeight.single,
          ),
        ),
      ),
    );
  }
}

/// 私有空态：没有快乐时光时给出一句行动引导。
class HappyTimeMemoryEmptyState extends StatelessWidget {
  const HappyTimeMemoryEmptyState({
    required this.messages,
    this.filtered = false,
    super.key,
  });

  final HappyTimeMessageCatalog messages;
  final bool filtered;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 60, 32, 120),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: HappyTimeMomentsStyle.mutedSurface,
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Icon(
              LucideIcons.images,
              size: 28,
              color: HappyTimeMomentsStyle.inkTertiary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            filtered
                ? messages.memoriesFilteredEmptyTitle
                : messages.memoriesEmptyTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: HappyTimeMomentsStyle.ink,
              fontSize: PetTextSize.bodyLarge,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            filtered
                ? messages.memoriesFilteredEmptyHint
                : messages.memoriesEmptyHint,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: HappyTimeMomentsStyle.inkSecondary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
            ),
          ),
        ],
      ),
    );
  }
}
