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
import '../pet_archive_calendar/widgets/care_page_widgets.dart';
import '../pet_archive_calendar/widgets/pet_archive_detail_frame.dart';
import '../pet_care/care_record_photo_picker.dart';
import '../theme/care_record_composer_tokens.dart';
import '../theme/pet_archive_calendar_tokens.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/pet_glass_icon_button.dart';
import '../widgets/pet_pressable.dart';
import 'care_module_history_page.dart';
import 'pet_photo_capture_page.dart';

/// 疫苗 / 驱虫 / 就医 / 用药的二级发布页。
///
/// 顶部只保留返回与历史记录列表入口，不再展示宠物头像；正文是一张白色发布卡：
/// 最多 9 张图片、标题（30 字）、文本内容（200 字）、发生时间与「立即发布」。
class CareRecordComposerPage extends ConsumerStatefulWidget {
  const CareRecordComposerPage({
    required this.petId,
    required this.type,
    super.key,
  });

  final String petId;
  final CareEntryType type;

  @override
  ConsumerState<CareRecordComposerPage> createState() =>
      _CareRecordComposerPageState();
}

class _CareRecordComposerPageState
    extends ConsumerState<CareRecordComposerPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late DateTime _date;

  final List<Uint8List> _photos = <Uint8List>[];
  bool _saving = false;
  bool _picking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    assert(widget.type.isHealth && widget.type != CareEntryType.weight);
    final messages = ref.read(petArchiveCalendarMessagesProvider);
    _titleController = TextEditingController(
      text: messages.composerTitleDefault(widget.type),
    );
    _contentController = TextEditingController();
    _date = ref.read(careTodayProvider);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
      body = _buildComposer(messages, bottom);
    }
    return PetArchiveDetailFrame(
      title: messages.moduleTitle(widget.type),
      messages: homeMessages,
      trailing: PetGlassIconButton(
        semanticLabel: messages.historyListSemantic(widget.type),
        tooltip: messages.historyListSemantic(widget.type),
        onPressed: _openHistory,
        child: const Icon(
          LucideIcons.list,
          size: PetGlassIconButton.iconSize,
          color: PetColors.text,
        ),
      ),
      child: body,
    );
  }

  Widget _buildComposer(PetArchiveCalendarMessages messages, double bottom) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        PetArchiveVisuals.archivePageGutter,
        PetArchiveCalendarStyle.smallGap,
        PetArchiveVisuals.archivePageGutter,
        bottom + PetArchiveCalendarStyle.sectionGap,
      ),
      child: Container(
        decoration: CareRecordComposerStyle.cardDecoration(),
        padding: CareRecordComposerStyle.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _ComposerPhotoGrid(
                      photos: _photos,
                      messages: messages,
                      onAdd: _picking || _saving
                          ? null
                          : () => unawaited(_choosePhotoSource()),
                      onRemove: _saving ? null : _removePhoto,
                    ),
                    const SizedBox(
                      height: CareRecordComposerStyle.photoContentGap,
                    ),
                    _ComposerTitleField(
                      controller: _titleController,
                      hintText: messages.composerTitleDefault(widget.type),
                      semanticLabel: messages.recordTitleLabel,
                      maxLength: CareRecordComposerStyle.titleMaxLength,
                    ),
                    const SizedBox(height: CareRecordComposerStyle.fieldGap),
                    _ComposerContentField(
                      controller: _contentController,
                      hintText: messages.composerContentHint(widget.type),
                      semanticLabel: messages.recordContentLabel,
                      maxLength: CareRecordComposerStyle.contentMaxLength,
                    ),
                    const SizedBox(height: CareRecordComposerStyle.dateGap),
                    _ComposerDateRow(
                      date: _date,
                      messages: messages,
                      onTap: _saving
                          ? null
                          : () => unawaited(_pickDate(messages)),
                    ),
                  ],
                ),
              ),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: CareRecordComposerStyle.fieldGap),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: PetArchiveCalendarStyle.errorStyle,
              ),
            ],
            const SizedBox(height: CareRecordComposerStyle.publishGap),
            _ComposerPublishButton(
              label: messages.publishAction,
              loading: _saving,
              onTap: _saving ? null : () => unawaited(_publish(messages)),
            ),
          ],
        ),
      ),
    );
  }

  void _openHistory() {
    if (_saving) return;
    unawaited(
      Navigator.of(context).push<void>(
        petSlideRoute<void>(
          pageBuilder: (_) =>
              CareModuleHistoryPage(petId: widget.petId, type: widget.type),
        ),
      ),
    );
  }

  Future<void> _choosePhotoSource() async {
    if (_picking || _saving) return;
    if (_photos.length >= CareRecordComposerStyle.maxPhotos) return;
    final messages = ref.read(petArchiveCalendarMessagesProvider);
    final source = await showCarePhotoSourceSheet(context, messages: messages);
    if (!mounted || source == null) return;
    await _pickPhotos(source);
  }

  Future<void> _pickPhotos(CarePhotoSource source) async {
    if (_picking || _saving) return;
    final remaining = CareRecordComposerStyle.maxPhotos - _photos.length;
    if (remaining <= 0) return;
    setState(() => _picking = true);
    try {
      final messages = ref.read(petArchiveCalendarMessagesProvider);
      switch (source) {
        case CarePhotoSource.camera:
          final photo = await _capturePhoto(messages);
          if (!mounted) return;
          if (photo != null) {
            _appendPhotos(<Uint8List>[photo]);
          }
        case CarePhotoSource.album:
          if (!mounted) return;
          final photos = await pickCareRecordPhotos(
            context,
            maxAssets: remaining,
            language: ref.read(appLanguageProvider),
          );
          if (!mounted) return;
          _appendPhotos(photos);
      }
    } finally {
      if (mounted) {
        setState(() => _picking = false);
      }
    }
  }

  Future<Uint8List?> _capturePhoto(PetArchiveCalendarMessages messages) {
    if (!mounted) return Future<Uint8List?>.value();
    return Navigator.of(context).push<Uint8List>(
      petSlideRoute<Uint8List>(
        pageBuilder: (_) => PetPhotoCapturePage(
          hint: messages.photoCaptureHint,
          language: ref.read(appLanguageProvider),
          confirmLabel: messages.photoCaptureConfirm,
          keyPrefix: 'care-record-camera',
          onConfirm: (captureContext, captured) async {
            Navigator.of(captureContext).pop(captured);
          },
        ),
      ),
    );
  }

  void _appendPhotos(List<Uint8List> photos) {
    if (!mounted || photos.isEmpty) return;
    final remaining = CareRecordComposerStyle.maxPhotos - _photos.length;
    if (remaining <= 0) return;
    setState(() {
      _photos.addAll(photos.take(remaining));
      _error = null;
    });
  }

  void _removePhoto(int index) {
    if (_saving || index < 0 || index >= _photos.length) return;
    setState(() {
      _photos.removeAt(index);
      _error = null;
    });
  }

  Future<void> _pickDate(PetArchiveCalendarMessages messages) async {
    final today = ref.read(careTodayProvider);
    final firstDate = DateTime(2000);
    var initial = _date;
    if (initial.isBefore(firstDate)) initial = firstDate;
    if (initial.isAfter(today)) initial = today;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: today,
      helpText: messages.occurredAtLabel,
      cancelText: messages.cancel,
      confirmText: messages.confirm,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = dateOnly(picked);
      _error = null;
    });
  }

  Future<void> _publish(PetArchiveCalendarMessages messages) async {
    if (_saving) return;
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();
    setState(() {
      _saving = true;
      _error = null;
    });
    final accountId = ref.read(careArchiveAccountIdProvider).value;
    if (accountId == null) {
      setState(() {
        _saving = false;
        _error = messages.saveFailed;
      });
      return;
    }
    final photoStore = ref.read(careArchivePhotoStoreProvider);
    final savedPhotoPaths = <String>[];
    try {
      for (final bytes in _photos) {
        final path = await photoStore.save(
          bytes: bytes,
          accountId: accountId,
          petId: widget.petId,
        );
        savedPhotoPaths.add(path);
      }
    } on Object {
      for (final path in savedPhotoPaths) {
        await photoStore.deleteFile(path);
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = messages.photoSaveFailed;
      });
      return;
    }
    if (!mounted) return;
    final details = CareEntryDetails(
      customTitle: title,
      note: content,
      photoPaths: List<String>.unmodifiable(savedPhotoPaths),
    );
    final saved = await ref
        .read(careArchiveProvider.notifier)
        .createRecord(
          petId: widget.petId,
          type: widget.type,
          actualDate: _date,
          details: details,
        );
    if (saved) {
      if (mounted) {
        Navigator.of(context).pop(true);
      }
      return;
    }
    for (final path in savedPhotoPaths) {
      await photoStore.deleteFile(path);
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = messages.saveFailed;
    });
  }
}

