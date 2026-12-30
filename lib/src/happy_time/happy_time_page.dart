import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart' show appClockProvider;
import '../pages/pet_photo_capture_page.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/back_arrow.dart';
import '../widgets/furball_toast.dart';
import 'feed/happy_time_feed_models.dart';
import 'feed/happy_time_feed_notifier.dart';
import 'happy_time_capture_file.dart';
import 'happy_time_compose_page.dart';
import 'happy_time_create_sheet.dart';
import 'happy_time_memory_models.dart';
import 'happy_time_memory_viewer_page.dart';
import 'happy_time_media_picker.dart';
import 'happy_time_messages.dart';
import 'happy_time_moment_widgets.dart';
import 'happy_time_text_post_page.dart';
import 'happy_time_widgets.dart';

/// 快乐时光详情页。
///
/// 页面的展示数据全部来自 [happyTimeFeedProvider]。当前由占位数据源提供，
/// 后续接入真实接口时替换 `happyTimeFeedRepositoryProvider` 即可。
class HappyTimePage extends ConsumerStatefulWidget {
  const HappyTimePage({this.messages, super.key});

  final HappyTimeMessageCatalog? messages;

  @override
  ConsumerState<HappyTimePage> createState() => _HappyTimePageState();
}

class _HappyTimePageState extends ConsumerState<HappyTimePage> {
  final ScrollController _scrollController = ScrollController();
  bool _createFlowActive = false;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _handleCameraTap(HappyTimeMessageCatalog messages) async {
    if (_createFlowActive) return;
    _createFlowActive = true;
    try {
      final action = await showHappyTimeCreateSheet(
        context: context,
        messages: messages,
      );
      if (!mounted || action == null) return;
      switch (action) {
        case HappyTimeCreateAction.capture:
          await _capturePhoto(messages);
        case HappyTimeCreateAction.album:
          await _pickAlbumMedia(messages);
        case HappyTimeCreateAction.device:
          showFurballToast(
            context,
            message: messages.devicePickerComingSoonToast,
          );
      }
    } finally {
      _createFlowActive = false;
    }
  }

  Future<void> _handleCameraLongPress(HappyTimeMessageCatalog messages) async {
    if (_createFlowActive) return;
    _createFlowActive = true;
    try {
      final feed = await _resolveFeed();
      if (!mounted || feed == null) return;
      final published = await Navigator.of(context).push<bool>(
        petSlideRoute<bool>(
          pageBuilder: (_) => HappyTimeTextPostPage(pets: feed.pets),
        ),
      );
      if (!mounted || published != true) return;
      _showPublishedToast(messages);
    } finally {
      _createFlowActive = false;
    }
  }

  Future<HappyTimeFeed?> _resolveFeed() async {
    final current = ref.read(happyTimeFeedProvider).value;
    if (current != null) return current;
    try {
      return await ref.read(happyTimeFeedProvider.future);
    } on Object {
      return null;
    }
  }

  Future<void> _capturePhoto(HappyTimeMessageCatalog messages) async {
    final language = ref.read(appConfigProvider).language;
    final photo = await Navigator.of(context).push<Uint8List>(
      petSlideRoute<Uint8List>(
        pageBuilder: (_) => PetPhotoCapturePage(
          hint: messages.cameraCaptureHint,
          language: language,
          confirmLabel: messages.nextStepLabel,
          keyPrefix: 'happy-time-camera-capture',
          onConfirm: (captureContext, captured) async {
            Navigator.of(captureContext).pop(captured);
          },
        ),
      ),
    );
    if (!mounted || photo == null) return;
    final path = await saveHappyTimeTemporaryImage(photo, prefix: 'camera');
    if (!mounted) return;
    if (path == null || path.isEmpty) {
      showFurballToast(
        context,
        message: messages.cameraCaptureFailedToast,
        variant: FurballToastVariant.error,
      );
      return;
    }
    final capturedAt = ref.read(appClockProvider)();
    await _openComposer(messages, <HappyTimeMemoryMediaSource>[
      HappyTimeMemoryMediaSource(
        sourceId: 'camera-${capturedAt.microsecondsSinceEpoch}',
        kind: HappyTimeMemoryMediaKind.photo,
        capturedAt: capturedAt,
        localPath: path,
      ),
    ]);
  }

