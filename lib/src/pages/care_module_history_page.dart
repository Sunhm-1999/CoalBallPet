import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/pet_archive_calendar_providers.dart';
import '../pet_archive_calendar/care_archive_models.dart';
import '../pet_archive_calendar/care_archive_queries.dart';
import '../pet_archive_calendar/widgets/care_page_widgets.dart';
import '../pet_archive_calendar/widgets/pet_archive_detail_frame.dart';
import '../theme/pet_archive_calendar_tokens.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_glass_icon_button.dart';
import 'care_entry_detail_page.dart';

/// 某只宠物某一类健康事项的全部历史记录。
///
/// 从发布页顶部 Action Bar 右侧的列表入口进入；列表只展示已经记录下来的
/// 疫苗 / 驱虫 / 就医 / 用药，不包含体重。
class CareModuleHistoryPage extends ConsumerWidget {
  const CareModuleHistoryPage({
    required this.petId,
    required this.type,
    super.key,
  });

  final String petId;
  final CareEntryType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    assert(type.isHealth && type != CareEntryType.weight);
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final homeMessages = ref.watch(homeMessagesProvider);
    final state = ref.watch(careArchiveProvider);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final Widget body;
    if (state.phase == CareArchivePhase.loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (state.phase == CareArchivePhase.error) {
      body = Center(
        child: Padding(
          padding: PetArchiveCalendarStyle.pagePadding,
          child: CareEmptyState(
            icon: LucideIcons.circleAlert,
            title: messages.loadFailed,
            actionLabel: messages.retry,
            onAction: () =>
                unawaited(ref.read(careArchiveProvider.notifier).retry()),
          ),
        ),
      );
    } else {
      final records = completedHealthEntries(
        state.value.entries,
        petId: petId,
        type: type,
      );
      if (records.isEmpty) {
        body = ListView(
          padding: EdgeInsets.fromLTRB(
            PetArchiveCalendarStyle.pageGutter,
            PetArchiveCalendarStyle.smallGap,
            PetArchiveCalendarStyle.pageGutter,
            bottom + PetArchiveCalendarStyle.sectionGap,
          ),
          children: <Widget>[
            CareEmptyState(
              icon: careEntryTypeIcon(type),
              title: messages.moduleEmptyTitle(type),
              hint: messages.historyEmptyHint,
            ),
          ],
        );
      } else {
        body = ListView.builder(
          padding: EdgeInsets.fromLTRB(
            PetArchiveCalendarStyle.pageGutter,
            PetArchiveCalendarStyle.smallGap,
            PetArchiveCalendarStyle.pageGutter,
            bottom + PetArchiveCalendarStyle.sectionGap,
          ),
          itemCount: records.length,
          itemBuilder: (BuildContext context, int index) {
            final entry = records[index];
            return Padding(
              padding: const EdgeInsets.only(
                bottom: PetArchiveCalendarStyle.smallGap,
              ),
              child: CareEntryTile(
                entry: entry,
                messages: messages,
                onTap: () => _openDetail(context, ref, entry),
              ),
            );
          },
        );
      }
    }
    return PetArchiveDetailFrame(
      title: messages.recordHistoryTitle(type),
      messages: homeMessages,
      trailing: PetGlassIconButton(
        semanticLabel: messages.composeRecordSemantic(type),
        tooltip: messages.composeRecordSemantic(type),
        onPressed: () => Navigator.of(context).pop(),
        plate: false,
        contentSize: PetIconSize.base,
        child: const Icon(
          LucideIcons.squarePen,
          size: PetIconSize.base,
          color: PetColors.text,
        ),
      ),
      child: body,
    );
  }

  void _openDetail(BuildContext context, WidgetRef ref, CareEntry entry) {
    unawaited(_openDetailAndHandleResult(context, ref, entry));
  }

  Future<void> _openDetailAndHandleResult(
    BuildContext context,
    WidgetRef ref,
    CareEntry entry,
  ) async {
    final result = await Navigator.of(context).push<CareEntryDetailResult>(
      petSlideRoute<CareEntryDetailResult>(
        pageBuilder: (_) => CareEntryDetailPage(entryId: entry.id),
      ),
    );
    if (!context.mounted || result != CareEntryDetailResult.duplicated) return;
    showFurballToast(
      context,
      message: ref
          .read(petArchiveCalendarMessagesProvider)
          .duplicateScheduleToast,
    );
  }
}