class _ComposerPhotoGrid extends StatelessWidget {
  const _ComposerPhotoGrid({
    required this.photos,
    required this.messages,
    required this.onAdd,
    required this.onRemove,
  });

  final List<Uint8List> photos;
  final PetArchiveCalendarMessages messages;
  final VoidCallback? onAdd;
  final ValueChanged<int>? onRemove;

  @override
  Widget build(BuildContext context) {
    final showAdd = photos.length < CareRecordComposerStyle.maxPhotos;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const gap = CareRecordComposerStyle.photoGap;
        const columns = CareRecordComposerStyle.photoColumns;
        final tileSize = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: <Widget>[
            for (var index = 0; index < photos.length; index++)
              _ComposerPhotoTile(
                key: ValueKey<int>(index),
                bytes: photos[index],
                size: tileSize,
                removeLabel: messages.photoRemoveSemantic(index + 1),
                onRemove: onRemove == null ? null : () => onRemove!.call(index),
              ),
            if (showAdd)
              _ComposerAddPhotoTile(
                size: tileSize,
                semanticLabel: messages.addPhotosSemantic(
                  count: photos.length,
                  max: CareRecordComposerStyle.maxPhotos,
                ),
                onTap: onAdd,
              ),
          ],
        );
      },
    );
  }
}

