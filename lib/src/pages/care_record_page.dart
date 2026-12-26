import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/care_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../app/providers/pet_care_providers.dart';
import '../care/care_models.dart';
import '../pet_care/care_record_photo_picker.dart';
import '../pet_care/pet_care_date_sheet.dart';
import '../pet_care/pet_care_models.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/furball_confirm_dialog.dart';
import '../widgets/pet_pressable.dart';
import 'care_common.dart';

/// 记录二级页：**只做一件事**——把「哪一天、做了什么」记进护理流水。
///
/// 2026-11-25 用户口径（逐字）：「点击添加记录的时候，起一个单独的页面，选择日期，
/// 上传照片，也可以不传，然后底部是记录，点击后保存记录」。所以这一页只有三块：
///
/// 1. **日期**（默认取首屏日期条选中的那天）：点开共用日历，最远 15 年前、最近今天；
/// 2. **照片（可选）**：相册选一张，选中后可换 / 可删；不选也能记录；
/// 3. **底部「记录」**：写入一条 [PetCareRecordSource.manual] 护理记录，成功回传
///    日期并回到首屏，首屏据此把记录卡切到这一天。
///
/// 照片**暂不落盘**：护理记录的服务端契约没有图片字段（见
/// [pickCareRecordPhoto]），这一页只负责预览与选择入口；保存时不会上传、也不会写
/// 本机文件。等后端补字段后，在这里补上传与保存即可，日期 / 记录的写入链路不用动。
class CareRecordPage extends ConsumerStatefulWidget {
  const CareRecordPage({
    required this.petId,
    required this.category,
    required this.kind,
    required this.initialDate,
    super.key,
  });

  final String petId;
  final CareCategory category;

  /// 要记录的护理项（洗澡 / 指甲 / 耳部 / 口腔 / 驱虫）。
  final PetCareKind kind;

  /// 首屏日期条选中的日期；超出「今天」时页面会夹到今天。
  final DateTime initialDate;

  @override
  ConsumerState<CareRecordPage> createState() => _CareRecordPageState();
}

