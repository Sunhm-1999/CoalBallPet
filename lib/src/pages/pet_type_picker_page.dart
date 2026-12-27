import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/pet_breed_catalog.dart';
import '../first_use/first_use_messages.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_centered_content.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/task_page_header.dart';

/// 添加宠物流程第一步：先选猫猫 / 狗狗。
///
/// 默认不选中；没有选就点「下一步」留在本页并提示，绝不替用户预选。
class PetTypePickerPage extends StatelessWidget {
  const PetTypePickerPage({
    required this.safeTop,
    required this.safeBottom,
    required this.messages,
    required this.petType,
    required this.onBack,
    required this.onSelected,
    required this.onNext,
    super.key,
  });

  final double safeTop;
  final double safeBottom;
  final FirstUseMessageCatalog messages;

  /// 当前流程状态里的物种文案（`'猫咪' / '狗狗'`）；空串 = 尚未选择。
  final String petType;

  final VoidCallback onBack;
  final ValueChanged<PetBreedSpecies> onSelected;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final selected = petBreedSpeciesOf(petType);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Material(
      key: const ValueKey('pet-type-picker-page'),
      color: Colors.transparent,
      child: Stack(
        children: [
          const Positioned.fill(
            child: RepaintBoundary(child: PetAppBackground()),
          ),
          PetCenteredContent(
            child: Column(
              children: [
                SizedBox(height: safeTop),
                TaskPageHeader(
                  title: messages.petTypeSelectTitle,
                  backSemanticLabel: messages.exitPetCreationSemantic,
                  onBack: onBack,
                  horizontalPadding: PetSizes.pageGutter,
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final minHeight = math.max(
                        0.0,
                        constraints.maxHeight - PetSpacing.s4,
                      );
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(
                          PetSizes.pageGutter,
                          0,
                          PetSizes.pageGutter,
                          PetSpacing.s4,
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: minHeight),
                          child: Center(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _PetTypeChoice(
                                    key: const ValueKey('pet-type-option-cat'),
                                    species: PetBreedSpecies.cat,
                                    label: messages.petTypeCatOptionLabel,
                                    selected: selected == PetBreedSpecies.cat,
                                    reduceMotion: reduceMotion,
                                    onTap: () =>
                                        onSelected(PetBreedSpecies.cat),
                                  ),
                                ),
                                const SizedBox(width: PetSpacing.s4),
                                Expanded(
                                  child: _PetTypeChoice(
                                    key: const ValueKey('pet-type-option-dog'),
                                    species: PetBreedSpecies.dog,
                                    label: messages.petTypeDogOptionLabel,
                                    selected: selected == PetBreedSpecies.dog,
                                    reduceMotion: reduceMotion,
                                    onTap: () =>
                                        onSelected(PetBreedSpecies.dog),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    PetSizes.pageGutter,
                    PetSpacing.s3,
                    PetSizes.pageGutter,
                    PetSpacing.s4 + safeBottom,
                  ),
                  child: PetPrimaryActionButton(
                    key: const ValueKey('pet-type-picker-next'),
                    label: messages.nextStepAction,
                    onTap: onNext,
                    height: PetSizes.controlLarge,
                    fontSize: PetTextSize.cardTitle,
                    fontWeight: PetTextWeight.heavy,
                    feedback: PetPressFeedback.pressBounce,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PetTypeChoice extends StatelessWidget {
  const _PetTypeChoice({
    required this.species,
    required this.label,
    required this.selected,
    required this.reduceMotion,
    required this.onTap,
    super.key,
  });

  final PetBreedSpecies species;
  final String label;
  final bool selected;
  final bool reduceMotion;
  final VoidCallback onTap;

  String get _asset => switch (species) {
    PetBreedSpecies.cat => PetAssets.petCatIcon,
    PetBreedSpecies.dog => PetAssets.petDogIcon,
  };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: PetPressable(
        semanticLabel: label,
        borderRadius: PetRadius.cardLarge,
        feedback: PetPressFeedback.subtle,
        clip: false,
        onTap: onTap,
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : PetMotion.fast,
          curve: Curves.easeOut,
          padding: const EdgeInsets.fromLTRB(
            PetSpacing.s3,
            PetSpacing.s4,
            PetSpacing.s3,
            PetSpacing.s3,
          ),
          decoration: BoxDecoration(
            color: selected ? PetColors.peach : PetColors.surface,
            border: selected
                ? Border.all(color: PetColors.coral, width: 2)
                : Border.all(color: PetColors.surfaceBorder),
            borderRadius: BorderRadius.circular(PetRadius.cardLarge),
            boxShadow: PetShadows.xs,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Image.asset(
                  _asset,
                  key: ValueKey('pet-type-option-${species.name}-image'),
                  fit: BoxFit.contain,
                  cacheWidth: 240,
                  excludeFromSemantics: true,
                ),
              ),
              const SizedBox(height: PetSpacing.s3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                style: TextStyle(
                  color: selected ? PetColors.coralDeep : PetColors.text,
                  fontSize: PetTextSize.section,
                  height: PetTextHeight.title,
                  fontWeight: selected
                      ? PetTextWeight.heavy
                      : PetTextWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
