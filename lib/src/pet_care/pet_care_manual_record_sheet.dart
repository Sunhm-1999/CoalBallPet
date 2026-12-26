import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../app/providers/pet_care_providers.dart';
import '../home/home_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_confirm_dialog.dart';
import '../widgets/instant_scrim_bottom_sheet.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/pet_chevron.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_task_art.dart';
import '../widgets/prototype_dialog_close_button.dart';
import 'pet_care_messages.dart';
import 'pet_care_date_sheet.dart';
import 'pet_care_models.dart';

import '../theme/pet_typography.dart';

/// 「手动记一次护理」的唯一实现：先定护理项（[kind] 为 null 时先让用户选一项），
/// 再选日期、按底部「确认记录」写入一条护理记录。
///
/// 两处共用同一份：护理详情页的主行动（项目已经在上下文里，直接进日历），以及
/// 「陪他成长 · 日常护理」分签宠物卡上的「已经做过了？手动记一次」——那一处只有
/// 类目、没有具体护理项（用户口径 2026-10-23），所以多一层项目选择；类目能对上
/// 护理项的（洗澡 / 驱虫 / 口腔 / 指甲 / 耳部，「推荐」按洗澡）不弹那一层，
/// 点开就是原来「护理详情 · 手动记录」那颗日历弹窗。
///
/// 日历本体、日期格圆点口径、写入与结果提示都只有这一版（AGENTS §56）。
Future<void> showPetCareManualRecordSheet({
  required BuildContext context,
  required WidgetRef ref,
  required String petId,
  required PetCareKind? kind,
  required PetCareMessageCatalog messages,
  HomePetSpecies species = HomePetSpecies.unknown,
}) async {
  var resolved = kind;
  if (resolved == null) {
    resolved = await _pickCareKind(
      context: context,
      messages: messages,
      species: species,
    );
    if (resolved == null) return;
  }
  if (!context.mounted) return;
  await _openRecordCalendar(
    context: context,
    ref: ref,
    petId: petId,
    kind: resolved,
    messages: messages,
  );
}

/// 通用入口没有护理项时，先让用户选一项（疫苗 / 体检类目走这一层）。
Future<PetCareKind?> _pickCareKind({
  required BuildContext context,
  required PetCareMessageCatalog messages,
  required HomePetSpecies species,
}) {
  return showInstantScrimBottomSheet<PetCareKind>(
    context: context,
    barrierColor: PetColors.modalScrim,
    builder: (sheetContext) => _CareKindPickerSheet(
      messages: messages,
      species: species,
      onPick: (kind) => Navigator.of(sheetContext).pop(kind),
      onClose: () => Navigator.of(sheetContext).pop(),
    ),
  );
}

/// 手动记录的日期日历：默认停在这项护理「上次护理」那天（没有记录就是今天），
/// 点日期只改选中态，按「确认记录」才写一条**新**记录。
Future<void> _openRecordCalendar({
  required BuildContext context,
  required WidgetRef ref,
  required String petId,
  required PetCareKind kind,
  required PetCareMessageCatalog messages,
}) async {
  // 日历本体与日期格口径只有一份（[pickPetCareRecordDate]）：这里只负责在用户
  // 确认之后写入，并给出结果提示。
  final date = await pickPetCareRecordDate(
    context: context,
    ref: ref,
    petId: petId,
    kind: kind,
    messages: messages,
    title: messages.recordDateTitle(kind),
  );
  if (!context.mounted || date == null) return;
  final now = ref.read(appClockProvider)();
  final occurredAt =
      date.year == now.year && date.month == now.month && date.day == now.day
      ? now
      : DateTime(date.year, date.month, date.day, 12);
  final analytics = ref.read(analyticsClientProvider);
  analytics.track(
    AnalyticsEventKey.recordSubmit,
    etype: AnalyticsEtype.submit,
    pageId: AnalyticsPageId.careHome,
    flowId: AnalyticsFlowId.careHome,
    params: <String, Object?>{
      'category': kind.name,
      'date': _analyticsDate(date),
      // 手动记录不带照片（照片入口只在护理记录页，见 `care_record_photo_picker`）。
      'hasPhoto': false,
    },
  );
  final recordWatch = Stopwatch()..start();
  final saved = await ref
      .read(petCareRecordsProvider.notifier)
      .record(
        petId: petId,
        kind: kind,
        occurredAt: occurredAt,
        source: PetCareRecordSource.manual,
      );
  recordWatch.stop();
  analytics.track(
    AnalyticsEventKey.recordResult,
    etype: AnalyticsEtype.result,
    pageId: AnalyticsPageId.careHome,
    flowId: AnalyticsFlowId.careHome,
    params: <String, Object?>{
      'ok': saved,
      if (!saved) 'code': 'CARE_RECORD_SAVE_FAILED',
      'costMs': recordWatch.elapsedMilliseconds,
    },
  );
  if (!context.mounted) return;
  if (!saved) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(messages.recordFailed)));
    return;
  }
  // 记录成功统一用屏幕中部弹窗反馈（2026-11-25 用户口径：不要底部 toast）。
  await showFurballNoticeDialog(
    context,
    title: messages.recordSaved,
    message: messages.recordSavedMessage(kind, date),
    confirmLabel: messages.recordSavedConfirm,
  );
}

