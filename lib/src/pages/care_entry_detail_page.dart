import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../app/providers/pet_archive_calendar_providers.dart';
import '../pet_archive_calendar/care_archive_actions.dart';
import '../pet_archive_calendar/care_archive_messages.dart';
import '../pet_archive_calendar/care_archive_models.dart';
import '../pet_archive_calendar/widgets/care_form_widgets.dart';
import '../pet_archive_calendar/widgets/care_page_widgets.dart';
import '../theme/pet_archive_calendar_tokens.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/furball_confirm_dialog.dart';
import '../widgets/furball_toast.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/pet_flat_button.dart';
import '../widgets/pet_pressable.dart';

/// 编辑日程页关闭时返回给列表页的结果。
enum CareEntryDetailResult { saved, deleted, duplicated }

/// 煤球小日子的事项编辑页：内容、起止时间、提醒、重复和影响的宠物一次保存。
///
/// 不再维护待处理 / 已完成 / 已取消等状态；顶部「…」里提供创建副本与删除日程。
class CareEntryDetailPage extends ConsumerWidget {
  const CareEntryDetailPage({required this.entryId, super.key});

  final String entryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final homeMessages = ref.watch(homeMessagesProvider);
    final state = ref.watch(careArchiveProvider);
    final Widget body;
    Widget? trailing;
    if (state.phase == CareArchivePhase.loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (state.phase == CareArchivePhase.error) {
      body = Center(
        child: Padding(
          padding: PetArchiveCalendarStyle.pagePadding,
          child: CareEmptyState(
            icon: LucideIcons.circleAlert,
            title: messages.loadFailed,
            hint: messages.localOnlyNote,
            actionLabel: messages.retry,
            onAction: () =>
                unawaited(ref.read(careArchiveProvider.notifier).retry()),
          ),
        ),
      );
    } else {
      final entry = state.value.entryById(entryId);
      if (entry == null) {
        body = _MissingEntry(
          messages: messages,
          onBack: () => Navigator.of(context).pop(),
        );
      } else {
        final series = state.value.seriesById(entry.seriesId);
        body = _ScheduleEditor(
          key: ValueKey<String>(
            '${entry.id}:${entry.updatedAt.millisecondsSinceEpoch}',
          ),
          entry: entry,
          series: series != null && series.active ? series : null,
        );
        trailing = _ScheduleMoreButton(entryId: entry.id);
      }
    }
    return HomeDetailFrame(
      title: messages.editScheduleTitle,
      messages: homeMessages,
      trailing: trailing,
      child: body,
    );
  }
}

class _MissingEntry extends StatelessWidget {
  const _MissingEntry({required this.messages, required this.onBack});

  final PetArchiveCalendarMessages messages;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: PetArchiveCalendarStyle.pagePadding,
        child: CareEmptyState(
          icon: LucideIcons.calendarX,
          title: messages.entryNotFound,
          hint: messages.localOnlyNote,
          actionLabel: messages.close,
          onAction: onBack,
        ),
      ),
    );
  }
}

enum _ScheduleMenuAction { duplicate, delete }

class _ScheduleMoreButton extends ConsumerStatefulWidget {
  const _ScheduleMoreButton({required this.entryId});

  final String entryId;

  @override
  ConsumerState<_ScheduleMoreButton> createState() =>
      _ScheduleMoreButtonState();
}

