import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart' show appClockProvider;
import '../home/home_repository.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_app_background.dart';
import 'happy_time_compose_page.dart';
import 'happy_time_memory_models.dart';
import 'happy_time_messages.dart';
import 'happy_time_moment_widgets.dart';
import 'happy_time_models.dart';
import 'happy_time_repository.dart';
import 'happy_time_widgets.dart';

/// 从设备云回看挑选一张照片、一段视频，或最多 9 张照片。
class HappyTimeAddPage extends ConsumerStatefulWidget {
  const HappyTimeAddPage({required this.pets, this.repository, super.key});

  final List<HappyTimePetOption> pets;
  final HappyTimeRepository? repository;

  @override
  ConsumerState<HappyTimeAddPage> createState() => _HappyTimeAddPageState();
}

class _HappyTimeAddPageState extends ConsumerState<HappyTimeAddPage> {
  late Future<_MediaChoices> _choicesFuture;
  HappyTimeMemoryMediaSource? _selectedVideo;
  final List<HappyTimeMemoryMediaSource> _selectedPhotos =
      <HappyTimeMemoryMediaSource>[];
  bool _openingComposer = false;

  @override
  void initState() {
    super.initState();
    _choicesFuture = _loadChoices();
  }

  Future<_MediaChoices> _loadChoices() async {
    final now = ref.read(appClockProvider)();
    final materials = <HappyTimeMemoryMediaSource>[];
    var failed = false;

    final repository = widget.repository;
    if (repository != null) {
      try {
        final result = await repository.getLibrary(
          petId: widget.pets.isEmpty ? '' : widget.pets.first.id,
        );
        if (result is HomeSucceeded<HappyTimeLibrary>) {
          failed = result.value.materialsFailed;
          final seen = <String>{};
          for (final clip in result.value.materials) {
            final source = _sourceFromMaterial(clip, now);
            if (source != null && seen.add(source.sourceId)) {
              materials.add(source);
            }
          }
        } else {
          failed = true;
        }
      } on Object {
        failed = true;
      }
    }

    return _MediaChoices(
      sources: List<HappyTimeMemoryMediaSource>.unmodifiable(materials),
      failed: failed,
    );
  }

  HappyTimeMemoryMediaSource? _sourceFromMaterial(
    HappyTimeMaterialClip clip,
    DateTime now,
  ) {
    final rawUrl = clip.videoUrl?.trim() ?? '';
    if (rawUrl.isEmpty) return null;
    final isRemote = _isHttpUrl(rawUrl);
    return HappyTimeMemoryMediaSource(
      sourceId: 'cloud-${clip.id}',
      kind: HappyTimeMemoryMediaKind.video,
      capturedAt: clip.capturedAt ?? now,
      localPath: isRemote ? null : rawUrl,
      remoteUrl: isRemote ? rawUrl : null,
      thumbnailLocalPath: clip.localThumbnailPath,
      thumbnailUrl: clip.imageUrl,
      thumbnailAssetPath: clip.imageAsset,
      durationMs: clip.durationMs,
      deviceName: clip.deviceName,
    );
  }

  bool _isHttpUrl(String value) =>
      value.startsWith('http://') || value.startsWith('https://');

  List<HappyTimeMemoryMediaSource> get _selected {
    final video = _selectedVideo;
    return video != null
        ? <HappyTimeMemoryMediaSource>[video]
        : List<HappyTimeMemoryMediaSource>.unmodifiable(_selectedPhotos);
  }

  bool _isSelected(HappyTimeMemoryMediaSource source) {
    if (source.kind == HappyTimeMemoryMediaKind.video) {
      return _selectedVideo?.sourceId == source.sourceId;
    }
    return _selectedPhotos.any((item) => item.sourceId == source.sourceId);
  }

  int _selectionNumber(HappyTimeMemoryMediaSource source) {
    if (source.kind == HappyTimeMemoryMediaKind.video) {
      return _selectedVideo?.sourceId == source.sourceId ? 1 : 0;
    }
    return _selectedPhotos.indexWhere(
          (item) => item.sourceId == source.sourceId,
        ) +
        1;
  }

  void _toggle(HappyTimeMemoryMediaSource source) {
    final messages = ref.read(happyTimeMessagesProvider);
    if (source.kind == HappyTimeMemoryMediaKind.video) {
      setState(() {
        if (_selectedVideo?.sourceId == source.sourceId) {
          _selectedVideo = null;
        } else {
          _selectedVideo = source;
          _selectedPhotos.clear();
        }
      });
      return;
    }
    if (_selectedPhotos.length >= 9 &&
        !_selectedPhotos.any((item) => item.sourceId == source.sourceId)) {
      showFurballToast(
        context,
        message: messages.photoSelectionLimitToast,
        variant: FurballToastVariant.error,
      );
      return;
    }
    setState(() {
      _selectedVideo = null;
      final index = _selectedPhotos.indexWhere(
        (item) => item.sourceId == source.sourceId,
      );
      if (index >= 0) {
        _selectedPhotos.removeAt(index);
      } else {
        _selectedPhotos.add(source);
      }
    });
  }

