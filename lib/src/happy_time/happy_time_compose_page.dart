import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart' show appClockProvider;
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_avatar_image.dart';
import 'happy_time_memory_models.dart';
import 'happy_time_memory_notifier.dart';
import 'happy_time_messages.dart';
import 'happy_time_moment_widgets.dart';
import 'happy_time_models.dart';
import 'happy_time_widgets.dart';

/// 给选中的一键素材写一句话，并选择它属于哪只宠物。
class HappyTimeComposePage extends ConsumerStatefulWidget {
  const HappyTimeComposePage({
    required this.pets,
    required this.media,
    super.key,
  });

  final List<HappyTimePetOption> pets;
  final List<HappyTimeMemoryMediaSource> media;

  @override
  ConsumerState<HappyTimeComposePage> createState() =>
      _HappyTimeComposePageState();
}

class _HappyTimeComposePageState extends ConsumerState<HappyTimeComposePage> {
  late final TextEditingController _captionController;
  late String _selectedPetId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _captionController = TextEditingController();
    _selectedPetId = widget.pets.isEmpty ? '' : widget.pets.first.id;
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  DateTime get _occurredAt {
    var latest = widget.media.first.capturedAt;
    for (final item in widget.media.skip(1)) {
      if (item.capturedAt.isAfter(latest)) latest = item.capturedAt;
    }
    return latest;
  }

  String get _deviceName {
    for (final item in widget.media) {
      if (item.deviceName.trim().isNotEmpty) return item.deviceName.trim();
    }
    return '';
  }

