import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../theme/pet_archive_calendar_tokens.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import '../../widgets/pet_pressable.dart';
import '../care_archive_messages.dart';
import '../care_archive_models.dart';
import 'care_photo_view.dart';

/// 日程编辑里可选的提醒提前量（分钟）：准时、提前 5 / 30 分钟、1 小时、1 天。
const List<int> careReminderChoiceMinutes = <int>[0, 5, 30, 60, 24 * 60];

InputDecoration careInputDecoration({String? hintText, bool hasError = false}) {
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(PetArchiveCalendarStyle.fieldRadius),
    borderSide: BorderSide(
      color: color,
      width: PetArchiveCalendarStyle.borderWidth,
    ),
  );
  return InputDecoration(
    hintText: hintText,
    hintStyle: PetTypography.body.copyWith(color: PetColors.textTertiary),
    filled: true,
    fillColor: PetColors.surface,
    isDense: true,
    contentPadding: PetArchiveCalendarStyle.fieldTextPadding,
    border: border(PetColors.surfaceBorder),
    enabledBorder: border(PetColors.surfaceBorder),
    focusedBorder: border(PetColors.coral),
    errorBorder: border(PetColors.danger),
    focusedErrorBorder: border(PetColors.danger),
    errorStyle: PetArchiveCalendarStyle.errorStyle,
    errorMaxLines: 3,
  );
}

class CareFormSection extends StatelessWidget {
  const CareFormSection({
    required this.children,
    this.title,
    this.icon,
    super.key,
  });

  final String? title;
  final IconData? icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: PetArchiveCalendarStyle.cardPadding,
      decoration: PetArchiveCalendarStyle.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Row(
              children: [
                if (icon != null) ...[
                  ExcludeSemantics(
                    child: Icon(
                      icon,
                      size: PetArchiveCalendarStyle.iconSmall,
                      color: PetColors.coralDeep,
                    ),
                  ),
                  const SizedBox(width: PetArchiveCalendarStyle.smallGap),
                ],
                Expanded(child: Text(title!, style: PetTypography.section)),
              ],
            ),
            const SizedBox(height: PetArchiveCalendarStyle.blockGap),
          ],
          ...children,
        ],
      ),
    );
  }
}

class CareTextField extends StatelessWidget {
  const CareTextField({
    required this.label,
    required this.controller,
    this.validator,
    this.keyboardType,
    this.maxLines = 1,
    this.hintText,
    this.inputFormatters,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final FormFieldValidator<String>? validator;
  final TextInputType? keyboardType;
  final int maxLines;
  final String? hintText;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: PetArchiveCalendarStyle.blockGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: PetTypography.label),
          const SizedBox(height: PetArchiveCalendarStyle.tightGap),
          TextFormField(
            controller: controller,
            validator: validator,
            keyboardType: keyboardType,
            maxLines: maxLines,
            inputFormatters: inputFormatters,
            style: PetTypography.body.copyWith(
              color: PetColors.text,
              fontWeight: PetTextWeight.medium,
            ),
            decoration: careInputDecoration(hintText: hintText),
          ),
        ],
      ),
    );
  }
}

/// 可点选的日期 / 时间字段（外观与输入框一致，真实触控区 ≥ 44）。
class CarePickerField extends StatelessWidget {
  const CarePickerField({
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
    this.clearLabel,
    this.errorText,
    this.semanticLabel,
    this.icon,
    super.key,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final String? clearLabel;
  final String? errorText;
  final String? semanticLabel;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: PetArchiveCalendarStyle.blockGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: PetTypography.label),
          const SizedBox(height: PetArchiveCalendarStyle.tightGap),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  label: semanticLabel ?? label,
                  child: PetPressable(
                    onTap: onTap,
                    borderRadius: PetArchiveCalendarStyle.fieldRadius,
                    feedback: PetPressFeedback.none,
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: PetArchiveCalendarStyle.pickerFieldMinHeight,
                      ),
                      padding: PetArchiveCalendarStyle.fieldTextPadding,
                      decoration: PetArchiveCalendarStyle.fieldDecoration(
                        border: errorText == null
                            ? PetColors.surfaceBorder
                            : PetColors.danger,
                      ),
                      child: Row(
                        children: [
                          if (icon != null) ...[
                            Icon(
                              icon,
                              size: PetArchiveCalendarStyle.iconSmall,
                              color: PetColors.textSecondary,
                            ),
                            const SizedBox(
                              width: PetArchiveCalendarStyle.smallGap,
                            ),
                          ],
                          Expanded(
                            child: Text(
                              value,
                              style: PetTypography.body.copyWith(
                                color: PetColors.text,
                                fontWeight: PetTextWeight.medium,
                              ),
                            ),
                          ),
                          if (onClear == null)
                            const Icon(
                              LucideIcons.chevronRight,
                              size: PetArchiveCalendarStyle.iconSmall,
                              color: PetColors.textTertiary,
                            ),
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
          if (errorText != null) ...[
            const SizedBox(height: PetArchiveCalendarStyle.tightGap),
            Text(errorText!, style: PetArchiveCalendarStyle.errorStyle),
          ],
        ],
      ),
    );
  }
}

