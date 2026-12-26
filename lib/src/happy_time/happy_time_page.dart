import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../analytics/analytics_page_view.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart' show appClockProvider;
import '../home/home_repository.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/common_messages.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_glass_icon_button.dart';
import '../widgets/prototype_pull_to_refresh.dart';
import 'happy_time_add_page.dart';
import 'happy_time_calendar_sheet.dart';
import 'happy_time_memory_models.dart';
import 'happy_time_memory_notifier.dart';
import 'happy_time_memory_viewer_page.dart';
import 'happy_time_messages.dart';
import 'happy_time_moment_widgets.dart';
import 'happy_time_models.dart';
import 'happy_time_repository.dart';

/// 快乐时光 V1：只属于用户的私人宠物回忆库。
///
/// 主线是“看见喜欢的素材 → 记下这一刻 → 写一句可不填的话 → 长期留在自己的
/// 时间流”。旧版本的自动成片仍以只读“以前的成片”并入这里，不会被删除。
class HappyTimePage extends ConsumerStatefulWidget {
  const HappyTimePage({
    required this.pets,
    this.repository,
    this.messages,
    super.key,
  });

  final List<HappyTimePetOption> pets;

  /// 云回看素材与旧版成片的数据源；为空时仍能使用本机已保存的快乐时光。
  final HappyTimeRepository? repository;

  final HappyTimeMessageCatalog? messages;

  @override
  ConsumerState<HappyTimePage> createState() => _HappyTimePageState();
}