class _ScheduleMoreButtonState extends ConsumerState<_ScheduleMoreButton> {
  Future<void> _openMenu() async {
    final messages = ref.read(petArchiveCalendarMessagesProvider);
    final action = await showModalBottomSheet<_ScheduleMenuAction>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      barrierColor: PetColors.modalScrim,
      builder: (sheetContext) {
        final bottom = MediaQuery.paddingOf(sheetContext).bottom;
        return Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: PetArchiveCalendarStyle.quickSheetMaxWidth,
            ),
            child: PetBottomSheetSurface(
              padding: EdgeInsets.fromLTRB(
                PetArchiveCalendarStyle.pageGutter,
                PetArchiveCalendarStyle.smallGap,
                PetArchiveCalendarStyle.pageGutter,
                PetArchiveCalendarStyle.blockGap + bottom,
              ),
              child: _ScheduleActionSheet(messages: messages),
            ),
          ),
        );
      },
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _ScheduleMenuAction.duplicate:
        await _duplicate();
      case _ScheduleMenuAction.delete:
        await _delete();
    }
  }

  Future<void> _duplicate() async {
    final messages = ref.read(petArchiveCalendarMessagesProvider);
    final newId = await ref
        .read(careArchiveProvider.notifier)
        .duplicateSchedule(widget.entryId);
    if (!mounted) return;
    if (newId == null) {
      showFurballToast(context, message: messages.saveFailed);
      return;
    }
    Navigator.of(context).pop(CareEntryDetailResult.duplicated);
  }

  Future<void> _delete() async {
    final messages = ref.read(petArchiveCalendarMessagesProvider);
    final ok = await showFurballConfirmDialog(
      context,
      title: messages.deleteScheduleTitle,
      message: messages.deleteScheduleBody,
      cancelLabel: messages.cancel,
      confirmLabel: messages.deleteScheduleAction,
      danger: true,
    );
    if (!mounted || !ok) return;
    final saved = await ref
        .read(careArchiveProvider.notifier)
        .deleteSchedule(widget.entryId);
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop(CareEntryDetailResult.deleted);
    } else {
      showFurballToast(context, message: messages.saveFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    return Semantics(
      button: true,
      label: messages.moreActionsSemantic,
      child: PetPressable(
        onTap: () => unawaited(_openMenu()),
        borderRadius: PetRadius.round,
        child: const SizedBox.square(
          dimension: PetArchiveCalendarStyle.touchTarget,
          child: Center(
            child: Icon(
              LucideIcons.ellipsis,
              size: PetArchiveCalendarStyle.icon,
              color: PetColors.text,
            ),
          ),
        ),
      ),
    );
  }
}

class _ScheduleActionSheet extends StatelessWidget {
  const _ScheduleActionSheet({required this.messages});

