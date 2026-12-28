import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../avatar/avatar_editor_models.dart';
import '../avatar/avatar_setting_flow.dart';
import '../data/pet_breed_catalog.dart';
import '../data/pet_demo_data.dart';
import '../data/pet_sex.dart';
import '../first_use/first_use_models.dart';
import '../first_use/first_use_repository.dart';
import '../home/home_models.dart';
import '../home/home_repository.dart';
import '../network/api_transport_types.dart';
import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_chevron.dart';
import '../widgets/pet_gender.dart';
import '../widgets/pet_name_field.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/profile_birth_picker_widgets.dart';
import '../widgets/profile_pet_editor_widgets.dart';
import '../widgets/profile_pet_widgets.dart';
import '../widgets/profile_shared_widgets.dart';
import '../widgets/profile_utility_widgets.dart';

import '../theme/pet_typography.dart';

/// 毛球小屋宠物卡齿轮进入的「宠物设置」独立页。
///
/// 不再复用「我的」整套 `ProfilePage`（其内部 surface/底部导航与 Tab 路由
/// 交织容易在返回时与毛球小屋混淆）；本页是独立路由叶子页：顶栏返回即 pop
/// 回首页宠物卡，保存成功同样 pop，天然一步回到毛球小屋。表单/背景选择/
/// 保存链路与「我的-宠物详情」保持一致（保存仍写服务端宠物资料，背景为本地偏好）。
class PetSettingsPage extends ConsumerStatefulWidget {
  const PetSettingsPage({required this.pet, this.onPetUpdated, super.key});

  /// 当前要设置的宠物（首页正在展示的那只）。
  final HomePet pet;

  /// 保存成功后的回调（首页用它把更新后的宠物写回本地数据）。
  final ValueChanged<HomePet>? onPetUpdated;

  @override
  ConsumerState<PetSettingsPage> createState() => _PetSettingsPageState();
}

class _PetSettingsPageState extends ConsumerState<PetSettingsPage> {
  late final TextEditingController _nameController;
  PetSex? _sex;
  PetBirthMonth? _birthMonth;
  bool _submitting = false;
  RequestCancellation? _saveCancellation;
  Uint8List? _avatarPreviewBytes;
  String? _avatarObjectKey;
  bool _pickingAvatar = false;

  HomePet get _pet => widget.pet;

