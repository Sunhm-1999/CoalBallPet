import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers/pet_archive_calendar_providers.dart';
import '../../theme/pet_archive_calendar_tokens.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import '../../widgets/furball_confirm_dialog.dart';
import '../../widgets/furball_toast.dart';
import '../../widgets/pet_bottom_sheet_surface.dart';
import '../../widgets/pet_flat_button.dart';
import '../../widgets/pet_pressable.dart';
import '../care_archive_messages.dart';
import '../care_archive_models.dart';
import '../care_quick_types.dart';
import 'care_form_widgets.dart';
import 'care_page_widgets.dart';

/// 快捷记录的第二层类型选择弹层：无、内置六类、自定义类型（最多 4 个）与新建入口。
Future<void> showCareQuickTypeSheet(
  BuildContext context, {
  required String selectedTypeId,
  required ValueChanged<String> onSelected,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    builder: (sheetContext) {
      final bottom = MediaQuery.paddingOf(sheetContext).bottom;
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: PetArchiveCalendarStyle.quickSheetMaxWidth,
              maxHeight:
                  MediaQuery.sizeOf(sheetContext).height *
                  PetArchiveCalendarStyle.quickTypeSheetMaxHeightFactor,
            ),
            child: PetBottomSheetSurface(
              padding: EdgeInsets.fromLTRB(
                PetArchiveCalendarStyle.pageGutter,
                PetArchiveCalendarStyle.smallGap,
                PetArchiveCalendarStyle.pageGutter,
                PetArchiveCalendarStyle.blockGap + bottom,
              ),
              child: _CareQuickTypeSheetBody(
                selectedTypeId: selectedTypeId,
                onSelected: onSelected,
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _CareQuickTypeSheetBody extends ConsumerStatefulWidget {
  const _CareQuickTypeSheetBody({
    required this.selectedTypeId,
    required this.onSelected,
  });

  final String selectedTypeId;
  final ValueChanged<String> onSelected;

  @override
  ConsumerState<_CareQuickTypeSheetBody> createState() =>
      _CareQuickTypeSheetBodyState();
}

class _CareQuickTypeSheetBodyState
    extends ConsumerState<_CareQuickTypeSheetBody> {
  late String _selectedId = widget.selectedTypeId;

  String _effectiveSelectedId(List<CareCustomType> customTypes) {
    if (careIsQuickBuiltinType(_selectedId)) return _selectedId;
    for (final type in customTypes) {
      if (type.id == _selectedId) return _selectedId;
    }
    return careQuickTypeNoneId;
  }

  void _select(String id) {
    setState(() => _selectedId = id);
    widget.onSelected(id);
    Navigator.of(context).pop();
  }

  Future<void> _createCustomType() async {
    final messages = ref.read(petArchiveCalendarMessagesProvider);
    final customTypes = ref.read(careArchiveProvider).value.customTypes;
    if (customTypes.length >= careQuickCustomTypeLimit) {
      showFurballToast(context, message: messages.quickTypeLimitReached);
      return;
    }
    final id = await showCareQuickTypeNameSheet(context);
    if (!mounted || id == null) return;
    setState(() => _selectedId = id);
    widget.onSelected(id);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _renameCustomType(CareCustomType type) async {
    await showCareQuickTypeNameSheet(context, type: type);
  }

  Future<void> _deleteCustomType(CareCustomType type) async {
    final messages = ref.read(petArchiveCalendarMessagesProvider);
    final confirmed = await showFurballConfirmDialog(
      context,
      title: messages.quickTypeDeleteTitle(type.name),
      message: messages.quickTypeDeleteBody,
      danger: true,
      confirmLabel: messages.quickTypeDeleteAction,
      cancelLabel: messages.cancel,
    );
    if (!mounted || !confirmed) return;
    final result = await ref
        .read(careArchiveProvider.notifier)
        .deleteCustomType(type.id);
    if (!mounted) return;
    if (result == CareCustomTypeEditResult.success) {
      if (_selectedId == type.id) {
        setState(() => _selectedId = careQuickTypeNoneId);
        widget.onSelected(careQuickTypeNoneId);
      }
      return;
    }
    showFurballToast(
      context,
      message: _customTypeResultMessage(result, messages),
    );
  }

  Future<void> _manageCustomType(CareCustomType type) async {
    final messages = ref.read(petArchiveCalendarMessagesProvider);
    final action = await _showQuickTypeActionSheet(
      context,
      type: type,
      messages: messages,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _QuickTypeAction.rename:
        await _renameCustomType(type);
      case _QuickTypeAction.delete:
        await _deleteCustomType(type);
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final customTypes = ref.watch(
      careArchiveProvider.select((state) => state.value.customTypes),
    );
    final selectedId = _effectiveSelectedId(customTypes);
    final limitReached = customTypes.length >= careQuickCustomTypeLimit;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                messages.quickTypeSheetTitle,
                textAlign: TextAlign.center,
                style: PetTypography.section,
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
        const SizedBox(height: PetArchiveCalendarStyle.smallGap),
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _QuickTypeRow(
                  label: messages.quickTypeNoneLabel,
                  selected: selectedId == careQuickTypeNoneId,
                  visual: null,
                  messages: messages,
                  onTap: () => _select(careQuickTypeNoneId),
                ),
                for (final id in careQuickBuiltinTypeIds)
                  _QuickTypeRow(
                    label: messages.quickTypeOptionLabel(id),
                    selected: selectedId == id,
                    visual: careQuickTypeVisual(id),
                    messages: messages,
                    onTap: () => _select(id),
                  ),
                for (final type in customTypes)
                  _QuickTypeRow(
                    label: type.name,
                    selected: selectedId == type.id,
                    visual: careQuickTypeVisual(type.id),
                    messages: messages,
                    onTap: () => _select(type.id),
                    onManage: () => unawaited(_manageCustomType(type)),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: PetArchiveCalendarStyle.smallGap),
        _AddQuickTypeButton(
          label: messages.quickTypeAddAction,
          atLimit: limitReached,
          onTap: () => unawaited(_createCustomType()),
        ),
      ],
    );
  }
}

class _QuickTypeRow extends StatelessWidget {
  const _QuickTypeRow({
    required this.label,
    required this.selected,
    required this.visual,
    required this.messages,
    required this.onTap,
    this.onManage,
  });

  final String label;
  final bool selected;
  final CareTypeVisual? visual;
  final PetArchiveCalendarMessages messages;
  final VoidCallback onTap;
  final VoidCallback? onManage;

  @override
  Widget build(BuildContext context) {
    final content = PetPressable(
      onTap: onTap,
      borderRadius: PetRadius.sm,
      feedback: PetPressFeedback.subtle,
      semanticLabel: label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: PetArchiveCalendarStyle.quickTypeRowMinHeight,
        ),
        child: Row(
          children: [
            Icon(
              selected ? LucideIcons.circleCheck : LucideIcons.circle,
              size: PetArchiveCalendarStyle.quickTypeCheckSize,
              color: selected ? PetColors.coral : PetColors.memoCheckRing,
            ),
            const SizedBox(width: PetArchiveCalendarStyle.smallGap),
            if (visual != null) ...[
              Container(
                width: PetArchiveCalendarStyle.quickTypeRowIconSize,
                height: PetArchiveCalendarStyle.quickTypeRowIconSize,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: visual!.soft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  visual!.icon,
                  size: PetArchiveCalendarStyle.quickTypeRowIconGlyph,
                  color: visual!.ink,
                ),
              ),
              const SizedBox(width: PetArchiveCalendarStyle.smallGap),
            ],
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PetTypography.cardTitle.copyWith(
                  fontWeight: selected
                      ? PetTextWeight.bold
                      : PetTextWeight.medium,
                ),
              ),
            ),
            const SizedBox(width: PetArchiveCalendarStyle.tinyGap),
          ],
        ),
      ),
    );
    return Semantics(
      selected: selected,
      child: Row(
        children: [
          Expanded(child: content),
          if (onManage != null)
            Semantics(
              button: true,
              label: '${messages.quickTypeManageSemantic}：$label',
              child: PetPressable(
                onTap: onManage,
                borderRadius: PetRadius.round,
                feedback: PetPressFeedback.subtle,
                child: const SizedBox.square(
                  dimension: PetArchiveCalendarStyle.quickTypeRowMinHeight,
                  child: Center(
                    child: Icon(
                      LucideIcons.ellipsis,
                      size: PetArchiveCalendarStyle.quickTypeCheckSize,
                      color: PetColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AddQuickTypeButton extends StatelessWidget {
  const _AddQuickTypeButton({
    required this.label,
    required this.atLimit,
    required this.onTap,
  });

  final String label;
  final bool atLimit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.round,
        feedback: PetPressFeedback.subtle,
        semanticLabel: label,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: PetArchiveCalendarStyle.touchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PetArchiveCalendarStyle.blockGap,
            ),
            child: Center(
              child: Text(
                label,
                style: PetTypography.cardTitle.copyWith(
                  color: atLimit ? PetColors.textTertiary : PetColors.coralDeep,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _QuickTypeAction { rename, delete }

Future<_QuickTypeAction?> _showQuickTypeActionSheet(
  BuildContext context, {
  required CareCustomType type,
  required PetArchiveCalendarMessages messages,
}) {
  return showModalBottomSheet<_QuickTypeAction>(
    context: context,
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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: PetArchiveCalendarStyle.smallGap,
                  ),
                  child: Text(
                    type.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: PetTypography.section,
                  ),
                ),
                _QuickTypeActionRow(
                  icon: LucideIcons.pencil,
                  label: messages.quickTypeRenameAction,
                  color: PetColors.text,
                  onTap: () =>
                      Navigator.of(sheetContext).pop(_QuickTypeAction.rename),
                ),
                _QuickTypeActionRow(
                  icon: LucideIcons.trash2,
                  label: messages.quickTypeDeleteAction,
                  color: PetColors.danger,
                  onTap: () =>
                      Navigator.of(sheetContext).pop(_QuickTypeAction.delete),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _QuickTypeActionRow extends StatelessWidget {
  const _QuickTypeActionRow({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      onTap: onTap,
      borderRadius: PetRadius.sm,
      feedback: PetPressFeedback.subtle,
      semanticLabel: label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: PetArchiveCalendarStyle.quickTypeRowMinHeight,
        ),
        child: Row(
          children: [
            Icon(icon, size: PetArchiveCalendarStyle.icon, color: color),
            const SizedBox(width: PetArchiveCalendarStyle.smallGap),
            Expanded(
              child: Text(
                label,
                style: PetTypography.cardTitle.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 新建 / 重命名自定义类型；成功时返回该类型 id。
Future<String?> showCareQuickTypeNameSheet(
  BuildContext context, {
  CareCustomType? type,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    builder: (sheetContext) {
      final insets = MediaQuery.viewInsetsOf(sheetContext).bottom;
      final bottom = MediaQuery.paddingOf(sheetContext).bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: insets),
        child: Align(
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
              child: _CareQuickTypeNameEditor(type: type),
            ),
          ),
        ),
      );
    },
  );
}

class _CareQuickTypeNameEditor extends ConsumerStatefulWidget {
  const _CareQuickTypeNameEditor({this.type});

  final CareCustomType? type;

  @override
  ConsumerState<_CareQuickTypeNameEditor> createState() =>
      _CareQuickTypeNameEditorState();
}

class _CareQuickTypeNameEditorState
    extends ConsumerState<_CareQuickTypeNameEditor> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.type?.name ?? '',
  );
  bool _saving = false;
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final messages = ref.read(petArchiveCalendarMessagesProvider);
    final name = _controller.text.trim();
    String? error;
    if (name.isEmpty) {
      error = messages.quickTypeNameEmptyError;
    } else if (name.length > careQuickTypeNameMaxLength) {
      error = messages.quickTypeNameTooLongError;
    }
    if (error != null) {
      setState(() => _errorText = error);
      return;
    }
    setState(() {
      _saving = true;
      _errorText = null;
    });
    final notifier = ref.read(careArchiveProvider.notifier);
    final CareCustomTypeEditResult result;
    final String? savedId;
    if (widget.type == null) {
      final added = await notifier.addCustomType(name);
      result = added.result;
      savedId = added.id;
    } else {
      result = await notifier.renameCustomType(widget.type!.id, name);
      savedId = widget.type!.id;
    }
    if (!mounted) return;
    if (result == CareCustomTypeEditResult.success) {
      Navigator.of(context).pop(savedId);
      return;
    }
    setState(() {
      _saving = false;
      _errorText = _customTypeResultMessage(result, messages);
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.type == null
                    ? messages.quickTypeAddAction
                    : messages.quickTypeRenameTitle,
                style: PetTypography.section,
              ),
            ),
            Semantics(
              button: true,
              label: messages.close,
              child: PetPressable(
                onTap: _saving ? null : () => Navigator.of(context).pop(),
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
        const SizedBox(height: PetArchiveCalendarStyle.blockGap),
        TextField(
          controller: _controller,
          autofocus: true,
          enabled: !_saving,
          maxLength: careQuickTypeNameMaxLength,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => unawaited(_submit()),
          onChanged: (_) {
            if (_errorText != null) setState(() => _errorText = null);
          },
          style: PetTypography.body.copyWith(
            color: PetColors.text,
            fontWeight: PetTextWeight.medium,
          ),
          decoration: careInputDecoration(
            hintText: messages.quickTypeNameHint,
            hasError: _errorText != null,
          ).copyWith(errorText: _errorText, counterText: ''),
        ),
        const SizedBox(height: PetArchiveCalendarStyle.blockGap),
        Row(
          children: [
            Expanded(
              child: PetFlatButton(
                label: messages.cancel,
                onTap: _saving ? null : () => Navigator.of(context).pop(),
                tone: PetFlatButtonTone.secondary,
                expand: true,
                height: PetArchiveCalendarStyle.touchTarget,
              ),
            ),
            const SizedBox(width: PetArchiveCalendarStyle.smallGap),
            Expanded(
              child: PetFlatButton(
                label: messages.quickAddSaveAction,
                onTap: _saving ? null : () => unawaited(_submit()),
                loading: _saving,
                expand: true,
                height: PetArchiveCalendarStyle.touchTarget,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

String _customTypeResultMessage(
  CareCustomTypeEditResult result,
  PetArchiveCalendarMessages messages,
) {
  return switch (result) {
    CareCustomTypeEditResult.success => '',
    CareCustomTypeEditResult.emptyName => messages.quickTypeNameEmptyError,
    CareCustomTypeEditResult.nameTooLong => messages.quickTypeNameTooLongError,
    CareCustomTypeEditResult.duplicateName =>
      messages.quickTypeNameDuplicateError,
    CareCustomTypeEditResult.limitReached => messages.quickTypeLimitReached,
    CareCustomTypeEditResult.notFound => messages.quickTypeNotFoundError,
    CareCustomTypeEditResult.failed => messages.saveFailed,
  };
}
