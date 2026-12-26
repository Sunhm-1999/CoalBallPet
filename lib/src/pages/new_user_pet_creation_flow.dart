import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/camera_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../camera/pet_camera.dart';
import '../camera/pet_camera_capture.dart';
import '../data/pet_breed_catalog.dart';
import '../data/pet_sex.dart';
import '../first_use/first_use_messages.dart';
import '../first_use/first_use_models.dart';
import '../first_use/first_use_repository.dart';
import '../home/home_models.dart';
import '../home/home_repository.dart';
import '../home/pet_idle_animations.dart';
import '../profile/profile_data_controller_notifier.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_page_transitions.dart';
import '../widgets/back_arrow.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/decode_size.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_chevron.dart';
import '../widgets/pet_creation_error_notice.dart';
import '../widgets/pet_create_hero.dart';
import '../widgets/pet_gender.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_idle_cloud_image.dart';
import '../widgets/pet_name_field.dart';
import '../widgets/pet_photo_avatar.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_signed_url_image.dart';
import '../widgets/pet_weight_picker.dart';
import 'new_user_picker_widgets.dart';
import 'pet_breed_picker_page.dart';
import 'new_user_pet_creation_controller_notifier.dart';
import 'new_user_pet_creation_types.dart';
import 'pet_creation_celebration_page.dart';
import 'pet_photo_capture_page.dart';
import 'pet_type_picker_page.dart';

import '../theme/pet_typography.dart';

export 'new_user_pet_creation_types.dart'
    show
        PetCreationPickerMode,
        PetCreationPhotoSource,
        PetCreationStage,
        PetCreationSubmitState,
        defaultPetBirthMonth,
        petBirthMonthLabel;

class PetCreationFlowPage extends ConsumerStatefulWidget {
  const PetCreationFlowPage({
    required this.repository,
    required this.messages,
    this.now,
    this.warmHomeOnSave = false,
    super.key,
  });

  final FirstUseRepository repository;
  final FirstUseMessageCatalog messages;
  final DateTime Function()? now;

  /// 创建成功后是否在庆祝页的成功态里把首页首帧要用的数据取好，再带着结果退出本页。
  ///
  /// 只给「无宠物毛球小屋」那条链打开（`new_user_home_page.dart` 的
  /// `_openPetEditor`）：它拿到保存结果会直接 `pushReplacementNamed('/home')`，
  /// 不预热就会先进去一个「通用萨摩耶立绘 + 0 毛球」的半成品首帧，然后再换成本
  /// 宠物（用户口径 2026-12-03 截图反馈的「过渡界面」）。
  ///
  /// 预热时机已随新流程改到**创建成功之后**（「开始体验」成功的那一帧），在
  /// 「创建好啦！ / 带它回家」这个成功态期间并行完成；点「带它回家」/ 系统返回
  /// 会等这份预热（最长 [_warmHomeBudget]）再交回入口原本的 `FirstUsePet`。
  ///
  /// 「我的」页那条建档链不导航到首页，保持默认 `false`。
  final bool warmHomeOnSave;

  @override
  ConsumerState<PetCreationFlowPage> createState() =>
      _PetCreationFlowPageState();
}

class _PetCreationFlowPageState extends ConsumerState<PetCreationFlowPage> {
  /// 预热首页数据的最长等待：超过就照常退出，首页自己还有一套兜底加载。
  static const Duration _warmHomeBudget = Duration(milliseconds: 600);

  // 默认昵称是**文案**（用户可改，不是落库值），按当前语言在 initState 取一次。
  late final TextEditingController _petName;
  late final Object _scopeKey = Object();
  VoidCallback? _petInternalBack;
  int _handledNoticeSequence = 0;
  int _handledSavedSequence = 0;
  bool _listening = false;
  bool _samoyedPrecached = false;
  Future<void>? _warmHome;
  bool _finishing = false;

  /// 交接是否已经收尾（pop 之前置位）：晚到的预热结果不再写预取 provider，
  /// 否则会留成一次性脏数据，被**下一次**进首页的那个 `HomePage` 消费。
  bool _handoffClosed = false;
  DateTime get _now => widget.now?.call() ?? DateTime.now();

  PetCreationFlowArgs get _args => (
    repository: widget.repository,
    messages: widget.messages,
    now: widget.now,
    reduceMotion: MediaQuery.disableAnimationsOf(context),
  );

  (Object, PetCreationFlowArgs) get _scope => (_scopeKey, _args);

  @override
  void initState() {
    super.initState();
    _petName = TextEditingController(
      text: ref.read(firstUseMessagesProvider).defaultPetName,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 预热 key 必须与展示侧一致：拍摄卡兜底图是 `cacheWidth: 720`
    // （`ResizeImage` key ≠ 裸 `AssetImage` key），此前裸 key 预热等于白解码；
    // 同时补「只跑一次」守卫（依赖变化会重复调用本方法）。
    if (!_samoyedPrecached) {
      _samoyedPrecached = true;
      unawaited(
        precacheImage(
          ResizeImage.resizeIfNeeded(
            720,
            null,
            const AssetImage(PetAssets.petSamoyed),
          ),
          context,
        ),
      );
    }
    if (_listening) return;
    _listening = true;
    ref.listenManual<PetCreationFlowState>(
      petCreationFlowStateProvider(_scope),
      _handleStateChanged,
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _petName.dispose();
    super.dispose();
  }

  void _handleStateChanged(
    PetCreationFlowState? previous,
    PetCreationFlowState next,
  ) {
    if (!mounted) return;
    final notice = next.notice;
    if (next.noticeSequence > _handledNoticeSequence && notice != null) {
      _handledNoticeSequence = next.noticeSequence;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showToast(notice);
      });
    }
    final savedPet = next.savedPet;
    if (next.savedSequence > _handledSavedSequence && savedPet != null) {
      _handledSavedSequence = next.savedSequence;
      if (widget.warmHomeOnSave) {
        // 创建成功的那一刻在庆祝页的成功态里开始预热；点「带它回家」/ 成功后
        // 系统返回会等它（最长 [_warmHomeBudget]）再交接。
        unawaited(_ensureWarmHome(savedPet));
      }
    }
  }

  /// 开始（或复用）首页首帧预热；失败 / 超时最多等 [_warmHomeBudget] 不影响交接。
  Future<void> _ensureWarmHome(FirstUsePet pet) {
    final current = _warmHome;
    if (current != null) return current;
    final future = () async {
      try {
        await _warmHomeFor(pet).timeout(_warmHomeBudget, onTimeout: () {});
      } on Object {
        // 首页 `initialize` 还有自己那套兜底加载，这里只做加速。
      }
    }();
    _warmHome = future;
    return future;
  }

