import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/pet_breed_catalog.dart';
import '../first_use/first_use_messages.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_centered_content.dart';
import '../widgets/pet_name_field.dart';
import '../widgets/pet_nav_feedback.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/profile_back_button.dart';
import 'new_user_pet_creation_types.dart';

/// 添加爱宠首屏：先认识这位新成员。
///
/// 一屏收集身份、名字与月龄；「完成」后继续走现有的品种 / 档案流程。
/// 类型、昵称与月龄都齐了才允许继续，但不在进入页面时替用户默认选一个。
class PetTypePickerPage extends StatefulWidget {
  const PetTypePickerPage({
    required this.safeTop,
    required this.safeBottom,
    required this.messages,
    required this.petType,
    required this.nameController,
    required this.petAgeChoice,
    required this.petAgeMonths,
    required this.submitting,
    required this.onBack,
    required this.onSelected,
    required this.onAgeChanged,
    required this.onNext,
    super.key,
  });

  final double safeTop;
  final double safeBottom;
  final FirstUseMessageCatalog messages;

  /// 当前流程状态里的物种文案（`'猫咪' / '狗狗'`）；空串 = 尚未选择。
  final String petType;

  /// 同一个流程里共用的昵称输入框：去品种 / 档案页再回来时保留输入。
  final TextEditingController nameController;

  final PetAgeChoice? petAgeChoice;
  final int? petAgeMonths;
  final bool submitting;

  final VoidCallback onBack;
  final ValueChanged<PetBreedSpecies> onSelected;

  /// 选月龄：快速项传 [PetAgeChoice]，手填传解析后的月数；清空传 `null`。
  final void Function(PetAgeChoice? choice, int? months) onAgeChanged;

  /// 点「完成」时把昵称一起交回流程状态。
  final ValueChanged<String> onNext;

  @override
  State<PetTypePickerPage> createState() => _PetTypePickerPageState();
}

class _PetTypePickerPageState extends State<PetTypePickerPage> {
  static const double _formMaxWidth = 460;

  late final TextEditingController _ageController;
  bool _syncingAgeText = false;

  @override
  void initState() {
    super.initState();
    _ageController = TextEditingController(text: _initialAgeText());
  }

  @override
  void didUpdateWidget(covariant PetTypePickerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 从手填切去快速选项或清空时，把输入框里的旧月数一起收掉；用户正在手填
    // （choice == custom）时不动 controller，避免吞掉输入法 composing。
    if (widget.petAgeChoice != PetAgeChoice.custom &&
        _ageController.text.isNotEmpty) {
      _replaceAgeText('');
    }
  }

  @override
  void dispose() {
    _ageController.dispose();
    super.dispose();
  }

  String _initialAgeText() {
    if (widget.petAgeChoice != PetAgeChoice.custom) return '';
    return widget.petAgeMonths?.toString() ?? '';
  }

  bool get _hasValidAge =>
      petAgeSelectionIsValid(widget.petAgeChoice, widget.petAgeMonths);

  void _replaceAgeText(String text) {
    _syncingAgeText = true;
    _ageController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _syncingAgeText = false;
  }