class _CareRecordPageState extends ConsumerState<CareRecordPage> {
  late DateTime _date;
  Uint8List? _photo;
  bool _pickingPhoto = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final today = DateUtils.dateOnly(ref.read(appClockProvider)());
    final initial = DateUtils.dateOnly(widget.initialDate);
    _date = initial.isAfter(today) ? today : initial;
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(careFlowMessagesProvider);
    final now = ref.read(appClockProvider)();
    final relative = messages.careAgoLabel(_date, now);
    return CarePageScaffold(
      title: messages.careRecordPageTitle(widget.category),
      // 单数主行动：整页只有这一颗按钮，沉在底部随时可点（与疫苗记录页同一写法）。
      bottomBar: CareBottomBar(
        wideButton: true,
        button: CarePrimaryButton(
          label: messages.careRecordAction,
          loading: _saving,
          enabled: widget.petId.isNotEmpty,
          onTap: () => unawaited(_save()),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _RecordDateCard(
            dateLabel: messages.careRecordDateLabel,
            dateText: messages.careFullDate(_date),
            relative: relative,
            onTap: () => unawaited(_pickDate()),
          ),
          // 有可量化周期的护理项（洗澡 / 指甲 / 耳部 / 口腔）记一笔就能算出下次；
          // 驱虫按医嘱、没有可算的周期，这句会误导，所以不画。
          if (widget.kind.remindAfterDays != null) ...[
            const SizedBox(height: PetSpacing.s2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s1),
              child: Text(
                messages.careRecordDateHint,
                textScaler: PetType.fixedTextScaler,
                style: PetTypography.caption.copyWith(
                  color: PetColors.textTertiary,
                ),
              ),
            ),
          ],
          const SizedBox(height: PetSpacing.s3),
          _RecordPhotoCard(
            title: messages.careRecordPhotoLabel,
            optional: messages.careRecordPhotoOptional,
            addLabel: messages.careRecordPhotoAdd,
            changeLabel: messages.careRecordPhotoChange,
            removeLabel: messages.careRecordPhotoRemove,
            bytes: _photo,
            picking: _pickingPhoto,
            onAdd: () => unawaited(_pickPhoto()),
            onRemove: _removePhoto,
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    if (_saving) return;
    final date = await pickPetCareRecordDate(
      context: context,
      ref: ref,
      petId: widget.petId,
      kind: widget.kind,
      messages: ref.read(petCareMessagesProvider),
      title: ref.read(careFlowMessagesProvider).careRecordDateSheetTitle,
      initialDate: _date,
    );
    if (!mounted || date == null) return;
    setState(() => _date = date);
  }

  Future<void> _pickPhoto() async {
    if (_saving || _pickingPhoto) return;
    setState(() => _pickingPhoto = true);
    final bytes = await pickCareRecordPhoto(
      context,
      language: ref.read(appLanguageProvider),
    );
    if (!mounted) return;
    setState(() {
      _pickingPhoto = false;
      if (bytes != null) _photo = bytes;
    });
  }

  void _removePhoto() {
    if (_saving || _photo == null) return;
    setState(() => _photo = null);
  }

  Future<void> _save() async {
    if (_saving || widget.petId.isEmpty) return;
    setState(() => _saving = true);
    final messages = ref.read(careFlowMessagesProvider);
    final now = ref.read(appClockProvider)();
    // 与手动记录弹层同一口径：当天记的用「现在」，补记历史日期用当天中午。
    final occurredAt = DateUtils.isSameDay(_date, now)
        ? now
        : DateTime(_date.year, _date.month, _date.day, 12);
    final saved = await ref
        .read(petCareRecordsProvider.notifier)
        .record(
          petId: widget.petId,
          kind: widget.kind,
          occurredAt: occurredAt,
          source: PetCareRecordSource.manual,
        );
    if (!mounted) return;
    if (!saved) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(messages.careRecordSaveFailed)));
      return;
    }
    // 记录成功用屏幕中部弹窗确认（2026-11-25 用户口径：不要底部 toast）；
    // 用户点掉弹窗后再回到首屏，首屏把日期条切到这一天。
    await showFurballNoticeDialog(
      context,
      title: messages.careRecordSaved,
      message: messages.careRecordSavedMessage(_date, widget.category),
      confirmLabel: messages.careRecordSavedConfirm,
    );
    if (!mounted) return;
    Navigator.of(context).pop(_date);
  }
}

/// 日期卡：标签 + 完整日期 + 相对说法，整卡点开共用日历。
class _RecordDateCard extends StatelessWidget {
  const _RecordDateCard({
    required this.dateLabel,
    required this.dateText,
    required this.relative,
    required this.onTap,
  });

