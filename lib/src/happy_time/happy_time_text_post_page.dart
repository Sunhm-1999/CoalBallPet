import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/furball_toast.dart';
import 'feed/happy_time_feed_notifier.dart';
import 'happy_time_messages.dart';
import 'happy_time_models.dart';
import 'happy_time_widgets.dart';

/// 长按相机进入的纯文字发表页。
class HappyTimeTextPostPage extends ConsumerStatefulWidget {
  const HappyTimeTextPostPage({required this.pets, super.key});

  final List<HappyTimePetOption> pets;

  @override
  ConsumerState<HappyTimeTextPostPage> createState() =>
      _HappyTimeTextPostPageState();
}

class _HappyTimeTextPostPageState extends ConsumerState<HappyTimeTextPostPage> {
  late final TextEditingController _controller;
  String? _selectedPetId;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController()..addListener(_onTextChanged);
    _selectedPetId = widget.pets.isEmpty ? null : widget.pets.first.id;
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onTextChanged)
      ..dispose();
    super.dispose();
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  bool get _canSubmit =>
      !_submitting &&
      _selectedPetId != null &&
      _controller.text.trim().isNotEmpty;

  Future<void> _publish(HappyTimeMessageCatalog messages) async {
    final petId = _selectedPetId;
    if (!_canSubmit || petId == null) return;
    setState(() => _submitting = true);
    try {
      await ref
          .read(happyTimeFeedProvider.notifier)
          .publishText(petId: petId, caption: _controller.text);
    } on Object {
      if (!mounted) return;
      setState(() => _submitting = false);
      showFurballToast(
        context,
        message: messages.saveFailedToast,
        variant: FurballToastVariant.error,
      );
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(happyTimeMessagesProvider);
    final safeTop = MediaQuery.paddingOf(context).top;
    return PopScope(
      canPop: !_submitting,
      child: Scaffold(
        backgroundColor: HappyTimeMomentsStyle.pageFill,
        body: SafeArea(
          top: false,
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
                      _TextPostTopbar(
                        messages: messages,
                        canSubmit: _canSubmit,
                        submitting: _submitting,
                        onCancel: () => Navigator.of(context).maybePop(),
                        onPublish: () => _publish(messages),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(
                            HappyTimeMomentsStyle.pageGutter,
                            HappyTimeMomentsStyle.textPostFieldTopGap,
                            HappyTimeMomentsStyle.pageGutter,
                            28,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextField(
                                key: const ValueKey('happy-time-text-post'),
                                controller: _controller,
                                autofocus: true,
                                minLines: 7,
                                maxLines: null,
                                maxLength: messages.memoryCaptionMaxLength,
                                decoration: InputDecoration(
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  counterText: '',
                                  hintText: messages.textPostHint,
                                  hintStyle: PetTypography.bodyLarge.copyWith(
                                    color: PetColors.textTertiary,
                                  ),
                                  contentPadding: EdgeInsets.zero,
                                ),
                                cursorColor: PetColors.coralDeep,
                                style: PetTypography.bodyLarge.copyWith(
                                  color: HappyTimeMomentsStyle.ink,
                                ),
                              ),
                              if (widget.pets.isNotEmpty) ...[
                                const SizedBox(
                                  height: HappyTimeMomentsStyle
                                      .textPostPetSectionGap,
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: HappyTimeMomentsStyle
                                        .textPostPetSectionPadding,
                                  ),
                                  child: Text(
                                    messages.textPostPetLabel,
                                    style: PetTypography.label.copyWith(
                                      color: PetColors.textSecondary,
                                      fontWeight: PetTextWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(
                                  height: HappyTimeMomentsStyle
                                      .textPostPetSectionPadding,
                                ),
                                Wrap(
                                  spacing:
                                      HappyTimeMomentsStyle.textPostPetChipGap,
                                  runSpacing:
                                      HappyTimeMomentsStyle.textPostPetChipGap,
                                  children: [
                                    for (final pet in widget.pets)
                                      HappyTimePetChoice(
                                        pet: pet,
                                        selected: pet.id == _selectedPetId,
                                        keyPrefix: 'happy-time-text-post-pet',
                                        onTap: _submitting
                                            ? null
                                            : () => setState(
                                                () => _selectedPetId = pet.id,
                                              ),
                                      ),
                                  ],
                                ),
                              ],
                            ],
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
      ),
    );
  }
}

class _TextPostTopbar extends StatelessWidget {
  const _TextPostTopbar({
    required this.messages,
    required this.canSubmit,
    required this.submitting,
    required this.onCancel,
    required this.onPublish,
  });

  final HappyTimeMessageCatalog messages;
  final bool canSubmit;
  final bool submitting;
  final VoidCallback onCancel;
  final VoidCallback onPublish;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: HappyTimeMomentsStyle.textPostTopbarHeight,
      child: Row(
        children: [
          SizedBox(
            width: HappyTimeMomentsStyle.textPostSideActionWidth,
            height: HappyTimeMomentsStyle.textPostTopbarHeight,
            child: Semantics(
              button: true,
              label: messages.cancelLabel,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: submitting ? null : onCancel,
                child: Center(
                  child: Text(
                    messages.cancelLabel,
                    style: PetTypography.bodyLarge.copyWith(
                      color: HappyTimeMomentsStyle.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              messages.textPostTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: PetTypography.pageTitle,
            ),
          ),
          SizedBox(
            width: HappyTimeMomentsStyle.textPostSideActionWidth,
            height: HappyTimeMomentsStyle.textPostTopbarHeight,
            child: Center(
              child: _PublishAction(
                messages: messages,
                canSubmit: canSubmit,
                submitting: submitting,
                onTap: onPublish,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PublishAction extends StatelessWidget {
  const _PublishAction({
    required this.messages,
    required this.canSubmit,
    required this.submitting,
    required this.onTap,
  });

  final HappyTimeMessageCatalog messages;
  final bool canSubmit;
  final bool submitting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = canSubmit && !submitting;
    return Semantics(
      button: true,
      enabled: enabled,
      label: messages.textPostPublishLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: PetSizes.touchTarget,
            minHeight: PetSizes.touchTarget,
          ),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(
                minWidth: HappyTimeMomentsStyle.textPostSubmitMinWidth,
                minHeight: HappyTimeMomentsStyle.textPostSubmitHeight,
              ),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(
                horizontal:
                    HappyTimeMomentsStyle.textPostSubmitHorizontalPadding,
              ),
              decoration: BoxDecoration(
                color: enabled ? PetColors.coral : PetColors.surfaceMuted,
                borderRadius: BorderRadius.circular(
                  HappyTimeMomentsStyle.textPostSubmitRadius,
                ),
              ),
              child: submitting
                  ? const SizedBox.square(
                      dimension: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.8,
                        color: PetColors.onCoral,
                      ),
                    )
                  : Text(
                      messages.textPostPublishLabel,
                      style: PetTypography.label.copyWith(
                        color: enabled
                            ? PetColors.onCoral
                            : PetColors.textTertiary,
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