class _HappyTimePageState extends ConsumerState<HappyTimePage> {
  late Future<HomeResult<HappyTimeLibrary>?> _libraryFuture;
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    _libraryFuture = _loadLibrary();
  }

  Future<HomeResult<HappyTimeLibrary>?> _loadLibrary() {
    final repository = widget.repository;
    if (repository == null) {
      return Future<HomeResult<HappyTimeLibrary>?>.value();
    }
    final petId = widget.pets.isEmpty ? '' : widget.pets.first.id;
    return repository
        .getLibrary(petId: petId)
        .then<HomeResult<HappyTimeLibrary>?>((result) => result);
  }

  Future<void> _refresh(HappyTimeMessageCatalog messages, DateTime now) async {
    final nextLibrary = _loadLibrary();
    setState(() => _libraryFuture = nextLibrary);
    try {
      await Future.wait<void>([
        ref.read(happyTimeMemoriesProvider.notifier).refresh(),
        nextLibrary.then((_) {}),
      ]);
    } on Object catch (error) {
      if (mounted) {
        showFurballToast(
          context,
          message: messages.memoriesLoadErrorHint,
          variant: FurballToastVariant.error,
        );
      }
      // 页面自己的错误态/旧数据仍可展示；滑动手势不因一次刷新失败锁死。
      debugPrint('Happy Time refresh failed: $error');
    }
  }

  void _retryLocal() {
    ref.invalidate(happyTimeMemoryStoreProvider);
    ref.invalidate(happyTimeMemoriesProvider);
  }

  void _retryLibrary() {
    setState(() => _libraryFuture = _loadLibrary());
  }

  Future<void> _pickDate(HappyTimeMessageCatalog messages, DateTime now) async {
    final base = _selectedDate ?? now;
    var year = base.year;
    var month = base.month;
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return HappyTimeCalendarSheet(
              year: year,
              month: month,
              highlightDate: _selectedDate ?? now,
              today: now,
              messages: messages,
              canGoPrevious: true,
              canGoNext:
                  year < now.year || (year == now.year && month < now.month),
              onClose: () => Navigator.of(sheetContext).pop(),
              onPreviousMonth: () {
                setSheetState(() {
                  final previous = DateTime(year, month - 1);
                  year = previous.year;
                  month = previous.month;
                });
              },
              onNextMonth: () {
                setSheetState(() {
                  final next = DateTime(year, month + 1);
                  year = next.year;
                  month = next.month;
                });
              },
              onSelectDate: (date) => Navigator.of(sheetContext).pop(date),
            );
          },
        );
      },
    );
    if (!mounted || picked == null) return;
    setState(() {
      _selectedDate = DateTime(picked.year, picked.month, picked.day);
    });
  }

  void _clearDate() {
    if (_selectedDate == null) return;
    setState(() => _selectedDate = null);
  }

  Future<void> _openAdd(HappyTimeMessageCatalog messages) async {
    if (ref.read(happyTimeMemoriesProvider).hasError) {
      showFurballToast(
        context,
        message: messages.memoriesLoadErrorTitle,
        variant: FurballToastVariant.error,
      );
      return;
    }
    if (widget.pets.isEmpty) {
      showFurballToast(
        context,
        message: messages.noPetsToast,
        variant: FurballToastVariant.error,
      );
      return;
    }
    final saved = await Navigator.of(context).push<bool>(
      petSlideRoute<bool>(
        pageBuilder: (_) =>
            HappyTimeAddPage(pets: widget.pets, repository: widget.repository),
      ),
    );
    if (!mounted || saved != true) return;
    // 新回忆按“发生时间”落位；清掉日期筛选，至少保证它不再被当前筛选隐藏。
    setState(() => _selectedDate = null);
    showFurballToast(context, message: messages.savedToast);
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

  Future<void> _editCaption(
    HappyTimeTimelineEntry entry,
    HappyTimeMessageCatalog messages,
  ) async {
    final current = entry.caption;
    final controller = TextEditingController(text: current);
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(messages.editCaptionTitle),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLines: 4,
            maxLength: messages.memoryCaptionMaxLength,
            decoration: InputDecoration(hintText: messages.captionHint),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(messages.cancelLabel),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: Text(messages.saveLabel),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (!mounted || value == null) return;
    final localMemoryId = entry.localMemoryId;
    final legacyVideoId = entry.legacyVideoId;
    final bool updated;
    if (localMemoryId != null) {
      updated = await ref
          .read(happyTimeMemoriesProvider.notifier)
          .updateCaption(localMemoryId, value);
    } else if (legacyVideoId != null) {
      updated = await ref
          .read(happyTimeMemoryStoreProvider)
          .updateLegacyCaption(legacyVideoId, value);
      if (updated) ref.invalidate(happyTimeLegacyCaptionsProvider);
    } else {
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

  Future<void> _deleteMemory(
    String memoryId,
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
    final deleted = await ref
        .read(happyTimeMemoriesProvider.notifier)
        .delete(memoryId);
    if (!mounted) return;
    showFurballToast(
      context,
      message: deleted ? messages.deletedToast : messages.deleteFailedToast,
      variant: deleted ? FurballToastVariant.normal : FurballToastVariant.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final HappyTimeMessageCatalog messages =
        widget.messages ?? ref.watch(happyTimeMessagesProvider);
    final now = ref.watch(appClockProvider)();
    final localAsync = ref.watch(happyTimeMemoriesProvider);
    final legacyCaptions =
        ref.watch(happyTimeLegacyCaptionsProvider).value ??
        const <String, String>{};
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return AnalyticsPageView(
      pageId: AnalyticsPageId.contentHappyTime,
      flowId: AnalyticsFlowId.contentHappy,
      entry: 'push',
      child: Scaffold(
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
                            title: messages.pageTitle,
                            messages: messages,
                            onBack: () => Navigator.of(context).maybePop(),
                            trailing: PetGlassIconButton(
                              plate: false,
                              contentSize: 26,
                              semanticLabel: messages.addMemorySemantics,
                              onPressed: () => _openAdd(messages),
                              child: const Icon(
                                LucideIcons.plus,
                                size: 26,
                                color: PetColors.text,
                              ),
                            ),
                          ),
                          Expanded(
                            child: ClipRect(
                              child: ColoredBox(
                                color: HappyTimeMomentsStyle.pageFill,
                                child: FutureBuilder<HomeResult<HappyTimeLibrary>?>(
                                  future: _libraryFuture,
                                  builder: (context, librarySnapshot) {
                                    final libraryResult = librarySnapshot.data;
                                    final library = switch (libraryResult) {
                                      HomeSucceeded<HappyTimeLibrary>(
                                        :final value,
                                      ) =>
                                        value,
                                      _ => null,
                                    };
                                    final libraryFailed =
                                        librarySnapshot.hasError ||
                                        libraryResult
                                            is HomeFailed<HappyTimeLibrary> ||
                                        library?.videosFailed == true;
                                    final libraryLoading =
                                        librarySnapshot.connectionState ==
                                        ConnectionState.waiting;
                                    final local =
                                        localAsync.value ??
                                        const <HappyTimeMemory>[];
                                    final localFailed =
                                        localAsync.hasError && local.isEmpty;
                                    final localLoading =
                                        localAsync.isLoading && local.isEmpty;
                                    final entries = _buildTimelineEntries(
                                      local: local,
                                      library: library,
                                      legacyCaptions: legacyCaptions,
                                      pets: widget.pets,
                                      now: now,
                                    );
                                    final visibleEntries = _selectedDate == null
                                        ? entries
                                        : entries
                                              .where(
                                                (entry) => happyTimeSameDay(
                                                  _selectedDate,
                                                  entry.occurredAt,
                                                ),
                                              )
                                              .toList(growable: false);
                                    return PrototypePullToRefresh(
                                      keyPrefix: 'happy-time-memory-refresh',
                                      messages: CommonMessageCatalog(
                                        messages.language,
                                      ),
                                      onRefresh: () => _refresh(messages, now),
                                      child: CustomScrollView(
                                        key: const PageStorageKey<String>(
                                          'happy-time-memory-scroll',
                                        ),
                                        physics:
                                            const AlwaysScrollableScrollPhysics(
                                              parent: ClampingScrollPhysics(),
                                            ),
                                        slivers: [
                                          SliverToBoxAdapter(
                                            child: _MemoryFilterBar(
                                              selectedDate: _selectedDate,
                                              now: now,
                                              messages: messages,
                                              onPickDate: () =>
                                                  _pickDate(messages, now),
                                              onClearDate: _clearDate,
                                            ),
                                          ),
                                          if (libraryFailed)
                                            SliverToBoxAdapter(
                                              child: _LegacyLoadBanner(
                                                messages: messages,
                                                onRetry: _retryLibrary,
                                              ),
                                            ),
                                          if (localFailed)
                                            SliverFillRemaining(
                                              hasScrollBody: false,
                                              child: _MemoryLoadError(
                                                messages: messages,
                                                onRetry: _retryLocal,
                                              ),
                                            )
                                          else if (localLoading ||
                                              (libraryLoading &&
                                                  entries.isEmpty))
                                            const SliverFillRemaining(
                                              hasScrollBody: false,
                                              child: Center(
                                                child:
                                                    CircularProgressIndicator(),
                                              ),
                                            )
                                          else if (visibleEntries.isEmpty)
                                            SliverFillRemaining(
                                              hasScrollBody: false,
                                              child: HappyTimeMemoryEmptyState(
                                                messages: messages,
                                                filtered: _selectedDate != null,
                                              ),
                                            )
                                          else
                                            SliverPadding(
                                              padding: EdgeInsets.fromLTRB(
                                                HappyTimeMomentsStyle
                                                    .pageGutter,
                                                0,
                                                HappyTimeMomentsStyle
                                                    .pageGutter,
                                                116 + safeBottom,
                                              ),
                                              sliver: SliverList(
                                                delegate: SliverChildBuilderDelegate(
                                                  (context, index) {
                                                    final entry =
                                                        visibleEntries[index];
                                                    return _TimelineItem(
                                                      entry: entry,
                                                      messages: messages,
                                                      now: now,
                                                      showDivider:
                                                          index <
                                                          visibleEntries
                                                                  .length -
                                                              1,
                                                      onOpenMedia:
                                                          (mediaIndex) =>
                                                              _openViewer(
                                                                entry,
                                                                mediaIndex,
                                                                messages,
                                                              ),
                                                      onEditCaption: () =>
                                                          _editCaption(
                                                            entry,
                                                            messages,
                                                          ),
                                                      onDelete:
                                                          entry.localMemoryId ==
                                                              null
                                                          ? null
                                                          : () => _deleteMemory(
                                                              entry
                                                                  .localMemoryId!,
                                                              messages,
                                                            ),
                                                    );
                                                  },
                                                  childCount:
                                                      visibleEntries.length,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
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
            Positioned(
              left: 0,
              right: 0,
              bottom: safeBottom + 16,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PetPrimaryActionButton(
                      label: messages.addMemoryLabel,
                      semanticLabel: messages.addMemorySemantics,
                      height: 48,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 22,
                      ),
                      leading: const Icon(
                        LucideIcons.plus,
                        size: 20,
                        color: PetColors.onCoral,
                      ),
                      onTap: () => _openAdd(messages),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<HappyTimeTimelineEntry> _buildTimelineEntries({
    required List<HappyTimeMemory> local,
    required HappyTimeLibrary? library,
    required Map<String, String> legacyCaptions,
    required List<HappyTimePetOption> pets,
    required DateTime now,
  }) {
    final petById = <String, HappyTimePetOption>{
      for (final pet in pets) pet.id: pet,
    };
    final entries = <HappyTimeTimelineEntry>[
      for (final memory in local)
        HappyTimeTimelineEntry(
          id: 'local-${memory.id}',
          localMemoryId: memory.id,
          isLegacy: false,
          petId: memory.petId,
          petName: memory.petName,
          petImageAsset:
              petById[memory.petId]?.imageAsset ?? memory.petImageAsset,
          petImageUrl: petById[memory.petId]?.imageUrl,
          caption: memory.caption,
          occurredAt: memory.occurredAt,
          savedAt: memory.savedAt,
          deviceName: memory.deviceName,
          media: [
            for (final media in memory.media)
              HappyTimeTimelineMedia(
                id: media.id,
                kind: media.kind,
                localPath: media.localPath,
                coverLocalPath: media.coverLocalPath,
                durationMs: media.durationMs,
              ),
          ],
        ),
    ];
    final legacyVideos = library?.videos ?? const <HappyTimeVideoFile>[];
    for (final video in legacyVideos) {
      if (video.status != HappyTimeVideoStatus.completed) continue;
      final videoUrl = video.videoUrl?.trim() ?? '';
      if (videoUrl.isEmpty) continue;
      final overrideCaption = legacyCaptions[video.id];
      final titleCaption = video.title.trim() == messagesFallbackVideoTitle
          ? ''
          : video.title.trim();
      entries.add(
        HappyTimeTimelineEntry(
          id: 'legacy-${video.id}',
          legacyVideoId: video.id,
          isLegacy: true,
          petId: '',
          petName: '',
          petImageAsset: video.imageAsset,
          caption: overrideCaption ?? titleCaption,
          occurredAt: video.createdAt ?? now,
          savedAt: video.createdAt,
          deviceName: '',
          media: [
            HappyTimeTimelineMedia(
              id: video.id,
              kind: HappyTimeMemoryMediaKind.video,
              localPath: '',
              remoteUrl: videoUrl,
              coverUrl: video.imageUrl ?? '',
              coverAsset: video.imageAsset,
              durationMs: video.durationMs,
            ),
          ],
        ),
      );
    }
    entries.sort((a, b) {
      final byOccurrence = b.occurredAt.compareTo(a.occurredAt);
      if (byOccurrence != 0) return byOccurrence;
      final aSaved = a.savedAt ?? a.occurredAt;
      final bSaved = b.savedAt ?? b.occurredAt;
      return bSaved.compareTo(aSaved);
    });
    return List<HappyTimeTimelineEntry>.unmodifiable(entries);
  }

  String get messagesFallbackVideoTitle =>
      const HappyTimeMessageCatalog.chinese().fallbackVideoTitle;
}

class _MemoryFilterBar extends StatelessWidget {
  const _MemoryFilterBar({
    required this.selectedDate,
    required this.now,
    required this.messages,
    required this.onPickDate,
    required this.onClearDate,
  });

  final DateTime? selectedDate;
  final DateTime now;
  final HappyTimeMessageCatalog messages;
  final VoidCallback onPickDate;
  final VoidCallback onClearDate;

  @override
  Widget build(BuildContext context) {
    final filterLabel = selectedDate == null
        ? messages.calendarFilterAll
        : messages.calendarFilterDate(selectedDate!, now);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 2),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                label: messages.privateBadgeSemantics,
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.lock,
                      size: 14,
                      color: HappyTimeMomentsStyle.inkSecondary,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        messages.privateBadge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: HappyTimeMomentsStyle.inkSecondary,
                          fontSize: 12.5,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Flexible(
              child: Semantics(
                button: true,
                label: messages.calendarFilterSemantics,
                child: GestureDetector(
                  key: const ValueKey('happy-time-filter-date'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onPickDate,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: PetSizes.touchTarget,
                      minHeight: PetSizes.touchTarget,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.calendarDays,
                            size: 14,
                            color: HappyTimeMomentsStyle.link,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              filterLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: HappyTimeMomentsStyle.link,
                                fontSize: 13,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (selectedDate != null)
              Semantics(
                button: true,
                label: messages.clearDateFilterLabel,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onClearDate,
                  child: const SizedBox.square(
                    dimension: PetSizes.touchTarget,
                    child: Center(
                      child: Icon(
                        LucideIcons.x,
                        size: 18,
                        color: HappyTimeMomentsStyle.inkSecondary,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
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
  final VoidCallback? onEditCaption;
  final VoidCallback? onDelete;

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

class _LegacyLoadBanner extends StatelessWidget {
  const _LegacyLoadBanner({required this.messages, required this.onRetry});

  final HappyTimeMessageCatalog messages;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              messages.legacyLoadFailedBanner,
              style: const TextStyle(
                color: HappyTimeMomentsStyle.inkSecondary,
                fontSize: 12.5,
              ),
            ),
          ),
          TextButton(onPressed: onRetry, child: Text(messages.retryLabel)),
        ],
      ),
    );
  }
}

class _MemoryLoadError extends StatelessWidget {
  const _MemoryLoadError({required this.messages, required this.onRetry});

  final HappyTimeMessageCatalog messages;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 40, 32, 120),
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