class CareChoiceChip extends StatelessWidget {
  const CareChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.semanticLabel,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel ?? label,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetArchiveCalendarStyle.chipRadius,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: PetArchiveCalendarStyle.chipMinHeight,
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(
            horizontal: PetArchiveCalendarStyle.chipPaddingH,
            vertical: PetArchiveCalendarStyle.chipPaddingV,
          ),
          decoration: PetArchiveCalendarStyle.fieldDecoration(
            color: selected ? PetColors.coralDeep : PetColors.surface,
            border: selected ? PetColors.coralDeep : PetColors.surfaceBorder,
            radius: PetArchiveCalendarStyle.chipRadius,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: PetTypography.label.copyWith(
              color: selected ? PetColors.onCoral : PetColors.textSecondary,
              fontWeight: selected ? PetTextWeight.bold : PetTextWeight.medium,
            ),
          ),
        ),
      ),
    );
  }
}

class CareFormPhotoField extends StatelessWidget {
  const CareFormPhotoField({
    required this.messages,
    required this.onPick,
    required this.onRemove,
    this.path,
    this.bytes,
    this.errorText,
    super.key,
  });

  final PetArchiveCalendarMessages messages;
  final VoidCallback onPick;
  final VoidCallback onRemove;
  final String? path;
  final Uint8List? bytes;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final hasPhoto =
        (path?.isNotEmpty ?? false) || (bytes != null && bytes!.isNotEmpty);
    return Padding(
      padding: const EdgeInsets.only(bottom: PetArchiveCalendarStyle.blockGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(messages.photoLabel, style: PetTypography.label),
          const SizedBox(height: PetArchiveCalendarStyle.smallGap),
          if (hasPhoto) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(
                PetArchiveCalendarStyle.cardRadius,
              ),
              child: bytes != null && bytes!.isNotEmpty
                  ? Image.memory(
                      bytes!,
                      height: PetArchiveCalendarStyle.photoPreviewHeight,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    )
                  : CarePhotoView(path: path, messages: messages),
            ),
            const SizedBox(height: PetArchiveCalendarStyle.smallGap),
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    label: messages.replacePhoto,
                    child: PetPressable(
                      onTap: onPick,
                      borderRadius: PetRadius.control,
                      child: Container(
                        constraints: const BoxConstraints(
                          minHeight: PetArchiveCalendarStyle.touchTarget,
                        ),
                        alignment: Alignment.center,
                        decoration: PetArchiveCalendarStyle.fieldDecoration(),
                        child: Text(
                          messages.replacePhoto,
                          style: PetTypography.label,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: PetArchiveCalendarStyle.smallGap),
                Expanded(
                  child: Semantics(
                    button: true,
                    label: messages.removePhoto,
                    child: PetPressable(
                      onTap: onRemove,
                      borderRadius: PetRadius.control,
                      child: Container(
                        constraints: const BoxConstraints(
                          minHeight: PetArchiveCalendarStyle.touchTarget,
                        ),
                        alignment: Alignment.center,
                        decoration: PetArchiveCalendarStyle.fieldDecoration(),
                        child: Text(
                          messages.removePhoto,
                          style: PetTypography.label.copyWith(
                            color: PetColors.danger,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ] else
            Semantics(
              button: true,
              label: messages.addPhoto,
              child: PetPressable(
                onTap: onPick,
                borderRadius: PetArchiveCalendarStyle.fieldRadius,
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: PetArchiveCalendarStyle.photoMinHeight,
                  ),
                  alignment: Alignment.center,
                  decoration: PetArchiveCalendarStyle.fieldDecoration(),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.imagePlus,
                        size: PetArchiveCalendarStyle.icon,
                        color: PetColors.coralDeep,
                      ),
                      const SizedBox(width: PetArchiveCalendarStyle.smallGap),
                      Text(
                        messages.addPhoto,
                        style: PetTypography.label.copyWith(
                          color: PetColors.coralDeep,
                        ),
                      ),
                    ],
                  ),
                ),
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

class _CareEditorHeading extends StatelessWidget {
  const _CareEditorHeading({required this.title, this.icon});

  final String title;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (icon != null) ...[
          ExcludeSemantics(
            child: Icon(
              icon,
              size: PetArchiveCalendarStyle.iconSmall,
              color: PetColors.coralDeep,
            ),
          ),
          const SizedBox(width: PetArchiveCalendarStyle.smallGap),
        ],
        Expanded(child: Text(title, style: PetTypography.cardTitle)),
      ],
    );
  }
}

/// 提醒方式编辑器：准时提醒 / 提前 5 分钟 / 提前 30 分钟 / 提前 1 小时 / 提前 1 天。
class CareReminderEditor extends StatelessWidget {
  const CareReminderEditor({
    required this.messages,
    required this.selectedMinutes,
    required this.onChanged,
    this.title,
    this.icon,
    this.errorText,
    this.showNoTimeNote = false,
    super.key,
  });

  final PetArchiveCalendarMessages messages;
  final String? title;
  final IconData? icon;
  final int selectedMinutes;
  final ValueChanged<int> onChanged;
  final String? errorText;
  final bool showNoTimeNote;

  @override
  Widget build(BuildContext context) {
    final selected = careReminderChoiceMinutes.contains(selectedMinutes)
        ? selectedMinutes
        : careReminderChoiceMinutes.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) ...[
          _CareEditorHeading(title: title!, icon: icon),
          const SizedBox(height: PetArchiveCalendarStyle.smallGap),
        ],
        Wrap(
          spacing: PetArchiveCalendarStyle.chipGap,
          runSpacing: PetArchiveCalendarStyle.chipGap,
          children: [
            for (final minutes in careReminderChoiceMinutes)
              CareChoiceChip(
                label: messages.reminderOffsetLabel(minutes),
                selected: selected == minutes,
                onTap: () => onChanged(minutes),
              ),
          ],
        ),
        if (errorText != null) ...[
          const SizedBox(height: PetArchiveCalendarStyle.tightGap),
          Text(errorText!, style: PetArchiveCalendarStyle.errorStyle),
        ],
        if (showNoTimeNote) ...[
          const SizedBox(height: PetArchiveCalendarStyle.tightGap),
          Text(messages.reminderNoTimeNote, style: PetTypography.caption),
        ],
      ],
    );
  }
}