  /// 庆祝页成功态下「带它回家」或系统返回：完成交接并带着 `FirstUsePet` 退出。
  Future<void> _finishCelebration() async {
    if (_finishing) return;
    final state = ref.read(petCreationFlowStateProvider(_scope));
    final pet = state.savedPet;
    if (state.submitState != PetCreationSubmitState.success || pet == null) {
      return;
    }
    _finishing = true;
    FocusScope.of(context).unfocus();
    if (widget.warmHomeOnSave) {
      await _ensureWarmHome(pet);
    }
    _handoffClosed = true;
    if (!mounted) return;
    Navigator.of(context).pop(pet);
  }

  /// 把首页首帧要用的数据先取好（与 `app/splash_gate.dart` 的启动预取同一口径，
  /// 只是这里的"preferredPet"就是刚创建成功的这只）。
  ///
  /// * pets 列表：写 `homePreloadedPetsProvider`，首页 `initialize` 直接 seed，
  ///   跳过二次 `GET pets`；
  /// * dashboard：只**发起**不等待，写 `homePreloadedDashboardProvider`
  ///   （首页有 800ms 预算复用它）；
  /// * 头像：顶栏 192 / 底栏 108 两档先解码进缓存（失败静默）；
  /// * 钱包：并行拉一次，顶栏余额不再从 `0` 跳到真实值。
  Future<void> _warmHomeFor(FirstUsePet pet) async {
    unawaited(ref.read(profileDataStateProvider.notifier).loadWallet());
    final repository = ref.read(homeRepositoryProvider);
    if (repository == null) return;
    final HomeResult<List<HomePet>> result;
    try {
      result = await repository.getPets();
    } on Object {
      return;
    }
    if (!mounted || _handoffClosed) return;
    final pets = switch (result) {
      HomeSucceeded<List<HomePet>>(:final value) => value,
      HomeFailed<List<HomePet>>() => const <HomePet>[],
    };
    if (pets.isEmpty) return;
    // 新宠物还没出现在列表里（服务端最终一致）时不写预取：否则 dashboard 会
    // 预取到另一只宠物身上，首页反而更错。让首页走它自己的常规加载。
    final target = pets
        .where((candidate) => candidate.petId == pet.petId)
        .firstOrNull;
    if (target == null) return;
    ref.read(homePreloadedPetsProvider.notifier).set(pets);
    ref.read(homePreloadedPetProvider.notifier).set(target);
    ref
        .read(homePreloadedDashboardProvider.notifier)
        .set(repository.getDashboard(pet: target, localDate: _now));
    // 头像先解码进缓存：必须与展示侧用**同一个 provider**（`PetAvatarImage` 走的是
    // 带稳定缓存键的 `petSignedUrlImageProvider`，裸 `NetworkImage` 的键对不上，
    // 预热等于白解码）。顶栏 192 / 底栏 108 两档；失败静默，首页照常回退。
    final avatarUrl = target.avatarUrl?.trim();
    if (avatarUrl == null || avatarUrl.isEmpty) return;
    final identity = petStableMediaIdentity(avatarUrl);
    for (final width in const <int>[192, 108]) {
      unawaited(
        precacheImage(
          petSignedUrlImageProvider(
            url: avatarUrl,
            cacheIdentity: identity,
            decodeWidth: width,
          ),
          context,
        ).catchError((Object _) {}),
      );
    }
  }

  void _showToast(String message) {
    showFurballToast(
      context,
      message: message,
      duration: const Duration(milliseconds: 4000),
    );
  }

  void _close() {
    ref.read(petCreationFlowStateProvider(_scope).notifier).close();
    FocusScope.of(context).unfocus();
    _petInternalBack = null;
    Navigator.of(context).pop();
  }

  void _handleBack() {
    if (_petInternalBack case final internalBack?) {
      internalBack();
      return;
    }
    final state = ref.read(petCreationFlowStateProvider(_scope));
    final notifier = ref.read(petCreationFlowStateProvider(_scope).notifier);
    if (state.photoSourceOpen) {
      notifier.closePhotoSource();
      return;
    } else if (state.pickerMode != null) {
      notifier.closePicker();
      return;
    }
    switch (state.stage) {
      case PetCreationStage.type:
        _close();
        break;
      case PetCreationStage.breed:
        notifier.backToType();
        break;
      case PetCreationStage.camera:
      case PetCreationStage.cameraConfirm:
        notifier.cancelCameraToBreed();
        break;
      case PetCreationStage.recognizing:
        notifier.cancelRecognition();
        break;
      case PetCreationStage.profile:
        notifier.backToBreed();
        break;
      case PetCreationStage.celebrating:
        switch (state.submitState) {
          case PetCreationSubmitState.submitting:
            // 提交中不能回表单，也不能回「开始体验」重来。
            return;
          case PetCreationSubmitState.success:
            // 成功后的系统返回 = 完成，不能再创建一次。
            unawaited(_finishCelebration());
            break;
          case PetCreationSubmitState.idle:
          case PetCreationSubmitState.failure:
            notifier.backToProfileFromCelebration();
            break;
        }
        break;
    }
  }

  Future<void> _pickAvatarPhoto() async {
    final messages = widget.messages;
    final photo = await Navigator.of(context).push<Uint8List>(
      petSlideRoute<Uint8List>(
        pageBuilder: (_) => PetPhotoCapturePage(
          hint: messages.petAvatarPhotoHint,
          language: messages.language,
          keyPrefix: 'new-user-pet-avatar-camera',
          confirmLabel: messages.useThisPhoto,
          onConfirm: (captureContext, photo) async {
            Navigator.of(captureContext).pop(photo);
          },
        ),
      ),
    );
    if (!mounted || photo == null) return;
    await ref
        .read(petCreationFlowStateProvider(_scope).notifier)
        .uploadAvatarPhoto(photo);
  }