class _ComposerPhotoTile extends StatelessWidget {
  const _ComposerPhotoTile({
    required this.bytes,
    required this.size,
    required this.removeLabel,
    required this.onRemove,
    super.key,
  });

  final Uint8List bytes;
  final double size;
  final String removeLabel;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(PetRadius.sm),
            child: Image.memory(
              bytes,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: Semantics(
              button: true,
              label: removeLabel,
              child: PetPressable(
                onTap: onRemove,
                enabled: onRemove != null,
                borderRadius: PetRadius.round,
                child: SizedBox.square(
                  dimension: PetArchiveCalendarStyle.touchTarget,
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: CareRecordComposerStyle.photoRemovePadding,
                      child: Container(
                        width: CareRecordComposerStyle.photoRemoveVisualSize,
                        height: CareRecordComposerStyle.photoRemoveVisualSize,
                        decoration: const BoxDecoration(
                          color: PetColors.mediaCaptionScrim,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          LucideIcons.x,
                          size: CareRecordComposerStyle.photoRemoveGlyphSize,
                          color: PetColors.surface,
                        ),
                      ),
                    ),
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

class _ComposerAddPhotoTile extends StatelessWidget {
  const _ComposerAddPhotoTile({
    required this.size,
    required this.semanticLabel,
    required this.onTap,
  });

  final double size;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticLabel,
      child: PetPressable(
        onTap: onTap,
        enabled: onTap != null,
        borderRadius: PetRadius.sm,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: CareRecordComposerStyle.photoTileFace,
            borderRadius: BorderRadius.circular(PetRadius.sm),
          ),
          child: Container(
            width: CareRecordComposerStyle.photoAddSize,
            height: CareRecordComposerStyle.photoAddSize,
            decoration: const BoxDecoration(
              color: CareRecordComposerStyle.photoAddFace,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              LucideIcons.plus,
              size: PetIconSize.small,
              color: CareRecordComposerStyle.photoAddInk,
            ),
          ),
        ),
      ),
    );
  }
}

class _ComposerTitleField extends StatelessWidget {
  const _ComposerTitleField({
    required this.controller,
    required this.hintText,
    required this.semanticLabel,
    required this.maxLength,
  });

  final TextEditingController controller;
  final String hintText;
  final String semanticLabel;
  final int maxLength;

