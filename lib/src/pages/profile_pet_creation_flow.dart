import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../camera/pet_camera_capture.dart';
import '../data/pet_breed_catalog.dart';
import '../data/pet_sex.dart';
import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/back_arrow.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_chevron.dart';
import '../widgets/pet_create_hero.dart';
import '../widgets/pet_gender.dart';
import '../widgets/pet_name_field.dart';
import '../widgets/pet_photo_avatar.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/prototype_dialog_close_button.dart';
import 'profile_pet_creation_controller_notifier.dart';

import '../theme/pet_typography.dart';

class ProfilePetCreationFlow extends ConsumerStatefulWidget {
  const ProfilePetCreationFlow({
    super.key,
    required this.onClose,
    required this.onSaved,
  });

  final VoidCallback onClose;
  final void Function(String name, String breed, PetSex sex) onSaved;

  @override
  ConsumerState<ProfilePetCreationFlow> createState() =>
      ProfilePetCreationFlowState();
}

class ProfilePetCreationFlowState
    extends ConsumerState<ProfilePetCreationFlow> {
  /// 建档表单里预填的宠物名（用户可直接改，按当前语言给默认值）。
  late final TextEditingController _name;

  bool _profileAssetsScheduled = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(
      text: ref.read(profileMessagesProvider).defaultPetName,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_profileAssetsScheduled) return;
    _profileAssetsScheduled = true;
    final placeholderAsset =
        petBreedAvatarAssetFor(_recognizedBreed, '狗狗') ??
        PetAssets.breedDogGeneric;
    for (final (asset, width) in <(String, int)>[
      // 立绘素材 300×300：与展示侧（`PetCreateHero` 的 asset 分支）统一到
      // 300 档，预热 key 才对得上（原先预热 384、展示侧 384 也解出 300×300，
      // 两份 key 互不命中，等于白解码，§6 P2-6）。
      (PetAssets.homeSamoyedIdle, 300),
      (placeholderAsset, PetCreateAvatarStyle.decodeWidth),
      (PetAssets.deviceFeeder, 144),
      (PetAssets.deviceLitter, 144),
      (PetAssets.deviceCollar, 144),
      (PetAssets.deviceWater, 144),
      (PetAssets.deviceCamera, 144),
    ]) {
      unawaited(
        precacheImage(
          ResizeImage.resizeIfNeeded(width, null, AssetImage(asset)),
          context,
        ),
      );
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(profilePetCreationStateProvider);
    final messages = ref.watch(profileMessagesProvider);
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final inCameraStage =
        state.stage == ProfilePetCreationStage.camera ||
        state.stage == ProfilePetCreationStage.captured ||
        state.stage == ProfilePetCreationStage.recognizing;
    if (inCameraStage) {
      final controller = ref.read(profilePetCreationStateProvider.notifier);
      return PetCameraCaptureView(
        language: messages.language,
        hint: messages.photoCaptureHint,
        keyPrefix: 'profile-pet-camera',
        capturedPhoto: state.capturedPhoto,
        onCameraPhotoCaptured: controller.capturePhoto,
        onAlbumPhotoPicked: controller.capturePhoto,
        onRetake: controller.retakePhoto,
        onConfirm: () => unawaited(
          controller.recognize(
            reduceMotion: MediaQuery.disableAnimationsOf(context),
          ),
        ),
        confirmLabel: messages.usePhotoLabel,
        recognizing: state.stage == ProfilePetCreationStage.recognizing,
        recognizingTitle: messages.recognizingTitle,
        recognizingSubtitle: messages.recognizingCopy,
        onCancelRecognition: controller.backToCaptured,
        onClose: widget.onClose,
      );
    }
    return Material(
      color: Colors.transparent,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: SizedBox.expand(
            child: _profile(state, safeTop, safeBottom, messages),
          ),
        ),
      ),
    );
  }

  Widget _profile(
    ProfilePetCreationState state,
    double safeTop,
    double safeBottom,
    ProfileMessageCatalog messages,
  ) {
    // 2026-11-17 吸底适配复核：本浮层由 `showGeneralDialog`（RawDialogRoute）
    // 打开，路由不随键盘收放、也没有 Scaffold，昵称输入时「保存」会整条落到键盘
    // 下面。底栏按 `viewInsets` 顶到键盘上方，滚动区底部同步让出同一段高度。
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      key: const ValueKey('profile-pet-create-sheet'),
      child: Stack(
        children: [
          const Positioned.fill(child: PetAppBackground()),
          Positioned(
            top: safeTop + 76,
            left: 0,
            right: 0,
            bottom: 78 + safeBottom + keyboardInset,
            child: ClipRect(
              child: SingleChildScrollView(
                key: const ValueKey('profile-pet-profile-scroll'),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ProfilePetCreateHero(messages: messages),
                    const SizedBox(height: 18),
                    _ProfilePetForm(
                      name: _name,
                      sex: state.sex,
                      sexHasError: state.sexHasError,
                      messages: messages,
                      // 用户拍摄 / 识别所用的那张照片：挂在「基础资料」卡标题右侧
                      // （用户口径 2026-11-06，与新建档页同一份口径）。
                      photoBytes: state.capturedPhoto,
                      onSexSelected: ref
                          .read(profilePetCreationStateProvider.notifier)
                          .setSex,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: safeTop,
            left: 0,
            right: 0,
            child: SizedBox(
              key: const ValueKey('profile-pet-profile-header'),
              // 2026-11-17 用户口径（逐字）：「所有的标题和顶部的间距应该是一样的」
              // ——本页标题原先在 76dp 页头里再让出 8dp（标题中心高 4dp）。改为
              // 页头内垂直居中，与其它二级页标题同一条中线。
              height: PetSizes.pageHeaderHeight,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Center(
                      child: Text(
                        messages.createPetProfileTitle,
                        key: const ValueKey('profile-pet-profile-title'),
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.pageTitle,
                          height: PetTextHeight.body,
                          fontWeight: PetTextWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    // 返回键与标题同一条中线：76dp 页头内 42dp 圆钮居中。
                    top: (PetSizes.pageHeaderHeight - 42) / 2,
                    left: 20,
                    child: GestureDetector(
                      key: const ValueKey('profile-pet-profile-back'),
                      behavior: HitTestBehavior.opaque,
                      onTap: ref
                          .read(profilePetCreationStateProvider.notifier)
                          .backToCaptured,
                      // 返回键自带整枚面片（`BackArrowIcon`：奶白圆面 + 白边 +
                      // 深墨细箭头 + 暖影），此处不再画白底 / 白描边 / 落影。
                      child: const SizedBox.square(
                        dimension: 42,
                        child: BackArrowIcon(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: keyboardInset,
            child: Container(
              key: const ValueKey('profile-pet-save-footer'),
              height: 78 + safeBottom,
              padding: EdgeInsets.fromLTRB(20, 12, 20, 14 + safeBottom),
              // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，
              // 用户口径 2026-10-15）。几何沿用原值（可见高 52、字号 15、字重
              // w900、铺满页脚内容宽；原 17dp 圆角并入规范的
              // [PetRadius.control]）。原来那圈落影与裸 `GestureDetector` 的
              // 无按压缩放手感分别由面片自带的三层落影与 `feedback: none` 保留。
              child: PetPrimaryActionButton(
                key: const ValueKey('profile-pet-save'),
                label: messages.savePetProfileLabel,
                onTap: () {
                  final currentState = ref.read(
                    profilePetCreationStateProvider,
                  );
                  final name = _name.text.trim();
                  final sex = currentState.sex;
                  if (name.isEmpty || sex == null) {
                    ref
                        .read(profilePetCreationStateProvider.notifier)
                        .setSexError();
                    return;
                  }
                  // 昵称超长（> 12 字）：输入框不截断，保存这一步拦住并提示重填。
                  if (petNameTooLong(name)) {
                    showFurballToast(context, message: messages.petNameTooLong);
                    return;
                  }
                  // 命中内容安全词库：提示重填，不进建档链路（审核实测项）。
                  if (petNameContainsSensitive(name)) {
                    showFurballToast(
                      context,
                      message: messages.petNameSensitive,
                    );
                    return;
                  }
                  widget.onSaved(name, '萨摩耶', sex);
                },
                height: 52,
                fontSize: PetTextSize.cardTitle,
                fontWeight: PetTextWeight.heavy,
                semanticLabel: messages.savePetProfileLabel,
                feedback: PetPressFeedback.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfilePetCreateHero extends StatelessWidget {
  const _ProfilePetCreateHero({required this.messages});

  final ProfileMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return PetCreateHero(
      heroKey: const ValueKey('profile-pet-create-hero'),
      identityKey: const ValueKey('profile-pet-hero-identity'),
      // 身份块那行小标题（「物种与品种」）按用户口径 2026-11-05 下线（与新建档页同一份
      // 口径：创建宠物档案页不要那行字），本页**不传** [PetCreateHero.identityLabel]。
      // 品种是**落库值**（`萨摩耶`），展示走品种目录的英文名（缺失时回落中文）。
      identityValue: petBreedDisplayName(_recognizedBreed, messages.language),
      // 图标与创建档案页同一份口径：按品种取头像（这条链路只识别狗）。
      identityLeadingIcon: petBreedAvatarAssetFor(_recognizedBreed, '狗狗'),
      identityBadge: messages.identityBadge,
      language: messages.language,
    );
  }
}

/// 建档识别链路当前固定的品种**值**（落库口径，不随语言改变）。
const _recognizedBreed = '萨摩耶';

class _ProfilePetForm extends StatelessWidget {
  const _ProfilePetForm({
    required this.name,
    required this.sex,
    required this.sexHasError,
    required this.messages,
    required this.photoBytes,
    required this.onSexSelected,
  });

  final TextEditingController name;
  final PetSex? sex;
  final bool sexHasError;
  final ProfileMessageCatalog messages;

  /// 用户拍 / 选并用来识别的那张照片（`null` = 没有 → 头像画宠物图兜底）：
  /// 「基础资料」卡标题右侧那枚头像用它渲染（用户口径 2026-11-06）。
  final Uint8List? photoBytes;

  final ValueChanged<PetSex> onSexSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('profile-pet-form-section'),
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xEBFFFFFF),
        border: Border.all(color: const Color(0xF2EDE1D9)),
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
          // 卡头：标题在左、**宠物头像在右**（用户口径 2026-11-06「创建宠物时候的那个
          // 头像也没了，头像放在下面的基础资料里」，与新建档页同一份口径）。字段几何
          // （标签 + 51dp 行）一字未动。
          Row(
            children: [
              Expanded(
                child: Text(
                  messages.basicInfoTitle,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.bodyLarge,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: PetSpacing.s3),
              PetPhotoAvatar(
                photoBytes: photoBytes,
                placeholderAsset:
                    petBreedAvatarAssetFor(_recognizedBreed, '狗狗') ??
                    PetAssets.breedDogGeneric,
                semanticLabel: messages.petPhotoAvatarSemantic,
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 75.5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ProfilePetFieldLabel(messages.petNameLabel),
                const SizedBox(height: 5),
                SizedBox(
                  height: 51,
                  child: PetType.withFixedTextScaling(
                    context: context,
                    child: PetNameField(
                      shellKey: const ValueKey('profile-pet-name-field-shell'),
                      inputKey: const ValueKey('profile-pet-name-input'),
                      counterKey: const ValueKey('profile-pet-name-counter'),
                      controller: name,
                      overflowMessage: messages.petNameTooLong,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),
          SizedBox(
            height: 70.5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ProfilePetFieldLabel(messages.genderLabel),
                const SizedBox(height: 5),
                PetSexSelector(
                  selected: sex,
                  onSelected: onSexSelected,
                  hasError: sexHasError,
                  keyPrefix: 'profile-pet-gender',
                  language: messages.language,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 75.5,
            child: _ProfilePetAgeField(messages: messages),
          ),
        ],
      ),
    );
  }
}

class _ProfilePetFieldLabel extends StatelessWidget {
  const _ProfilePetFieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 19.5,
      child: Padding(
        padding: const EdgeInsets.only(left: 2),
        child: Text(
          label,
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: const TextStyle(
            color: PetColors.textWarmMuted,
            fontSize: PetTextSize.label,
            height: PetTextHeight.body,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ),
    );
  }
}

class _ProfilePetAgeField extends StatelessWidget {
  const _ProfilePetAgeField({required this.messages});

  final ProfileMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ProfilePetFieldLabel(messages.ageLabel),
        const SizedBox(height: 5),
        Container(
          key: const ValueKey('profile-pet-age-field'),
          height: 51,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: PetColors.surface,
            border: Border.all(color: const Color(0xFFE5E7EB)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  messages.petAgeYoungLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.bodyLarge,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.regular,
                  ),
                ),
              ),
              const SizedBox(
                key: ValueKey('profile-pet-age-chevron'),
                width: 16,
                height: 16,
                child: PetChevron(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SharedPetScanner extends StatefulWidget {
  const _SharedPetScanner({required this.messages, required this.onClose});

  final ProfileMessageCatalog messages;

  final VoidCallback onClose;

  @override
  State<_SharedPetScanner> createState() => _SharedPetScannerState();
}

class _SharedPetScannerState extends State<_SharedPetScanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = .5;
    } else if (!_controller.isAnimating) {
      unawaited(_controller.repeat(reverse: true));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Material(
          color: Colors.transparent,
          child: Container(
            key: const ValueKey('profile-shared-pet-scanner'),
            width: 350,
            height: 438,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color(0xFFF5F8FC),
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x260F172A),
                  offset: Offset(0, 18),
                  blurRadius: 42,
                ),
              ],
            ),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 58,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Text(
                        widget.messages.scanSharedPetTitle,
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                          fontSize: PetTextSize.pageTitle,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                      Positioned(
                        right: PetSizes.pageGutter,
                        top: 9,
                        child: PrototypeDialogCloseButton(
                          key: const ValueKey('profile-shared-pet-close'),
                          onPressed: widget.onClose,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 15, 22, 9),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          widget.messages.scanFrameHint,
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                            fontSize: PetTextSize.cardTitle,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          widget.messages.scanFrameCopy,
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                            color: PetColors.textWarmMuted,
                            fontSize: PetTextSize.caption,
                            height: PetTextHeight.body,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(
                  key: const ValueKey('profile-shared-pet-scan-view'),
                  width: 310,
                  height: 310,
                  decoration: BoxDecoration(
                    color: const Color(0xFF080808),
                    border: Border.all(color: PetColors.surface, width: 5),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x29532A25),
                        offset: Offset(0, 8),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) => Stack(
                        children: [
                          Positioned(
                            left: 22,
                            right: 22,
                            top: 20 + 178 * _controller.value,
                            child: Container(
                              height: 2,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFA886B),
                                borderRadius: BorderRadius.circular(99),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0xB3FA886B),
                                    blurRadius: 12,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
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
