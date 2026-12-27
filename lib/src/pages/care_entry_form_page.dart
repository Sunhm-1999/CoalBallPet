import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../app/providers/pet_archive_calendar_providers.dart';
import '../pet_archive_calendar/care_archive_actions.dart';
import '../pet_archive_calendar/care_archive_messages.dart';
import '../pet_archive_calendar/care_archive_models.dart';
import '../pet_archive_calendar/widgets/care_entry_pickers.dart';
import '../pet_archive_calendar/widgets/care_form_widgets.dart';
import '../pet_archive_calendar/widgets/care_page_widgets.dart';
import '../pet_care/care_record_photo_picker.dart';
import '../theme/pet_archive_calendar_tokens.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/pet_flat_button.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_switch.dart';

const List<int> _standardReminderOptionList = <int>[0, 60, 1440, 4320];

/// 记一笔 / 约一次 / 完成预约 / 编辑记录 / 编辑系列的表单入口。
///
/// 预约和记录共用同一个 [CareEntry]；完成时只把原预约原地改成记录，不新建第二条。
class CareEntryFormPage extends ConsumerWidget {
  const CareEntryFormPage({
    super.key,
    this.entryId,
    this.petId,
    this.initialType,
    this.startAsAppointment = false,
    this.completePlanned = false,
  });

  final String? entryId;
  final String? petId;
  final CareEntryType? initialType;
  final bool startAsAppointment;
  final bool completePlanned;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final homeMessages = ref.watch(homeMessagesProvider);
    if (entryId == null) {
      if (initialType == null) {
        return _SelectTypeFormGate(
          petId: petId ?? '',
          startAsAppointment: startAsAppointment,
        );
      }
      return _CareEntryFormBody(
        petId: petId ?? '',
        initialType: initialType!,
        startAsAppointment: startAsAppointment,
      );
    }
    final state = ref.watch(careArchiveProvider);
    if (state.phase == CareArchivePhase.loading) {
      return HomeDetailFrame(
        title: messages.recordOne,
        messages: homeMessages,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    if (state.phase == CareArchivePhase.error) {
      return HomeDetailFrame(
        title: messages.recordOne,
        messages: homeMessages,
        child: Center(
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
        ),
      );
    }
    final entry = state.value.entryById(entryId!);
    if (entry == null) {
      return HomeDetailFrame(
        title: messages.detailTitle,
        messages: homeMessages,
        child: Center(
          child: Padding(
            padding: PetArchiveCalendarStyle.pagePadding,
            child: CareEmptyState(
              icon: LucideIcons.calendarX,
              title: messages.entryNotFound,
              hint: messages.localOnlyNote,
              actionLabel: messages.close,
              onAction: () => Navigator.of(context).pop(),
            ),
          ),
        ),
      );
    }
    return _CareEntryFormBody(
      key: ValueKey<String>(
        '${entry.id}:$completePlanned:${entry.updatedAt.millisecondsSinceEpoch}',
      ),
      petId: entry.petId,
      entry: entry,
      series: state.value.seriesById(entry.seriesId),
      initialType: entry.type,
      completePlanned: completePlanned,
    );
  }
}

class _SelectTypeFormGate extends ConsumerStatefulWidget {
  const _SelectTypeFormGate({
    required this.petId,
    required this.startAsAppointment,
  });

  final String petId;
  final bool startAsAppointment;