  @override
  Widget build(BuildContext context) {
    final style = PetTypography.section.copyWith(
      color: PetColors.text,
      fontWeight: PetTextWeight.medium,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          label: semanticLabel,
          child: TextField(
            controller: controller,
            maxLines: 1,
            textInputAction: TextInputAction.next,
            inputFormatters: <TextInputFormatter>[
              LengthLimitingTextInputFormatter(maxLength),
            ],
            style: style,
            decoration: InputDecoration.collapsed(
              hintText: hintText,
              hintStyle: style.copyWith(color: PetColors.textSecondary),
            ),
          ),
        ),
        const SizedBox(height: CareRecordComposerStyle.counterGap),
        _ComposerCounter(controller: controller, maxLength: maxLength),
      ],
    );
  }
}

class _ComposerContentField extends StatelessWidget {
  const _ComposerContentField({
    required this.controller,
    required this.hintText,
    required this.semanticLabel,
    required this.maxLength,
  });

  final TextEditingController controller;
  final String hintText;
  final String semanticLabel;
  final int maxLength;

  @override
  Widget build(BuildContext context) {
    final style = PetTypography.body.copyWith(
      color: PetColors.text,
      height: PetTextHeight.body,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          label: semanticLabel,
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            minLines: CareRecordComposerStyle.contentMinLines,
            maxLines: null,
            textAlignVertical: TextAlignVertical.top,
            inputFormatters: <TextInputFormatter>[
              LengthLimitingTextInputFormatter(maxLength),
            ],
            style: style,
            decoration: InputDecoration.collapsed(
              hintText: hintText,
              hintStyle: style.copyWith(color: PetColors.textTertiary),
            ),
          ),
        ),
        const SizedBox(height: CareRecordComposerStyle.counterGap),
        _ComposerCounter(controller: controller, maxLength: maxLength),
      ],
    );
  }
}

class _ComposerCounter extends StatelessWidget {
  const _ComposerCounter({required this.controller, required this.maxLength});

  final TextEditingController controller;
  final int maxLength;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (BuildContext context, TextEditingValue value, Widget? child) {
        return Align(
          alignment: Alignment.centerRight,
          child: Text(
            '${value.text.characters.length}/$maxLength',
            style: PetTypography.caption.copyWith(
              color: PetColors.textTertiary,
            ),
          ),
        );
      },
    );
  }
}

class _ComposerDateRow extends StatelessWidget {
  const _ComposerDateRow({
    required this.date,
    required this.messages,
    required this.onTap,
  });

  final DateTime date;
  final PetArchiveCalendarMessages messages;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = messages.occurredAtLabel;
    final value = messages.dateIso(date);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: '$label，$value',
      child: PetPressable(
        onTap: onTap,
        enabled: onTap != null,
        borderRadius: PetRadius.control,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: PetArchiveCalendarStyle.touchTarget,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: PetTypography.bodyLarge.copyWith(
                    color: PetColors.text,
                  ),
                ),
              ),
              const SizedBox(width: PetArchiveCalendarStyle.smallGap),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    value,
                    style: PetTypography.bodyLarge.copyWith(
                      color: PetColors.text,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: PetArchiveCalendarStyle.tightGap),
              const ExcludeSemantics(
                child: Icon(
                  LucideIcons.chevronRight,
                  size: PetArchiveCalendarStyle.iconSmall,
                  color: PetColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ComposerPublishButton extends StatelessWidget {
  const _ComposerPublishButton({
    required this.label,
    required this.loading,
    required this.onTap,
  });

  final String label;
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !loading;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: PetPressable(
        onTap: enabled ? onTap : null,
        enabled: enabled,
        borderRadius: PetRadius.round,
        feedback: PetPressFeedback.pressBounce,
        clip: false,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(
            minHeight: CareRecordComposerStyle.publishMinHeight,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: PetSpacing.s5,
            vertical: PetSpacing.s3,
          ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: CareRecordComposerStyle.actionFace,
            borderRadius: BorderRadius.circular(PetRadius.round),
          ),
          child: loading
              ? const SizedBox.square(
                  dimension: CareRecordComposerStyle.publishIndicatorSize,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: CareRecordComposerStyle.actionInk,
                  ),
                )
              : Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PetTypography.bodyLarge.copyWith(
                    color: CareRecordComposerStyle.actionInk,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
        ),
      ),
    );
  }
}
