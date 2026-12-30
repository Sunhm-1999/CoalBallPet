import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../app/providers/pet_archive_calendar_providers.dart';
import '../app/providers/profile_providers.dart';
import '../avatar/avatar_editor_models.dart';
import '../avatar/avatar_setting_flow.dart';
import '../data/pet_breed_catalog.dart';
import '../data/pet_sex.dart';
import '../first_use/first_use_messages.dart';
import '../first_use/first_use_repository.dart';
import '../first_use/pet_profile_completion_messages.dart';
import '../home/home_controller_notifier.dart';
import '../home/home_models.dart';
import '../home/home_repository.dart';
import '../network/api_transport_types.dart';
import '../theme/pet_profile_completion_tokens.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_birth_date_picker.dart';
import '../widgets/pet_centered_content.dart';
import '../widgets/pet_gender.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_step_indicator.dart';
import '../widgets/pet_weight_picker.dart';
import '../widgets/pet_weight_wheel.dart';
import '../widgets/task_page_header.dart';
import 'pet_breed_picker_page.dart';
import 'pet_identity_claim_page.dart';
import 'pet_profile_completion_avatar_picker.dart';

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
  late DateTime _birthDate;
  double? _weightKg;
  Uint8List? _avatarPreview;
  String? _avatarObjectKey;
  HomePet? _completedPet;
  bool _submitting = false;
  bool _pickingPhoto = false;
  bool _closing = false;
  RequestCancellation? _saveCancellation;

  FirstUseMessageCatalog get _messages => ref.read(firstUseMessagesProvider);

  static DateTime _defaultBirthDate(DateTime today) {
    final year = today.year - 1;
    final maxDay = DateTime(year, today.month + 1, 0).day;
    final day = today.day <= maxDay ? today.day : maxDay;
    return DateTime.utc(year, today.month, day);
  }

  static DateTime _normalizeBirthDate(DateTime value, DateTime today) {
    final minimumYear = today.year - PetBirthDatePickerVisuals.maximumAgeYears;
    final year = value.year.clamp(minimumYear, today.year);
    final monthLimit = year == today.year ? today.month : 12;
    final month = value.month.clamp(1, monthLimit);
    final dayLimit = year == today.year && month == today.month
        ? today.day
        : DateTime(year, month + 1, 0).day;
    final day = value.day.clamp(1, dayLimit);
    return DateTime.utc(year, month, day);
  }

  @override
  void initState() {
    super.initState();
    final breed = widget.pet.breed?.trim();
    _breed = breed == null || breed.isEmpty ? null : breed;
    _sex = widget.pet.sex.isKnown ? widget.pet.sex : null;
    final today = ref.read(appClockProvider)();
    final existingBirthDate = widget.pet.birthDate;
    _birthDate = existingBirthDate == null
        ? _defaultBirthDate(today)
        : _normalizeBirthDate(existingBirthDate, today);
    // 体重步骤现在是页内滚轮：滚轮上停着的档位就是当前值，因此首次进入时
    // 取已有体重（旧数据按 0.5 kg 档位归整），没有则停在共享默认档 5.0 kg。
    _weightKg = petWeightOptionValue(
      petWeightOptionIndex(widget.pet.weightKg ?? petWeightDefaultKg),
    );
    _avatarObjectKey = widget.pet.avatarObjectKey;
  }

  @override
  void dispose() {
    _saveCancellation?.cancel();
    super.dispose();
  }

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
        break;
      case PetProfileCompletionStep.weight:
        if (_weightKg == null) {
          _toast(messages.petProfileCompletionWeightRequired);
          return;
        }
      case PetProfileCompletionStep.avatar:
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
    await _pickAvatar(AvatarPhotoSource.album);
  }

  Future<void> _takeAvatarPhoto() async {
    await _pickAvatar(AvatarPhotoSource.camera);
  }

  Future<void> _pickAvatar(AvatarPhotoSource source) async {
    if (_submitting || _pickingPhoto) return;
    setState(() => _pickingPhoto = true);
    final messages = _messages;
    try {
      final photo = await showAvatarSettingFlow(
        context: context,
        ref: ref,
        shape: AvatarEditorShape.roundedSquare,
        source: source,
        cameraHint: messages.petAvatarPhotoHint,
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
    final weightKg = _weightKg;
    if (breed == null || breed.isEmpty || sex == null || weightKg == null) {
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
      birthDate: _birthDate,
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
    // 「保存体重」的 `pet` 回包可能不带本次刚保存的头像：以带新头像的
    // 资料更新回包为底，把体重写回后的最新值叠上去，再补齐头像字段。
    final savedPet = withWeight.withAvatarFallbackFrom(updated);
    if (hasHomePet) {
      ref.read(homePageStateProvider.notifier).applyUpdatedPet(savedPet);
    } else {
      unawaited(
        ref
            .read(homePageStateProvider.notifier)
            .refresh(preferredPetId: savedPet.petId, force: true),
      );
    }
    final selectedPet = ref.read(profileSelectedPetProvider);
    if (selectedPet?.petId == savedPet.petId) {
      ref
          .read(profileSelectedPetProvider.notifier)
          .set(petDemoProfileFromHomePet(savedPet));
    }
    // 写接口都不带头像地址时，再向宠物列表（权威来源）补拉一次最新头像，
    // 成功后同步结果页与首页状态；不阻塞成功页展示。
    if ((savedPet.avatarUrl?.trim().isNotEmpty ?? false) == false) {
      unawaited(_refreshSavedPetAvatar(savedPet));
    }
    _saveCancellation = null;
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _completedPet = savedPet;
    });
    unawaited(HapticFeedback.lightImpact());
  }

  /// 保存成功后补拉一次权威宠物列表，把服务端最新头像写回结果页与首页状态。
  ///
  /// 写接口（更新资料 / 保存体重）的 `pet` 回包没带 `avatarUrl` 时，宠物列表
  /// 仍可能带最新签名地址；这里非阻塞补拉，避免用户已经保存了头像、页面却一直
  /// 展示本地默认头像。使用 ProviderContainer 是因为用户可能已经点「好的」
  /// 关闭本页，首页状态仍需要被更新。
  Future<void> _refreshSavedPetAvatar(HomePet saved) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final repository = container.read(homeRepositoryProvider);
    if (repository == null) return;
    final result = await repository.getPets();
    final latest = switch (result) {
      HomeSucceeded<List<HomePet>>(:final value) =>
        value.where((pet) => pet.petId == saved.petId).firstOrNull,
      HomeFailed<List<HomePet>>() => null,
    };
    if (latest == null) return;
    final merged = latest.withAvatarFallbackFrom(saved);
    if ((merged.avatarUrl?.trim().isNotEmpty ?? false) == false) return;
    final homeState = container.read(homePageStateProvider);
    if (homeState.pets.any((pet) => pet.petId == merged.petId)) {
      container.read(homePageStateProvider.notifier).applyUpdatedPet(merged);
    }
    final selected = container.read(profileSelectedPetProvider);
    if (selected?.petId == merged.petId) {
      container
          .read(profileSelectedPetProvider.notifier)
          .set(petDemoProfileFromHomePet(merged));
    }
    if (!mounted) return;
    final completed = _completedPet;
    if (completed?.petId == merged.petId) {
      setState(() => _completedPet = merged.withAvatarFallbackFrom(completed!));
    }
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
    final isLast = step == PetProfileCompletionStep.avatar;
    final canContinue = switch (step) {
      PetProfileCompletionStep.gender => _sex != null,
      PetProfileCompletionStep.birthday => true,
      PetProfileCompletionStep.weight => _weightKg != null,
      PetProfileCompletionStep.avatar => true,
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
                            label: isLast
                                ? messages.petProfileCompletionFinishAction
                                : messages.nextStepAction,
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
        final profileMessages = ref.read(profileMessagesProvider);
        return PetBirthDatePicker(
          key: const ValueKey('pet-completion-birthday'),
          title: messages.petBirthDatePickerTitle,
          initialDate: _birthDate,
          today: now,
          minimumYear: now.year - PetBirthDatePickerVisuals.maximumAgeYears,
          yearLabel: profileMessages.birthYearWheelLabel,
          monthLabel: profileMessages.birthMonthWheelLabel,
          dayLabel: messages.petBirthDayWheelLabel,
          enabled: !_submitting,
          onChanged: (value) {
            setState(() {
              _birthDate = DateTime.utc(value.year, value.month, value.day);
            });
          },
        );
      case PetProfileCompletionStep.weight:
        return PetWeightPicker(
          key: const ValueKey('pet-completion-weight'),
          title: messages.petWeightPickerTitle,
          initialKg: _weightKg,
          enabled: !_submitting,
          onChanged: (value) {
            setState(() => _weightKg = value);
          },
        );
      case PetProfileCompletionStep.avatar:
        return PetProfileCompletionAvatarPicker(
          messages: messages,
          species: widget.pet.species,
          breed: _breed,
          avatarPreview: _avatarPreview,
          avatarUrl: widget.pet.avatarUrl,
          enabled: !_submitting && !_pickingPhoto,
          onPickFromAlbum: () => unawaited(_pickAvatarFromAlbum()),
          onTakePhoto: () => unawaited(_takeAvatarPhoto()),
        );
      case PetProfileCompletionStep.breed:
        return const SizedBox.shrink();
    }
  }
}
