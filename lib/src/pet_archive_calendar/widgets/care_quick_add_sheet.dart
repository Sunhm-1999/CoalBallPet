import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers/navigation_providers.dart';
import '../../app/providers/pet_archive_calendar_providers.dart';
import '../../config/app_config.dart';
import '../../home/home_models.dart';
import '../../theme/pet_archive_calendar_tokens.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import '../../widgets/pet_flat_button.dart';
import '../../widgets/pet_pressable.dart';
import '../../widgets/pet_row_avatar.dart';
import '../care_archive_messages.dart';
import '../care_archive_models.dart';
import 'care_form_widgets.dart';
import 'care_page_widgets.dart';

/// 点右下角加号后升起的快捷记录弹窗；保存成功时返回写入的日期。
Future<DateTime?> showCareQuickAddSheet(
  BuildContext context, {
  required DateTime initialDate,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    builder: (sheetContext) {
      final viewInsets = MediaQuery.viewInsetsOf(sheetContext).bottom;
      final screenSize = MediaQuery.sizeOf(sheetContext);
      final width = math.min(
        screenSize.width,
        PetArchiveCalendarStyle.quickSheetMaxWidth,
      );
      final maxHeight =
          screenSize.height * PetArchiveCalendarStyle.quickSheetMaxHeightFactor;
      return Padding(
        padding: EdgeInsets.only(bottom: viewInsets),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            width: width,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: Material(
                color: PetColors.surface,
                clipBehavior: Clip.antiAlias,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(
                      PetArchiveCalendarStyle.quickSheetRadius,
                    ),
                  ),
                ),
                child: CareQuickAddSheet(initialDate: initialDate),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class CareQuickAddSheet extends ConsumerStatefulWidget {
  const CareQuickAddSheet({required this.initialDate, super.key});

  final DateTime initialDate;

  @override
  ConsumerState<CareQuickAddSheet> createState() => _CareQuickAddSheetState();
}

class _CareQuickAddSheetState extends ConsumerState<CareQuickAddSheet> {
  final TextEditingController _contentController = TextEditingController();
  final FocusNode _contentFocusNode = FocusNode();
  final Set<String> _selectedPetIds = <String>{};
  late DateTime _date;
  CareEntryType _type = CareEntryType.other;
  int? _minutes;
  bool _saving = false;
  bool _contentInvalid = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _date = dateOnly(widget.initialDate);
  }

  @override
  void dispose() {
    _contentController.dispose();
    _contentFocusNode.dispose();
    super.dispose();
  }

  void _clearError() {
    if (!_contentInvalid && _errorText == null) return;
    setState(() {
      _contentInvalid = false;
      _errorText = null;
    });
  }

  void _togglePet(String petId, bool selected) {
    setState(() {
      if (selected) {
        _selectedPetIds.add(petId);
      } else {
        _selectedPetIds.remove(petId);
      }
    });
  }

  Future<void> _pickDate(PetArchiveCalendarMessages messages) async {
    final today = ref.read(careTodayProvider);
    final firstDate = DateTime(2000);
    final lastDate = DateTime(today.year + 10, 12, 31);
    var initial = _date;
    if (initial.isBefore(firstDate)) initial = firstDate;
    if (initial.isAfter(lastDate)) initial = lastDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: messages.selectDate,
      cancelText: messages.cancel,
      confirmText: messages.confirm,
    );
    if (!mounted || picked == null) return;
    setState(() {
      _date = dateOnly(picked);
      _errorText = null;
    });
  }

  Future<void> _pickTime(PetArchiveCalendarMessages messages) async {
    final initial = _minutes ?? 9 * 60;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
      helpText: messages.selectTime,
      cancelText: messages.cancel,
      confirmText: messages.confirm,
    );
    if (!mounted || picked == null) return;
    setState(() {
      _minutes = picked.hour * 60 + picked.minute;
      _errorText = null;
    });
  }

  Future<void> _save(PetArchiveCalendarMessages messages) async {
    if (_saving) return;
    final content = _contentController.text.trim();
    if (content.isEmpty) {
      setState(() {
        _contentInvalid = true;
        _errorText = messages.quickAddContentRequired;
      });
      _contentFocusNode.requestFocus();
      return;
    }
    setState(() {
      _saving = true;
      _errorText = null;
      _contentInvalid = false;
    });
    final availablePetIds = <String>{
      for (final pet in ref.read(homePetsProvider)) pet.petId,
    };
    final saved = await ref
        .read(careArchiveProvider.notifier)
        .createCalendarEntry(
          title: content,
          type: _type,
          date: _date,
          minutes: _minutes,
          petIds: _selectedPetIds
              .where(availablePetIds.contains)
              .toList(growable: false),
        );
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop(_date);
      return;
    }
    setState(() {
      _saving = false;
      _errorText = messages.saveFailed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final pets = ref.watch(homePetsProvider);
    final petIds = <String>{for (final pet in pets) pet.petId};
    final selectedPetCount = _selectedPetIds.where(petIds.contains).length;
    final noPetSelected = selectedPetCount == 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: PetArchiveCalendarStyle.quickSheetTopPadding),
        Container(
          width: PetArchiveCalendarStyle.quickSheetHandleWidth,
          height: PetArchiveCalendarStyle.quickSheetHandleHeight,
          decoration: BoxDecoration(
            color: PetColors.surfaceBorder,
            borderRadius: BorderRadius.circular(PetRadius.round),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            PetArchiveCalendarStyle.pageGutter,
            PetArchiveCalendarStyle.tinyGap,
            PetArchiveCalendarStyle.smallGap,
            0,
          ),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    messages.quickAddTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PetTypography.section,
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: messages.close,
                child: PetPressable(
                  onTap: () => Navigator.of(context).pop(),
                  borderRadius: PetRadius.round,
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
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              PetArchiveCalendarStyle.pageGutter,
              PetArchiveCalendarStyle.smallGap,
              PetArchiveCalendarStyle.pageGutter,
              PetArchiveCalendarStyle.smallGap,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(messages.quickAddContentLabel, style: PetTypography.label),
                const SizedBox(height: PetArchiveCalendarStyle.tightGap),
                Semantics(
                  textField: true,
                  label: messages.quickAddContentLabel,
                  child: TextField(
                    controller: _contentController,
                    focusNode: _contentFocusNode,
                    autofocus: true,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    minLines: 2,
                    maxLines: 3,
                    onChanged: (_) => _clearError(),
                    style: PetTypography.body.copyWith(
                      color: PetColors.text,
                      fontWeight: PetTextWeight.medium,
                    ),
                    decoration: careInputDecoration(
                      hintText: messages.quickAddContentHint,
                      hasError: _contentInvalid,
                    ),
                  ),
                ),
                const SizedBox(height: PetArchiveCalendarStyle.blockGap),
                Text(messages.quickAddTypeLabel, style: PetTypography.label),
                const SizedBox(height: PetArchiveCalendarStyle.smallGap),
                LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = PetArchiveCalendarStyle.smallGap;
                    final columns = messages.language == AppLanguage.english
                        ? 3
                        : 4;
                    final chipWidth =
                        (constraints.maxWidth - gap * (columns - 1)) / columns;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final type in CareEntryType.values)
                          SizedBox(
                            width: chipWidth,
                            child: _QuickTypeChoice(
                              type: type,
                              label: messages.typeLabel(type),
                              selected: _type == type,
                              onTap: () => setState(() => _type = type),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: PetArchiveCalendarStyle.blockGap),
                Text(messages.quickAddWhenLabel, style: PetTypography.label),
                const SizedBox(height: PetArchiveCalendarStyle.smallGap),
                Row(
                  children: [
                    Expanded(
                      child: _QuickPickerButton(
                        icon: LucideIcons.calendarDays,
                        text: messages.dateShortWithWeekday(_date),
                        semanticLabel: messages.selectDate,
                        onTap: () => unawaited(_pickDate(messages)),
                      ),
                    ),
                    const SizedBox(width: PetArchiveCalendarStyle.smallGap),
                    Expanded(
                      child: _QuickPickerButton(
                        icon: LucideIcons.clock3,
                        text: _minutes == null
                            ? messages.quickAddAllDay
                            : messages.timeLabel(_minutes!),
                        semanticLabel: messages.selectTime,
                        onTap: () => unawaited(_pickTime(messages)),
                      ),
                    ),
                  ],
                ),
                if (_minutes != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: Semantics(
                      button: true,
                      label: messages.quickAddClearTime,
                      child: PetPressable(
                        onTap: () => setState(() => _minutes = null),
                        borderRadius: PetRadius.control,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: PetArchiveCalendarStyle.touchTarget,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: PetArchiveCalendarStyle.smallGap,
                              vertical: PetArchiveCalendarStyle.smallGap,
                            ),
                            child: Text(
                              messages.quickAddClearTime,
                              style: PetTypography.label.copyWith(
                                color: PetColors.coralDeep,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: PetArchiveCalendarStyle.blockGap),
                Text(messages.quickAddPetsLabel, style: PetTypography.label),
                const SizedBox(height: PetArchiveCalendarStyle.tinyGap),
                Text(messages.quickAddPetsHint, style: PetTypography.caption),
                const SizedBox(height: PetArchiveCalendarStyle.smallGap),
                if (pets.isEmpty)
                  Text(
                    messages.quickAddNoPetsHint,
                    style: PetTypography.caption,
                  )
                else
                  Wrap(
                    spacing: PetArchiveCalendarStyle.smallGap,
                    runSpacing: PetArchiveCalendarStyle.smallGap,
                    children: [
                      _PetNoneChoice(
                        label: messages.unassignedPetLabel,
                        selected: noPetSelected,
                        onTap: () => setState(_selectedPetIds.clear),
                      ),
                      for (final pet in pets)
                        _PetChoiceChip(
                          pet: pet,
                          selected: _selectedPetIds.contains(pet.petId),
                          onTap: () => _togglePet(
                            pet.petId,
                            !_selectedPetIds.contains(pet.petId),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            PetArchiveCalendarStyle.pageGutter,
            PetArchiveCalendarStyle.tinyGap,
            PetArchiveCalendarStyle.pageGutter,
            math.max(
              PetArchiveCalendarStyle.smallGap,
              MediaQuery.paddingOf(context).bottom,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_errorText != null) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      LucideIcons.circleAlert,
                      size: PetArchiveCalendarStyle.iconSmall,
                      color: PetColors.danger,
                    ),
                    const SizedBox(width: PetArchiveCalendarStyle.tightGap),
                    Expanded(
                      child: Text(
                        _errorText!,
                        style: PetArchiveCalendarStyle.errorStyle,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: PetArchiveCalendarStyle.smallGap),
              ],
              PetFlatButton(
                label: messages.quickAddSaveAction,
                onTap: _saving ? null : () => unawaited(_save(messages)),
                loading: _saving,
                expand: true,
                height: PetSizes.controlLarge,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuickTypeChoice extends StatelessWidget {
  const _QuickTypeChoice({
    required this.type,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final CareEntryType type;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.sm,
        feedback: PetPressFeedback.subtle,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: PetArchiveCalendarStyle.quickTypeChipMinHeight,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: PetArchiveCalendarStyle.smallGap,
            vertical: PetArchiveCalendarStyle.smallGap,
          ),
          decoration: PetArchiveCalendarStyle.fieldDecoration(
            color: selected ? PetColors.peach : PetColors.surface,
            border: selected ? PetColors.coral : PetColors.surfaceBorder,
            radius: PetRadius.sm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                careEntryTypeIcon(type),
                size: PetArchiveCalendarStyle.icon,
                color: selected ? PetColors.coralDeep : PetColors.textSecondary,
              ),
              const SizedBox(height: PetArchiveCalendarStyle.tinyGap),
              ExcludeSemantics(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: PetTypography.caption.copyWith(
                    color: selected
                        ? PetColors.coralDeep
                        : PetColors.textSecondary,
                    fontWeight: selected
                        ? PetTextWeight.bold
                        : PetTextWeight.medium,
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

class _QuickPickerButton extends StatelessWidget {
  const _QuickPickerButton({
    required this.icon,
    required this.text,
    required this.semanticLabel,
    required this.onTap,
  });

  final IconData icon;
  final String text;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$semanticLabel · $text',
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetArchiveCalendarStyle.fieldRadius,
        feedback: PetPressFeedback.subtle,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: PetArchiveCalendarStyle.pickerFieldMinHeight,
          ),
          padding: PetArchiveCalendarStyle.fieldPadding,
          decoration: PetArchiveCalendarStyle.fieldDecoration(),
          child: Row(
            children: [
              Icon(
                icon,
                size: PetArchiveCalendarStyle.iconSmall,
                color: PetColors.textSecondary,
              ),
              const SizedBox(width: PetArchiveCalendarStyle.tightGap),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PetTypography.body.copyWith(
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

class _PetNoneChoice extends StatelessWidget {
  const _PetNoneChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.sm,
        feedback: PetPressFeedback.subtle,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: PetArchiveCalendarStyle.quickPetChipMinHeight,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: PetArchiveCalendarStyle.smallGap,
          ),
          decoration: PetArchiveCalendarStyle.fieldDecoration(
            color: selected ? PetColors.peach : PetColors.surface,
            border: selected ? PetColors.coral : PetColors.surfaceBorder,
            radius: PetRadius.sm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.house,
                size: PetArchiveCalendarStyle.iconSmall,
                color: selected ? PetColors.coralDeep : PetColors.textSecondary,
              ),
              const SizedBox(width: PetArchiveCalendarStyle.tightGap),
              ExcludeSemantics(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PetTypography.caption.copyWith(
                    color: selected
                        ? PetColors.coralDeep
                        : PetColors.textSecondary,
                    fontWeight: selected
                        ? PetTextWeight.bold
                        : PetTextWeight.medium,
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

class _PetChoiceChip extends StatelessWidget {
  const _PetChoiceChip({
    required this.pet,
    required this.selected,
    required this.onTap,
  });

  final HomePet pet;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: pet.name,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.sm,
        feedback: PetPressFeedback.subtle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: PetArchiveCalendarStyle.quickPetChipMinHeight,
            maxWidth: PetArchiveCalendarStyle.quickPetChipMaxWidth,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: PetArchiveCalendarStyle.smallGap,
            ),
            decoration: PetArchiveCalendarStyle.fieldDecoration(
              color: selected ? PetColors.peach : PetColors.surface,
              border: selected ? PetColors.coral : PetColors.surfaceBorder,
              radius: PetRadius.sm,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PetRowAvatar(
                  size: PetArchiveCalendarStyle.quickPetAvatarSize,
                  asset: carePetAvatarAsset(pet),
                  networkUrl: pet.avatarUrl,
                  paw: pet.species == HomePetSpecies.unknown,
                ),
                const SizedBox(width: PetArchiveCalendarStyle.tightGap),
                Flexible(
                  child: ExcludeSemantics(
                    child: Text(
                      pet.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PetTypography.caption.copyWith(
                        color: selected
                            ? PetColors.coralDeep
                            : PetColors.textSecondary,
                        fontWeight: selected
                            ? PetTextWeight.bold
                            : PetTextWeight.medium,
                      ),
                    ),
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: PetArchiveCalendarStyle.tinyGap),
                  const Icon(
                    LucideIcons.circleCheck,
                    size: PetArchiveCalendarStyle.iconSmall,
                    color: PetColors.coralDeep,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