  final PetArchiveCalendarMessages messages;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ScheduleMenuRow(
          icon: LucideIcons.copy,
          label: messages.duplicateScheduleAction,
          onTap: () => Navigator.of(context).pop(_ScheduleMenuAction.duplicate),
        ),
        const SizedBox(height: PetArchiveCalendarStyle.tightGap),
        _ScheduleMenuRow(
          icon: LucideIcons.trash2,
          label: messages.deleteScheduleAction,
          color: PetColors.danger,
          onTap: () => Navigator.of(context).pop(_ScheduleMenuAction.delete),
        ),
        const SizedBox(height: PetArchiveCalendarStyle.smallGap),
        _ScheduleMenuRow(
          icon: LucideIcons.x,
          label: messages.cancel,
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

class _ScheduleMenuRow extends StatelessWidget {
  const _ScheduleMenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? PetColors.text;
    return Semantics(
      button: true,
      label: label,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.control,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: PetArchiveCalendarStyle.quickTypeRowMinHeight,
          ),
          alignment: Alignment.center,
          padding: PetArchiveCalendarStyle.fieldContentPadding,
          decoration: PetArchiveCalendarStyle.fieldDecoration(),
          child: Row(
            children: [
              Icon(icon, size: PetArchiveCalendarStyle.icon, color: ink),
              const SizedBox(width: PetArchiveCalendarStyle.smallGap),
              Expanded(
                child: Text(
                  label,
                  style: PetTypography.body.copyWith(
                    color: ink,
                    fontWeight: PetTextWeight.medium,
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

class _ScheduleEditor extends ConsumerStatefulWidget {
  const _ScheduleEditor({required this.entry, required this.series, super.key});

  final CareEntry entry;
  final CareSeries? series;

  @override
  ConsumerState<_ScheduleEditor> createState() => _ScheduleEditorState();
}

class _ScheduleEditorState extends ConsumerState<_ScheduleEditor> {
  late final TextEditingController _contentController;

  late DateTime _date;
  int? _startMinutes;
  int? _endMinutes;
  int _reminderMinutes = 0;
  CareRecurrenceKind _recurrence = CareRecurrenceKind.none;
  DateTime? _repeatEndDate;
  final Set<String> _selectedPetIds = <String>{};

  String? _contentError;
  String? _endTimeError;
  String? _reminderError;
  String? _repeatEndError;
  String? _saveError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    final messages = ref.read(petArchiveCalendarMessagesProvider);
    final customTitle = entry.details.customTitle.trim();
    final initialContent = customTitle.isNotEmpty
        ? customTitle
        : messages.entryTitle(entry);
    _contentController = TextEditingController.fromValue(
      TextEditingValue(
        text: initialContent,
        selection: TextSelection.collapsed(offset: initialContent.length),
      ),
    );
    _date = dateOnly(entry.displayDate ?? ref.read(careTodayProvider));
    _startMinutes = entry.displayMinutes;
    _endMinutes = entry.endMinutes;
    _selectedPetIds.addAll(entry.petIds);
    _reminderMinutes = _initialReminderMinutes(entry);
    _recurrence = widget.series?.recurrence ?? CareRecurrenceKind.none;
    _repeatEndDate = widget.series?.endDate;
  }

  int _initialReminderMinutes(CareEntry entry) {
    if (!entry.remindersEnabled || entry.reminderMinutesBefore.isEmpty) {
      return 0;
    }
    final first = entry.reminderMinutesBefore.first;
    var best = careReminderChoiceMinutes.first;
    var bestDistance = (best - first).abs();
    for (final option in careReminderChoiceMinutes.skip(1)) {
      final distance = (option - first).abs();
      if (distance < bestDistance) {
        best = option;
        bestDistance = distance;
      }
    }
    return best;
  }

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pickDate(PetArchiveCalendarMessages messages) async {
    final today = ref.read(careTodayProvider);
    final lastDate = DateTime(today.year + 10, today.month, today.day);
    final firstDate = DateTime(2000);
    var initial = _date;
    if (initial.isBefore(firstDate)) initial = firstDate;
    if (initial.isAfter(lastDate)) initial = lastDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: messages.scheduleDateLabel,
      cancelText: messages.cancel,
      confirmText: messages.confirm,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = dateOnly(picked);
      _repeatEndError = null;
      _reminderError = null;
    });
  }

  Future<void> _pickStartTime(PetArchiveCalendarMessages messages) async {
    final initial = _startMinutes ?? 9 * 60;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
      helpText: messages.startTimeLabel,
      cancelText: messages.cancel,
      confirmText: messages.confirm,
    );
    if (picked == null || !mounted) return;
    final minutes = picked.hour * 60 + picked.minute;
    setState(() {
      _startMinutes = minutes;
      if (_endMinutes == null || _endMinutes! < minutes) {
        final nextHour = minutes + 60;
        _endMinutes = nextHour > 23 * 60 + 59 ? 23 * 60 + 59 : nextHour;
      }
      _endTimeError = null;
      _reminderError = null;
    });
  }

  void _clearStartTime() {
    setState(() {
      _startMinutes = null;
      _endMinutes = null;
      _endTimeError = null;
      _reminderError = null;
    });
  }

  Future<void> _pickEndTime(PetArchiveCalendarMessages messages) async {
    final start = _startMinutes;
    final initial = _endMinutes ?? ((start ?? 9 * 60) + 60).clamp(0, 1439);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
      helpText: messages.endTimeLabel,
      cancelText: messages.cancel,
      confirmText: messages.confirm,
    );
    if (picked == null || !mounted) return;
    final minutes = picked.hour * 60 + picked.minute;
    setState(() {
      if (_startMinutes == null) {
        final candidate = minutes - 60;
        _startMinutes = candidate < 0 ? 0 : candidate;
      }
      _endMinutes = minutes;
      _endTimeError = null;
      _reminderError = null;
    });
  }

  Future<void> _pickRepeatEndDate(PetArchiveCalendarMessages messages) async {
    final today = ref.read(careTodayProvider);
    final firstDate = _date.isBefore(today) ? today : _date;
    final lastDate = DateTime(today.year + 10, today.month, today.day);
    var initial = _repeatEndDate ?? firstDate;
    if (initial.isBefore(firstDate)) initial = firstDate;
    if (initial.isAfter(lastDate)) initial = lastDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: messages.repeatEndDateField,
      cancelText: messages.cancel,
      confirmText: messages.confirm,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _repeatEndDate = dateOnly(picked);
      _repeatEndError = null;
    });
  }

  Future<void> _save(PetArchiveCalendarMessages messages) async {
    if (_saving) return;
    final content = _contentController.text.trim();
    final date = dateOnly(_date);
    final start = normalizeMinuteOfDay(_startMinutes);
    final end = normalizeMinuteOfDay(_endMinutes);
    final endError = start != null && end != null && end < start
        ? messages.endTimeBeforeStart
        : null;
    final offsets = <int>[_reminderMinutes];
    final now = ref.read(appClockProvider)().toLocal();
    final baseMinutes = start ?? 9 * 60;
    final baseAt = DateTime(
      date.year,
      date.month,
      date.day,
      baseMinutes ~/ 60,
      baseMinutes % 60,
    );
    var hasFutureReminder = false;
    if (baseAt.isAfter(now)) {
      hasFutureReminder = offsets.any(
        (minutes) => baseAt.subtract(Duration(minutes: minutes)).isAfter(now),
      );
    }
    final reminderTimeError = baseAt.isAfter(now) && !hasFutureReminder
        ? messages.reminderTimePassedError
        : null;
    final repeatEndError =
        _recurrence.repeats &&
            _repeatEndDate != null &&
            _repeatEndDate!.isBefore(date)
        ? messages.repeatEndBeforeStart
        : null;
    setState(() {
      _contentError = content.isEmpty ? messages.quickAddContentRequired : null;
      _endTimeError = endError;
      _reminderError = reminderTimeError;
      _repeatEndError = repeatEndError;
      _saveError = null;
    });
    if (content.isEmpty ||
        endError != null ||
        reminderTimeError != null ||
        repeatEndError != null) {
      return;
    }
    setState(() => _saving = true);
    if (hasFutureReminder) {
      await ensureCareNotificationPermission(context, ref);
      if (!mounted) return;
    }
    final saved = await ref
        .read(careArchiveProvider.notifier)
        .updateSchedule(
          entryId: widget.entry.id,
          content: content,
          date: date,
          startMinutes: start,
          endMinutes: end,
          petIds: _selectedPetIds.toList(growable: false),
          remindersEnabled: true,
          reminderMinutesBefore: offsets,
          recurrence: _recurrence,
          intervalDays: widget.series?.intervalDays ?? 1,
          recurrenceEndDate: _recurrence.repeats ? _repeatEndDate : null,
        );
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop(CareEntryDetailResult.saved);
      return;
    }
    setState(() {
      _saving = false;
      _saveError = messages.saveFailed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final pets = ref.watch(homePetsProvider);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final hasSeries = widget.series != null;
    final legacyLabel = _recurrence.isLegacy
        ? messages.recurrenceLabel(
            _recurrence,
            widget.series?.intervalDays ?? 1,
          )
        : null;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              PetArchiveCalendarStyle.pageGutter,
              PetArchiveCalendarStyle.blockGap,
              PetArchiveCalendarStyle.pageGutter,
              PetArchiveCalendarStyle.sectionGap,
            ),
            children: [
              _ContentEditor(
                controller: _contentController,
                messages: messages,
                errorText: _contentError,
                onChanged: (_) {
                  if (_contentError != null) {
                    setState(() => _contentError = null);
                  }
                },
              ),
              const SizedBox(height: PetArchiveCalendarStyle.blockGap),
              CareFormSection(
                title: messages.scheduleSettingsTitle,
                icon: LucideIcons.slidersHorizontal,
                children: [
                  _SchedulePickerRow(
                    icon: LucideIcons.calendarDays,
                    label: messages.scheduleDateLabel,
                    value: messages.dateFull(_date),
                    onTap: () => unawaited(_pickDate(messages)),
                  ),
                  const _ScheduleDivider(),
                  _SchedulePickerRow(
                    icon: LucideIcons.clock,
                    label: messages.startTimeLabel,
                    value: _startMinutes == null
                        ? messages.allDay
                        : messages.timeLabel(_startMinutes!),
                    onTap: () => unawaited(_pickStartTime(messages)),
                    onClear: _startMinutes == null ? null : _clearStartTime,
                    clearLabel: messages.clearTime,
                  ),
                  const _ScheduleDivider(),
                  _SchedulePickerRow(
                    icon: LucideIcons.clock,
                    label: messages.endTimeLabel,
                    value: _endMinutes == null
                        ? messages.notFilled
                        : messages.timeLabel(_endMinutes!),
                    onTap: () => unawaited(_pickEndTime(messages)),
                    onClear: _endMinutes == null
                        ? null
                        : () => setState(() {
                            _endMinutes = null;
                            _endTimeError = null;
                          }),
                    clearLabel: messages.clearTime,
                    errorText: _endTimeError,
                  ),
                  const SizedBox(height: PetArchiveCalendarStyle.blockGap),
                  const _ScheduleDivider(),
                  const SizedBox(height: PetArchiveCalendarStyle.blockGap),
                  CareReminderEditor(
                    messages: messages,
                    title: messages.reminderMethodLabel,
                    icon: LucideIcons.bell,
                    selectedMinutes: _reminderMinutes,
                    errorText: _reminderError,
                    showNoTimeNote: _startMinutes == null,
                    onChanged: (minutes) => setState(() {
                      _reminderMinutes = minutes;
                      _reminderError = null;
                    }),
                  ),
                  const SizedBox(height: PetArchiveCalendarStyle.blockGap),
                  const _ScheduleDivider(),
                  const SizedBox(height: PetArchiveCalendarStyle.blockGap),
                  CareRecurrenceEditor(
                    messages: messages,
                    title: messages.repeatMethodLabel,
                    icon: LucideIcons.repeat,
                    recurrence: _recurrence,
                    legacyLabel: legacyLabel,
                    repeatEndDate: _repeatEndDate,
                    repeatEndError: _repeatEndError,
                    showScopeHint: hasSeries,
                    onRecurrenceChanged: (kind) => setState(() {
                      _recurrence = kind;
                      _repeatEndError = null;
                    }),
                    onPickRepeatEndDate: () =>
                        unawaited(_pickRepeatEndDate(messages)),
                    onClearRepeatEndDate: () => setState(() {
                      _repeatEndDate = null;
                      _repeatEndError = null;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: PetArchiveCalendarStyle.blockGap),
              CareFormSection(
                title: messages.affectedPetsLabel,
                icon: LucideIcons.pawPrint,
                children: [
                  Text(messages.quickAddPetsHint, style: PetTypography.caption),
                  const SizedBox(height: PetArchiveCalendarStyle.smallGap),
                  Wrap(
                    spacing: PetArchiveCalendarStyle.smallGap,
                    runSpacing: PetArchiveCalendarStyle.smallGap,
                    children: [
                      CarePetNoneChoice(
                        label: messages.unassignedPetLabel,
                        selected: _selectedPetIds.isEmpty,
                        onTap: () => setState(_selectedPetIds.clear),
                      ),
                      for (final pet in pets)
                        CarePetChoiceChip(
                          pet: pet,
                          selected: _selectedPetIds.contains(pet.petId),
                          onTap: () => setState(() {
                            if (!_selectedPetIds.remove(pet.petId)) {
                              _selectedPetIds.add(pet.petId);
                            }
                          }),
                        ),
                    ],
                  ),
                ],
              ),
              if (_saveError != null) ...[
                const SizedBox(height: PetArchiveCalendarStyle.blockGap),
                Text(
                  _saveError!,
                  textAlign: TextAlign.center,
                  style: PetArchiveCalendarStyle.errorStyle,
                ),
              ],
            ],
          ),
        ),
        Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(
            PetArchiveCalendarStyle.pageGutter,
            PetArchiveCalendarStyle.smallGap,
            PetArchiveCalendarStyle.pageGutter,
            PetArchiveCalendarStyle.smallGap + bottom,
          ),
          decoration: const BoxDecoration(
            color: PetColors.surface,
            border: Border(
              top: BorderSide(
                color: PetColors.surfaceBorder,
                width: PetArchiveCalendarStyle.borderWidth,
              ),
            ),
          ),
          child: PetFlatButton(
            label: messages.save,
            onTap: _saving ? null : () => unawaited(_save(messages)),
            loading: _saving,
            expand: true,
            height: PetSizes.controlLarge,
          ),
        ),
      ],
    );
  }
}

