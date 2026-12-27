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
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _contentController;
  late final TextEditingController _everyNController;
  late final TextEditingController _customDaysController;

  late DateTime _date;
  int? _startMinutes;
  int? _endMinutes;
  bool _remindersEnabled = false;
  final Set<int> _standardReminderOffsets = <int>{};
  bool _customReminderEnabled = false;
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
    _everyNController = TextEditingController(
      text: widget.series == null ? '' : '${widget.series!.intervalDays}',
    );
    _customDaysController = TextEditingController();
    _date = dateOnly(entry.displayDate ?? ref.read(careTodayProvider));
    _startMinutes = entry.displayMinutes;
    _endMinutes = entry.endMinutes;
    _selectedPetIds.addAll(entry.petIds);
    _remindersEnabled = entry.remindersEnabled;
    for (final offset in entry.reminderMinutesBefore) {
      if (careStandardReminderOptionList.contains(offset)) {
        _standardReminderOffsets.add(offset);
      } else if (offset > 0 && offset % (24 * 60) == 0) {
        _customReminderEnabled = true;
        _customDaysController.text = '${offset ~/ (24 * 60)}';
      }
    }
    if (_remindersEnabled && entry.reminderMinutesBefore.isEmpty) {
      _standardReminderOffsets.add(0);
    }
    _recurrence = widget.series?.recurrence ?? CareRecurrenceKind.none;
    _repeatEndDate = widget.series?.endDate;
  }

  @override
  void dispose() {
    _contentController.dispose();
    _everyNController.dispose();
    _customDaysController.dispose();
    super.dispose();
  }

  List<int> _currentReminderOffsets() {
    if (!_remindersEnabled) return const <int>[];
    final values = <int>{..._standardReminderOffsets};
    if (_customReminderEnabled) {
      final days = int.tryParse(_customDaysController.text.trim());
      if (days != null && days >= 1 && days <= 30) {
        values.add(days * 24 * 60);
      }
    }
    return values.toList()..sort();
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
    final formValid = _formKey.currentState?.validate() ?? true;
    final content = _contentController.text.trim();
    final date = dateOnly(_date);
    final start = normalizeMinuteOfDay(_startMinutes);
    final end = normalizeMinuteOfDay(_endMinutes);
    final endError = start != null && end != null && end < start
        ? messages.endTimeBeforeStart
        : null;
    final offsets = _currentReminderOffsets();
    final selectionError =
        _remindersEnabled &&
            offsets.isEmpty &&
            (!_customReminderEnabled ||
                _customDaysController.text.trim().isEmpty)
        ? messages.reminderSelectOne
        : null;
    String? reminderTimeError;
    if (_remindersEnabled && offsets.isNotEmpty) {
      final now = ref.read(appClockProvider)().toLocal();
      final baseMinutes = start ?? 9 * 60;
      final baseAt = DateTime(
        date.year,
        date.month,
        date.day,
        baseMinutes ~/ 60,
        baseMinutes % 60,
      );
      if (baseAt.isAfter(now)) {
        final hasFutureReminder = offsets.any(
          (minutes) => baseAt.subtract(Duration(minutes: minutes)).isAfter(now),
        );
        if (!hasFutureReminder) {
          reminderTimeError = messages.reminderTimePassedError;
        }
      }
    }
    final repeatEndError =
        _recurrence.repeats &&
            _repeatEndDate != null &&
            _repeatEndDate!.isBefore(date)
        ? messages.repeatEndBeforeStart
        : null;
    setState(() {
      _contentError = content.isEmpty ? messages.quickAddContentRequired : null;
      _endTimeError = endError;
      _reminderError = selectionError ?? reminderTimeError;
      _repeatEndError = repeatEndError;
      _saveError = null;
    });
    if (!formValid ||
        content.isEmpty ||
        endError != null ||
        _reminderError != null ||
        repeatEndError != null) {
      return;
    }
    setState(() => _saving = true);
    if (_remindersEnabled) {
      await ensureCareNotificationPermission(context, ref);
      if (!mounted) return;
    }
    final intervalDays = int.tryParse(_everyNController.text.trim()) ?? 1;
    final saved = await ref
        .read(careArchiveProvider.notifier)
        .updateSchedule(
          entryId: widget.entry.id,
          content: content,
          date: date,
          startMinutes: start,
          endMinutes: end,
          petIds: _selectedPetIds.toList(growable: false),
          remindersEnabled: _remindersEnabled,
          reminderMinutesBefore: offsets,
          recurrence: _recurrence,
          intervalDays: intervalDays,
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
    return Form(
      key: _formKey,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                PetArchiveCalendarStyle.pageGutter,
                PetArchiveCalendarStyle.smallGap,
                PetArchiveCalendarStyle.pageGutter,
                PetArchiveCalendarStyle.blockGap,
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
                  children: [
                    CarePickerField(
                      label: messages.scheduleDateLabel,
                      value: messages.dateFull(_date),
                      icon: LucideIcons.calendar,
                      onTap: () => unawaited(_pickDate(messages)),
                      semanticLabel: messages.selectDateSemantic,
                    ),
                    CarePickerField(
                      label: messages.startTimeLabel,
                      value: _startMinutes == null
                          ? messages.allDay
                          : messages.timeLabel(_startMinutes!),
                      icon: LucideIcons.clock,
                      onTap: () => unawaited(_pickStartTime(messages)),
                      onClear: _startMinutes == null ? null : _clearStartTime,
                      clearLabel: messages.clearTime,
                      semanticLabel: messages.selectTimeSemantic,
                    ),
                    CarePickerField(
                      label: messages.endTimeLabel,
                      value: _endMinutes == null
                          ? messages.notFilled
                          : messages.timeLabel(_endMinutes!),
                      icon: LucideIcons.clock,
                      onTap: () => unawaited(_pickEndTime(messages)),
                      onClear: _endMinutes == null
                          ? null
                          : () => setState(() {
                              _endMinutes = null;
                              _endTimeError = null;
                            }),
                      clearLabel: messages.clearTime,
                      errorText: _endTimeError,
                      semanticLabel: messages.selectTimeSemantic,
                    ),
                    CareReminderEditor(
                      messages: messages,
                      title: messages.reminderMethodLabel,
                      enabled: _remindersEnabled,
                      standardOffsets: _standardReminderOffsets,
                      customEnabled: _customReminderEnabled,
                      customDaysController: _customDaysController,
                      hasSelection: _currentReminderOffsets().isNotEmpty,
                      errorText: _reminderError,
                      showNoTimeNote: _startMinutes == null,
                      onToggleEnabled: () => setState(() {
                        _remindersEnabled = !_remindersEnabled;
                        if (_remindersEnabled &&
                            _standardReminderOffsets.isEmpty &&
                            !_customReminderEnabled) {
                          _standardReminderOffsets.add(0);
                        }
                        _reminderError = null;
                      }),
                      onToggleStandard: (offset) => setState(() {
                        if (!_standardReminderOffsets.remove(offset)) {
                          _standardReminderOffsets.add(offset);
                        }
                        _reminderError = null;
                      }),
                      onToggleCustom: () => setState(() {
                        _customReminderEnabled = !_customReminderEnabled;
                        if (_customReminderEnabled &&
                            _customDaysController.text.trim().isEmpty) {
                          _customDaysController.text = '1';
                        }
                        _reminderError = null;
                      }),
                    ),
                    const SizedBox(height: PetArchiveCalendarStyle.blockGap),
                    CareRecurrenceEditor(
                      messages: messages,
                      title: messages.repeatMethodLabel,
                      recurrence: _recurrence,
                      everyNController: _everyNController,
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
                  children: [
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
    return Container(
      padding: PetArchiveCalendarStyle.cardPadding,
      decoration: PetArchiveCalendarStyle.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(messages.quickAddContentLabel, style: PetTypography.label),
          const SizedBox(height: PetArchiveCalendarStyle.smallGap),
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
            decoration: InputDecoration(
              hintText: messages.quickAddContentHint,
              hintStyle: PetTypography.bodyLarge.copyWith(
                color: PetColors.textTertiary,
                fontWeight: PetTextWeight.regular,
              ),
              border: InputBorder.none,
              isCollapsed: true,
              contentPadding: EdgeInsets.zero,
            ),
          ),
          if (errorText != null) ...[
            const SizedBox(height: PetArchiveCalendarStyle.tightGap),
            Text(errorText!, style: PetArchiveCalendarStyle.errorStyle),
          ],
        ],
      ),
    );
  }
}