  Future<void> _save(HappyTimeMessageCatalog messages) async {
    if (_saving) return;
    final pet = widget.pets
        .where((item) => item.id == _selectedPetId)
        .firstOrNull;
    if (pet == null) {
      showFurballToast(
        context,
        message: messages.noPetsToast,
        variant: FurballToastVariant.error,
      );
      return;
    }
    setState(() => _saving = true);
    HappyTimeMemory? saved;
    try {
      saved = await ref
          .read(happyTimeMemoriesProvider.notifier)
          .save(
            HappyTimeMemoryDraft(
              petId: pet.id,
              petName: pet.name,
              petImageAsset: pet.imageAsset,
              caption: _captionController.text,
              media: widget.media,
            ),
          );
    } on Object {
      saved = null;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved == null) {
      showFurballToast(
        context,
        message: messages.saveFailedToast,
        variant: FurballToastVariant.error,
      );
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    // 从设备消息详情直接进入配文页时，时间流页不在路由栈里。这里显式订阅，
    // 让 autoDispose 的回忆 provider 在“保存中”（可能下载云视频）一直存活。
    ref.watch(happyTimeMemoriesProvider);
    final messages = ref.watch(happyTimeMessagesProvider);
    final now = ref.watch(appClockProvider)();
    final safeTop = MediaQuery.paddingOf(context).top;
    final isVideo =
        widget.media.length == 1 &&
        widget.media.first.kind == HappyTimeMemoryMediaKind.video;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: true,
        body: Stack(
          children: [
            const Positioned.fill(child: PetAppBackground()),
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth > PetLayout.contentMaxWidth
                      ? PetLayout.contentMaxWidth
                      : constraints.maxWidth;
                  return Center(
                    child: SizedBox(
                      width: width,
                      height: constraints.maxHeight,
                      child: Column(
                        children: [
                          SizedBox(height: safeTop),
                          HappyTimeTopbar(
                            title: messages.addMemoryLabel,
                            messages: messages,
                            onBack: _saving
                                ? () {}
                                : () => Navigator.of(context).maybePop(),
                          ),
                          Expanded(
                            child: ClipRect(
                              child: ColoredBox(
                                color: HappyTimeMomentsStyle.pageFill,
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    6,
                                    16,
                                    28,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _SelectionPreview(
                                        media: widget.media,
                                        isVideo: isVideo,
                                      ),
                                      const SizedBox(height: 18),
                                      _FieldHeading(
                                        label: messages.captionFieldLabel,
                                        trailing: messages.captionOptionalLabel,
                                      ),
                                      const SizedBox(height: 8),
                                      _CaptionField(
                                        controller: _captionController,
                                        messages: messages,
                                      ),
                                      const SizedBox(height: 18),
                                      _FieldHeading(
                                        label: messages.petPickerLabel,
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          for (final pet in widget.pets)
                                            _PetChoice(
                                              pet: pet,
                                              selected:
                                                  pet.id == _selectedPetId,
                                              onTap: _saving
                                                  ? null
                                                  : () => setState(
                                                      () => _selectedPetId =
                                                          pet.id,
                                                    ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 20),
                                      _MomentMetaLine(
                                        occurredAt: _occurredAt,
                                        deviceName: _deviceName,
                                        now: now,
                                        messages: messages,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        bottomNavigationBar: ColoredBox(
          color: HappyTimeMomentsStyle.pageFill,
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: PetPrimaryActionButton(
              label: messages.saveMomentLabel,
              semanticLabel: messages.saveMomentLabel,
              loading: _saving,
              loadingLabel: messages.savingLabel,
              height: 50,
              onTap: _saving ? null : () => _save(messages),
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectionPreview extends StatelessWidget {
  const _SelectionPreview({required this.media, required this.isVideo});

  final List<HappyTimeMemoryMediaSource> media;
  final bool isVideo;

  @override
  Widget build(BuildContext context) {
    if (isVideo) {
      final source = media.first;
      return ClipRRect(
        borderRadius: BorderRadius.circular(HappyTimeMomentsStyle.imageRadius),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: [
              HappyTimeImage(
                asset: source.thumbnailAssetPath?.trim().isNotEmpty == true
                    ? source.thumbnailAssetPath!
                    : PetAssets.petSamoyed,
                localPath: source.thumbnailLocalPath,
                url: source.thumbnailUrl,
                fit: BoxFit.cover,
              ),
              const Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: PetColors.mediaPlayBadgeScrim,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(
                    dimension: 48,
                    child: Icon(
                      LucideIcons.play,
                      size: 32,
                      color: MediaViewerColors.viewerText,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (media.length == 1) {
      final source = media.first;
      return LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(constraints.maxWidth * 0.68, 248.0);
          return Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: width,
              child: AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(
                    HappyTimeMomentsStyle.imageRadius,
                  ),
                  child: HappyTimeImage(
                    asset: source.assetPath?.trim().isNotEmpty == true
                        ? source.assetPath!
                        : PetAssets.petSamoyed,
                    localPath: source.localPath,
                    url: source.remoteUrl,
                    fit: BoxFit.cover,
                    cacheWidth: (width * MediaQuery.devicePixelRatioOf(context))
                        .round(),
                  ),
                ),
              ),
            ),
          );
        },
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 3.0;
        final cell = (constraints.maxWidth - gap * 2) / 3;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final source in media)
              SizedBox.square(
                dimension: cell,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: HappyTimeImage(
                    asset: source.assetPath?.trim().isNotEmpty == true
                        ? source.assetPath!
                        : PetAssets.petSamoyed,
                    localPath: source.localPath,
                    url: source.remoteUrl,
                    fit: BoxFit.cover,
                    cacheWidth: (cell * MediaQuery.devicePixelRatioOf(context))
                        .round(),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _FieldHeading extends StatelessWidget {
  const _FieldHeading({required this.label, this.trailing});

  final String label;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: HappyTimeMomentsStyle.ink,
              fontSize: PetTextSize.label,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (trailing != null)
          Text(
            trailing!,
            style: const TextStyle(
              color: HappyTimeMomentsStyle.inkTertiary,
              fontSize: PetTextSize.caption,
            ),
          ),
      ],
    );
  }
}

class _CaptionField extends StatelessWidget {
  const _CaptionField({required this.controller, required this.messages});

  final TextEditingController controller;
  final HappyTimeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: HappyTimeMomentsStyle.mutedSurface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        child: TextField(
          key: const ValueKey('happy-time-compose-caption'),
          controller: controller,
          maxLines: 5,
          minLines: 2,
          maxLength: messages.memoryCaptionMaxLength,
          decoration: InputDecoration(
            border: InputBorder.none,
            counterText: '',
            hintText: messages.captionHint,
            hintStyle: const TextStyle(
              color: HappyTimeMomentsStyle.inkTertiary,
              fontSize: PetTextSize.body,
              height: 1.45,
            ),
            contentPadding: const EdgeInsets.symmetric(vertical: 8),
          ),
          style: const TextStyle(
            color: HappyTimeMomentsStyle.ink,
            fontSize: PetTextSize.body,
            height: 1.45,
          ),
        ),
      ),
    );
  }
}

class _PetChoice extends StatelessWidget {
  const _PetChoice({
    required this.pet,
    required this.selected,
    required this.onTap,
  });

  final HappyTimePetOption pet;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: pet.name,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 6, 10, 6),
          decoration: BoxDecoration(
            color: selected
                ? PetColors.surface
                : HappyTimeMomentsStyle.mutedSurface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected ? HappyTimeMomentsStyle.link : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox.square(
                  dimension: 28,
                  child: PetAvatarImage(
                    asset: pet.imageAsset,
                    networkUrl: pet.imageUrl,
                    imageKey: ValueKey('happy-time-compose-pet-${pet.id}'),
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                    decodeWidth: 84,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  pet.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: HappyTimeMomentsStyle.ink,
                    fontSize: PetTextSize.label,
                    fontWeight: FontWeight.w600,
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

class _MomentMetaLine extends StatelessWidget {
  const _MomentMetaLine({
    required this.occurredAt,
    required this.deviceName,
    required this.now,
    required this.messages,
  });

  final DateTime occurredAt;
  final String deviceName;
  final DateTime now;
  final HappyTimeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final buffer = StringBuffer(messages.momentTimeLabel(occurredAt, now));
    if (deviceName.trim().isNotEmpty) {
      buffer
        ..write(' · ')
        ..write(messages.fromDeviceLabel(deviceName.trim()));
    }
    return Row(
      children: [
        const Icon(
          LucideIcons.clock,
          size: PetIconSize.inline,
          color: HappyTimeMomentsStyle.inkTertiary,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            buffer.toString(),
            style: const TextStyle(
              color: HappyTimeMomentsStyle.inkSecondary,
              fontSize: PetTextSize.caption,
            ),
          ),
        ),
      ],
    );
  }
}
