import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../app/providers/pet_welcome_providers.dart';
import '../avatar/avatar_editor_models.dart';
import '../avatar/avatar_setting_flow.dart';
import '../data/pet_breed_catalog.dart';
import '../data/pet_sex.dart';
import '../first_use/first_use_messages.dart';
import '../first_use/first_use_models.dart';
import '../first_use/first_use_repository.dart';
import '../home/home_models.dart';
import '../home/home_repository.dart';
import '../theme/pet_tokens.dart';
import '../widgets/back_arrow.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_chevron.dart';
import '../widgets/pet_creation_error_notice.dart';
import '../widgets/pet_create_hero.dart';
import '../widgets/pet_gender.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_name_field.dart';
import '../widgets/pet_photo_avatar.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_signed_url_image.dart';
import '../widgets/pet_stage_card.dart';
import '../widgets/pet_weight_picker.dart';
import 'new_user_picker_widgets.dart';
import 'pet_breed_picker_page.dart';
import 'new_user_pet_creation_controller_notifier.dart';
import 'new_user_pet_creation_types.dart';
import 'pet_creation_celebration_page.dart';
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
    _petName = TextEditingController();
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
      if (next.stage == PetCreationStage.type &&
          next.submitState == PetCreationSubmitState.success) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_finishQuickCreation(savedPet));
        });
      }
    }
  }

  /// 首屏极速建档成功后退出页面，并把一次性欢迎吊牌交给根导航。
  ///
  /// 等 pop 转场走完再写入队列，避免吊牌盖住退出动画；固定延迟只在正常动效下
  /// 生效，减少动效模式立即展示。
  Future<void> _finishQuickCreation(FirstUsePet pet) async {
    if (_finishing) return;
    _finishing = true;
    FocusScope.of(context).unfocus();
    if (widget.warmHomeOnSave) {
      await _ensureWarmHome(pet);
    }
    if (!mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final delay = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : PetMotion.slow;
    _handoffClosed = true;
    Navigator.of(context).pop(pet);
    Future<void>.delayed(delay, () {
      container.read(pendingPetWelcomeProvider.notifier).show(pet);
    });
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
  Future<void> _warmHomeFor(FirstUsePet pet) async {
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
        if (state.submitState == PetCreationSubmitState.submitting ||
            state.submitState == PetCreationSubmitState.success) {
          return;
        }
        _close();
        break;
      case PetCreationStage.breed:
        notifier.backToType();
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
    final photo = await showAvatarSettingFlow(
      context: context,
      ref: ref,
      shape: AvatarEditorShape.roundedSquare,
      cameraHint: widget.messages.petAvatarPhotoHint,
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
          nameController: _petName,
          petAgeChoice: state.petAgeChoice,
          petAgeMonths: state.petAgeMonths,
          submitting:
              state.submitState == PetCreationSubmitState.submitting ||
              state.submitState == PetCreationSubmitState.success,
          onBack: _handleBack,
          onSelected: (species) => notifier.setPetType(species.label),
          onAgeChanged: (choice, months) =>
              notifier.setPetAge(choice, months: months),
          onNext: (name) => unawaited(notifier.createPetFromType(name)),
        );
      case PetCreationStage.breed:
        return PetBreedPickerPage(
          messages: messages,
          safeTop: safe.top,
          safeBottom: safe.bottom,
          petType: state.petType,
          selectedBreed: state.petBreed,
          onBack: _handleBack,
          onSelected: (species, breed) =>
              notifier.selectBreedFromCatalog(species: species, breed: breed),
          creationWizard: true,
          onNext: notifier.continueFromBreed,
        );
      case PetCreationStage.celebrating:
        return PetCreationCelebrationPage(
          safeTop: safe.top,
          safeBottom: safe.bottom,
          messages: messages,
          petName: state.draftName,
          petType: state.petType,
          petBreed: state.petBreed,
          submitState: state.submitState,
          errorMessage: state.formError,
          onBack: _handleBack,
          onStartExperience: () => unawaited(notifier.startExperience()),
          onFinishCelebration: () => unawaited(_finishCelebration()),
        );
      case PetCreationStage.profile:
        return NewUserPetCreatePage(
          safeTop: safe.top,
          safeBottom: safe.bottom,
          petName: _petName,
          petType: state.petType,
          petBirthMonth: state.petBirthMonth,
          currentDate: _now,
          petBreed: state.petBreed,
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
          onClosePhotoSource: notifier.closePhotoSource,
          onSelectPhoto: notifier.selectPhoto,
          onPetSex: notifier.setPetSex,
          onChooseAge: notifier.chooseAge,
          onChooseWeight: notifier.chooseWeight,
          onClosePicker: notifier.closePicker,
          onSelectAge: notifier.selectAge,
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
    required this.petName,
    required this.petType,
    required this.petBirthMonth,
    required this.currentDate,
    required this.petBreed,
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
    required this.onClosePhotoSource,
    required this.onSelectPhoto,
    required this.onPetSex,
    required this.onChooseAge,
    this.onChooseWeight,
    required this.onClosePicker,
    required this.onSelectAge,
    this.onSelectWeight,
    required this.onSave,
    super.key,
  });

  final double safeTop;
  final double safeBottom;
  final TextEditingController petName;
  final String petType;
  final PetBirthMonth petBirthMonth;
  final DateTime currentDate;
  final String petBreed;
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
  final VoidCallback onClosePhotoSource;
  final VoidCallback onSelectPhoto;
  final ValueChanged<PetSex> onPetSex;
  final VoidCallback onChooseAge;

  final VoidCallback? onChooseWeight;
  final VoidCallback onClosePicker;
  final ValueChanged<PetBirthMonth> onSelectAge;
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

  /// 表单「毛色」行的展示值（**只读**）：取自所选品种在目录里自带的颜色。
  ///
  /// `null` / 空串 = 没有毛色（裸名品种）：整行（含标签）不显示。
  String? get _hairColorLabel {
    final messages = ref.read(firstUseMessagesProvider);
    final label = petBreedOptionFor(
      widget.petBreed,
    )?.hairColorDisplayName(messages.language);
    final trimmed = label?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  @override
  void dispose() {
    widget.onInternalBackChanged(null);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(firstUseMessagesProvider);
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
                                // 舞台与「毛球小屋」主页同款：复用 [PetStageCard]，
                                // 按当前物种播放主页当前使用的通用猫 / 狗 webp；不再按品种、
                                // 年龄、毛色解析旧版默认形象。
                                RepaintBoundary(
                                  child: _PetCreateStage(
                                    messages: messages,
                                    petType: widget.petType,
                                    petBreed: widget.petBreed,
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

class _PetCreateStage extends StatelessWidget {
  const _PetCreateStage({
    required this.messages,
    required this.petType,
    required this.petBreed,
    this.reduceMotion = false,
  });

  final FirstUseMessageCatalog messages;
  final String petType;
  final String petBreed;

  /// 滚动期间为 true：舞台切静态首帧，避免动图逐帧解码和滚动一起掉帧。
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
    final isCat = petBreedSpeciesOf(petType) == PetBreedSpecies.cat;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PetStageCard(
          key: const ValueKey('new-user-pet-create-hero'),
          animationAsset: isCat
              ? PetAssets.homeCatDefaultAnimation
              : PetAssets.homeDogDefaultAnimation,
          stillAsset: isCat
              ? PetAssets.homeCatDefaultAnimationStill
              : PetAssets.homeDogDefaultAnimationStill,
          reduceMotion: reduceMotion,
        ),
        const SizedBox(height: PetSpacing.s3),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: PetStageIdentityBar(
            identityKey: const ValueKey('new-user-pet-hero-identity'),
            identityValue: identityValue,
            identityLeadingIcon: identityAvatar,
          ),
        ),
      ],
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
              messages.createPetProfileTitle,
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
    required this.placeholderAsset,
    required this.uploading,
    required this.onTap,
  });

  final FirstUseMessageCatalog messages;
  final Uint8List? photoBytes;
  final String placeholderAsset;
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
          placeholderAsset: placeholderAsset,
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

  /// 「毛色」行的展示值：**只读固定值**（所选品种自带的颜色），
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
    final placeholderAsset =
        petBreedAvatarAssetFor(petBreed, petType) ?? PetAssets.breedDogGeneric;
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
                placeholderAsset: placeholderAsset,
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