  void _handleAgeTextChanged(String value) {
    if (_syncingAgeText) return;
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      widget.onAgeChanged(null, null);
      return;
    }
    widget.onAgeChanged(PetAgeChoice.custom, int.tryParse(trimmed) ?? 0);
  }

  void _selectAgePreset(PetAgeChoice choice) {
    if (widget.submitting) return;
    FocusScope.of(context).unfocus();
    if (_ageController.text.isNotEmpty) {
      _replaceAgeText('');
    }
    if (widget.petAgeChoice != choice) {
      unawaited(PetNavFeedback.playSelection());
    }
    widget.onAgeChanged(choice, null);
  }

  void _submit() {
    if (widget.submitting) return;
    FocusScope.of(context).unfocus();
    widget.onNext(widget.nameController.text.trim());
  }

  void _submitIfReady() {
    if (widget.submitting) return;
    final hasType = widget.petType.trim().isNotEmpty;
    final hasName = widget.nameController.text.trim().isNotEmpty;
    if (!hasType || !hasName || !_hasValidAge) return;
    _submit();
  }

  @override
  Widget build(BuildContext context) {
    final selectedSpecies = petBreedSpeciesOf(widget.petType);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    return Material(
      key: const ValueKey('pet-type-picker-page'),
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const Positioned.fill(
            child: RepaintBoundary(child: PetAppBackground()),
          ),
          PetCenteredContent(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = math.min(constraints.maxWidth, _formMaxWidth);
                return Center(
                  child: SizedBox(
                    width: width,
                    height: constraints.maxHeight,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(height: widget.safeTop),
                        _AddPetHeader(
                          title: widget.messages.addPetTitle,
                          backSemanticLabel:
                              widget.messages.exitPetCreationSemantic,
                          onBack: widget.onBack,
                        ),
                        const SizedBox(height: PetSpacing.s3),
                        _AddPetTagline(text: widget.messages.addPetTagline),
                        const SizedBox(height: PetSpacing.s4),
                        Expanded(
                          child: SingleChildScrollView(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: EdgeInsets.fromLTRB(
                              PetSizes.pageGutter,
                              0,
                              PetSizes.pageGutter,
                              PetSpacing.s4 + widget.safeBottom + keyboardInset,
                            ),
                            child: _buildForm(
                              context,
                              selectedSpecies,
                              reduceMotion,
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
    );
  }

  Widget _buildForm(
    BuildContext context,
    PetBreedSpecies? selectedSpecies,
    bool reduceMotion,
  ) {
    final messages = widget.messages;
    final ageInvalid =
        widget.petAgeChoice == PetAgeChoice.custom &&
        (widget.petAgeMonths ?? 0) <= 0;

    return Container(
      key: const ValueKey('add-pet-form-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: PetCardDecoration.surface(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _AddPetSectionTitle(text: messages.petIdentityField),
          const SizedBox(height: PetSpacing.s3),
          Row(
            children: [
              Expanded(
                child: _PetTypeChoice(
                  key: const ValueKey('pet-type-option-dog'),
                  species: PetBreedSpecies.dog,
                  label: messages.petTypeDogOptionLabel,
                  selected: selectedSpecies == PetBreedSpecies.dog,
                  reduceMotion: reduceMotion,
                  onTap: () {
                    if (widget.submitting) return;
                    FocusScope.of(context).unfocus();
                    if (selectedSpecies != PetBreedSpecies.dog) {
                      unawaited(PetNavFeedback.playSelection());
                    }
                    widget.onSelected(PetBreedSpecies.dog);
                  },
                ),
              ),
              const SizedBox(width: PetSpacing.s3),
              Expanded(
                child: _PetTypeChoice(
                  key: const ValueKey('pet-type-option-cat'),
                  species: PetBreedSpecies.cat,
                  label: messages.petTypeCatOptionLabel,
                  selected: selectedSpecies == PetBreedSpecies.cat,
                  reduceMotion: reduceMotion,
                  onTap: () {
                    if (widget.submitting) return;
                    FocusScope.of(context).unfocus();
                    if (selectedSpecies != PetBreedSpecies.cat) {
                      unawaited(PetNavFeedback.playSelection());
                    }
                    widget.onSelected(PetBreedSpecies.cat);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: PetSpacing.s6),
          _AddPetSectionTitle(text: messages.petNameQuestion),
          const SizedBox(height: PetSpacing.s2),
          _buildNameField(context),
          const SizedBox(height: PetSpacing.s6),
          _AddPetSectionTitle(text: messages.petAgeQuestion),
          const SizedBox(height: PetSpacing.s3),
          Wrap(
            spacing: PetSpacing.s2,
            runSpacing: PetSpacing.s2,
            children: [
              _PetAgeOptionChip(
                key: const ValueKey('pet-age-option-3-months'),
                label: messages.petAgeThreeMonthsOption,
                selected: widget.petAgeChoice == PetAgeChoice.threeMonths,
                reduceMotion: reduceMotion,
                onTap: () => _selectAgePreset(PetAgeChoice.threeMonths),
              ),
              _PetAgeOptionChip(
                key: const ValueKey('pet-age-option-6-months'),
                label: messages.petAgeSixMonthsOption,
                selected: widget.petAgeChoice == PetAgeChoice.sixMonths,
                reduceMotion: reduceMotion,
                onTap: () => _selectAgePreset(PetAgeChoice.sixMonths),
              ),
              _PetAgeOptionChip(
                key: const ValueKey('pet-age-option-forgotten'),
                label: messages.petAgeForgottenOption,
                selected: widget.petAgeChoice == PetAgeChoice.forgotten,
                reduceMotion: reduceMotion,
                onTap: () => _selectAgePreset(PetAgeChoice.forgotten),
              ),
            ],
          ),
          const SizedBox(height: PetSpacing.s3),
          _PetAgeInputField(
            controller: _ageController,
            hintText: messages.petAgeCustomHint,
            unitText: messages.petAgeMonthsUnit,
            invalidHint: ageInvalid ? messages.petAgeInvalidHint : null,
            readOnly: widget.submitting,
            onChanged: _handleAgeTextChanged,
            onSubmitted: (_) => _submitIfReady(),
          ),
          const SizedBox(height: PetSpacing.s7),
          _buildSubmitButton(context),
        ],
      ),
    );
  }

  Widget _buildNameField(BuildContext context) {
    final messages = widget.messages;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(PetRadius.round),
      borderSide: BorderSide.none,
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(PetRadius.round),
      borderSide: const BorderSide(color: PetColors.coral, width: 1.5),
    );

    return TextField(
      key: const ValueKey('add-pet-name-field'),
      controller: widget.nameController,
      readOnly: widget.submitting,
      maxLength: petNameMaxLength,
      maxLengthEnforcement: MaxLengthEnforcement.none,
      inputFormatters: [
        PetNameInputFormatter(
          onOverflow: () =>
              showFurballToast(context, message: messages.petNameTooLong),
        ),
      ],
      maxLines: 1,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _submitIfReady(),
      style: PetTypography.bodyLarge.copyWith(color: PetColors.text),
      cursorColor: PetColors.coral,
      decoration: InputDecoration(
        isDense: true,
        counterText: '',
        filled: true,
        fillColor: PetColors.surfaceMuted,
        hintText: messages.petNameHint,
        hintStyle: PetTypography.bodyLarge.copyWith(
          color: PetColors.textSecondary,
          fontWeight: PetTextWeight.regular,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: PetSpacing.s4,
          vertical: 14,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: focusedBorder,
        disabledBorder: border,
        errorBorder: border,
        focusedErrorBorder: focusedBorder,
      ),
    );
  }

  Widget _buildSubmitButton(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: widget.nameController,
      builder: (context, value, child) {
        final ready =
            !widget.submitting &&
            widget.petType.trim().isNotEmpty &&
            value.text.trim().isNotEmpty &&
            _hasValidAge;
        return PetPrimaryActionButton(
          key: const ValueKey('pet-type-picker-next'),
          label: widget.messages.doneAction,
          onTap: ready ? _submit : null,
          loading: widget.submitting,
          loadingLabel: widget.messages.creatingPetAction,
          height: PetSizes.controlLarge,
          fontSize: PetTextSize.bodyLarge,
          fontWeight: PetTextWeight.heavy,
          feedback: PetPressFeedback.pressBounce,
        );
      },
    );
  }
}

class _AddPetHeader extends StatelessWidget {
  const _AddPetHeader({
    required this.title,
    required this.backSemanticLabel,
    required this.onBack,
  });

  final String title;
  final String backSemanticLabel;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: PetSizes.pageGutter),
      child: SizedBox(
        height: PetSizes.controlLarge,
        child: Row(
          children: [
            ProfileBackButton(
              onPressed: onBack,
              semanticLabel: backSemanticLabel,
            ),
            const SizedBox(width: PetSpacing.s2),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PetTypography.pageTitle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddPetTagline extends StatelessWidget {
  const _AddPetTagline({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: PetSizes.pageGutter),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ExcludeSemantics(
                child: Icon(
                  Icons.auto_awesome,
                  size: PetTextSize.caption,
                  color: PetColors.coral,
                ),
              ),
              const SizedBox(width: PetSpacing.s2),
              Text(
                text,
                style: PetTypography.caption.copyWith(
                  color: PetColors.textSecondary,
                  fontWeight: PetTextWeight.medium,
                ),
              ),
              const SizedBox(width: PetSpacing.s2),
              const ExcludeSemantics(
                child: Icon(
                  Icons.auto_awesome,
                  size: PetTextSize.caption,
                  color: PetColors.coral,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddPetSectionTitle extends StatelessWidget {
  const _AddPetSectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: PetTypography.cardTitle,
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
    PetBreedSpecies.cat => PetAssets.petTypeCatPortrait,
    PetBreedSpecies.dog => PetAssets.petTypeDogPortrait,
  };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: PetPressable(
        semanticLabel: label,
        borderRadius: PetRadius.control,
        feedback: PetPressFeedback.subtle,
        clip: false,
        onTap: onTap,
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : PetMotion.fast,
          curve: Curves.easeOut,
          constraints: const BoxConstraints(minHeight: 104),
          padding: const EdgeInsets.fromLTRB(
            PetSpacing.s3,
            PetSpacing.s3,
            PetSpacing.s3,
            PetSpacing.s2,
          ),
          decoration: BoxDecoration(
            color: selected ? PetColors.surface : PetColors.surfaceMuted,
            border: Border.all(
              color: selected ? PetColors.text : PetColors.surfaceMuted,
              width: 1.5,
            ),
            borderRadius: BorderRadius.circular(PetRadius.control),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: Image.asset(
                  _asset,
                  key: ValueKey('pet-type-option-${species.name}-image'),
                  fit: BoxFit.contain,
                  cacheWidth: 240,
                  excludeFromSemantics: true,
                ),
              ),
              const SizedBox(height: PetSpacing.s1),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: PetTypography.label.copyWith(
                  color: selected ? PetColors.text : PetColors.textSecondary,
                  fontWeight: selected
                      ? PetTextWeight.heavy
                      : PetTextWeight.medium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PetAgeOptionChip extends StatelessWidget {
  const _PetAgeOptionChip({
    required this.label,
    required this.selected,
    required this.reduceMotion,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: PetPressable(
        semanticLabel: label,
        borderRadius: PetRadius.round,
        feedback: PetPressFeedback.subtle,
        clip: false,
        onTap: onTap,
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : PetMotion.fast,
          curve: Curves.easeOut,
          constraints: const BoxConstraints(minHeight: PetSizes.touchTarget),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(
            horizontal: PetSpacing.s4,
            vertical: PetSpacing.s2,
          ),
          decoration: BoxDecoration(
            color: selected ? PetColors.surface : PetColors.surfaceMuted,
            borderRadius: BorderRadius.circular(PetRadius.round),
            border: Border.all(
              color: selected ? PetColors.text : PetColors.surfaceMuted,
              width: 1.5,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PetTypography.label.copyWith(
              color: selected ? PetColors.text : PetColors.textSecondary,
              fontWeight: selected ? PetTextWeight.heavy : PetTextWeight.medium,
            ),
          ),
        ),
      ),
    );
  }
}

class _PetAgeInputField extends StatelessWidget {
  const _PetAgeInputField({
    required this.controller,
    required this.hintText,
    required this.unitText,
    required this.invalidHint,
    required this.readOnly,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final String hintText;
  final String unitText;
  final String? invalidHint;
  final bool readOnly;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    final invalid = invalidHint != null;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(PetRadius.round),
      borderSide: BorderSide(
        color: invalid ? PetColors.danger : Colors.transparent,
        width: 1.5,
      ),
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(PetRadius.round),
      borderSide: BorderSide(
        color: invalid ? PetColors.danger : PetColors.coral,
        width: 1.5,
      ),
    );

    return TextField(
      key: const ValueKey('pet-age-custom-input'),
      controller: controller,
      readOnly: readOnly,
      keyboardType: const TextInputType.numberWithOptions(
        decimal: false,
        signed: false,
      ),
      textInputAction: TextInputAction.done,
      maxLines: 1,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(3),
      ],
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      style: PetTypography.bodyLarge.copyWith(color: PetColors.text),
      cursorColor: PetColors.coral,
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: PetColors.surfaceMuted,
        hintText: hintText,
        hintStyle: PetTypography.bodyLarge.copyWith(
          color: PetColors.textSecondary,
          fontWeight: PetTextWeight.regular,
        ),
        suffixText: unitText,
        suffixStyle: PetTypography.body.copyWith(
          color: PetColors.textSecondary,
        ),
        errorText: invalidHint,
        errorStyle: PetTypography.caption.copyWith(color: PetColors.danger),
        errorMaxLines: 2,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: PetSpacing.s4,
          vertical: 14,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: focusedBorder,
        disabledBorder: border,
        errorBorder: border,
        focusedErrorBorder: focusedBorder,
      ),
    );
  }
}
