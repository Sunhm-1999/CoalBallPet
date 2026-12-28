import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/camera_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../app/providers/pet_archive_calendar_providers.dart';
import '../app/providers/profile_providers.dart';
import '../data/pet_breed_catalog.dart';
import '../data/pet_sex.dart';
import '../first_use/first_use_messages.dart';
import '../first_use/first_use_models.dart';
import '../first_use/first_use_repository.dart';
import '../home/home_controller_notifier.dart';
import '../home/home_models.dart';
import '../home/home_repository.dart';
import '../network/api_transport_types.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_centered_content.dart';
import '../widgets/pet_chevron.dart';
import '../widgets/pet_gender.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_step_indicator.dart';
import '../widgets/pet_weight_picker.dart';
import '../widgets/profile_birth_picker_widgets.dart';
import '../widgets/profile_shared_widgets.dart';
import '../widgets/profile_weight_picker_widgets.dart';
import '../widgets/task_page_header.dart';
import 'new_user_pet_creation_types.dart';
import 'pet_breed_picker_page.dart';
import 'pet_identity_claim_page.dart';
import 'pet_profile_completion_avatar_step.dart';
import 'pet_photo_capture_page.dart';

/// 极速建档后需要补的五项资料：品种 → 性别 → 生日 → 体重 → 头像。
enum PetProfileCompletionStep { breed, gender, birthday, weight, avatar }

const int petProfileCompletionStepCount = 5;

/// 从欢迎吊牌进入的五步资料完善页。
///
/// 五项都在这一步流程里完成，最后用一次更新写回这只已经创建好的宠物。
class PetProfileCompletionPage extends ConsumerStatefulWidget {
  const PetProfileCompletionPage({required this.pet, super.key});

  final HomePet pet;

  @override
  ConsumerState<PetProfileCompletionPage> createState() =>
      _PetProfileCompletionPageState();
}