  bool get _readOnly => _pet.relationship == HomePetRelationship.caregiver;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: _pet.name);
    _sex = _pet.sex.isKnown ? _pet.sex : null;
    _birthMonth = _pet.birthDate == null
        ? null
        : PetBirthMonth.fromDateTime(_pet.birthDate!);
  }

  @override
  void dispose() {
    _saveCancellation?.cancel();
    _nameController.dispose();
    super.dispose();
  }

  String _speciesLabel(HomePet pet, ProfileMessageCatalog messages) {
    final breed = pet.breed?.trim();
    // 品种按**目录里的规范名**展示（目录项改名后老数据仍显示规范名，与详情页同一口径）。
    if (breed != null && breed.isNotEmpty) return petBreedCanonicalName(breed);
    return switch (pet.species) {
      HomePetSpecies.cat => messages.speciesCatLabel,
      HomePetSpecies.dog => messages.speciesDogLabel,
      // 物种未确权（存量数据）：服务端只是**按犬兜底出片**，不代表这就是狗
      // （核对单 §三.1），所以这里不冒充犬、也不冒充猫，走中性的「宠物」。
      HomePetSpecies.unknown => messages.speciesPetLabel,
    };
  }

  PetDemoProfile _profileOf(HomePet pet, ProfileMessageCatalog messages) {
    final age = pet.ageYears == null
        ? messages.ageUnknownLabel
        : messages.ageYearsLabel(pet.ageYears!);
    final avatar = pet.species == HomePetSpecies.cat
        ? PetAssets.petCat
        : PetAssets.petSamoyed;
    return PetDemoProfile(
      petId: pet.petId,
      name: pet.name,
      meta: '${_speciesLabel(pet, messages)} · $age',
      image: avatar,
      networkImageUrl: pet.avatarUrl?.trim(),
      companionDays: 0,
      weight: 0,
      waterCount: 0,
      waterTotal: '0 ml',
      mealCount: 0,
      mealTotal: '0 g',
      activityMinutes: 0,
      sex: pet.sex,
      sharedByDisplayName: pet.sharedByDisplayName,
    );
  }

  void _toast(String message) {
    showFurballToast(context, message: message);
  }

  Future<void> _chooseBirthMonth() async {
    final selected = await showModalBottomSheet<PetBirthMonth>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x3B0F172A),
      builder: (sheetContext) => ProfileTextScaleScope(
        child: PetBirthMonthSheet(
          initial: _birthMonth,
          now: DateTime.now(),
          safeBottom: MediaQuery.paddingOf(sheetContext).bottom,
          messages: ref.read(profileMessagesProvider),
        ),
      ),
    );
    if (!mounted || selected == null) return;
    setState(() => _birthMonth = selected);
  }

  Future<void> _pickAvatar() async {
    if (_readOnly || _submitting || _pickingAvatar || !mounted) return;
    _pickingAvatar = true;
    try {
      final bytes = await showAvatarSettingFlow(
        context: context,
        ref: ref,
        shape: AvatarEditorShape.roundedSquare,
        cameraHint: ref.read(firstUseMessagesProvider).petAvatarPhotoHint,
      );
      if (!mounted || bytes == null || bytes.isEmpty) return;
      setState(() {
        _avatarPreviewBytes = bytes;
        _avatarObjectKey = null;
      });
    } finally {
      if (mounted) {
        setState(() => _pickingAvatar = false);
      }
    }
  }

  Future<void> _save() async {
    if (_readOnly || _submitting) return;
    final messages = ref.read(homeMessagesProvider);
    final name = _nameController.text.trim();
    final sex = _sex;
    final birthMonth = _birthMonth;
    final repository = ref.read(homeRepositoryProvider);
    // 昵称先按服务端同一口径判空（去首尾空白）：一个空格过去能通过这里的
    // `name.isEmpty`，到服务端却被 trim 成空串并按 `USER_REQUEST_FIELD_INVALID`
    // 拒绝，用户只能看到与事实无关的「请求参数异常，请稍后重试」。
    if (name.isEmpty) {
      _toast(ref.read(profileMessagesProvider).petNameRequired);
      return;
    }
    // 昵称超长（> 12 字）：输入框不截断，这里拦住并提示重填，不下发更新请求。
    // 服务端的同一上限（`petNameMaxRunes`）不可达时才该报字段错误，客户端
    // 提前拦下就不会把它降级成上面那句通用提示。
    if (petNameTooLong(name)) {
      _toast(ref.read(profileMessagesProvider).petNameTooLong);
      return;
    }
    // 命中内容安全词库：提示重填，不下发更新请求（避免创建后用改名绕过）。
    if (petNameContainsSensitive(name)) {
      _toast(ref.read(profileMessagesProvider).petNameSensitive);
      return;
    }
    if (repository == null) {
      _toast(
        messages.presentFailure(
          const HomeFailure(kind: HomeFailureKind.unsupportedPlatform),
        ),
      );
      return;
    }
    if (name.isEmpty || sex == null || birthMonth == null) {
      _toast(ref.read(profileMessagesProvider).completePetProfileHint);
      return;
    }
    FocusScope.of(context).unfocus();
    _saveCancellation?.cancel();
    final cancellation = RequestCancellation();
    _saveCancellation = cancellation;
    setState(() => _submitting = true);
    var avatarObjectKey = _avatarObjectKey;
    final pendingAvatar = _avatarPreviewBytes;
    if (pendingAvatar != null &&
        pendingAvatar.isNotEmpty &&
        avatarObjectKey == null) {
      final firstUseRepository = ref.read(firstUseRepositoryProvider);
      final firstUseMessages = ref.read(firstUseMessagesProvider);
      if (firstUseRepository == null) {
        setState(() => _submitting = false);
        _toast(
          firstUseMessages.present(
            const FirstUseFailure(
              kind: FirstUseFailureKind.unsupportedPlatform,
            ),
          ),
        );
        return;
      }
      final upload = await firstUseRepository.uploadPetPhoto(
        photoData: pendingAvatar,
        cancellation: cancellation,
      );
      if (!mounted || cancellation.isCancelled) return;
      switch (upload) {
        case FirstUsePetPhotoUploadSucceeded(:final objectKey):
          avatarObjectKey = objectKey;
          setState(() => _avatarObjectKey = objectKey);
        case FirstUsePetPhotoUploadFailed(:final failure):
          setState(() => _submitting = false);
          if (failure.kind == FirstUseFailureKind.cancelled) return;
          _toast(firstUseMessages.present(failure));
          return;
      }
    }
    final result = await repository.updatePet(
      pet: _pet,
      name: name,
      sex: sex,
      birthDate: birthMonth.firstDayUtc,
      avatarObjectKey: avatarObjectKey,
      cancellation: cancellation,
    );
    if (!mounted || cancellation.isCancelled) return;
    setState(() => _submitting = false);
    switch (result) {
      case HomeSucceeded<HomePet>(:final value):
        unawaited(
          ref.read(petAvatarThumbRepositoryProvider).evictPet(value.petId),
        );
        widget.onPetUpdated?.call(value);
        // 保存成功直接返回上一层：档案页已更新即确认，不再 pop 后弹 toast。
        Navigator.of(context).pop();
      case HomeFailed<HomePet>(:final failure):
        if (failure.kind == HomeFailureKind.cancelled) return;
        if (failure.kind == HomeFailureKind.unauthenticated) return;
        _toast(messages.presentFailure(failure));
    }
  }

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final pet = _pet;
    final messages = ref.watch(profileMessagesProvider);
    final profilePet = _profileOf(pet, messages);
    // 品种行与「物种 · 年龄」meta 同一口径：目录项改名后老数据显示规范名。
    final storedBreed = pet.breed?.trim();
    final breed = storedBreed == null || storedBreed.isEmpty
        ? storedBreed
        : petBreedCanonicalName(storedBreed);
    final petAvatar = ProfilePetAvatar(
      key: const ValueKey('pet-settings-avatar'),
      image: profilePortraitFor(profilePet),
      networkImageUrl: _avatarPreviewBytes == null
          ? profilePet.networkImageUrl
          : null,
      imageBytes: _readOnly ? null : _avatarPreviewBytes,
      sex: _sex ?? PetSex.unknown,
      size: 92,
      radius: 28,
      badgeSize: 24,
      badgeOffset: -3,
      language: messages.language,
      showEditBadge: !_readOnly,
    );
    final utilityPage = ProfileUtilityPage(
      title: _readOnly
          ? messages.petProfileTitle(pet.name)
          : messages.petSettingsTitle,
      safeTop: safeTop,
      safeBottom: safeBottom,
      onBack: () => Navigator.of(context).maybePop(),
      topInset: 6,
      titleFontSize: PetType.pageTitle,
      // 页脚已只剩「保存修改」一颗（2026-10-30 用户口径：「删除详情页下面的分享
      // 宠物的按钮」）：内容高 75（52 + 上 10 / 下 12 + 1dp 描边），safeBottom 由
      // `ProfileUtilityPage` 另行追加。原来的 129 是含分享按钮时的旧高度。
      footerHeight: _readOnly ? 0 : 75,
      footer: _readOnly
          ? null
          : PetProfileSaveFooter(
              safeBottom: safeBottom,
              submitting: _submitting,
              messages: messages,
              onSave: _save,
            ),
      child: Column(
        children: [
          const SizedBox(height: 6),
          if (_readOnly)
            petAvatar
          else
            PetPressable(
              key: const ValueKey('pet-settings-avatar-entry'),
              onTap: _submitting || _pickingAvatar ? null : _pickAvatar,
              semanticLabel: messages.changeAvatarSemantic,
              borderRadius: 28,
              clip: false,
              child: petAvatar,
            ),
          if (_readOnly) ...[
            const SizedBox(height: 16),
            Container(
              key: const ValueKey('pet-settings-shared-notice'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFFEDF6F2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                messages.sharedPetNotice(
                  pet.sharedByDisplayName ?? messages.familyMemberFallback,
                ),
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: Color(0xFF5F8276),
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Container(
            key: const ValueKey('pet-settings-fields'),
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFFFDFFFE),
              border: Border.all(color: const Color(0xFFE5E7EB)),
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x090F172A),
                  offset: Offset(0, 8),
                  blurRadius: 18,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PetDetailFieldLabel(messages.nicknameLabel),
                const SizedBox(height: 6),
                SizedBox(
                  height: 51,
                  child: TextField(
                    key: const ValueKey('pet-settings-name'),
                    controller: _nameController,
                    readOnly: _readOnly,
                    maxLength: petNameMaxLength,
                    // 超长不静默截断：内容留在框里并弹提示，保存时由 [_save] 的
                    // `petNameTooLong` 校验拦住（四处昵称输入框同一口径）。
                    maxLengthEnforcement: MaxLengthEnforcement.none,
                    inputFormatters: [
                      PetNameInputFormatter(
                        onOverflow: () => _toast(messages.petNameTooLong),
                      ),
                    ],
                    maxLines: 1,
                    textAlignVertical: TextAlignVertical.center,
                    style: const TextStyle(
                      fontSize: PetTextSize.bodyLarge,
                      height: PetTextHeight.body,
                    ),
                    decoration: petDetailInputDecoration(readOnly: _readOnly),
                  ),
                ),
                const SizedBox(height: 15),
                PetDetailFieldLabel(messages.genderLabel),
                const SizedBox(height: 6),
                IgnorePointer(
                  ignoring: _readOnly,
                  child: PetSexSelector(
                    selected: _sex,
                    onSelected: (value) => setState(() => _sex = value),
                    keyPrefix: 'pet-settings-sex',
                    language: messages.language,
                  ),
                ),
                const SizedBox(height: 15),
                PetDetailFieldLabel(messages.birthDateLabel),
                const SizedBox(height: 6),
                PetPressable(
                  onTap: _readOnly ? null : _chooseBirthMonth,
                  semanticLabel: messages.selectBirthMonthLabel,
                  borderRadius: 15,
                  // 表单控件不做按下位移（用户口径 2026-09-23：点出生日期时整块往下
                  // 陷一下、底线还被裁掉）。它和同栏的昵称/品种一样原地不动，点开的是
                  // 年月选择弹层，弹层本身就是反馈。
                  feedback: PetPressFeedback.none,
                  child: Container(
                    key: const ValueKey('pet-settings-birth-date'),
                    height: 51,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: _readOnly ? const Color(0xFFF3F4F6) : Colors.white,
                      border: Border.all(
                        color: _readOnly
                            ? Colors.transparent
                            : const Color(0xFFE5E7EB),
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _birthMonth == null
                                ? messages.birthMonthHint
                                : messages.birthMonthValue(
                                    _birthMonth!.year,
                                    _birthMonth!.month,
                                  ),
                            key: const ValueKey('pet-settings-birth-label'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              color: _birthMonth == null
                                  ? const Color(0xFF4B5563)
                                  : const Color(0xFF111827),
                              fontSize: PetTextSize.bodyLarge,
                            ),
                          ),
                        ),
                        // 行尾箭头是共享的 [PetChevron]（原来是本文件私有的
                        // `ProfilePetChevronPainter`，已随本轮收敛并入共享件）。
                        const SizedBox.square(
                          dimension: 16,
                          child: PetChevron(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                PetDetailFieldLabel(messages.breedLabel),
                const SizedBox(height: 6),
                Container(
                  key: const ValueKey('pet-settings-breed'),
                  height: 51,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    breed == null || breed.isEmpty
                        ? messages.notFilledLabel
                        : breed,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: Color(0xFF4B5563),
                      fontSize: PetTextSize.bodyLarge,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          const Positioned.fill(
            child: RepaintBoundary(child: PetAppBackground()),
          ),
          utilityPage,
        ],
      ),
    );
  }
}
