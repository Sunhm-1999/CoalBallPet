import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/pet_breed_catalog.dart';
import '../first_use/first_use_messages.dart';
import '../home/home_models.dart';
import '../home/pet_idle_animations.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/decode_size.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_celebration_confetti.dart';
import '../widgets/pet_centered_content.dart';
import '../widgets/pet_creation_error_notice.dart';
import '../widgets/pet_idle_cloud_image.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/profile_back_button.dart';
import 'new_user_pet_creation_types.dart';

/// 档案页保存后的全屏庆祝 / 预览页。
///
/// 进入时**还没有创建宠物**：首屏是欢迎语 + 所选品种的动态形象 + 彩屑；
/// 点「开始体验」才发起建档。失败留在本页可重试，成功后在同一页切到「创建好啦！」。
class PetCreationCelebrationPage extends StatefulWidget {
  const PetCreationCelebrationPage({
    required this.safeTop,
    required this.safeBottom,
    required this.messages,
    required this.petName,
    required this.petType,
    required this.petBreed,
    required this.petAgeStage,
    required this.submitState,
    required this.errorMessage,
    required this.onBack,
    required this.onStartExperience,
    required this.onFinishCelebration,
    super.key,
  });

  final double safeTop;
  final double safeBottom;
  final FirstUseMessageCatalog messages;
  final String petName;
  final String petType;
  final String petBreed;
  final String? petAgeStage;
  final PetCreationSubmitState submitState;
  final String? errorMessage;
  final VoidCallback onBack;
  final VoidCallback onStartExperience;
  final VoidCallback onFinishCelebration;

  @override
  State<PetCreationCelebrationPage> createState() =>
      _PetCreationCelebrationPageState();
}

class _PetCreationCelebrationPageState
    extends State<PetCreationCelebrationPage> {
  @override
  void initState() {
    super.initState();
    // 进入庆祝页的一次轻触感，不随系统减弱动效关闭（它不是画面运动）。
    unawaited(HapticFeedback.lightImpact());
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final submitting = widget.submitState == PetCreationSubmitState.submitting;
    final succeeded = widget.submitState == PetCreationSubmitState.success;
    final failed = widget.submitState == PetCreationSubmitState.failure;
    final canGoBack =
        widget.submitState == PetCreationSubmitState.idle || failed;
    final greeting = succeeded
        ? messages.petCelebrationCreated
        : messages.petCelebrationGreeting;
    final status = switch (widget.submitState) {
      PetCreationSubmitState.submitting => messages.petCelebrationCreating,
      PetCreationSubmitState.success => messages.petCelebrationTakeHome,
      PetCreationSubmitState.failure => messages.petCelebrationRetry,
      PetCreationSubmitState.idle => messages.petCelebrationStart,
    };
    final onTap = switch (widget.submitState) {
      PetCreationSubmitState.submitting => null,
      PetCreationSubmitState.success => widget.onFinishCelebration,
      PetCreationSubmitState.failure ||
      PetCreationSubmitState.idle => widget.onStartExperience,
    };

    final species = switch (petBreedSpeciesOf(widget.petType)) {
      PetBreedSpecies.dog => HomePetSpecies.dog,
      PetBreedSpecies.cat => HomePetSpecies.cat,
      null => null,
    };
    final effectiveAgeStage =
        messages.petAgeStageSuggestion(widget.petAgeStage) ??
        FirstUseMessageCatalog.petAgeStageAdultWire;
    final lifeStage =
        effectiveAgeStage == FirstUseMessageCatalog.petAgeStageYoungWire
        ? PetLifeStage.puppy
        : PetLifeStage.adult;
    final animation =
        petIdleAnimationFor(
          widget.petBreed,
          species: species,
          lifeStage: lifeStage,
        ) ??
        dogDefaultIdleAnimation;

    return Material(
      key: const ValueKey('pet-creation-celebration-page'),
      color: Colors.transparent,
      child: Stack(
        children: [
          const Positioned.fill(
            child: RepaintBoundary(child: PetAppBackground()),
          ),
          PetCenteredContent(
            child: Column(
              children: [
                SizedBox(height: widget.safeTop),
                SizedBox(
                  height: PetSizes.pageHeaderHeight,
                  child: canGoBack
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.only(
                              left: PetSizes.pageGutter,
                            ),
                            child: ProfileBackButton(
                              key: const ValueKey('pet-celebration-back'),
                              onPressed: widget.onBack,
                              semanticLabel: messages.backToPetProfileSemantic,
                            ),
                          ),
                        )
                      : null,
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      PetSizes.pageGutter,
                      0,
                      PetSizes.pageGutter,
                      PetSpacing.s4 + widget.safeBottom,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          header: true,
                          liveRegion: succeeded,
                          child: Text(
                            greeting,
                            key: const ValueKey('pet-celebration-greeting'),
                            textAlign: TextAlign.center,
                            textScaler: PetType.fixedTextScaler,
                            style: PetTypography.page.copyWith(
                              height: PetTextHeight.title,
                            ),
                          ),
                        ),
                        const SizedBox(height: PetSpacing.s2),
                        Text(
                          messages.petCelebrationWelcome(widget.petName),
                          key: const ValueKey('pet-celebration-subtitle'),
                          textAlign: TextAlign.center,
                          textScaler: PetType.fixedTextScaler,
                          style: PetTypography.bodyLarge.copyWith(
                            color: PetColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: PetSpacing.s4),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final side = math.max(
                                0.0,
                                math.min(
                                  math.min(
                                    constraints.maxWidth,
                                    constraints.maxHeight,
                                  ),
                                  340.0,
                                ),
                              );
                              return Center(
                                child: SizedBox.square(
                                  dimension: side,
                                  child: PetIdleCloudImage(
                                    setId: animation.breedId,
                                    cacheWidth: petIdleDecodeWidth(
                                      animation.animation,
                                      384,
                                    ),
                                    reduceMotion: reduceMotion,
                                    imageKey: const ValueKey(
                                      'pet-celebration-idle-image',
                                    ),
                                    stillKey: const ValueKey(
                                      'pet-celebration-idle-still',
                                    ),
                                    placeholderKey: const ValueKey(
                                      'pet-celebration-idle-placeholder',
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        if (failed && widget.errorMessage != null) ...[
                          const SizedBox(height: PetSpacing.s3),
                          PetCreationErrorNotice(
                            key: const ValueKey('pet-celebration-error'),
                            message: widget.errorMessage!,
                            textAlign: TextAlign.center,
                          ),
                        ],
                        const SizedBox(height: PetSpacing.s4),
                        PetPrimaryActionButton(
                          key: const ValueKey('pet-celebration-primary'),
                          label: status,
                          onTap: onTap,
                          loading: submitting,
                          loadingLabel: messages.petCelebrationCreating,
                          height: PetSizes.controlLarge,
                          fontSize: PetTextSize.cardTitle,
                          fontWeight: PetTextWeight.heavy,
                          keepPrimaryFaceWhenDisabled: true,
                          feedback: PetPressFeedback.none,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Positioned.fill(child: PetCelebrationConfetti()),
        ],
      ),
    );
  }
}
