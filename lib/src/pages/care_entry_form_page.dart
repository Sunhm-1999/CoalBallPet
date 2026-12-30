import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/pet_archive_calendar_providers.dart';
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

/// 「记一笔」的新建记录表单入口。
///
/// 编辑日程统一走 [CareEntryDetailPage]；这里只负责新建记录。
class CareEntryFormPage extends ConsumerWidget {
  const CareEntryFormPage({super.key, this.petId, this.initialType});

  final String? petId;
  final CareEntryType? initialType;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (initialType == null) {
      return _SelectTypeFormGate(petId: petId ?? '');
    }
    return _CareEntryFormBody(petId: petId ?? '', initialType: initialType!);
  }
}

class _SelectTypeFormGate extends ConsumerStatefulWidget {
  const _SelectTypeFormGate({required this.petId});

  final String petId;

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
          pageBuilder: (_, _, _) =>
              CareEntryFormPage(petId: widget.petId, initialType: type),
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
  const _CareEntryFormBody({required this.petId, required this.initialType});

  final String petId;
  final CareEntryType initialType;

  @override
  ConsumerState<_CareEntryFormBody> createState() => _CareEntryFormBodyState();
}

class _CareEntryFormBodyState extends ConsumerState<_CareEntryFormBody> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final CareEntryType _type;
  late DateTime _date;
  int? _minutes;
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
  late final TextEditingController _customTitleController;

  CareDewormingKind? _dewormingKind;
  CareGroomingKind? _groomingKind;
  DateTime? _medicationEndDate;

  String? _dateError;
  String? _dewormingKindError;
  String? _groomingKindError;
  String? _medicationEndError;
  String? _saveError;
  String? _photoError;

  Uint8List? _pickedPhotoBytes;
  bool _removePhoto = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    final today = ref.read(careTodayProvider);
    _date = today;
    _minutes = null;
    _initialPhotoPath = null;

    _vaccineNameController = _textController('');
    _doseNumberController = _textController('');
    _clinicController = _textController('');
    _batchNumberController = _textController('');
    _medicineNameController = _textController('');
    _dosageController = _textController('');
    _doctorController = _textController('');
    _complaintController = _textController('');
    _diagnosisController = _textController('');
    _prescriptionController = _textController('');
    _costController = _textController('');
    _usageController = _textController('');
    _weightController = _textController('');
    _noteController = _textController('');
    _customTitleController = _textController('');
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
      _customTitleController,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String _title(PetArchiveCalendarMessages messages) {
    final typeName = messages.typeLabel(_type);
    return messages.recordFormTitle(_type, typeName: typeName);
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
            _FormTypeHeader(type: _type, messages: messages),
            const SizedBox(height: PetArchiveCalendarStyle.blockGap),
            CareFormSection(
              children: [
                CarePickerField(
                  label: messages.recordDateLabel,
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
              label: messages.saveRecordAction,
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
    if (_type.isHealth) {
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
    final lastDate = today;
    final firstDate = DateTime(2000);
    var initial = _date;
    if (initial.isBefore(firstDate)) initial = firstDate;
    if (initial.isAfter(lastDate)) initial = lastDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: messages.recordDateLabel,
      cancelText: messages.cancel,
      confirmText: messages.confirm,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = dateOnly(picked);
      _dateError = null;
      _medicationEndError = null;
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

  Future<void> _save(PetArchiveCalendarMessages messages) async {
    if (_saving) return;
    final formValid = _formKey.currentState?.validate() ?? true;
    final today = ref.read(careTodayProvider);
    final enteredDate = dateOnly(_date);
    final dateError = enteredDate.isAfter(today)
        ? messages.dateFutureForRecordError
        : null;
    final dewormingError =
        _type == CareEntryType.deworming && _dewormingKind == null
        ? messages.requiredFieldError
        : null;
    final groomingError =
        _type == CareEntryType.grooming && _groomingKind == null
        ? messages.requiredFieldError
        : null;
    final medicationError =
        _type == CareEntryType.medication &&
            _medicationEndDate != null &&
            _medicationEndDate!.isBefore(enteredDate)
        ? messages.endDateBeforeStart
        : null;
    setState(() {
      _dateError = dateError;
      _dewormingKindError = dewormingError;
      _groomingKindError = groomingError;
      _medicationEndError = medicationError;
      _saveError = null;
      _photoError = null;
    });
    if (!formValid ||
        dateError != null ||
        dewormingError != null ||
        groomingError != null ||
        medicationError != null) {
      return;
    }
    setState(() => _saving = true);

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
    final saved = await ref
        .read(careArchiveProvider.notifier)
        .createRecord(
          petId: widget.petId,
          type: _type,
          actualDate: enteredDate,
          actualMinutes: _minutes,
          details: details,
        );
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
      vaccineName: _vaccineNameController.text.trim(),
      doseNumber: _doseNumberController.text.trim(),
      clinic: _clinicController.text.trim(),
      batchNumber: _batchNumberController.text.trim(),
      dewormingKind: _dewormingKind,
      medicineName: _medicineNameController.text.trim(),
      dosage: _dosageController.text.trim(),
      doctor: _doctorController.text.trim(),
      complaint: _complaintController.text.trim(),
      diagnosis: _diagnosisController.text.trim(),
      prescription: _prescriptionController.text.trim(),
      usage: _usageController.text.trim(),
      cost: _type == CareEntryType.medical && costText.isNotEmpty
          ? double.tryParse(costText)
          : null,
      medicationEndDate: _type == CareEntryType.medication
          ? _medicationEndDate
          : null,
      weightKg: _type == CareEntryType.weight && weightText.isNotEmpty
          ? double.tryParse(weightText)
          : null,
      groomingKind: _groomingKind,
      customTitle: _customTitleController.text.trim(),
      location: '',
      note: _noteController.text.trim(),
      photoPaths: <String>[
        if (photoPath != null && photoPath.isNotEmpty) photoPath,
      ],
    );
  }
}

class _FormTypeHeader extends StatelessWidget {
  const _FormTypeHeader({required this.type, required this.messages});

  final CareEntryType type;
  final PetArchiveCalendarMessages messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: PetArchiveCalendarStyle.compactCardPadding,
      decoration: PetArchiveCalendarStyle.cardDecoration(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CareTypeBadge(type: type),
          const SizedBox(width: PetArchiveCalendarStyle.smallGap),
          Expanded(
            child: Text(
              messages.typeLabel(type),
              style: PetTypography.cardTitle,
            ),
          ),
        ],
      ),
    );
  }
}