  Widget _buildStage(
    BuildContext context,
    PetCreationFlowState state,
    EdgeInsets safe,
  ) {
    final messages = widget.messages;
    final notifier = ref.read(petCreationFlowStateProvider(_scope).notifier);
    switch (state.stage) {
      case PetCreationStage.type:
        return PetTypePickerPage(
          safeTop: safe.top,
          safeBottom: safe.bottom,
          messages: messages,
          petType: state.petType,
          onBack: _handleBack,
          onSelected: (species) => notifier.setPetType(species.label),
          onNext: notifier.continueFromType,
        );
      case PetCreationStage.breed:
        return PetBreedPickerPage(
          messages: messages,
          safeTop: safe.top,
          safeBottom: safe.bottom,
          petType: state.petType,
          selectedBreed: state.petBreed,
          ageStage: state.petAgeStage,
          onBack: _handleBack,
          onSelected: (species, breed) =>
              notifier.selectBreedFromCatalog(species: species, breed: breed),
          creationWizard: true,
          onNext: notifier.continueFromBreed,
          onCameraRecognize: notifier.openCameraFromBreed,
        );
      case PetCreationStage.celebrating:
        return PetCreationCelebrationPage(
          safeTop: safe.top,
          safeBottom: safe.bottom,
          messages: messages,
          petName: state.draftName,
          petType: state.petType,
          petBreed: state.petBreed,
          petAgeStage: state.petAgeStage,
          submitState: state.submitState,
          errorMessage: state.formError,
          onBack: _handleBack,
          onStartExperience: () => unawaited(notifier.startExperience()),
          onFinishCelebration: () => unawaited(_finishCelebration()),
        );
      case PetCreationStage.camera:
      case PetCreationStage.cameraConfirm:
      case PetCreationStage.recognizing:
      case PetCreationStage.profile:
        return NewUserPetCreatePage(
          safeTop: safe.top,
          safeBottom: safe.bottom,
          stage: state.stage,
          petName: _petName,
          petType: state.petType,
          petBirthMonth: state.petBirthMonth,
          currentDate: _now,
          petBreed: state.petBreed,
          manualBreedPick: state.manualBreedPick,
          petAgeStage: state.petAgeStage,
          petHairColorCode: state.petHairColorCode,
          petHairColor: state.petHairColor,
          petSex: state.petSex,
          petWeightKg: state.petWeightKg,
          capturedPhoto: state.capturedPhoto,
          preview: false,
          photoSourceOpen: state.photoSourceOpen,
          pickerMode: state.pickerMode,
          formError: state.formError,
          avatarUploading: state.avatarUploading,
          onInternalBackChanged: (handler) => _petInternalBack = handler,
          onBack: _handleBack,
          onPickAvatarPhoto: () => unawaited(_pickAvatarPhoto()),
          onCapturePhoto: notifier.capturePhoto,
          onRetakePhoto: notifier.retakePhoto,
          onConfirmPhoto: () => unawaited(notifier.confirmPhoto()),
          onCancelRecognition: notifier.cancelRecognition,
          onAlbumPhotoPicked: notifier.captureAlbumPhoto,
          onClosePhotoSource: notifier.closePhotoSource,
          onSelectPhoto: notifier.selectPhoto,
          onPetSex: notifier.setPetSex,
          onChooseAge: notifier.chooseAge,
          onChooseAgeStage: notifier.chooseAgeStage,
          onChooseWeight: notifier.chooseWeight,
          onClosePicker: notifier.closePicker,
          onSelectAge: notifier.selectAge,
          onSelectAgeStage: notifier.selectAgeStage,
          onSelectWeight: notifier.selectWeight,
          onSave: () => unawaited(notifier.save(_petName.text)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(petCreationFlowStateProvider(_scope));
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBack();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: Color(0xFFF5F6F8),
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: Scaffold(
          // 不透明暖白：这一页是 opaque 路由，任何一帧里只要出现透明区域都会露出
          // 路由背后的纯黑（进入转场那一帧就是用户看到的「闪一下」）。
          // 表单步自己会铺整页插画底，相机 / 权限步由取景组件铺满，所以这里平时看不见。
          backgroundColor: const Color(0xFFF5F8FC),
          // 键盘弹出时**不压缩页面**（用户口径 2026-10-22：「点击输入宠物昵称时，
          // 把页面背景顶上去了」「不应该把底部按钮顶上去」）：背景是整页 `Positioned.fill`，
          // 底部按钮钉在卡底，Scaffold 一旦按键盘收窄 body，两者会一起被顶起。
          // 设为 false 后键盘盖在页面上，背景与按钮都停在原位。
          resizeToAvoidBottomInset: false,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final safe = MediaQuery.paddingOf(context);
              return Center(
                child: SizedBox(
                  width: math.min(
                    constraints.maxWidth,
                    PetLayout.contentMaxWidth,
                  ),
                  height: constraints.maxHeight,
                  child: Builder(
                    builder: (context) => _buildStage(context, state, safe),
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

class NewUserPetCreatePage extends ConsumerStatefulWidget {
  const NewUserPetCreatePage({
    required this.safeTop,
    required this.safeBottom,
    required this.stage,
    required this.petName,
    required this.petType,
    required this.petBirthMonth,
    required this.currentDate,
    required this.petBreed,
    this.manualBreedPick = false,
    this.petAgeStage,
    this.petHairColorCode,
    this.petHairColor,
    required this.petSex,
    this.petWeightKg,
    required this.capturedPhoto,
    required this.preview,
    required this.photoSourceOpen,
    required this.pickerMode,
    required this.formError,
    this.avatarUploading = false,
    required this.onInternalBackChanged,
    required this.onBack,
    this.onPickAvatarPhoto,
    required this.onCapturePhoto,
    required this.onRetakePhoto,
    required this.onConfirmPhoto,
    required this.onCancelRecognition,
    required this.onAlbumPhotoPicked,
    required this.onClosePhotoSource,
    required this.onSelectPhoto,
    required this.onPetSex,
    required this.onChooseAge,
    required this.onChooseAgeStage,
    this.onChooseWeight,
    required this.onClosePicker,
    required this.onSelectAge,
    required this.onSelectAgeStage,
    this.onSelectWeight,
    required this.onSave,
    super.key,
  });

  final double safeTop;
  final double safeBottom;
  final PetCreationStage stage;
  final TextEditingController petName;
  final String petType;
  final PetBirthMonth petBirthMonth;
  final DateTime currentDate;
  final String petBreed;

  /// 用户是否手动改过物种 / 品种（见 `PetCreationFlowState.manualBreedPick`）。
  final bool manualBreedPick;

  /// 识别建议的年龄阶段（照片体态阶段的中文文案 `年幼` / `成年`；缺失为 `null`）。
  ///
  /// 档案页**只读展示**（用户口径 2026-12-02：「年龄阶段不是一个可选项」）：
  /// 识别到 `年幼` / `成年` 就显示对应档位，识别不出时默认显示 `成年`；
  /// 页面不再提供选择弹层。该值只影响展示与立绘年龄档，不写进品种文案。
  final String? petAgeStage;

  /// 识别建议的毛色**机器码**（定长字符串，**前导零有含义**：`02` / `0102` 原样保留）：
  /// 只用来查本地化展示表（`data/pet_hair_color.dart`），查不到就回退 [petHairColor]。
  ///
  /// ⚠ 只在**没手动改过**物种 / 品种时参与「毛色」行的展示：手动选品种后那一行的取值
  /// 改由品种自己声明（`PetBreedOption.hairColor`），见 `_NewUserPetCreatePageState
  /// ._hairColorLabel`。
  final String? petHairColorCode;

  /// 识别建议的毛色**展示文案**（后端解析好的中文文案；缺失为 `null`）。
  /// 同样只用于展示。**不在这里重新拼装 4 位双色中文**（拼装规则由后端维护）。
  final String? petHairColor;
  final PetSex? petSex;

  /// 已选体重（千克，`null` = 还没选 → 表单那一格显示「未填写」）。
  ///
  /// 用户口径 2026-10-23：建档页新增「体重」一行，点击底部弹出上下滑动的滚轮弹层。
  /// 2026-10-27 起随建档请求的 `weightKg` 一次提交到服务端（`pet.weight_kg`），
  /// 不再只留在本机（见 `PetCreationFlowState.petWeightKg`）。
  final double? petWeightKg;
  final Uint8List? capturedPhoto;
  final bool preview;
  final bool photoSourceOpen;
  final PetCreationPickerMode? pickerMode;
  final String? formError;
  final bool avatarUploading;
  final ValueChanged<VoidCallback?> onInternalBackChanged;
  final VoidCallback onBack;
  final VoidCallback? onPickAvatarPhoto;
  final ValueChanged<Uint8List> onCapturePhoto;
  final VoidCallback onRetakePhoto;
  final VoidCallback onConfirmPhoto;
  final VoidCallback onCancelRecognition;
  final ValueChanged<Uint8List> onAlbumPhotoPicked;
  final VoidCallback onClosePhotoSource;
  final VoidCallback onSelectPhoto;
  final ValueChanged<PetSex> onPetSex;
  final VoidCallback onChooseAge;

  /// 旧「年龄阶段」弹层入口：档案页已不再调用（年龄阶段只读，用户口径 2026-12-02）。
  /// 参数保留是为了让既有预览 / 测试调用点继续编译，不再有生产行为。
  final VoidCallback onChooseAgeStage;
  final VoidCallback? onChooseWeight;
  final VoidCallback onClosePicker;
  final ValueChanged<PetBirthMonth> onSelectAge;
  final ValueChanged<String> onSelectAgeStage;
  final ValueChanged<double>? onSelectWeight;
  final VoidCallback onSave;

  @override
  ConsumerState<NewUserPetCreatePage> createState() =>
      _NewUserPetCreatePageState();
}

class _NewUserPetCreatePageState extends ConsumerState<NewUserPetCreatePage> {
  final ScrollController _scrollController = ScrollController();

  /// 滚动中把立绘切到静态首帧。
  ///
  /// 待机立绘是逐帧解码的动图：滚动位移与逐帧解码叠在一起会掉帧（用户口径
  /// 2026-10-22：「上下滑动有点卡」）。用 `ScrollNotification` 的**开始 / 结束**
  /// 两个通知切换，不给 controller 挂每帧回调——后者滑动时每帧都会触发一次回调
  /// 并重建一个 Timer，本身就是额外的帧开销。
  bool _scrolling = false;

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification && !_scrolling) {
      setState(() => _scrolling = true);
    } else if (notification is ScrollEndNotification && _scrolling) {
      setState(() => _scrolling = false);
    }
    return false;
  }

  /// 表单「毛色」行的展示值（**只读**，没有输入框、不允许用户手改；用户口径 2026-10-19）。
  ///
  /// 取值优先级：
  /// 1. 用户**手动改过**物种 / 品种（[NewUserPetCreatePage.manualBreedPick]）→ 所选品种
  ///    在目录里**自带的颜色**（`PetBreedOption.hairColor`，与品种名里的颜色词逐字一致），
  ///    如「泰迪犬-灰色」→「灰色」、「边境牧羊犬-咖啡/红棕」→「咖啡/红棕」；
  /// 2. 否则 → **识别建议**：毛色机器码查本地化表，命中不到回退服务端下发的文案
  ///    （[FirstUseMessageCatalog.petHairColorSuggestion]）。
  ///
  /// `null` / 空串 = **没有毛色**（裸名品种、这次没识别出毛色）：整行（含标签）不显示——
  /// 毛色既然是不可手改的固定值，留一行空的也没有可改的余地。
  String? get _hairColorLabel {
    final messages = ref.read(firstUseMessagesProvider);
    final label = widget.manualBreedPick
        ? petBreedOptionFor(
            widget.petBreed,
          )?.hairColorDisplayName(messages.language)
        : messages.petHairColorSuggestion(
            code: widget.petHairColorCode,
            serverText: widget.petHairColor,
          );
    final trimmed = label?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  /// 识别接口给出的原始年龄阶段：`无法判断` / 缺失归一成「没有建议」，与控制器预填口径
  /// 是同一份规则（`FirstUseMessageCatalog.petAgeStageSuggestion`）。
  String? get _ageStageSuggestion => ref
      .read(firstUseMessagesProvider)
      .petAgeStageSuggestion(widget.petAgeStage);

  /// 表单展示 / 立绘实际用的年龄阶段：识别不出（缺失 / `无法判断`）时**默认成年**
  /// （用户口径 2026-12-02：「识别不出的时候默认用成年」）。
  ///
  /// 年龄阶段**不是可手改项**：它只反映识别结果，页面不再提供选择入口；这两个档位
  /// 只影响展示与立绘素材的年龄档，不写进品种文案。
  String get _effectiveAgeStage =>
      _ageStageSuggestion ?? FirstUseMessageCatalog.petAgeStageAdultWire;

  @override
  void dispose() {
    widget.onInternalBackChanged(null);
    _scrollController.dispose();
    super.dispose();
  }

  /// 档案页立绘要显示的**默认形象**（「物种与品种」选什么就显示什么）。
  ///
  /// 用户口径（2026-10-26）：立绘**素材来源**由这一套自己决定（见
  /// `PetIdleCloudImage`），这里只负责解析出**用哪一套素材**——也就是素材集 id
  /// （= `PetIdleAnimation.breedId`，云端清单里的 `setId` 与之逐字相同）：
  /// **已上云**的素材集走 `PetAnimationCache`（按需下载 + sha256 校验），
  /// **还没上云**的（用户口径 2026-10-2x：全部猫的品种形象）直接读包内素材。
  ///
  /// 命中规则（与宠物卡同一套口径，2026-11-02 起**两条路径合并成同一个解析入口**
  /// `petIdleAnimationFor(品种文案, species:, lifeStage:)`）：
  /// 先按品种关键词查内置注册表，命中就用该品种那一支（手动改过品种与识别建议都走这一条）；
  /// 没命中再落物种兜底（猫 → 通用猫，狗 → 通用狗）。
  ///
  /// ⚠ 识别路径过去是「猫一律通用猫」（用户口径 2026-09-30，那时猫**一套品种专属
  /// 素材都没有**，让识别出来的猫统一显示通用猫是为了避免误显示别的品种）。2026-10-13
  /// 起猫陆续交付了品种专属形象（英短各色 / 橘猫 / 缅因猫各色 / 波斯猫 / 暹罗猫…），
  /// 用户口径 2026-10-13 追加：**识别成「缅因猫-橘色」这类已交付品种时，立绘要显示
  /// 该品种自己的形象**（2026-11-02 起两条路径走的就是同一个
  /// `petIdleAnimationFor` 调用，不再各写一份）。
  /// 关键词表里查不到的猫（如「布偶猫」还没交付专属形象）照旧落通用猫，所以这条
  /// 改动对「没有专属素材的猫」是**零影响**；狗那条分支不受影响。
  ///
  /// **年龄档**（用户口径 2026-11-02：品种里不带年龄）：这一页的「年龄阶段」那一栏
  /// （只读，取识别结果）决定立绘走**成年还是幼年那一套素材**——识别为「年幼」时，
  /// 幼年素材（云端与包内都有，一支没少）当场换上；该品种没有幼年素材时照旧用成年那一支
  /// （不留空窗）。识别不出年龄时默认成年（用户口径 2026-12-02）。
  /// 所以这里把 [_profileHeroLifeStage] 交给 `petIdleAnimationFor`，
  /// **不再靠品种文案里的「-幼犬 / -幼猫」后缀**（那个后缀已经不再生成、也不在品种选项里）。
  ///
  /// 所以这里**永远**给得出一套素材（最差是通用狗 / 通用猫）：狗那几十套云端清单里
  /// 都在，猫那几套包内都有，立绘不会因为没有 setId 而空白。
  PetIdleAnimation get _profileHeroIdleAnimation =>
      petIdleAnimationFor(
        widget.petBreed,
        species: _profileHeroSpecies,
        lifeStage: _profileHeroLifeStage,
      ) ??
      dogDefaultIdleAnimation;

  /// 立绘用的**年龄档**：识别到「年幼」就是 [PetLifeStage.puppy]，其余（成年 /
  /// 识别不出时默认的成年）走成年那一套。
  PetLifeStage get _profileHeroLifeStage =>
      _effectiveAgeStage == FirstUseMessageCatalog.petAgeStageYoungWire
      ? PetLifeStage.puppy
      : PetLifeStage.adult;

  /// 档案页当前物种（未知 / 空 → null，此时不做物种兜底）。
  HomePetSpecies? get _profileHeroSpecies =>
      switch (petBreedSpeciesOf(widget.petType)) {
        PetBreedSpecies.dog => HomePetSpecies.dog,
        PetBreedSpecies.cat => HomePetSpecies.cat,
        null => null,
      };

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(firstUseMessagesProvider);
    if (widget.stage == PetCreationStage.camera ||
        widget.stage == PetCreationStage.cameraConfirm ||
        widget.stage == PetCreationStage.recognizing) {
      return _PetCameraPage(
        safeTop: widget.safeTop,
        safeBottom: widget.safeBottom,
        capturedPhoto: widget.capturedPhoto,
        preview: widget.preview,
        onClose: widget.onBack,
        onCapture: widget.onCapturePhoto,
        onRetake: widget.onRetakePhoto,
        onConfirm: widget.onConfirmPhoto,
        onAlbumPhotoPicked: widget.onAlbumPhotoPicked,
        recognizing: widget.stage == PetCreationStage.recognizing,
        onCancelRecognition: widget.onCancelRecognition,
      );
    }

    return Material(
      key: const ValueKey('new-user-pet-editor'),
      color: Colors.transparent,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            children: [
              const Positioned.fill(
                child: RepaintBoundary(child: PetAppBackground()),
              ),
              Column(
                children: [
                  SizedBox(height: widget.safeTop),
                  SizedBox(
                    key: const ValueKey('new-user-pet-profile-header'),
                    height: 76,
                    child: _PetProfileHeader(
                      messages: messages,
                      onBack: widget.onBack,
                    ),
                  ),
                  Expanded(
                    child: ClipRect(
                      child: NotificationListener<ScrollNotification>(
                        onNotification: _handleScrollNotification,
                        child: SingleChildScrollView(
                          key: const ValueKey('new-user-pet-profile-scroll'),
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
                          child: RepaintBoundary(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const SizedBox(height: 6),
                                // 立绘的素材集 id 取自内置品种注册表（「物种与品种」选什么
                                // 就是哪一套），**来源由这一套自己决定**（见
                                // `PetIdleCloudImage`）：已上云的走 `PetAnimationCache`
                                // （按需下载 + sha256 校验后从本地文件渲染），**云端那支
                                // 没就绪就画包内注册表那一套**（云端那一套与包内那支逐字节
                                // 相同，画面像素不变；2026-10-14 用户口径「狗的素材如果云端
                                // 找不到就用本地加载」）；**还没上云的猫**（用户口径
                                // 2026-10-2x）同样直接读包内素材——云端还没有它们的对象。
                                RepaintBoundary(
                                  child: _PetCreateHero(
                                    messages: messages,
                                    petType: widget.petType,
                                    petBreed: widget.petBreed,
                                    heroCloudSetId:
                                        _profileHeroIdleAnimation.breedId,
                                    // 解码宽度沿用改造前的同一口径（`petIdleDecodeWidth`
                                    // 把 300×300 的立绘素材压到 300，与首页共用缓存 key）。
                                    heroImageDecodeWidth: petIdleDecodeWidth(
                                      _profileHeroIdleAnimation.animation,
                                      384,
                                    ),
                                    // 滚动时立绘停成静态首帧，减少每帧解码负担。
                                    reduceMotion: _scrolling,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                RepaintBoundary(
                                  child: _PetProfileForm(
                                    messages: messages,
                                    petName: widget.petName,
                                    // 用户拍摄 / 选取并用来识别的那张照片：挂在「基础资料」
                                    // 卡标题右侧（用户口径 2026-11-06，见 `PetPhotoAvatar`）。
                                    photoBytes: widget.capturedPhoto,
                                    avatarUploading: widget.avatarUploading,
                                    onPickAvatarPhoto: widget.onPickAvatarPhoto,
                                    petAge: petBirthMonthLabel(
                                      widget.petBirthMonth,
                                      widget.currentDate,
                                      messages.language,
                                    ),
                                    petType: widget.petType,
                                    petBreed: widget.petBreed,
                                    petAgeStage: _effectiveAgeStage,
                                    hairColor: _hairColorLabel,
                                    petSex: widget.petSex,
                                    // 体重：没手动选过就显示「未填写」，不再按物种预填
                                    // 10 kg / 4 kg（用户口径 2026-10-23：「创建宠物档案
                                    // 页面不要默认选择体重为 10kg」）。
                                    petWeight: switch (widget.petWeightKg) {
                                      final weight? => petWeightLabel(weight),
                                      null => messages.petWeightUnset,
                                    },
                                    onPetSex: widget.onPetSex,
                                    sexHasError:
                                        widget.formError?.contains(
                                          messages.requiredPetGender,
                                        ) ??
                                        false,
                                    onChooseAge: widget.onChooseAge,
                                    onChooseWeight: widget.onChooseWeight,
                                  ),
                                ),
                                if (widget.formError case final error?) ...[
                                  const SizedBox(height: 10),
                                  PetCreationErrorNotice(
                                    key: const ValueKey(
                                      'new-user-pet-form-error',
                                    ),
                                    message: error,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Container(
                    key: const ValueKey('new-user-pet-save-footer'),
                    width: double.infinity,
                    padding: EdgeInsets.fromLTRB(
                      20,
                      12,
                      20,
                      14 + widget.safeBottom,
                    ),
                    child: PetPrimaryActionButton(
                      key: const ValueKey('new-user-pet-save'),
                      // 「保存」只校验并产出草稿、进入庆祝页；真正的创建在庆祝页
                      // 「开始体验」时才发。返回改资料不会重复建宠。
                      label: messages.savePetProfile,
                      onTap: widget.onSave,
                      keepPrimaryFaceWhenDisabled: true,
                      height: 52,
                      fontSize: PetTextSize.cardTitle,
                      fontWeight: PetTextWeight.heavy,
                      feedback: PetPressFeedback.none,
                    ),
                  ),
                ],
              ),
              if (widget.photoSourceOpen)
                NewUserPhotoSourceOverlay(
                  messages: messages,
                  safeBottom: widget.safeBottom,
                  onClose: widget.onClosePhotoSource,
                  onSelect: widget.onSelectPhoto,
                ),
              if (widget.pickerMode == PetCreationPickerMode.age)
                NewUserAgePickerOverlay(
                  messages: messages,
                  safeBottom: widget.safeBottom,
                  selected: widget.petBirthMonth,
                  currentDate: widget.currentDate,
                  onClose: widget.onClosePicker,
                  onSelected: widget.onSelectAge,
                ),
              // 旧「年龄阶段」弹层：档案页已不提供手改入口（用户口径 2026-12-02）。
              // 挂载保留只为既有预览 / 测试能直接构造 `pickerMode`；生产流程不会再进入。
              if (widget.pickerMode == PetCreationPickerMode.ageStage)
                NewUserAgeStagePickerOverlay(
                  messages: messages,
                  safeBottom: widget.safeBottom,
                  selected: _effectiveAgeStage,
                  onClose: widget.onClosePicker,
                  onSelected: widget.onSelectAgeStage,
                ),
              // 体重：底部弹层，上下滑动滚轮选择（用户口径 2026-10-23）。
              if (widget.pickerMode == PetCreationPickerMode.weight)
                NewUserWeightPickerOverlay(
                  messages: messages,
                  safeBottom: widget.safeBottom,
                  // 没手动选过就交给面板自己的默认档（5.0 kg）——创建页不再按物种
                  // 预填 10 kg / 4 kg（用户口径 2026-10-23）。
                  selectedKg: widget.petWeightKg,
                  onClose: widget.onClosePicker,
                  onSelected: widget.onSelectWeight ?? (_) {},
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PetCameraPage extends ConsumerWidget {
  const _PetCameraPage({
    required this.safeTop,
    required this.safeBottom,
    required this.capturedPhoto,
    required this.preview,
    required this.onClose,
    required this.onCapture,
    required this.onRetake,
    required this.onConfirm,
    required this.onAlbumPhotoPicked,
    this.recognizing = false,
    required this.onCancelRecognition,
  });

  final double safeTop;
  final double safeBottom;
  final Uint8List? capturedPhoto;
  final bool preview;
  final VoidCallback onClose;
  final ValueChanged<Uint8List> onCapture;
  final VoidCallback onRetake;
  final VoidCallback onConfirm;
  final ValueChanged<Uint8List> onAlbumPhotoPicked;
  final bool recognizing;
  final VoidCallback onCancelRecognition;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(firstUseMessagesProvider);
    final driverFactory = preview
        ? createPreviewPetCameraDriver
        : ref.read(petCameraDriverFactoryProvider) ??
              createDevicePetCameraDriver;
    return PetCameraCaptureView(
      language: messages.language,
      title: messages.photoRecognitionAction,
      hint: messages.cameraFullBodyHint,
      keyPrefix: 'new-user-pet-camera',
      capturedPhoto: capturedPhoto,
      onCameraPhotoCaptured: onCapture,
      onAlbumPhotoPicked: onAlbumPhotoPicked,
      onRetake: onRetake,
      onConfirm: onConfirm,
      confirmLabel: messages.useThisPhoto,
      recognizing: recognizing,
      recognizingTitle: messages.recognizingPetTitle,
      recognizingSubtitle: messages.recognizingPetSubtitle,
      onCancelRecognition: onCancelRecognition,
      onClose: onClose,
      driverFactory: driverFactory,
      safeTop: safeTop,
      safeBottom: safeBottom,
    );
  }
}

class _PetCreateHero extends StatelessWidget {
  const _PetCreateHero({
    required this.messages,
    required this.petType,
    required this.petBreed,
    this.heroCloudSetId,
    this.heroImageDecodeWidth = 384,
    this.reduceMotion = false,
  });

  final FirstUseMessageCatalog messages;
  final String petType;
  final String petBreed;

  /// 立绘用的**素材集 id**（＝内置注册表的 `PetIdleAnimation.breedId`）。
  ///
  /// 非空时立绘由 `PetIdleCloudImage` 渲染，来源按这一套自己分：
  /// **已上云**的**云端优先 + 包内兜底**（按需下载 + sha256 校验），云端那支没就绪就画
  /// 内置注册表里的包内素材（2026-10-14 用户口径「狗的素材如果云端找不到就用本地
  /// 加载」）；**还没上云**的（现网＝全部猫的品种形象）直接读内置注册表的包内素材
  /// （用户口径 2026-10-2x）。
  final String? heroCloudSetId;

  /// 立绘的解码宽度（沿用 `petIdleDecodeWidth` 的统一口径）。
  final int heroImageDecodeWidth;

  /// 滚动期间为 true：立绘切静态首帧，避免动图逐帧解码和滚动一起掉帧。
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    // 身份块的值只留**品种名**，物种改用前面的图标（用户口径 2026-09-24：
    // 「物种与品种」前面用图标而不是「狗狗 / 猫咪」文案）。物种识别不出来时
    // 退回旧写法（把两项拼起来），至少信息不丢。
    //
    // `petBreed` / `petType` 是**落库值**（中文），展示走 `pet_breed_catalog`
    // 的展示名映射：命中目录按语言给名，服务端下发 / 用户自定义的值原样返回。
    final language = messages.language;
    final breed = petBreed.trim();
    // 图标口径（2026-10-10）：从「统一的物种头像」换成**当前品种自己的头像**
    // （[petBreedAvatarAssetFor]：专属图 → 同品种主图 → 犬种通用犬 / 猫头），
    // 与「修改」列表页每行左侧同一份口径。
    final identityAvatar = petBreedAvatarAssetFor(breed, petType);
    final identityValue = breed.isEmpty
        ? petBreedDisplayName(petType.trim(), language)
        : petBreedDisplayName(breed, language);
    return PetCreateHero(
      heroKey: const ValueKey('new-user-pet-create-hero'),
      identityKey: const ValueKey('new-user-pet-hero-identity'),
      // 身份块那行小标题（「物种与品种」）按用户口径 2026-11-05 下线：
      // 「创建宠物档案页面的『物种和品种』的文字不要」——本页**不传** [identityLabel]，
      // 身份块里只剩品种图标 + 品种名。改品种统一回上一步的「选择品种」页，
      // 立绘上不再放第二颗「修改」入口。
      identityValue: identityValue,
      identityLeadingIcon: identityAvatar,
      // 身份块下面那行品种选择引导（「识别不准或毛色不符？去品种库挑挑看」）按当次用户
      // 口径下线：「去掉这行文案」——**本页不传** [PetCreateHero.identityGuide]，
      // 身份块里只剩品种图标 + 品种名；改品种统一返回上一步的「选择品种」页。
      // 立绘来源由这一套自己决定（见 [heroCloudSetId]）；`heroImage` 保持默认值
      // 不再参与渲染。
      heroImageOverride: PetIdleCloudImage(
        setId: heroCloudSetId,
        cacheWidth: heroImageDecodeWidth,
        reduceMotion: reduceMotion,
        imageKey: const ValueKey('new-user-pet-hero-cloud-image'),
        stillKey: const ValueKey('new-user-pet-hero-cloud-still'),
        placeholderKey: const ValueKey('new-user-pet-hero-cloud-placeholder'),
      ),
      // 立绘上的标签与标题也跟随当前建档语言。
      language: language,
    );
  }
}

class _PetProfileHeader extends StatelessWidget {
  const _PetProfileHeader({required this.messages, required this.onBack});

  final FirstUseMessageCatalog messages;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // 2026-11-17 用户口径（逐字）：「所有的标题和顶部的间距应该是一样的」
        // ——标题原先在 76dp 页头里再让出 8dp（中心高 4dp），现改为页头内居中。
        Positioned.fill(
          child: Center(
            child: Text(
              messages.petProfileTitle,
              key: const ValueKey('new-user-pet-title-row'),
              textScaler: PetType.fixedTextScaler,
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
          // 返回键与标题同一条中线：76dp 页头内 44dp 触控区居中。
          top: (PetSizes.pageHeaderHeight - PetSizes.touchTarget) / 2,
          left: 20,
          child: Semantics(
            button: true,
            label: messages.backToBreedSelectionSemantic,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onBack,
              // 返回键自带整枚面片（`BackArrowIcon`：奶白圆面 + 白边 + 深墨细箭头 +
              // 暖影），这里不再画白底 / 白描边 / 落影。
              child: const SizedBox.square(
                key: ValueKey('new-user-pet-back'),
                dimension: PetSizes.touchTarget,
                child: BackArrowIcon(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 档案页「基础资料」卡右上角的头像入口：点一下拍照 / 换头像（也可从相册选）。
class _PetProfileAvatarEntry extends StatelessWidget {
  const _PetProfileAvatarEntry({
    required this.messages,
    required this.photoBytes,
    required this.uploading,
    required this.onTap,
  });

  final FirstUseMessageCatalog messages;
  final Uint8List? photoBytes;
  final bool uploading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final canTap = onTap != null && !uploading;
    final avatar = Stack(
      alignment: Alignment.center,
      children: [
        PetPhotoAvatar(
          photoBytes: photoBytes,
          semanticLabel: onTap == null ? messages.petAvatarPhotoSemantic : null,
        ),
        if (uploading)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: PetColors.surface.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(
                  PetCreateAvatarStyle.radius,
                ),
              ),
              child: const Center(
                child: SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: PetColors.coral,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    if (onTap == null) return avatar;
    return Semantics(
      button: true,
      enabled: canTap,
      label: messages.petAvatarAction,
      child: GestureDetector(
        key: const ValueKey('new-user-pet-avatar-entry'),
        behavior: HitTestBehavior.opaque,
        onTap: canTap ? onTap : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            avatar,
            const SizedBox(height: PetSpacing.s1),
            ExcludeSemantics(
              child: Text(
                messages.petAvatarAction,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.coralDeep,
                  fontSize: PetTextSize.micro,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PetProfileForm extends StatelessWidget {
  const _PetProfileForm({
    required this.messages,
    required this.petName,
    required this.photoBytes,
    required this.avatarUploading,
    required this.onPickAvatarPhoto,
    required this.petType,
    required this.petAge,
    required this.petBreed,
    required this.petAgeStage,
    required this.hairColor,
    required this.petSex,
    required this.petWeight,
    required this.onPetSex,
    required this.sexHasError,
    required this.onChooseAge,
    required this.onChooseWeight,
  });

  final FirstUseMessageCatalog messages;
  final TextEditingController petName;

  /// 用户拍 / 选并用来识别的那张照片（`null` = 没有 → 头像画宠物图兜底）：
  /// 「基础资料」卡标题右侧那枚头像用它渲染（用户口径 2026-11-06）。
  final Uint8List? photoBytes;
  final bool avatarUploading;
  final VoidCallback? onPickAvatarPhoto;

  final String petType;
  final String petAge;
  final String petBreed;

  /// 年龄阶段的展示值：识别结果（`年幼` / `成年`）；识别不出时由上层默认成 `成年`
  /// （用户口径 2026-12-02）。这一行**只读**，没有 chevron / 弹层。
  final String? petAgeStage;

  /// 「毛色」行的展示值：**只读固定值**（识别建议或所选品种自带的颜色），
  /// `null` = 没有毛色 → 整行不显示。取值规则见 `_NewUserPetCreatePageState._hairColorLabel`。
  final String? hairColor;
  final PetSex? petSex;

  /// 「体重」行的展示值：已选 → `5.0 kg`，还没选 → `未填写`（用户口径 2026-10-23）。
  final String petWeight;
  final ValueChanged<PetSex> onPetSex;
  final bool sexHasError;
  final VoidCallback onChooseAge;

  /// 点「体重」那一行打开底部滚轮弹层；`null` = 该行只读（宿主没接这条链路）。
  final VoidCallback? onChooseWeight;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('new-user-pet-form-section'),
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
          // 头像也没了，头像放在下面的基础资料里」）。头像只挂在这一行，字段几何
          // （标签 + 51dp 行）一字未动；`Row` 居中让标题落在头像的竖直中线上。
          Row(
            children: [
              Expanded(
                child: Text(
                  messages.basicInfoSection,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.bodyLarge,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: PetSpacing.s3),
              _PetProfileAvatarEntry(
                messages: messages,
                photoBytes: photoBytes,
                uploading: avatarUploading,
                onTap: onPickAvatarPhoto,
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 75.5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PetFieldLabel(messages.petNameField),
                const SizedBox(height: 5),
                SizedBox(
                  height: 51,
                  child: PetType.withFixedTextScaling(
                    context: context,
                    child: PetNameField(
                      shellKey: const ValueKey('new-user-pet-name-field-shell'),
                      inputKey: const ValueKey('new-user-pet-name-input'),
                      counterKey: const ValueKey('new-user-pet-name-counter'),
                      controller: petName,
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
                _PetFieldLabel(messages.petGenderField),
                const SizedBox(height: 5),
                PetSexSelector(
                  selected: petSex,
                  onSelected: onPetSex,
                  hasError: sexHasError,
                  keyPrefix: 'new-user-pet-gender',
                  language: messages.language,
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),
          SizedBox(
            height: 75.5,
            child: _PetSelectField(
              label: messages.petBirthDateField,
              value: petAge,
              onTap: onChooseAge,
            ),
          ),
          // 体重（用户口径 2026-10-23）：点这一行底部弹出上下滑动的体重滚轮。
          // 2026-10-27 起它随建档请求的 `weightKg` 一起提交到服务端（`pet.weight_kg`），
          // 页面这里只负责选择与展示（见 `PetCreationFlowState.petWeightKg`）。
          const SizedBox(height: 15),
          SizedBox(
            height: 75.5,
            child: _PetSelectField(
              fieldKey: const ValueKey('new-user-pet-weight'),
              label: messages.petWeightField,
              value: petWeight,
              onTap: onChooseWeight,
            ),
          ),
          // 识别建议两行：年龄阶段 / 毛色。都只做展示（年龄阶段只读、毛色是不可手改的
          // 固定值），不提供选择弹层；两张表都没有这两列。
          const SizedBox(height: 15),
          SizedBox(
            height: 75.5,
            child: _PetSelectField(
              fieldKey: const ValueKey('new-user-pet-age-stage'),
              label: messages.petAgeStageField,
              value: messages.petAgeStageLabel(petAgeStage),
            ),
          ),
          // 毛色：没有值（裸名品种 / 这次没识别出毛色）时**整行不显示**。
          if (hairColor case final color?) ...[
            const SizedBox(height: 15),
            SizedBox(
              height: 75.5,
              child: _PetSelectField(
                fieldKey: const ValueKey('new-user-pet-hair-color'),
                label: messages.petHairColorField,
                value: color,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PetFieldLabel extends StatelessWidget {
  const _PetFieldLabel(this.label);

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
          textScaler: PetType.fixedTextScaler,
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

/// 「选择类字段」的通用外壳：标签 + 51 高白底描边行 + 右侧 chevron。
///
/// [onTap] 传 `null` 就是**只读行**（固定值展示，如「出生日期」那类不可点的行）：不响应
/// 点击、不显示 chevron、也不报 button 语义——外观与可选行逐字一致，只是点不动。
class _PetSelectField extends StatelessWidget {
  const _PetSelectField({
    required this.label,
    required this.value,
    this.onTap,
    this.fieldKey,
  });

  final String label;
  final String value;

  /// `null` = 只读（不可点、无 chevron）。
  final VoidCallback? onTap;

  /// 字段自身的 key；不给时沿用「按标签拼 key」的旧口径。
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final onTap = this.onTap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PetFieldLabel(label),
        const SizedBox(height: 5),
        Semantics(
          button: onTap != null,
          label: label,
          value: value,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              key: fieldKey ?? ValueKey('new-user-pet-select-$label'),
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
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.bodyLarge,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.regular,
                      ),
                    ),
                  ),
                  if (onTap != null)
                    // 行尾箭头是共享的 [PetChevron]（原来是字号 20 的字形 `›`）。
                    const PetChevron(),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