  void _retry() {
    setState(() => _choicesFuture = _loadChoices());
  }

  Future<void> _next(HappyTimeMessageCatalog messages) async {
    if (_openingComposer || _selected.isEmpty) return;
    setState(() => _openingComposer = true);
    final saved = await Navigator.of(context).push<bool>(
      petSlideRoute<bool>(
        pageBuilder: (_) =>
            HappyTimeComposePage(pets: widget.pets, media: _selected),
      ),
    );
    if (!mounted) return;
    setState(() => _openingComposer = false);
    if (saved == true) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(happyTimeMessagesProvider);
    final now = ref.watch(appClockProvider)();
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final selectedCount = _selected.length;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          const Positioned.fill(child: PetAppBackground()),
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth > PetLayout.contentMaxWidth
                    ? PetLayout.contentMaxWidth
                    : constraints.maxWidth;
                return Center(
                  child: SizedBox(
                    width: width,
                    height: constraints.maxHeight,
                    child: Column(
                      children: [
                        SizedBox(height: safeTop),
                        HappyTimeTopbar(
                          title: messages.sourcePickerTitle,
                          messages: messages,
                          onBack: () => Navigator.of(context).maybePop(),
                        ),
                        Expanded(
                          child: ClipRect(
                            child: ColoredBox(
                              color: HappyTimeMomentsStyle.pageFill,
                              child: FutureBuilder<_MediaChoices>(
                                future: _choicesFuture,
                                builder: (context, snapshot) {
                                  if (snapshot.connectionState ==
                                      ConnectionState.waiting) {
                                    return const Center(
                                      child: CircularProgressIndicator(),
                                    );
                                  }
                                  final data = snapshot.data;
                                  if (data == null) {
                                    return _SourceErrorState(
                                      messages: messages,
                                      onRetry: _retry,
                                    );
                                  }
                                  if (data.failed) {
                                    return _SourceErrorState(
                                      messages: messages,
                                      onRetry: _retry,
                                    );
                                  }
                                  return _SourceContent(
                                    sources: data.sources,
                                    messages: messages,
                                    now: now,
                                    bottomInset:
                                        safeBottom +
                                        (selectedCount > 0 ? 92 : 24),
                                    isSelected: _isSelected,
                                    selectionNumber: _selectionNumber,
                                    onTap: _toggle,
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (selectedCount > 0)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _SelectionBar(
                selectedCount: selectedCount,
                isVideo: _selectedVideo != null,
                messages: messages,
                busy: _openingComposer,
                onNext: () => unawaited(_next(messages)),
              ),
            ),
        ],
      ),
    );
  }
}

class _MediaChoices {
  const _MediaChoices({required this.sources, required this.failed});

  final List<HappyTimeMemoryMediaSource> sources;
  final bool failed;
}

class _SourceContent extends StatelessWidget {
  const _SourceContent({
    required this.sources,
    required this.messages,
    required this.now,
    required this.bottomInset,
    required this.isSelected,
    required this.selectionNumber,
    required this.onTap,
  });

  final List<HappyTimeMemoryMediaSource> sources;
  final HappyTimeMessageCatalog messages;
  final DateTime now;
  final double bottomInset;
  final bool Function(HappyTimeMemoryMediaSource) isSelected;
  final int Function(HappyTimeMemoryMediaSource) selectionNumber;
  final ValueChanged<HappyTimeMemoryMediaSource> onTap;

  @override
  Widget build(BuildContext context) {
    if (sources.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 30, 32, 80),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                LucideIcons.images,
                size: 32,
                color: HappyTimeMomentsStyle.inkTertiary,
              ),
              const SizedBox(height: 12),
              Text(
                messages.sourceCloudEmptyTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: HappyTimeMomentsStyle.ink,
                  fontSize: PetTextSize.bodyLarge,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                messages.sourceCloudEmptyHint,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: HappyTimeMomentsStyle.inkSecondary,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return CustomScrollView(
      key: const PageStorageKey<String>('happy-time-source-cloud'),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: Text(
              messages.cloudSourceNote,
              style: const TextStyle(
                color: HappyTimeMomentsStyle.inkSecondary,
                fontSize: PetTextSize.caption,
                height: 1.4,
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 3,
              crossAxisSpacing: 3,
            ),
            delegate: SliverChildBuilderDelegate((context, index) {
              final source = sources[index];
              final selected = isSelected(source);
              return _SourceTile(
                source: source,
                messages: messages,
                now: now,
                selected: selected,
                selectionNumber: selectionNumber(source),
                onTap: () => onTap(source),
              );
            }, childCount: sources.length),
          ),
        ),
      ],
    );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({
    required this.source,
    required this.messages,
    required this.now,
    required this.selected,
    required this.selectionNumber,
    required this.onTap,
  });

  final HappyTimeMemoryMediaSource source;
  final HappyTimeMessageCatalog messages;
  final DateTime now;
  final bool selected;
  final int selectionNumber;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final decodeWidth =
        (MediaQuery.sizeOf(context).width /
                3 *
                MediaQuery.devicePixelRatioOf(context))
            .round();
    final cover = source.kind == HappyTimeMemoryMediaKind.video
        ? _VideoSourceCover(source: source, decodeWidth: decodeWidth)
        : _PhotoSourceCover(source: source, decodeWidth: decodeWidth);
    final label = source.kind == HappyTimeMemoryMediaKind.video
        ? messages.sourceKindVideo
        : messages.sourceKindPhoto;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, ${messages.momentTimeLabel(source.capturedAt, now)}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(
            HappyTimeMomentsStyle.imageRadius,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              cover,
              if (source.kind == HappyTimeMemoryMediaKind.video)
                const Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: PetColors.mediaPlayBadgeScrim,
                      shape: BoxShape.circle,
                    ),
                    child: SizedBox.square(
                      dimension: 32,
                      child: Icon(
                        LucideIcons.play,
                        size: PetIconSize.small,
                        color: MediaViewerColors.viewerText,
                      ),
                    ),
                  ),
                ),
              if (selected)
                const Positioned.fill(
                  child: ColoredBox(color: PetColors.mediaCaptionScrim),
                ),
              Positioned(
                top: 5,
                right: 5,
                child: _SelectionMark(
                  selected: selected,
                  number: source.kind == HappyTimeMemoryMediaKind.photo
                      ? selectionNumber
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectionMark extends StatelessWidget {
  const _SelectionMark({required this.selected, required this.number});

  final bool selected;
  final int? number;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 23,
      height: 23,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? PetColors.coral : PetColors.mediaPlayBadgeScrim,
        shape: BoxShape.circle,
        border: Border.all(color: MediaViewerColors.viewerText, width: 1.3),
      ),
      child: selected
          ? number == null
                ? const Icon(
                    LucideIcons.check,
                    size: PetIconSize.inline,
                    color: MediaViewerColors.viewerText,
                  )
                : Text(
                    '$number',
                    style: const TextStyle(
                      color: MediaViewerColors.viewerText,
                      fontSize: PetTextSize.caption,
                      fontWeight: FontWeight.w700,
                    ),
                  )
          : null,
    );
  }
}

class _PhotoSourceCover extends StatelessWidget {
  const _PhotoSourceCover({required this.source, required this.decodeWidth});

  final HappyTimeMemoryMediaSource source;
  final int decodeWidth;

  @override
  Widget build(BuildContext context) {
    return HappyTimeImage(
      asset: source.assetPath?.trim().isNotEmpty == true
          ? source.assetPath!
          : PetAssets.petSamoyed,
      localPath: source.localPath,
      url: source.remoteUrl,
      fit: BoxFit.cover,
      cacheWidth: decodeWidth,
    );
  }
}

class _VideoSourceCover extends StatelessWidget {
  const _VideoSourceCover({required this.source, required this.decodeWidth});

  final HappyTimeMemoryMediaSource source;
  final int decodeWidth;

  @override
  Widget build(BuildContext context) {
    final fallback = source.thumbnailAssetPath?.trim().isNotEmpty == true
        ? source.thumbnailAssetPath!
        : PetAssets.petSamoyed;
    return HappyTimeImage(
      asset: fallback,
      localPath: source.thumbnailLocalPath,
      url: source.thumbnailUrl,
      fit: BoxFit.cover,
      cacheWidth: decodeWidth,
    );
  }
}

class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.selectedCount,
    required this.isVideo,
    required this.messages,
    required this.busy,
    required this.onNext,
  });

  final int selectedCount;
  final bool isVideo;
  final HappyTimeMessageCatalog messages;
  final bool busy;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: HappyTimeMomentsStyle.pageFill,
      child: SafeArea(
        top: false,
        minimum: EdgeInsets.zero,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(
              top: BorderSide(color: HappyTimeMomentsStyle.dividerColor),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    isVideo
                        ? messages.selectedVideoLabel
                        : messages.selectedPhotosLabel(selectedCount),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: HappyTimeMomentsStyle.inkSecondary,
                      fontSize: PetTextSize.label,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 132,
                  child: PetPrimaryActionButton(
                    label: busy ? messages.savingLabel : messages.nextStepLabel,
                    loading: busy,
                    height: 44,
                    onTap: busy ? null : onNext,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SourceErrorState extends StatelessWidget {
  const _SourceErrorState({required this.messages, required this.onRetry});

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
              LucideIcons.cloudOff,
              size: 32,
              color: HappyTimeMomentsStyle.inkTertiary,
            ),
            const SizedBox(height: 12),
            Text(
              messages.sourceLoadFailedTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: HappyTimeMomentsStyle.ink,
                fontSize: PetTextSize.bodyLarge,
                fontWeight: PetTextWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              messages.sourceLoadFailedHint,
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