  @override
  ConsumerState<_SelectTypeFormGate> createState() =>
      _SelectTypeFormGateState();
}

class _SelectTypeFormGateState extends ConsumerState<_SelectTypeFormGate> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_choose()));
  }

  Future<void> _choose() async {
    if (_started || !mounted) return;
    _started = true;
    final messages = ref.read(petArchiveCalendarMessagesProvider);
    final type = await showCareEntryTypeSheet(context, messages: messages);
    if (!mounted) return;
    if (type == null) {
      Navigator.of(context).pop();
      return;
    }
    unawaited(
      Navigator.of(context).pushReplacement<void, void>(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => CareEntryFormPage(
            petId: widget.petId,
            initialType: type,
            startAsAppointment: widget.startAsAppointment,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final homeMessages = ref.watch(homeMessagesProvider);
    return HomeDetailFrame(
      title: messages.chooseTypeTitle,
      messages: homeMessages,
      child: const Center(child: CircularProgressIndicator()),
    );
  }
}

class _CareEntryFormBody extends ConsumerStatefulWidget {
  const _CareEntryFormBody({
    super.key,
    required this.petId,
    required this.initialType,
    this.entry,
    this.series,
    this.startAsAppointment = false,
    this.completePlanned = false,
  });

  final String petId;
  final CareEntry? entry;
  final CareSeries? series;
  final CareEntryType initialType;
  final bool startAsAppointment;
  final bool completePlanned;

  @override
  ConsumerState<_CareEntryFormBody> createState() => _CareEntryFormBodyState();
}

class _CareEntryFormBodyState extends ConsumerState<_CareEntryFormBody> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final CareEntryType _type;
  late DateTime _date;
  int? _minutes;
  late String _initialLocation;
  late String? _initialPhotoPath;

  late final TextEditingController _vaccineNameController;
  late final TextEditingController _doseNumberController;
  late final TextEditingController _clinicController;
  late final TextEditingController _batchNumberController;
  late final TextEditingController _medicineNameController;
  late final TextEditingController _dosageController;
  late final TextEditingController _doctorController;
  late final TextEditingController _complaintController;
  late final TextEditingController _diagnosisController;
  late final TextEditingController _prescriptionController;
  late final TextEditingController _costController;
  late final TextEditingController _usageController;
  late final TextEditingController _weightController;
  late final TextEditingController _noteController;
  late final TextEditingController _locationController;
  late final TextEditingController _customTitleController;
  late final TextEditingController _everyNController;
  late final TextEditingController _customDaysController;

  CareDewormingKind? _dewormingKind;
  CareGroomingKind? _groomingKind;
  DateTime? _medicationEndDate;

  bool _remindersEnabled = false;
  final Set<int> _standardReminderOffsets = <int>{};
  bool _customReminderEnabled = false;
  CareRecurrenceKind _recurrence = CareRecurrenceKind.none;
  DateTime? _repeatEndDate;

  String? _dateError;
  String? _dewormingKindError;
  String? _groomingKindError;
  String? _medicationEndError;
  String? _reminderError;
  String? _repeatEndError;
  String? _saveError;
  String? _photoError;

  Uint8List? _pickedPhotoBytes;
  bool _removePhoto = false;
  bool _saving = false;

  bool get _editing => widget.entry != null;
  bool get _completing => widget.completePlanned;
  bool get _planMode =>
      !_completing &&
      ((widget.entry != null &&
              widget.entry!.state == CareEntryState.planned) ||
          (widget.entry == null && widget.startAsAppointment));
  bool get _recordMode => !_planMode;
  bool get _newPlan => _planMode && widget.entry == null;
  bool get _seriesEditing =>
      _planMode && widget.entry?.seriesId != null && widget.series != null;
  bool get _showHealthFields => _recordMode && _type.isHealth;

  @override
  void initState() {
    super.initState();
    _type = widget.entry?.type ?? widget.initialType;
    final details = widget.entry?.details ?? const CareEntryDetails();
    final today = ref.read(careTodayProvider);
    final entry = widget.entry;
    if (_completing) {
      _date = today;
      _minutes = entry?.plannedMinutes ?? entry?.actualMinutes;
    } else if (_planMode) {
      _date = dateOnly(entry?.plannedDate ?? today);
      _minutes = entry?.plannedMinutes;
    } else if (_editing) {
      _date = dateOnly(entry?.actualDate ?? entry?.plannedDate ?? today);
      _minutes = entry?.actualMinutes;
    } else {
      _date = today;
      _minutes = null;
    }
    _initialLocation = details.location;
    _initialPhotoPath = details.photoPath;
    _dewormingKind = details.dewormingKind;
    _groomingKind = details.groomingKind;
    _medicationEndDate = details.medicationEndDate;

    _vaccineNameController = _textController(details.vaccineName);
    _doseNumberController = _textController(details.doseNumber);
    _clinicController = _textController(
      _completing &&
              (details.clinic.isEmpty) &&
              (details.location.trim().isNotEmpty) &&
              (_type == CareEntryType.vaccine || _type == CareEntryType.medical)
          ? details.location
          : details.clinic,
    );
    _batchNumberController = _textController(details.batchNumber);
    _medicineNameController = _textController(details.medicineName);
    _dosageController = _textController(details.dosage);
    _doctorController = _textController(details.doctor);
    _complaintController = _textController(details.complaint);
    _diagnosisController = _textController(details.diagnosis);
    _prescriptionController = _textController(details.prescription);
    _costController = _textController(
      details.cost == null ? '' : details.cost!.toStringAsFixed(2),
    );
    _usageController = _textController(details.usage);
    _weightController = _textController(
      details.weightKg == null ? '' : details.weightKg!.toStringAsFixed(1),
    );
    _noteController = _textController(details.note);
    _locationController = _textController(details.location);
    _customTitleController = _textController(details.customTitle);
    _everyNController = _textController('');
    _customDaysController = _textController('');

    if (_planMode) {
      _remindersEnabled = widget.entry?.remindersEnabled ?? true;
      final initial = widget.entry?.reminderMinutesBefore ?? const <int>[0];
      for (final offset in initial) {
        if (_standardReminderOptionList.contains(offset)) {
          _standardReminderOffsets.add(offset);
        } else if (offset > 0 && offset % (24 * 60) == 0) {
          _customReminderEnabled = true;
          _customDaysController.text = '${offset ~/ (24 * 60)}';
        }
      }
      if (initial.isEmpty) _standardReminderOffsets.add(0);
      _recurrence = widget.series?.recurrence ?? CareRecurrenceKind.none;
      _repeatEndDate = widget.series?.endDate;
      _everyNController.text = widget.series == null
          ? ''
          : '${widget.series!.intervalDays}';
    }
  }

  TextEditingController _textController(String text) =>
      TextEditingController(text: text);

  @override
  void dispose() {
    for (final controller in <TextEditingController>[
      _vaccineNameController,
      _doseNumberController,
      _clinicController,
      _batchNumberController,
      _medicineNameController,
      _dosageController,
      _doctorController,
      _complaintController,
      _diagnosisController,
      _prescriptionController,
      _costController,
      _usageController,
      _weightController,
      _noteController,
      _locationController,
      _customTitleController,
      _everyNController,
      _customDaysController,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String _title(PetArchiveCalendarMessages messages) {
    final typeName = _displayTypeName(messages);
    if (_completing) {
      return messages.completeFormTitle(_type, typeName: typeName);
    }
    if (_editing) {
      if (_seriesEditing) return messages.editSeriesFormTitle;
      if (_planMode) {
        return messages.editAppointmentFormTitle(_type, typeName: typeName);
      }
      return messages.editRecordFormTitle(_type, typeName: typeName);
    }
    return _planMode
        ? messages.planFormTitle(_type, typeName: typeName)
        : messages.recordFormTitle(_type, typeName: typeName);
  }

  String _displayTypeName(PetArchiveCalendarMessages messages) {
    final entry = widget.entry;
    if (entry != null && entry.quickTypeId != null) {
      return messages.entryTypeLabel(entry);
    }
    return messages.typeLabel(_type);
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final homeMessages = ref.watch(homeMessagesProvider);
    final today = ref.watch(careTodayProvider);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final supplement = _buildSupplement(messages, today);
    return HomeDetailFrame(
      title: _title(messages),
      messages: homeMessages,
      child: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            PetArchiveCalendarStyle.pageGutter,
            PetArchiveCalendarStyle.smallGap,
            PetArchiveCalendarStyle.pageGutter,
            bottom + PetArchiveCalendarStyle.sectionGap,
          ),
          children: [
            _FormTypeHeader(
              type: _type,
              messages: messages,
              quickTypeId: widget.entry?.quickTypeId,
              typeLabel: _displayTypeName(messages),
              caption: _seriesEditing
                  ? messages.seriesEditScopeHint
                  : _completing
                  ? messages.markCompleteHint
                  : null,
            ),
            if (_seriesEditing) ...[
              const SizedBox(height: PetArchiveCalendarStyle.smallGap),
              Container(
                padding: PetArchiveCalendarStyle.subtlePadding,
                decoration: PetArchiveCalendarStyle.fieldDecoration(
                  color: PetColors.peach,
                  border: PetColors.surfaceBorder,
                ),
                child: Text(
                  messages.seriesTypeFixedHint,
                  style: PetTypography.caption.copyWith(
                    color: PetColors.coralDeep,
                  ),
                ),
              ),
            ],
            const SizedBox(height: PetArchiveCalendarStyle.blockGap),
            CareFormSection(
              children: [
                CarePickerField(
                  label: _planMode
                      ? messages.planDateLabel
                      : messages.recordDateLabel,
                  value: messages.dateFull(_date),
                  icon: LucideIcons.calendar,
                  onTap: () => unawaited(_pickDate(messages)),
                  errorText: _dateError,
                  semanticLabel: messages.selectDateSemantic,
                ),
                CarePickerField(
                  label: messages.timeLabelText,
                  value: _minutes == null
                      ? messages.allDay
                      : messages.timeLabel(_minutes!),
                  icon: LucideIcons.clock,
                  onTap: () => unawaited(_pickTime(messages)),
                  onClear: _minutes == null
                      ? null
                      : () => setState(() => _minutes = null),
                  clearLabel: messages.clearTime,
                  semanticLabel: messages.selectTimeSemantic,
                ),
                ..._buildRequiredTypeFields(messages),
              ],
            ),
            if (supplement.isNotEmpty) ...[
              const SizedBox(height: PetArchiveCalendarStyle.blockGap),
              CareFormSection(title: messages.stepTitle, children: supplement),
            ],
            if (_planMode) ...[
              const SizedBox(height: PetArchiveCalendarStyle.blockGap),
              _buildReminderSection(messages),
              const SizedBox(height: PetArchiveCalendarStyle.blockGap),
              _buildRecurrenceSection(messages),
            ],
            if (_saveError != null) ...[
              const SizedBox(height: PetArchiveCalendarStyle.blockGap),
              Text(
                _saveError!,
                textAlign: TextAlign.center,
                style: PetArchiveCalendarStyle.errorStyle,
              ),
            ],
            const SizedBox(height: PetArchiveCalendarStyle.blockGap),
            PetFlatButton(
              label: _completing
                  ? messages.saveCompleteAction
                  : _planMode
                  ? messages.savePlanAction
                  : messages.saveRecordAction,
              onTap: _saving ? null : () => unawaited(_save(messages)),
              loading: _saving,
              expand: true,
              height: PetSizes.controlLarge,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildRequiredTypeFields(PetArchiveCalendarMessages messages) {
    if (!_recordMode) return const <Widget>[];
    switch (_type) {
      case CareEntryType.vaccine:
        return <Widget>[
          CareTextField(
            label: messages.vaccineNameLabel,
            controller: _vaccineNameController,
            validator: _requiredValidator(messages),
          ),
        ];
      case CareEntryType.deworming:
        return <Widget>[
          _buildChoiceGroup<CareDewormingKind>(
            label: messages.dewormingKindLabelText,
            values: CareDewormingKind.values,
            selected: _dewormingKind,
            onSelected: (value) => setState(() {
              _dewormingKind = value;
              _dewormingKindError = null;
            }),
            labelFor: messages.dewormingKindLabel,
            errorText: _dewormingKindError,
          ),
        ];
      case CareEntryType.medical:
        return const <Widget>[];
      case CareEntryType.medication:
        return <Widget>[
          CareTextField(
            label: messages.medicineNameRequiredLabel,
            controller: _medicineNameController,
            validator: _requiredValidator(messages),
          ),
        ];
      case CareEntryType.weight:
        return <Widget>[
          CareTextField(
            label: messages.weightLabelText,
            controller: _weightController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (value) {
              final text = (value ?? '').trim();
              final parsed = double.tryParse(text);
              final decimals = text.contains('.')
                  ? text.split('.').last.length
                  : 0;
              if (parsed == null ||
                  parsed < 0.1 ||
                  parsed > 150 ||
                  decimals > 1) {
                return messages.weightInvalid;
              }
              return null;
            },
          ),
        ];
      case CareEntryType.grooming:
        return <Widget>[
          _buildChoiceGroup<CareGroomingKind>(
            label: messages.groomingKindLabelText,
            values: CareGroomingKind.values,
            selected: _groomingKind,
            onSelected: (value) => setState(() {
              _groomingKind = value;
              _groomingKindError = null;
            }),
            labelFor: messages.groomingKindLabel,
            errorText: _groomingKindError,
          ),
        ];
      case CareEntryType.other:
        return <Widget>[
          CareTextField(
            label: messages.customTitleLabel,
            controller: _customTitleController,
            validator: _requiredValidator(messages),
          ),
        ];
    }
  }

  List<Widget> _buildSupplement(
    PetArchiveCalendarMessages messages,
    DateTime today,
  ) {
    final fields = <Widget>[];
    if (_planMode) {
      if (_type == CareEntryType.grooming) {
        fields.add(
          _buildChoiceGroup<CareGroomingKind>(
            label: messages.groomingKindOptionalLabel,
            values: CareGroomingKind.values,
            selected: _groomingKind,
            onSelected: (value) => setState(() => _groomingKind = value),
            labelFor: messages.groomingKindLabel,
          ),
        );
      }
      if (_type == CareEntryType.other) {
        fields.add(
          CareTextField(
            label: messages.customTitleOptionalLabel,
            controller: _customTitleController,
          ),
        );
      }
      fields.add(
        CareTextField(
          label: messages.locationLabel,
          controller: _locationController,
        ),
      );
    } else if (_showHealthFields) {
      switch (_type) {
        case CareEntryType.vaccine:
          fields.addAll(<Widget>[
            CareTextField(
              label: messages.doseNumberLabel,
              controller: _doseNumberController,
            ),
            CareTextField(
              label: messages.clinicLabel,
              controller: _clinicController,
            ),
            CareTextField(
              label: messages.batchNumberLabel,
              controller: _batchNumberController,
            ),
          ]);
        case CareEntryType.deworming:
          fields.addAll(<Widget>[
            CareTextField(
              label: messages.medicineNameLabel,
              controller: _medicineNameController,
            ),
            CareTextField(
              label: messages.dosageLabel,
              controller: _dosageController,
            ),
          ]);
        case CareEntryType.medical:
          fields.addAll(<Widget>[
            CareTextField(
              label: messages.clinicLabel,
              controller: _clinicController,
            ),
            CareTextField(
              label: messages.doctorLabel,
              controller: _doctorController,
            ),
            CareTextField(
              label: messages.complaintLabel,
              controller: _complaintController,
              maxLines: 2,
            ),
            CareTextField(
              label: messages.diagnosisLabel,
              controller: _diagnosisController,
              maxLines: 2,
            ),
            CareTextField(
              label: messages.prescriptionLabel,
              controller: _prescriptionController,
              maxLines: 2,
            ),
            CareTextField(
              label: messages.costLabel,
              controller: _costController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: _optionalCostValidator(messages),
            ),
          ]);
        case CareEntryType.medication:
          fields.addAll(<Widget>[
            CareTextField(
              label: messages.dosageLabel,
              controller: _dosageController,
            ),
            CareTextField(
              label: messages.usageLabel,
              controller: _usageController,
            ),
            CarePickerField(
              label: messages.medicationEndDateLabel,
              value: _medicationEndDate == null
                  ? messages.notFilled
                  : messages.dateFull(_medicationEndDate!),
              icon: LucideIcons.calendarDays,
              onTap: () => unawaited(_pickMedicationEndDate(messages, today)),
              onClear: _medicationEndDate == null
                  ? null
                  : () => setState(() => _medicationEndDate = null),
              clearLabel: messages.clearDateSemantic,
              errorText: _medicationEndError,
            ),
          ]);
        case CareEntryType.weight:
          break;
        case CareEntryType.grooming:
        case CareEntryType.other:
          break;
      }
    }

    fields.add(
      CareTextField(
        label: messages.noteLabel,
        controller: _noteController,
        maxLines: 2,
      ),
    );
    fields.add(
      CareFormPhotoField(
        messages: messages,
        path: _removePhoto ? null : _initialPhotoPath,
        bytes: _pickedPhotoBytes,
        errorText: _photoError,
        onPick: () => unawaited(_pickPhoto()),
        onRemove: () => setState(() {
          _pickedPhotoBytes = null;
          _removePhoto = true;
          _photoError = null;
        }),
      ),
    );
    return fields;
  }

  Widget _buildChoiceGroup<T>({
    required String label,
    required List<T> values,
    required T? selected,
    required ValueChanged<T> onSelected,
    required String Function(T) labelFor,
    String? errorText,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: PetArchiveCalendarStyle.blockGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: PetTypography.label),
          const SizedBox(height: PetArchiveCalendarStyle.smallGap),
          Wrap(
            spacing: PetArchiveCalendarStyle.chipGap,
            runSpacing: PetArchiveCalendarStyle.chipGap,
            children: [
              for (final value in values)
                CareChoiceChip(
                  label: labelFor(value),
                  selected: selected == value,
                  onTap: () => onSelected(value),
                ),
            ],
          ),
          if (errorText != null) ...[
            const SizedBox(height: PetArchiveCalendarStyle.tightGap),
            Text(errorText, style: PetArchiveCalendarStyle.errorStyle),
          ],
        ],
      ),
    );
  }

  Widget _buildReminderSection(PetArchiveCalendarMessages messages) {
    final offsets = _currentReminderOffsets();
    return CareFormSection(
      title: messages.reminderTitle,
      children: [
        Semantics(
          toggled: _remindersEnabled,
          child: PetPressable(
            onTap: () => setState(() {
              _remindersEnabled = !_remindersEnabled;
              if (_remindersEnabled &&
                  _standardReminderOffsets.isEmpty &&
                  !_customReminderEnabled) {
                _standardReminderOffsets.add(0);
              }
              _reminderError = null;
            }),
            borderRadius: PetRadius.control,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: PetArchiveCalendarStyle.touchTarget,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      messages.remindersEnabledLabel,
                      style: PetTypography.label,
                    ),
                  ),
                  PetSwitch(value: _remindersEnabled, onChanged: null),
                ],
              ),
            ),
          ),
        ),
        if (_remindersEnabled) ...[
          const SizedBox(height: PetArchiveCalendarStyle.blockGap),
          Wrap(
            spacing: PetArchiveCalendarStyle.chipGap,
            runSpacing: PetArchiveCalendarStyle.chipGap,
            children: [
              for (final offset in _standardReminderOptionList)
                CareChoiceChip(
                  label: messages.reminderOffsetLabel(offset),
                  selected: _standardReminderOffsets.contains(offset),
                  onTap: () => setState(() {
                    if (!_standardReminderOffsets.remove(offset)) {
                      _standardReminderOffsets.add(offset);
                    }
                    _reminderError = null;
                  }),
                ),
              CareChoiceChip(
                label: messages.reminderCustom,
                selected: _customReminderEnabled,
                onTap: () => setState(() {
                  _customReminderEnabled = !_customReminderEnabled;
                  if (_customReminderEnabled &&
                      _customDaysController.text.trim().isEmpty) {
                    _customDaysController.text = '1';
                  }
                  _reminderError = null;
                }),
              ),
            ],
          ),
          if (_customReminderEnabled) ...[
            const SizedBox(height: PetArchiveCalendarStyle.blockGap),
            CareTextField(
              label: messages.reminderCustomDaysField,
              controller: _customDaysController,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              validator: (value) {
                final days = int.tryParse((value ?? '').trim());
                if (days == null || days < 1 || days > 30) {
                  return messages.reminderCustomRange;
                }
                return null;
              },
            ),
          ],
          if (_reminderError != null) ...[
            Text(_reminderError!, style: PetArchiveCalendarStyle.errorStyle),
            const SizedBox(height: PetArchiveCalendarStyle.smallGap),
          ],
          if (_minutes == null) ...[
            Text(messages.reminderNoTimeNote, style: PetTypography.caption),
          ],
          if (offsets.isEmpty && _reminderError == null) ...[
            const SizedBox(height: PetArchiveCalendarStyle.tightGap),
            Text(messages.reminderSelectOne, style: PetTypography.caption),
          ],
        ],
      ],
    );
  }

  Widget _buildRecurrenceSection(PetArchiveCalendarMessages messages) {
    if (_newPlan) {
      return CareFormSection(
        title: messages.repeatTitle,
        children: [
          Wrap(
            spacing: PetArchiveCalendarStyle.chipGap,
            runSpacing: PetArchiveCalendarStyle.chipGap,
            children: [
              for (final kind in CareRecurrenceKind.values)
                CareChoiceChip(
                  label: messages.recurrenceChoiceLabel(kind),
                  selected: _recurrence == kind,
                  onTap: () => setState(() {
                    _recurrence = kind;
                    _repeatEndError = null;
                  }),
                ),
            ],
          ),
          if (_recurrence == CareRecurrenceKind.everyNDays) ...[
            const SizedBox(height: PetArchiveCalendarStyle.blockGap),
            CareTextField(
              label: messages.repeatEveryNDaysField,
              controller: _everyNController,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              validator: (value) {
                final days = int.tryParse((value ?? '').trim());
                if (days == null || days < 1 || days > 365) {
                  return messages.repeatEveryNDaysRange;
                }
                return null;
              },
            ),
          ],
          if (_recurrence.repeats) ...[
            const SizedBox(height: PetArchiveCalendarStyle.blockGap),
            CarePickerField(
              label: messages.repeatEndDateField,
              value: _repeatEndDate == null
                  ? messages.repeatForever
                  : messages.dateFull(_repeatEndDate!),
              icon: LucideIcons.repeat,
              onTap: () => unawaited(_pickRepeatEndDate(messages)),
              onClear: _repeatEndDate == null
                  ? null
                  : () => setState(() => _repeatEndDate = null),
              clearLabel: messages.clearDateSemantic,
              errorText: _repeatEndError,
              semanticLabel: messages.selectDateSemantic,
            ),
            Text(messages.repeatEndDateHint, style: PetTypography.caption),
          ],
        ],
      );
    }
    final String summary;
    if (_seriesEditing) {
      summary = messages.seriesRepeatSummary(widget.series!);
    } else {
      summary = messages.recurrenceLabel(CareRecurrenceKind.none, 1);
    }
    return CareFormSection(
      title: messages.repeatTitle,
      children: [
        Text(summary, style: PetTypography.body),
        if (_seriesEditing) ...[
          const SizedBox(height: PetArchiveCalendarStyle.tightGap),
          Text(messages.recurrenceLockedHint, style: PetTypography.caption),
        ],
      ],
    );
  }

  FormFieldValidator<String> _requiredValidator(
    PetArchiveCalendarMessages messages,
  ) {
    return (value) =>
        (value ?? '').trim().isEmpty ? messages.requiredFieldError : null;
  }

  FormFieldValidator<String> _optionalCostValidator(
    PetArchiveCalendarMessages messages,
  ) {
    return (value) {
      final raw = (value ?? '').trim();
      if (raw.isEmpty) return null;
      final parsed = double.tryParse(raw);
      if (parsed == null || parsed < 0) return messages.invalidNumber;
      return null;
    };
  }

  Future<void> _pickDate(PetArchiveCalendarMessages messages) async {
    final today = ref.read(careTodayProvider);
    final lastDate = _planMode
        ? DateTime(today.year + 10, today.month, today.day)
        : today;
    final firstDate = _planMode ? today : DateTime(2000);
    var initial = _date;
    if (initial.isBefore(firstDate)) initial = firstDate;
    if (initial.isAfter(lastDate)) initial = lastDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: _planMode ? messages.planDateLabel : messages.recordDateLabel,
      cancelText: messages.cancel,
      confirmText: messages.confirm,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = dateOnly(picked);
      _dateError = null;
      _medicationEndError = null;
      _repeatEndError = null;
      _reminderError = null;
    });
  }

  Future<void> _pickTime(PetArchiveCalendarMessages messages) async {
    final initial = _minutes ?? 9 * 60;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
      helpText: messages.timeOnlyLabel,
      cancelText: messages.cancel,
      confirmText: messages.confirm,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _minutes = picked.hour * 60 + picked.minute;
      _reminderError = null;
    });
  }

  Future<void> _pickMedicationEndDate(
    PetArchiveCalendarMessages messages,
    DateTime today,
  ) async {
    var firstDate = _date;
    var lastDate = DateTime(today.year + 10, today.month, today.day);
    if (lastDate.isBefore(firstDate)) lastDate = firstDate;
    var initial = _medicationEndDate ?? firstDate;
    if (initial.isBefore(firstDate)) initial = firstDate;
    if (initial.isAfter(lastDate)) initial = lastDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: messages.medicationEndDateLabel,
      cancelText: messages.cancel,
      confirmText: messages.confirm,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _medicationEndDate = dateOnly(picked);
      _medicationEndError = null;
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

  Future<void> _pickPhoto() async {
    Uint8List? bytes;
    try {
      bytes = await pickCareRecordPhoto(
        context,
        language: ref.read(appLanguageProvider),
      );
    } on Object {
      if (mounted) {
        setState(
          () => _photoError = ref
              .read(petArchiveCalendarMessagesProvider)
              .photoPickFailed,
        );
      }
      return;
    }
    if (!mounted || bytes == null) return;
    setState(() {
      _pickedPhotoBytes = bytes;
      _removePhoto = false;
      _photoError = null;
    });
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

  Future<void> _save(PetArchiveCalendarMessages messages) async {
    if (_saving) return;
    final formValid = _formKey.currentState?.validate() ?? true;
    final today = ref.read(careTodayProvider);
    final enteredDate = dateOnly(_date);
    final dateError = _recordMode && enteredDate.isAfter(today)
        ? messages.dateFutureForRecordError
        : _planMode && enteredDate.isBefore(today)
        ? messages.dateInPastForPlanError
        : _seriesEditing &&
              _repeatEndDate != null &&
              enteredDate.isAfter(_repeatEndDate!)
        ? messages.repeatEndBeforeStart
        : null;
    final dewormingError =
        _recordMode &&
            _type == CareEntryType.deworming &&
            _dewormingKind == null
        ? messages.requiredFieldError
        : null;
    final groomingError =
        _recordMode && _type == CareEntryType.grooming && _groomingKind == null
        ? messages.requiredFieldError
        : null;
    final medicationError =
        _recordMode &&
            _type == CareEntryType.medication &&
            _medicationEndDate != null &&
            _medicationEndDate!.isBefore(enteredDate)
        ? messages.endDateBeforeStart
        : null;
    final repeatEndError =
        _newPlan &&
            _recurrence.repeats &&
            _repeatEndDate != null &&
            _repeatEndDate!.isBefore(enteredDate)
        ? messages.repeatEndBeforeStart
        : null;
    final offsets = _currentReminderOffsets();
    final selectionError =
        _planMode &&
            _remindersEnabled &&
            offsets.isEmpty &&
            (!_customReminderEnabled ||
                _customDaysController.text.trim().isEmpty)
        ? messages.reminderSelectOne
        : null;
    String? reminderTimeError;
    if (_planMode && _remindersEnabled && offsets.isNotEmpty) {
      final now = ref.read(appClockProvider)().toLocal();
      final baseMinutes = _minutes ?? 9 * 60;
      final baseAt = DateTime(
        enteredDate.year,
        enteredDate.month,
        enteredDate.day,
        baseMinutes ~/ 60,
        baseMinutes % 60,
      );
      final hasFutureReminder = offsets.any(
        (minutes) => baseAt.subtract(Duration(minutes: minutes)).isAfter(now),
      );
      if (!hasFutureReminder) {
        reminderTimeError = messages.reminderTimePassedError;
      }
    }
    final reminderError = selectionError ?? reminderTimeError;
    setState(() {
      _dateError = dateError;
      _dewormingKindError = dewormingError;
      _groomingKindError = groomingError;
      _medicationEndError = medicationError;
      _repeatEndError = repeatEndError;
      _reminderError = reminderError;
      _saveError = null;
      _photoError = null;
    });
    if (!formValid ||
        dateError != null ||
        dewormingError != null ||
        groomingError != null ||
        medicationError != null ||
        repeatEndError != null ||
        reminderError != null) {
      return;
    }
    setState(() => _saving = true);

    if (_planMode && _remindersEnabled) {
      await ensureCareNotificationPermission(context, ref);
      if (!mounted) return;
    }

    final accountId = ref.read(careArchiveAccountIdProvider).value;
    if (accountId == null) {
      setState(() {
        _saving = false;
        _saveError = messages.saveFailed;
      });
      return;
    }
    String? savedPhotoPath;
    var photoPath = _removePhoto ? null : _initialPhotoPath;
    if (_pickedPhotoBytes != null) {
      try {
        savedPhotoPath = await ref
            .read(careArchivePhotoStoreProvider)
            .save(
              bytes: _pickedPhotoBytes!,
              accountId: accountId,
              petId: widget.petId,
            );
        photoPath = savedPhotoPath;
      } on Object {
        if (!mounted) return;
        setState(() {
          _saving = false;
          _photoError = messages.photoSaveFailed;
        });
        return;
      }
    }
    if (!mounted) return;

    final details = _buildDetails(photoPath: photoPath);
    final intervalDays = int.tryParse(_everyNController.text.trim()) ?? 1;
    bool saved;
    if (_completing) {
      saved = await ref
          .read(careArchiveProvider.notifier)
          .completeEntry(
            entryId: widget.entry!.id,
            actualDate: enteredDate,
            actualMinutes: _minutes,
            details: details,
          );
    } else if (widget.entry == null) {
      if (_planMode) {
        saved = await ref
            .read(careArchiveProvider.notifier)
            .createAppointment(
              petId: widget.petId,
              type: _type,
              plannedDate: enteredDate,
              plannedMinutes: _minutes,
              details: details,
              remindersEnabled: _remindersEnabled,
              reminderMinutesBefore: offsets,
              recurrence: _recurrence,
              intervalDays: intervalDays,
              recurrenceEndDate: _recurrence.repeats ? _repeatEndDate : null,
            );
      } else {
        saved = await ref
            .read(careArchiveProvider.notifier)
            .createRecord(
              petId: widget.petId,
              type: _type,
              actualDate: enteredDate,
              actualMinutes: _minutes,
              details: details,
            );
      }
    } else if (_planMode) {
      if (_seriesEditing) {
        saved = await ref
            .read(careArchiveProvider.notifier)
            .updateSeriesFromOccurrence(
              entryId: widget.entry!.id,
              anchorDate: enteredDate,
              timeMinutes: _minutes,
              details: details,
              remindersEnabled: _remindersEnabled,
              reminderMinutesBefore: offsets,
            );
      } else {
        saved = await ref
            .read(careArchiveProvider.notifier)
            .updateAppointment(
              entryId: widget.entry!.id,
              plannedDate: enteredDate,
              plannedMinutes: _minutes,
              details: details,
              remindersEnabled: _remindersEnabled,
              reminderMinutesBefore: offsets,
            );
      }
    } else {
      saved = await ref
          .read(careArchiveProvider.notifier)
          .updateRecord(
            entryId: widget.entry!.id,
            actualDate: enteredDate,
            actualMinutes: _minutes,
            details: details,
          );
    }
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop(true);
      return;
    }
    if (savedPhotoPath != null) {
      await ref.read(careArchivePhotoStoreProvider).deleteFile(savedPhotoPath);
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saveError = messages.saveFailed;
    });
  }

  CareEntryDetails _buildDetails({required String? photoPath}) {
    final costText = _costController.text.trim();
    final weightText = _weightController.text.trim();
    return CareEntryDetails(
      vaccineName: _recordMode ? _vaccineNameController.text.trim() : '',
      doseNumber: _recordMode ? _doseNumberController.text.trim() : '',
      clinic: _recordMode ? _clinicController.text.trim() : '',
      batchNumber: _recordMode ? _batchNumberController.text.trim() : '',
      dewormingKind: _recordMode ? _dewormingKind : null,
      medicineName: _recordMode ? _medicineNameController.text.trim() : '',
      dosage: _recordMode ? _dosageController.text.trim() : '',
      doctor: _recordMode ? _doctorController.text.trim() : '',
      complaint: _recordMode ? _complaintController.text.trim() : '',
      diagnosis: _recordMode ? _diagnosisController.text.trim() : '',
      prescription: _recordMode ? _prescriptionController.text.trim() : '',
      usage: _recordMode ? _usageController.text.trim() : '',
      cost: _recordMode && _type == CareEntryType.medical && costText.isNotEmpty
          ? double.tryParse(costText)
          : null,
      medicationEndDate: _recordMode && _type == CareEntryType.medication
          ? _medicationEndDate
          : null,
      weightKg:
          _recordMode && _type == CareEntryType.weight && weightText.isNotEmpty
          ? double.tryParse(weightText)
          : null,
      groomingKind: _groomingKind,
      customTitle: _customTitleController.text.trim(),
      location: _planMode ? _locationController.text.trim() : _initialLocation,
      note: _noteController.text.trim(),
      photoPath: photoPath,
    );
  }
}

class _FormTypeHeader extends StatelessWidget {
  const _FormTypeHeader({
    required this.type,
    required this.messages,
    this.quickTypeId,
    this.typeLabel,
    this.caption,
  });

  final CareEntryType type;
  final PetArchiveCalendarMessages messages;
  final String? quickTypeId;
  final String? typeLabel;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: PetArchiveCalendarStyle.compactCardPadding,
      decoration: PetArchiveCalendarStyle.cardDecoration(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CareTypeBadge(type: type, quickTypeId: quickTypeId),
          const SizedBox(width: PetArchiveCalendarStyle.smallGap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  typeLabel ?? messages.typeLabel(type),
                  style: PetTypography.cardTitle,
                ),
                if (caption != null) ...[
                  const SizedBox(height: PetArchiveCalendarStyle.tightGap),
                  Text(caption!, style: PetTypography.caption),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