  final String dateLabel;
  final String dateText;
  final String relative;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CareSurfaceCard(
      padding: const EdgeInsets.all(PetSpacing.s3),
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.control,
        semanticLabel: '$dateLabel，$dateText，$relative',
        child: Row(
          children: <Widget>[
            Container(
              width: PetSizes.controlSmall,
              height: PetSizes.controlSmall,
              decoration: BoxDecoration(
                color: PetColors.taskSkinRewardSoft,
                borderRadius: BorderRadius.circular(PetRadius.sm),
              ),
              child: const Icon(
                LucideIcons.calendarDays,
                size: 20,
                color: PetColors.coralDeep,
              ),
            ),
            const SizedBox(width: PetSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    dateLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: PetTypography.caption.copyWith(
                      color: PetColors.textTertiary,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    dateText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.pageTitle,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    relative,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: PetTypography.caption.copyWith(
                      color: PetColors.textSecondary,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: PetSpacing.s2),
            const Icon(
              LucideIcons.chevronRight,
              size: 18,
              color: PetColors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

/// 照片卡：标题 +「可选」+ 一块 16:10 的选图 / 预览区。
class _RecordPhotoCard extends StatelessWidget {
  const _RecordPhotoCard({
    required this.title,
    required this.optional,
    required this.addLabel,
    required this.changeLabel,
    required this.removeLabel,
    required this.bytes,
    required this.picking,
    required this.onAdd,
    required this.onRemove,
  });

  final String title;
  final String optional;
  final String addLabel;
  final String changeLabel;
  final String removeLabel;
  final Uint8List? bytes;
  final bool picking;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return CareSurfaceCard(
      padding: const EdgeInsets.all(PetSpacing.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                title,
                textScaler: PetType.fixedTextScaler,
                style: PetTypography.cardTitle,
              ),
              const SizedBox(width: PetSpacing.s2),
              Text(
                optional,
                textScaler: PetType.fixedTextScaler,
                style: PetTypography.caption.copyWith(
                  color: PetColors.textTertiary,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: PetSpacing.s3),
          LayoutBuilder(
            builder: (context, constraints) {
              final tileWidth = constraints.maxWidth;
              return bytes == null
                  ? _EmptyPhotoTile(
                      addLabel: addLabel,
                      picking: picking,
                      onTap: onAdd,
                    )
                  : _PhotoPreview(
                      bytes: bytes!,
                      tileWidth: tileWidth,
                      changeLabel: changeLabel,
                      removeLabel: removeLabel,
                      picking: picking,
                      onChange: onAdd,
                      onRemove: onRemove,
                    );
            },
          ),
        ],
      ),
    );
  }
}

/// 还没选图：虚线框 + 相机图标 +「添加照片」。
class _EmptyPhotoTile extends StatelessWidget {
  const _EmptyPhotoTile({
    required this.addLabel,
    required this.picking,
    required this.onTap,
  });

  final String addLabel;
  final bool picking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CareDashedBorder(
      radius: PetRadius.sm,
      color: PetColors.coralLine,
      child: PetPressable(
        onTap: picking ? null : onTap,
        borderRadius: PetRadius.sm,
        semanticLabel: addLabel,
        child: AspectRatio(
          aspectRatio: _photoAspect,
          child: Container(
            decoration: BoxDecoration(
              color: PetColors.taskSkinSurfaceMuted,
              borderRadius: BorderRadius.circular(PetRadius.sm),
            ),
            alignment: Alignment.center,
            child: picking
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        PetColors.coral,
                      ),
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        LucideIcons.imagePlus,
                        size: 28,
                        color: PetColors.textSecondary,
                      ),
                      const SizedBox(height: PetSpacing.s2),
                      Text(
                        addLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: PetType.fixedTextScaler,
                        style: PetTypography.caption.copyWith(
                          color: PetColors.textSecondary,
                          fontWeight: PetTextWeight.bold,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// 已选图：铺满预览 + 右上角删除 + 右下角「更换」；点图本身也能重新选。
class _PhotoPreview extends StatelessWidget {
  const _PhotoPreview({
    required this.bytes,
    required this.tileWidth,
    required this.changeLabel,
    required this.removeLabel,
    required this.picking,
    required this.onChange,
    required this.onRemove,
  });

  final Uint8List bytes;
  final double tileWidth;
  final String changeLabel;
  final String removeLabel;
  final bool picking;
  final VoidCallback onChange;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(PetRadius.sm),
      child: AspectRatio(
        aspectRatio: _photoAspect,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Image.memory(
              bytes,
              fit: BoxFit.cover,
              cacheWidth: (tileWidth * dpr).round(),
              gaplessPlayback: true,
            ),
            PetPressable(
              borderRadius: PetRadius.sm,
              onTap: picking ? null : onChange,
              semanticLabel: changeLabel,
              child: const SizedBox.expand(),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: PetPressable(
                borderRadius: PetRadius.round,
                onTap: onRemove,
                semanticLabel: removeLabel,
                child: SizedBox(
                  width: PetSizes.touchTarget,
                  height: PetSizes.touchTarget,
                  child: Center(
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: const BoxDecoration(
                        color: PetColors.mediaCaptionScrim,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.x,
                        size: 15,
                        color: PetColors.onCoral,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: PetSpacing.s2,
              bottom: PetSpacing.s2,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PetSpacing.s2,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: PetColors.mediaCaptionScrim,
                    borderRadius: BorderRadius.circular(PetRadius.round),
                  ),
                  child: Text(
                    changeLabel,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.onCoral,
                      fontSize: PetTextSize.micro,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
            if (picking)
              const ColoredBox(
                color: PetColors.mediaCaptionScrim,
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        PetColors.onCoral,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 照片预览区比例：16:10 与首屏 hero 同一档，一屏里日期卡 + 照片卡都放得下。
const double _photoAspect = 16 / 10;