class _PetProfileCompletionPageState
    extends ConsumerState<PetProfileCompletionPage> {
  static const double _formMaxWidth = 520;

  PetProfileCompletionStep _step = PetProfileCompletionStep.breed;
  String? _breed;
  PetSex? _sex;
  PetBirthMonth? _birthMonth;
  double? _weightKg;
  Uint8List? _avatarPreview;
  String? _avatarObjectKey;
  HomePet? _completedPet;
  bool _submitting = false;
  bool _pickingPhoto = false;
  bool _closing = false;
  RequestCancellation? _saveCancellation;

  FirstUseMessageCatalog get _messages => ref.read(firstUseMessagesProvider);

  @override
  void initState() {
    super.initState();
    final breed = widget.pet.breed?.trim();
    _breed = breed == null || breed.isEmpty ? null : breed;
    _sex = widget.pet.sex.isKnown ? widget.pet.sex : null;
    _birthMonth = widget.pet.birthDate == null
        ? null
        : PetBirthMonth.fromDateTime(widget.pet.birthDate!);
    _weightKg = widget.pet.weightKg;
    _avatarObjectKey = widget.pet.avatarObjectKey;
  }

  @override
  void dispose() {
    _saveCancellation?.cancel();
    super.dispose();
  }

  bool get _hasAvatar =>
      _avatarPreview != null ||
      (_avatarObjectKey?.trim().isNotEmpty ?? false) ||
      (widget.pet.avatarUrl?.trim().isNotEmpty ?? false);

  String _stepLabel(
    FirstUseMessageCatalog messages, [
    PetProfileCompletionStep? step,
  ]) => switch (step ?? _step) {
    PetProfileCompletionStep.breed => messages.chooseBreedTitle,
    PetProfileCompletionStep.gender => messages.petGenderField,
    PetProfileCompletionStep.birthday => messages.petBirthDateField,
    PetProfileCompletionStep.weight => messages.petWeightField,
    PetProfileCompletionStep.avatar => messages.petAvatarPhotoSemantic,
  };

  void _toast(String message) {
    showFurballToast(context, message: message);
  }

  void _handleBack() {
    if (_completedPet != null) {
      _finishClaim();
      return;
    }
    if (_submitting || _pickingPhoto) return;
    if (_step == PetProfileCompletionStep.breed) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _step = PetProfileCompletionStep.values[_step.index - 1];
    });
  }

  void _advance() {
    if (_submitting || _pickingPhoto || _completedPet != null) return;
    final messages = _messages;
    switch (_step) {
      case PetProfileCompletionStep.breed:
        if (_breed == null || _breed!.isEmpty) {
          _toast(messages.petBreedSelectRequired);
          return;
        }
      case PetProfileCompletionStep.gender:
        if (_sex == null) {
          _toast(messages.selectGenderPrompt);
          return;
        }
      case PetProfileCompletionStep.birthday:
        if (_birthMonth == null) {
          _toast(messages.petProfileCompletionBirthdayRequired);
          return;
        }
      case PetProfileCompletionStep.weight:
        if (_weightKg == null) {
          _toast(messages.petProfileCompletionWeightRequired);
          return;
        }
      case PetProfileCompletionStep.avatar:
        if (!_hasAvatar) {
          _toast(messages.petProfileCompletionAvatarRequired);
          return;
        }
        unawaited(_saveProfile());
        return;
    }
    setState(() {
      _step = PetProfileCompletionStep.values[_step.index + 1];
    });
  }

  void _handleStepSelected(int index) {
    if (_submitting || _completedPet != null) return;
    if (index < 0 || index >= PetProfileCompletionStep.values.length) return;
    final target = PetProfileCompletionStep.values[index];
    if (target.index < _step.index) {
      setState(() => _step = target);
      return;
    }
    if (target.index == _step.index + 1) {
      _advance();
    }
  }

  PetStepIndicator _buildStepIndicator(FirstUseMessageCatalog messages) {
    final stepSemanticLabels = <String>[
      for (final step in PetProfileCompletionStep.values)
        messages.petProfileCompletionStep(
          step.index + 1,
          petProfileCompletionStepCount,
          _stepLabel(messages, step),
        ),
    ];
    return PetStepIndicator(
      keyPrefix: 'pet-profile-completion',
      currentIndex: _step.index,
      stepSemanticLabels: stepSemanticLabels,
      semanticLabel: messages.petProfileCompletionTitle,
      enabled: !_submitting,
      onStepSelected: _handleStepSelected,
    );
  }

  void _applyAvatarPreview(Uint8List photo) {
    setState(() {
      _avatarPreview = photo;
      _avatarObjectKey = null;
    });
  }

  Future<void> _pickAvatarFromAlbum() async {
    if (_submitting || _pickingPhoto) return;
    setState(() => _pickingPhoto = true);
    final messages = _messages;
    Uint8List? photo;
    try {
      photo = await ref.read(petPhotoPickerProvider).pickPhoto(context);
    } on Object {
      if (mounted) _toast(messages.photoSelectionFailed);
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
    if (!mounted || photo == null || photo.isEmpty) return;
    _applyAvatarPreview(photo);
  }

  Future<void> _takeAvatarPhoto() async {
    if (_submitting || _pickingPhoto) return;
    setState(() => _pickingPhoto = true);
    final messages = _messages;
    try {
      final photo = await Navigator.of(context).push<Uint8List>(
        petSlideRoute<Uint8List>(
          pageBuilder: (_) => PetPhotoCapturePage(
            hint: messages.petAvatarPhotoHint,
            language: messages.language,
            keyPrefix: 'pet-completion-avatar-camera',
            confirmLabel: messages.useThisPhoto,
            onConfirm: (captureContext, photo) async {
              Navigator.of(captureContext).pop(photo);
            },
          ),
        ),
      );
      if (!mounted || photo == null || photo.isEmpty) return;
      _applyAvatarPreview(photo);
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  void _finishClaim() {
    if (_closing) return;
    final pet = _completedPet;
    if (pet == null) return;
    _closing = true;
    Navigator.of(context).pop(pet);
  }

  Future<void> _pickBirthMonth() async {
    if (_submitting) return;
    final now = ref.read(appClockProvider)();
    final messages = ref.read(profileMessagesProvider);
    final selected = await showModalBottomSheet<PetBirthMonth>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      barrierColor: PetColors.modalScrim,
      builder: (sheetContext) => ProfileTextScaleScope(
        child: PetBirthMonthSheet(
          initial: _birthMonth,
          now: now,
          safeBottom: MediaQuery.paddingOf(sheetContext).bottom,
          messages: messages,
        ),
      ),
    );
    if (!mounted || selected == null) return;
    setState(() => _birthMonth = selected);
  }

  Future<void> _pickWeight() async {
    if (_submitting) return;
    final messages = ref.read(profileMessagesProvider);
    final selected = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      barrierColor: PetColors.modalScrim,
      builder: (sheetContext) => ProfileTextScaleScope(
        child: PetWeightSheet(
          initial: _weightKg,
          safeBottom: MediaQuery.paddingOf(sheetContext).bottom,
          messages: messages,
        ),
      ),
    );
    if (!mounted || selected == null) return;
    setState(() => _weightKg = selected);
  }

  Future<void> _saveProfile() async {
    if (_submitting) return;
    final messages = _messages;
    final firstUseRepository = ref.read(firstUseRepositoryProvider);
    final homeRepository = ref.read(homeRepositoryProvider);
    if (firstUseRepository == null || homeRepository == null) {
      _toast(
        messages.present(
          const FirstUseFailure(kind: FirstUseFailureKind.unsupportedPlatform),
        ),
      );
      return;
    }
    final breed = _breed?.trim();
    final sex = _sex;
    final birthMonth = _birthMonth;
    final weightKg = _weightKg;
    if (breed == null ||
        breed.isEmpty ||
        sex == null ||
        birthMonth == null ||
        weightKg == null ||
        !_hasAvatar) {
      return;
    }

    _saveCancellation?.cancel();
    final cancellation = RequestCancellation();
    _saveCancellation = cancellation;
    setState(() => _submitting = true);

    var avatarObjectKey = _avatarObjectKey;
    final preview = _avatarPreview;
    if (preview != null && avatarObjectKey == null) {
      final upload = await firstUseRepository.uploadPetPhoto(
        photoData: preview,
        cancellation: cancellation,
      );
      if (!mounted || cancellation.isCancelled) return;
      switch (upload) {
        case FirstUsePetPhotoUploadSucceeded(:final objectKey):
          avatarObjectKey = objectKey;
          _avatarObjectKey = objectKey;
        case FirstUsePetPhotoUploadFailed(:final failure):
          if (failure.kind == FirstUseFailureKind.cancelled) return;
          setState(() => _submitting = false);
          _toast(messages.present(failure));
          return;
      }
    }

    final homeMessages = ref.read(homeMessagesProvider);
    final update = await homeRepository.updatePet(
      pet: widget.pet,
      name: widget.pet.name,
      sex: sex,
      birthDate: birthMonth.firstDayUtc,
      species: widget.pet.species == HomePetSpecies.unknown
          ? null
          : widget.pet.species,
      breed: breed,
      avatarObjectKey: avatarObjectKey,
      cancellation: cancellation,
    );
    if (!mounted || cancellation.isCancelled) return;
    final HomePet updated;
    switch (update) {
      case HomeSucceeded<HomePet>(:final value):
        updated = value;
      case HomeFailed<HomePet>(:final failure):
        if (failure.kind == HomeFailureKind.cancelled) return;
        setState(() => _submitting = false);
        _toast(homeMessages.presentFailure(failure));
        return;
    }

    final HomePet withWeight;
    final weightUpdate = await homeRepository.updatePetWeight(
      petId: updated.petId,
      weightKg: weightKg,
      cancellation: cancellation,
    );
    if (!mounted || cancellation.isCancelled) return;
    switch (weightUpdate) {
      case HomeSucceeded<HomePet>(:final value):
        withWeight = value;
      case HomeFailed<HomePet>(:final failure):
        if (failure.kind == HomeFailureKind.cancelled) return;
        setState(() => _submitting = false);
        _toast(homeMessages.presentFailure(failure));
        return;
    }

    final hasHomePet = ref
        .read(homePageStateProvider)
        .pets
        .any((pet) => pet.petId == withWeight.petId);
    if (hasHomePet) {
      ref.read(homePageStateProvider.notifier).applyUpdatedPet(withWeight);
    } else {
      unawaited(
        ref
            .read(homePageStateProvider.notifier)
            .refresh(preferredPetId: withWeight.petId, force: true),
      );
    }
    final selectedPet = ref.read(profileSelectedPetProvider);
    if (selectedPet?.petId == withWeight.petId) {
      ref
          .read(profileSelectedPetProvider.notifier)
          .set(petDemoProfileFromHomePet(withWeight));
    }
    _saveCancellation = null;
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _completedPet = withWeight;
    });
    unawaited(HapticFeedback.lightImpact());
  }

  @override
  Widget build(BuildContext context) {
    final messages = _messages;
    final safe = MediaQuery.paddingOf(context);
    final completedPet = _completedPet;
    final Widget page;
    if (completedPet != null) {
      page = PetIdentityClaimPage(
        pet: completedPet,
        messages: messages,
        archiveMessages: ref.watch(petArchiveCalendarMessagesProvider),
        today: ref.watch(appClockProvider)(),
        avatarPreview: _avatarPreview,
        onConfirm: _finishClaim,
      );
    } else if (_step == PetProfileCompletionStep.breed) {
      final isCat = widget.pet.species == HomePetSpecies.cat;
      page = PetBreedPickerPage(
        safeTop: safe.top,
        safeBottom: safe.bottom,
        petType: isCat ? PetBreedSpecies.cat.label : PetBreedSpecies.dog.label,
        selectedBreed: _breed ?? '',
        species: widget.pet.species == HomePetSpecies.cat
            ? PetBreedSpecies.cat
            : widget.pet.species == HomePetSpecies.dog
            ? PetBreedSpecies.dog
            : null,
        messages: messages,
        creationWizard: true,
        backSemanticLabel: messages.backSemantic,
        subtitle: messages.petProfileCompletionStep(
          1,
          petProfileCompletionStepCount,
          messages.chooseBreedTitle,
        ),
        belowHeader: _buildStepIndicator(messages),
        onBack: _handleBack,
        onSelected: (species, breed) {
          setState(() => _breed = breed);
        },
        onNext: _advance,
      );
    } else if (_step == PetProfileCompletionStep.avatar) {
      page = PetProfileCompletionAvatarStep(
        safeTop: safe.top,
        safeBottom: safe.bottom,
        messages: messages,
        currentStep: _step.index,
        stepCount: petProfileCompletionStepCount,
        species: widget.pet.species,
        avatarPreview: _avatarPreview,
        avatarUrl: widget.pet.avatarUrl,
        submitting: _submitting,
        pickingPhoto: _pickingPhoto,
        onBack: _handleBack,
        onPickFromAlbum: () => unawaited(_pickAvatarFromAlbum()),
        onTakePhoto: () => unawaited(_takeAvatarPhoto()),
        onDone: _advance,
      );
    } else {
      page = _buildFormStep(context, messages);
    }
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBack();
      },
      child: AnimatedSwitcher(
        duration: reduceMotion ? Duration.zero : PetMotion.normal,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          if (reduceMotion) return child;
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.97, end: 1).animate(curved),
              child: child,
            ),
          );
        },
        child: KeyedSubtree(
          key: ValueKey<String>(
            completedPet != null ? 'pet-identity-claim' : 'pet-profile-form',
          ),
          child: page,
        ),
      ),
    );
  }

  Widget _buildFormStep(BuildContext context, FirstUseMessageCatalog messages) {
    final safe = MediaQuery.paddingOf(context);
    final step = _step;
    final canContinue = switch (step) {
      PetProfileCompletionStep.gender => _sex != null,
      PetProfileCompletionStep.birthday => _birthMonth != null,
      PetProfileCompletionStep.weight => _weightKg != null,
      PetProfileCompletionStep.avatar => false,
      PetProfileCompletionStep.breed => true,
    };

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const RepaintBoundary(child: PetAppBackground()),
          PetCenteredContent(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth < _formMaxWidth
                    ? constraints.maxWidth
                    : _formMaxWidth;
                return Center(
                  child: SizedBox(
                    width: width,
                    height: constraints.maxHeight,
                    child: Column(
                      children: [
                        SizedBox(height: safe.top),
                        TaskPageHeader(
                          title: messages.petProfileCompletionTitle,
                          subtitle: messages.petProfileCompletionStep(
                            step.index + 1,
                            petProfileCompletionStepCount,
                            _stepLabel(messages),
                          ),
                          backSemanticLabel: messages.backSemantic,
                          onBack: _handleBack,
                          horizontalPadding: PetSizes.pageGutter,
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            PetSizes.pageGutter,
                            PetSpacing.s1,
                            PetSizes.pageGutter,
                            PetSpacing.s2,
                          ),
                          child: _buildStepIndicator(messages),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(
                              PetSizes.pageGutter,
                              PetSpacing.s4,
                              PetSizes.pageGutter,
                              PetSpacing.s4,
                            ),
                            child: _buildStepBody(step, messages),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            PetSizes.pageGutter,
                            PetSpacing.s3,
                            PetSizes.pageGutter,
                            PetSpacing.s4 + safe.bottom,
                          ),
                          child: PetPrimaryActionButton(
                            key: const ValueKey('pet-completion-next'),
                            label: messages.nextStepAction,
                            onTap: canContinue && !_submitting
                                ? _advance
                                : null,
                            loading: _submitting,
                            loadingLabel: _submitting
                                ? messages.savingPet
                                : null,
                            height: PetSizes.controlLarge,
                            fontSize: PetTextSize.cardTitle,
                            fontWeight: PetTextWeight.heavy,
                            feedback: PetPressFeedback.none,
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

  Widget _buildStepBody(
    PetProfileCompletionStep step,
    FirstUseMessageCatalog messages,
  ) {
    switch (step) {
      case PetProfileCompletionStep.gender:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(messages.selectGenderPrompt, style: PetTypography.section),
            const SizedBox(height: PetSpacing.s4),
            PetSexSelector(
              selected: _sex,
              language: messages.language,
              keyPrefix: 'pet-completion-sex',
              onSelected: (value) => setState(() => _sex = value),
            ),
          ],
        );
      case PetProfileCompletionStep.birthday:
        final now = ref.read(appClockProvider)();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              ref.read(profileMessagesProvider).birthMonthHint,
              style: PetTypography.section,
            ),
            const SizedBox(height: PetSpacing.s4),
            _PetCompletionPickField(
              key: const ValueKey('pet-completion-birthday'),
              value: _birthMonth == null
                  ? null
                  : petBirthMonthLabel(_birthMonth!, now, messages.language),
              placeholder: ref.read(profileMessagesProvider).birthMonthHint,
              semanticLabel: messages.petBirthDateField,
              onTap: _pickBirthMonth,
            ),
          ],
        );
      case PetProfileCompletionStep.weight:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(messages.petWeightPickerTitle, style: PetTypography.section),
            const SizedBox(height: PetSpacing.s4),
            _PetCompletionPickField(
              key: const ValueKey('pet-completion-weight'),
              value: _weightKg == null ? null : petWeightLabel(_weightKg!),
              placeholder: messages.petWeightUnset,
              semanticLabel: messages.petWeightField,
              onTap: _pickWeight,
            ),
          ],
        );
      case PetProfileCompletionStep.avatar:
      case PetProfileCompletionStep.breed:
        return const SizedBox.shrink();
    }
  }
}

class _PetCompletionPickField extends StatelessWidget {
  const _PetCompletionPickField({
    required this.value,
    required this.placeholder,
    required this.semanticLabel,
    required this.onTap,
    super.key,
  });

  final String? value;
  final String placeholder;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null;
    return PetPressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
      borderRadius: PetRadius.sm,
      feedback: PetPressFeedback.none,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s4),
          decoration: BoxDecoration(
            color: PetColors.surface,
            borderRadius: BorderRadius.circular(PetRadius.sm),
            border: Border.all(color: PetColors.surfaceBorder),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  hasValue ? value! : placeholder,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PetTypography.bodyLarge.copyWith(
                    color: hasValue ? PetColors.text : PetColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(
                width: PetSizes.touchTarget,
                height: PetSizes.touchTarget,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: PetChevron(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