/// 重复方式编辑器：无 / 每天 / 工作日 / 每周日 / 每月，以及可选的结束日期。
class CareRecurrenceEditor extends StatelessWidget {
  const CareRecurrenceEditor({
    required this.messages,
    required this.recurrence,
    required this.repeatEndDate,
    required this.onRecurrenceChanged,
    required this.onPickRepeatEndDate,
    required this.onClearRepeatEndDate,
    this.title,
    this.icon,
    this.repeatEndError,
    this.showScopeHint = false,
    this.legacyLabel,
    super.key,
  });

  final PetArchiveCalendarMessages messages;
  final String? title;
  final IconData? icon;
  final CareRecurrenceKind recurrence;
  final DateTime? repeatEndDate;
  final ValueChanged<CareRecurrenceKind> onRecurrenceChanged;
  final VoidCallback onPickRepeatEndDate;
  final VoidCallback onClearRepeatEndDate;
  final String? repeatEndError;
  final bool showScopeHint;
  final String? legacyLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) ...[
          _CareEditorHeading(title: title!, icon: icon),
          const SizedBox(height: PetArchiveCalendarStyle.smallGap),
        ],
        if (legacyLabel != null) ...[
          Container(
            padding: PetArchiveCalendarStyle.subtlePadding,
            decoration: PetArchiveCalendarStyle.fieldDecoration(
              color: PetColors.peach,
              border: PetColors.coralLine,
            ),
            child: Text(
              messages.legacyRepeatLabel(legacyLabel!),
              style: PetTypography.caption.copyWith(color: PetColors.coralDeep),
            ),
          ),
          const SizedBox(height: PetArchiveCalendarStyle.smallGap),
        ],
        Wrap(
          spacing: PetArchiveCalendarStyle.chipGap,
          runSpacing: PetArchiveCalendarStyle.chipGap,
          children: [
            for (final kind in careScheduleRecurrenceOptions)
              CareChoiceChip(
                label: messages.recurrenceChoiceLabel(kind),
                selected: recurrence == kind,
                onTap: () => onRecurrenceChanged(kind),
              ),
          ],
        ),
        if (recurrence.repeats) ...[
          const SizedBox(height: PetArchiveCalendarStyle.blockGap),
          CarePickerField(
            label: messages.repeatEndDateField,
            value: repeatEndDate == null
                ? messages.repeatForever
                : messages.dateFull(repeatEndDate!),
            icon: LucideIcons.calendarDays,
            onTap: onPickRepeatEndDate,
            onClear: repeatEndDate == null ? null : onClearRepeatEndDate,
            clearLabel: messages.clearDateSemantic,
            errorText: repeatEndError,
            semanticLabel: messages.selectDateSemantic,
          ),
          Text(messages.repeatEndDateHint, style: PetTypography.caption),
        ],
        if (showScopeHint) ...[
          const SizedBox(height: PetArchiveCalendarStyle.tightGap),
          Text(messages.seriesEditScopeHint, style: PetTypography.caption),
        ],
      ],
    );
  }
}