  Future<void> _pickAlbumMedia(HappyTimeMessageCatalog messages) async {
    final media = await pickHappyTimeAlbumMedia(
      context,
      language: ref.read(appConfigProvider).language,
      messages: messages,
    );
    if (!mounted || media == null || media.isEmpty) return;
    await _openComposer(messages, media);
  }

  Future<void> _openComposer(
    HappyTimeMessageCatalog messages,
    List<HappyTimeMemoryMediaSource> media,
  ) async {
    final feed = ref.read(happyTimeFeedProvider).value;
    if (!mounted || feed == null) return;
    final notifier = ref.read(happyTimeFeedProvider.notifier);
    final published = await Navigator.of(context).push<bool>(
      petSlideRoute<bool>(
        pageBuilder: (_) => HappyTimeComposePage(
          pets: feed.pets,
          media: media,
          onSave: (draft) async {
            try {
              await notifier.publishMedia(draft);
              return true;
            } on Object {
              return false;
            }
          },
        ),
      ),
    );
    if (!mounted || published != true) return;
    _showPublishedToast(messages);
  }

  void _showPublishedToast(HappyTimeMessageCatalog messages) {
    showFurballToast(context, message: messages.momentPublishedToast);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  Future<void> _editCaption(
    HappyTimeTimelineEntry entry,
    HappyTimeMessageCatalog messages,
  ) async {
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) =>
          _EditCaptionDialog(initialCaption: entry.caption, messages: messages),
    );
    if (!mounted || value == null) return;
    var updated = false;
    try {
      updated = await ref
          .read(happyTimeFeedProvider.notifier)
          .updateCaption(entryId: entry.id, caption: value);
    } on Object {
      updated = false;
    }
    if (!mounted) return;
    showFurballToast(
      context,
      message: updated
          ? messages.captionSavedToast
          : messages.captionSaveFailedToast,
      variant: updated ? FurballToastVariant.normal : FurballToastVariant.error,
    );
  }

  Future<void> _deleteEntry(
    HappyTimeTimelineEntry entry,
    HappyTimeMessageCatalog messages,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(messages.deleteConfirmTitle),
          content: Text(messages.deleteConfirmMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(messages.cancelLabel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(messages.deleteAction),
            ),
          ],
        );
      },
    );
    if (!mounted || confirmed != true) return;
    var deleted = false;
    try {
      deleted = await ref
          .read(happyTimeFeedProvider.notifier)
          .deleteEntry(entry.id);
    } on Object {
      deleted = false;
    }
    if (!mounted) return;
    showFurballToast(
      context,
      message: deleted ? messages.deletedToast : messages.deleteFailedToast,
      variant: deleted ? FurballToastVariant.normal : FurballToastVariant.error,
    );
  }

  Future<void> _openViewer(
    HappyTimeTimelineEntry entry,
    int index,
    HappyTimeMessageCatalog messages,
  ) {
    return Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => HappyTimeMemoryViewerPage(
          entry: entry,
          initialMediaIndex: index,
          messages: messages,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final HappyTimeMessageCatalog messages =
        widget.messages ?? ref.watch(happyTimeMessagesProvider);
    final feedAsync = ref.watch(happyTimeFeedProvider);
    final now = ref.watch(appClockProvider)();
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: HappyTimeMomentsStyle.pageFill,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth > PetLayout.contentMaxWidth
              ? PetLayout.contentMaxWidth
              : constraints.maxWidth;
          final coverHeight = math.min(
            width * HappyTimeMomentsStyle.coverHeightFactor,
            HappyTimeMomentsStyle.coverHeightMax,
          );
          return Center(
            child: SizedBox(
              width: width,
              height: constraints.maxHeight,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomScrollView(
                      key: const PageStorageKey<String>(
                        'happy-time-feed-scroll',
                      ),
                      controller: _scrollController,
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: ClampingScrollPhysics(),
                      ),
                      slivers: [
                        SliverToBoxAdapter(
                          child: _HappyTimeCover(
                            height: coverHeight,
                            width: width,
                            feed: feedAsync.value,
                            messages: messages,
                          ),
                        ),
                        ..._buildFeedSlivers(
                          context,
                          feedAsync: feedAsync,
                          messages: messages,
                          now: now,
                          safeBottom: safeBottom,
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: _HappyTimeOverlayTopbar(
                      messages: messages,
                      scrollController: _scrollController,
                      coverHeight: coverHeight,
                      onBack: () => Navigator.of(context).maybePop(),
                      onCameraTap: () => _handleCameraTap(messages),
                      onCameraLongPress: () => _handleCameraLongPress(messages),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _buildFeedSlivers(
    BuildContext context, {
    required AsyncValue<HappyTimeFeed> feedAsync,
    required HappyTimeMessageCatalog messages,
    required DateTime now,
    required double safeBottom,
  }) {
    final feed = feedAsync.value;
    if (feedAsync.hasError && feed == null) {
      return <Widget>[
        SliverFillRemaining(
          hasScrollBody: false,
          child: _FeedLoadError(
            messages: messages,
            onRetry: () => ref.invalidate(happyTimeFeedProvider),
          ),
        ),
      ];
    }
    if (feed == null) {
      return const <Widget>[
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (feed.entries.isEmpty) {
      return <Widget>[
        SliverFillRemaining(
          hasScrollBody: false,
          child: HappyTimeMemoryEmptyState(messages: messages),
        ),
      ];
    }
    return <Widget>[
      SliverPadding(
        padding: EdgeInsets.fromLTRB(
          HappyTimeMomentsStyle.pageGutter,
          0,
          HappyTimeMomentsStyle.pageGutter,
          safeBottom + 28,
        ),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate((context, index) {
            final entry = feed.entries[index];
            return _TimelineItem(
              entry: entry,
              messages: messages,
              now: now,
              showDivider: index < feed.entries.length - 1,
              onOpenMedia: (mediaIndex) =>
                  _openViewer(entry, mediaIndex, messages),
              onEditCaption: () => _editCaption(entry, messages),
              onDelete: () => _deleteEntry(entry, messages),
            );
          }, childCount: feed.entries.length),
        ),
      ),
    ];
  }
}

/// 「编辑文字」弹窗。
///
/// 控制器必须由弹窗自身的 State 持有：`showDialog` 的 future 在路由开始退场时
/// 就已完成，此时弹窗里的 [TextField] 仍会随退场动画重建；若在 `await showDialog`
/// 返回后立即 `dispose`，会先报「TextEditingController was used after being
/// disposed」，随后连带触发框架 `_dependents.isEmpty` 断言（整页红屏）。
class _EditCaptionDialog extends StatefulWidget {
  const _EditCaptionDialog({
    required this.initialCaption,
    required this.messages,
  });

  final String initialCaption;
  final HappyTimeMessageCatalog messages;

  @override
  State<_EditCaptionDialog> createState() => _EditCaptionDialogState();
}

class _EditCaptionDialogState extends State<_EditCaptionDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialCaption,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    return AlertDialog(
      title: Text(messages.editCaptionTitle),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: 4,
        maxLength: messages.memoryCaptionMaxLength,
        decoration: InputDecoration(hintText: messages.captionHint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(messages.cancelLabel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(messages.saveLabel),
        ),
      ],
    );
  }
}

class _HappyTimeCover extends StatelessWidget {
  const _HappyTimeCover({
    required this.height,
    required this.width,
    required this.feed,
    required this.messages,
  });

  final double height;
  final double width;
  final HappyTimeFeed? feed;
  final HappyTimeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final cover = feed?.cover;
    final asset = cover?.assetPath?.trim() ?? '';
    final image = HappyTimeImage(
      asset: asset.isEmpty
          ? HappyTimeMomentsStyle.coverPlaceholderAsset
          : asset,
      url: cover?.url?.trim().isEmpty == true ? null : cover?.url,
      localPath: cover?.localPath?.trim().isEmpty == true
          ? null
          : cover?.localPath,
      fit: BoxFit.cover,
      alignment: Alignment.center,
      cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).round(),
    );
    return SizedBox(
      height: height,
      width: width,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            image: true,
            label: messages.coverLabel,
            child: ExcludeSemantics(child: image),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: HappyTimeMomentsStyle.coverScrimColors,
                stops: HappyTimeMomentsStyle.coverScrimStops,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HappyTimeOverlayTopbar extends StatelessWidget {
  const _HappyTimeOverlayTopbar({
    required this.messages,
    required this.scrollController,
    required this.coverHeight,
    required this.onBack,
    required this.onCameraTap,
    required this.onCameraLongPress,
  });

  final HappyTimeMessageCatalog messages;
  final ScrollController scrollController;
  final double coverHeight;
  final VoidCallback onBack;
  final VoidCallback onCameraTap;
  final VoidCallback onCameraLongPress;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final barHeight = topInset + HappyTimeMomentsStyle.topbarHeight;
    return AnimatedBuilder(
      animation: scrollController,
      builder: (context, child) {
        final offset = scrollController.hasClients
            ? scrollController.offset
            : 0.0;
        final fadeStart = math.max(
          0.0,
          coverHeight - barHeight - HappyTimeMomentsStyle.overlayTopbarFadeSpan,
        );
        final progress =
            ((offset - fadeStart) / HappyTimeMomentsStyle.overlayTopbarFadeSpan)
                .clamp(0.0, 1.0)
                .toDouble();
        final background = Color.lerp(
          PetColors.surface.withValues(alpha: 0),
          PetColors.surface,
          progress,
        )!;
        final ink = Color.lerp(
          HappyTimeMomentsStyle.overlayInk,
          PetColors.text,
          progress,
        )!;
        final darkStatusBar = progress >= 0.55;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: darkStatusBar
                ? Brightness.dark
                : Brightness.light,
            statusBarBrightness: darkStatusBar
                ? Brightness.light
                : Brightness.dark,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: background,
              border: Border(
                bottom: BorderSide(
                  color: HappyTimeMomentsStyle.dividerColor.withValues(
                    alpha: progress,
                  ),
                  width: HappyTimeMomentsStyle.dividerThickness,
                ),
              ),
            ),
            child: Padding(
              padding: EdgeInsets.only(top: topInset),
              child: SizedBox(
                height: HappyTimeMomentsStyle.topbarHeight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: HappyTimeMomentsStyle.topbarSideInset,
                  ),
                  child: Row(
                    children: [
                      SizedBox.square(
                        dimension: PetSizes.touchTarget,
                        child: Semantics(
                          button: true,
                          label: messages.backLabel,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: onBack,
                            child: Center(child: BackArrowIcon(color: ink)),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          messages.pageTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: HappyTimeMomentsStyle.navTitleText.copyWith(
                            color: ink,
                          ),
                        ),
                      ),
                      SizedBox.square(
                        dimension: PetSizes.touchTarget,
                        child: Semantics(
                          button: true,
                          label: messages.feedCameraSemantics,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: onCameraTap,
                            onLongPress: onCameraLongPress,
                            child: Center(
                              child: Icon(
                                LucideIcons.camera,
                                size:
                                    HappyTimeMomentsStyle.overlayActionIconSize,
                                color: ink,
                              ),
                            ),
                          ),
                        ),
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
}

class _TimelineItem extends StatelessWidget {
  const _TimelineItem({
    required this.entry,
    required this.messages,
    required this.now,
    required this.showDivider,
    required this.onOpenMedia,
    required this.onEditCaption,
    required this.onDelete,
  });

  final HappyTimeTimelineEntry entry;
  final HappyTimeMessageCatalog messages;
  final DateTime now;
  final bool showDivider;
  final ValueChanged<int> onOpenMedia;
  final VoidCallback onEditCaption;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HappyTimeMomentTile(
            entry: entry,
            messages: messages,
            now: now,
            onOpenMedia: onOpenMedia,
            onEditCaption: onEditCaption,
            onDelete: onDelete,
          ),
          if (showDivider) ...[
            const SizedBox(height: 14),
            const Divider(
              height: HappyTimeMomentsStyle.dividerThickness,
              thickness: HappyTimeMomentsStyle.dividerThickness,
              color: HappyTimeMomentsStyle.dividerColor,
            ),
          ],
        ],
      ),
    );
  }
}

class _FeedLoadError extends StatelessWidget {
  const _FeedLoadError({required this.messages, required this.onRetry});

  final HappyTimeMessageCatalog messages;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 40, 32, 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              LucideIcons.circleAlert,
              size: 32,
              color: HappyTimeMomentsStyle.inkTertiary,
            ),
            const SizedBox(height: 12),
            Text(
              messages.memoriesLoadErrorTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: HappyTimeMomentsStyle.ink,
                fontSize: PetTextSize.bodyLarge,
                fontWeight: PetTextWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              messages.memoriesLoadErrorHint,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: HappyTimeMomentsStyle.inkSecondary,
                fontSize: PetTextSize.caption,
              ),
            ),
            const SizedBox(height: 12),
            TextButton(onPressed: onRetry, child: Text(messages.retryLabel)),
          ],
        ),
      ),
    );
  }
}