class _ScheduleDivider extends StatelessWidget {
  const _ScheduleDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(
      height: PetArchiveCalendarStyle.borderWidth,
      thickness: PetArchiveCalendarStyle.borderWidth,
      color: PetColors.surfaceBorder,
    );
  }
}

class _SchedulePickerRow extends StatelessWidget {
  const _SchedulePickerRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
    this.clearLabel,
    this.errorText,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final String? clearLabel;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                label: '$label，$value',
                child: PetPressable(
                  onTap: onTap,
                  borderRadius: PetRadius.control,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: PetArchiveCalendarStyle.scheduleRowMinHeight,
                    ),
                    child: Row(
                      children: [
                        _ScheduleSettingIcon(icon: icon),
                        const SizedBox(width: PetSpacing.s3),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                label,
                                style: PetTypography.caption.copyWith(
                                  color: PetColors.textSecondary,
                                ),
                              ),
                              const SizedBox(
                                height: PetArchiveCalendarStyle.tinyGap,
                              ),
                              Text(
                                value,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: PetTypography.body.copyWith(
                                  color: PetColors.text,
                                  fontWeight: PetTextWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (onClear == null) ...[
                          const SizedBox(
                            width: PetArchiveCalendarStyle.smallGap,
                          ),
                          const Icon(
                            LucideIcons.chevronRight,
                            size: PetArchiveCalendarStyle.iconSmall,
                            color: PetColors.textTertiary,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (onClear != null) ...[
              const SizedBox(width: PetArchiveCalendarStyle.tightGap),
              Semantics(
                button: true,
                label: clearLabel ?? '',
                child: PetPressable(
                  onTap: onClear,
                  borderRadius: PetRadius.control,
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
          ],
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(
              top: PetArchiveCalendarStyle.tightGap,
              left: PetArchiveCalendarStyle.scheduleRowIconBox + PetSpacing.s3,
            ),
            child: Text(errorText!, style: PetArchiveCalendarStyle.errorStyle),
          ),
      ],
    );
  }
}

class _ScheduleSettingIcon extends StatelessWidget {
  const _ScheduleSettingIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: PetArchiveCalendarStyle.scheduleRowIconBox,
        height: PetArchiveCalendarStyle.scheduleRowIconBox,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: PetColors.peach,
          borderRadius: BorderRadius.circular(PetRadius.sm),
        ),
        child: Icon(
          icon,
          size: PetArchiveCalendarStyle.iconSmall,
          color: PetColors.coralDeep,
        ),
      ),
    );
  }
}

class _ContentEditor extends StatelessWidget {
  const _ContentEditor({
    required this.controller,
    required this.messages,
    required this.onChanged,
    this.errorText,
  });

  final TextEditingController controller;
  final PetArchiveCalendarMessages messages;
  final ValueChanged<String> onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return CareFormSection(
      title: messages.quickAddContentLabel,
      icon: LucideIcons.notebookPen,
      children: [
        TextField(
          controller: controller,
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
          minLines: 4,
          maxLines: null,
          textAlignVertical: TextAlignVertical.top,
          onChanged: onChanged,
          style: PetTypography.bodyLarge.copyWith(
            color: PetColors.text,
            fontWeight: PetTextWeight.medium,
            height: PetTextHeight.body,
          ),
          decoration:
              careInputDecoration(
                hintText: messages.quickAddContentHint,
              ).copyWith(
                contentPadding: PetArchiveCalendarStyle.fieldTextPadding,
                errorText: errorText,
              ),
        ),
      ],
    );
  }
}