/// 埋点用的日期串（`YYYY-MM-DD`）：只上报日期，不带自由文本。
String _analyticsDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

/// 先选护理项那一层：六个护理项，配图与护理任务卡同一张（按物种取，
/// 没登记的物种不占位）。
class _CareKindPickerSheet extends StatelessWidget {
  const _CareKindPickerSheet({
    required this.messages,
    required this.species,
    required this.onPick,
    required this.onClose,
  });

  final PetCareMessageCatalog messages;
  final HomePetSpecies species;
  final ValueChanged<PetCareKind> onPick;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    // 横屏 / 矮视口里六行放不下时面板内部滚动，不撑出屏幕。
    final maxHeight = MediaQuery.sizeOf(context).height * 0.92;
    return Material(
      type: MaterialType.transparency,
      child: PetBottomSheetSurface(
        constraints: BoxConstraints(maxWidth: 600, maxHeight: maxHeight),
        padding: EdgeInsets.fromLTRB(
          PetSizes.pageGutter,
          PetSpacing.s4,
          PetSizes.pageGutter,
          PetSpacing.s5 + bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 2026-10-29 用户口径（逐字）：「记哪一项护理弹窗顶部的横线也不要」——
              // 顶部抓手与它下方那 12dp 间距一起下线，标题直接从面板上内距开始。
              Row(
                children: [
                  // 左侧空槽与右侧关闭钮同宽，标题在整宽上居中（与日历弹层同一写法）。
                  const SizedBox(width: PetSizes.touchTarget),
                  Expanded(
                    child: Text(
                      messages.manualRecordKindTitle,
                      textAlign: TextAlign.center,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        // 底部弹窗居中标题统一档（用户口径 2026-10-30）。
                        fontSize: PetTextSize.pageTitle,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ),
                  PrototypeDialogCloseButton(onPressed: onClose),
                ],
              ),
              const SizedBox(height: PetSpacing.s2),
              for (final kind in PetCareKind.values)
                _CareKindRow(
                  kind: kind,
                  messages: messages,
                  species: species,
                  onTap: () => onPick(kind),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CareKindRow extends StatelessWidget {
  const _CareKindRow({
    required this.kind,
    required this.messages,
    required this.species,
    required this.onTap,
  });

  final PetCareKind kind;
  final PetCareMessageCatalog messages;
  final HomePetSpecies species;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final art = PetTaskArt.care(kind, species: species);
    return PetPressable(
      borderRadius: PetRadius.control,
      semanticLabel: messages.careKindLabel(kind),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: PetSpacing.s2,
          vertical: PetSpacing.s2,
        ),
        child: Row(
          children: [
            if (art != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(PetRadius.xs),
                child: Image.asset(
                  art,
                  width: PetSizes.controlSmall,
                  height: PetSizes.controlSmall,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                ),
              ),
              const SizedBox(width: PetSpacing.s3),
            ],
            Expanded(
              child: Text(
                messages.careKindLabel(kind),
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.label,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ),
            const PetChevron(height: 14),
          ],
        ),
      ),
    );
  }
}
