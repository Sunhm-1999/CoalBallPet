import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
// 组2 已停用（home_idle_generation 专属待机形象，2026-10-04）：
// import '../app/providers/digital_pet_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../data/pet_breed_catalog.dart';
import '../data/pet_demo_data.dart';
import '../device/device_list_controller_notifier.dart';
import '../first_use/first_use_messages.dart';
import '../first_use/first_use_models.dart';
import '../first_use/first_use_repository.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_bottom_nav.dart';
import '../widgets/tab_shell_bridge.dart';
import 'devices_page.dart';
import 'main_tab_page.dart';
import 'new_user_device_setup_controller_notifier.dart';
import 'new_user_device_setup_types.dart';
import 'new_user_home_flow_overlays.dart';
import 'new_user_pet_creation_flow.dart';
import 'new_user_picker_widgets.dart';
import 'new_user_onboarding_guide.dart';
import 'profile_page.dart';

class NewUserHomePage extends ConsumerStatefulWidget {
  const NewUserHomePage({
    this.registrationEntry = false,
    this.sharedPetInvitationCode,
    this.tabShellBridge,
    super.key,
  });

  final bool registrationEntry;
  final String? sharedPetInvitationCode;

  /// 主 Tab 外壳桥：非空表示本页作为 `MainTabPage` 的毛球小屋 Tab 内嵌
  /// （无宠物入口 `/new-user-home` 走这条），此时本页不渲染自己的底部导航与
  /// [PopScope]，Tab 切换/返回/浮层让位全部委托外壳统一处理——与设备页、
  /// 福利中心、我的页的内嵌约定完全一致。
  final TabShellBridge? tabShellBridge;

  @override
  ConsumerState<NewUserHomePage> createState() => _NewUserHomePageState();
}

class _NewUserHomePageState extends ConsumerState<NewUserHomePage>
    with AutomaticKeepAliveClientMixin {
  bool _navProviderSynced = false;
  bool _showDeviceSetup = false;

  bool _petCreated = false;
  bool _deviceBound = false;
  Object _deviceFlowScope = Object();

  /// 注册礼弹窗只处理一次（弹窗确认 / 返回 / 外壳返回三条路都可能推进）。

  /// 注册礼金额：弹窗是独立路由，不会跟着本页 `setState` 重建，所以金额用
  /// notifier 推给弹窗（注册礼数据 mount 之后才异步到手，见 `_loadOrdersAssets`）。

  // 输入框预填值：宠物昵称与设备名是**文案**（用户可改，不是落库值），按语言取；
  // Wi-Fi 名称 / 密码是 **SSID 与口令值**（见 `_WifiNetworkPickerOverlay._networks`
  // 里那一份同样不译的网络名），任何语言下都保持原样。
  late final TextEditingController _petName;
  final _wifiName = TextEditingController(text: '毛球的家');
  final _wifiPassword = TextEditingController(text: 'maoqiu2026');
  late final TextEditingController _deviceName;

  /// 预览兜底订单数据源：这里的默认值只是 `didChangeDependencies` 之前的占位，
  /// 实际生效的是同方法里按当前语言取的赋值（`PreviewOrdersRepository(language:)`）。
  DateTime get _now => ref.read(appClockProvider)();

  FirstUseRepository get _repository =>
      ref.read(firstUseRepositoryProvider) ?? const PreviewFirstUseRepository();

  FirstUseMessageCatalog get _messages => ref.read(firstUseMessagesProvider);

  String get _devicePrimaryPet => _petName.text.trim().isEmpty
      ? ref.read(firstUseMessagesProvider).defaultPetName
      : _petName.text.trim();

  DeviceSetupFlowArgs get _deviceFlowArgs => (primaryPet: _devicePrimaryPet);

  DeviceSetupFlowControllerNotifier get _deviceFlowNotifier => ref.read(
    deviceSetupFlowStateProvider((_deviceFlowScope, _deviceFlowArgs)).notifier,
  );

  DeviceSetupFlowState get _deviceState => ref.read(
    deviceSetupFlowStateProvider((_deviceFlowScope, _deviceFlowArgs)),
  );

  /// 内嵌主 Tab 外壳时需要保持页面存活（切走再切回不重建引导进度/浮层状态）。
  /// 独立路由模式下没有 KeepAlive 宿主，返回 false 即可。
  @override
  bool get wantKeepAlive => widget.tabShellBridge != null;

  /// 需要底栏**让位**（整块隐藏）的浮层：整页接管的**宠物档案创建**与**设备配网**。
  ///
  /// 这两种浮层自己就是整页流程，底部由它们的内容接管，底栏留着反而挡路。
  ///
  /// **2026-10-26 起注册引导的「宠物」那一步不再让位**（用户口径：「提示出来后，底部的
  /// 导航栏没有呀」）。历史上这一步让位是因为气泡挂在两步按钮**下方**、按钮按设计标线
  /// 不能动，当时判断「只有收起底栏才放得下」（2026-10-22 口径「被导航栏压住了」）。
  /// 现在按当前机型实测，气泡底沿（约 670dp）仍在底栏上界（约 688dp）之上、两者不重叠，
  /// 因此恢复底栏：它跟页面一起被压暗（见 [_shellNavDimmed]）、不可点，
  /// 与引导其它阶段同一层视觉。
  bool get _shellNavHidden => _showDeviceSetup;

  /// 需要底栏**留在原地、但一起被压暗**的浮层：注册引导的**全部**阶段
  /// （「恭喜获得注册礼」弹窗 → 毛球飞入 → 积分 → 宠物）。
  ///
  /// 它们把整页压暗、只在局部留高亮；底栏是画在页面之上的独立一层，早先的做法是直接让位
  /// （Offstage），但那样底部会露出一块**空灰**（用户口径 2026-10-10：「怎么底部导航栏没有
  /// 显示出来」）。现在改为「底栏留在原地 + 由外壳把底栏**自身绘制的内容**染上同色压暗 +
  /// 不可点」：底栏矩形里没画东西的地方（贴底栏圆角之外、横幅左右留白）原样透出页面那层
  /// 已压暗的背景，整条底栏与页面其余部分保持同一层视觉——**不能再**在底栏矩形上盖一块
  /// 矩形色，那会把同一块背景压两次、露出两条偏黑的边（用户口径 2026-10-10 第二轮）。
  ///
  /// 把浮层开关同步给外壳：**让位**与**只压暗**分别下发。
  void _syncShellOverlay() {
    final bridge = widget.tabShellBridge;
    bridge?.setOverlayOpen(_shellNavHidden);
  }

  /// 外壳的系统返回处理：逐层关掉本页浮层，返回 true 表示已消费。
  bool _shellRoutePopAllowed() => !_shellNavHidden;

  void _handleShellBack() {
    if (_showDeviceSetup) {
      _handleDeviceBack();
    }
  }

  @override
  void initState() {
    super.initState();
    final messages = ref.read(firstUseMessagesProvider);
    _petName = TextEditingController(text: messages.defaultPetName);
    _deviceName = TextEditingController(text: messages.defaultDeviceName);
    // 埋点：进首用首页（04-A §4 `guide_view`，页面型事件）。首帧之后上报，
    // 避开 build 期间入队，也让公共属性（屏幕尺寸）先稳定。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(analyticsClientProvider)
          .track(
            AnalyticsEventKey.guideView,
            etype: AnalyticsEtype.page,
            pageId: AnalyticsPageId.onboardNewUserHome,
            flowId: AnalyticsFlowId.onboardGuide,
            params: <String, Object?>{
              'hasPet': _petCreated,
              'hasDevice': _deviceBound,
            },
          );
    });
    final bridge = widget.tabShellBridge;
    if (bridge != null) {
      bridge.attach(
        handleBack: _handleShellBack,
        routePopAllowed: _shellRoutePopAllowed,
      );
      // 首帧的让位状态必须补一次：新手引导在 `registrationEntry` 下开局就是
      // 满铺浮层。写入会通知外壳的 ValueListenableBuilder（正在 build/layout
      // 中的兄弟子树），因此推迟到本帧结束。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncShellOverlay();
      });
    }
  }

  @override
  void dispose() {
    widget.tabShellBridge?.detach();
    _petName.dispose();
    _wifiName.dispose();
    _wifiPassword.dispose();
    _deviceName.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 主 Tab 外壳内嵌时由外壳负责初始 Tab，避免与 PageView 竞争；
    // 独立路由进入时仍保持「回到毛球小屋 Tab 0」的原有行为。
    if (!_navProviderSynced && widget.tabShellBridge == null) {
      _navProviderSynced = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(selectedTabProvider.notifier).select(0);
      });
    }
  }

  /// 打开「创建宠物」页：与「我的」页 /「添加分享宠物」**同一套** `petSlideRoute`
  /// 不透明路由（从右往左滑入）。
  ///
  /// 历史（用户口径 2026-11-20：「为啥就毛球小屋，点击创建宠物会闪一下进入呢，
  /// 我的页面……点击创建宠物就是正常的从右往左滑动进入」）：这里原本是**页面内嵌
  /// 覆盖层**（`NewUserHomePetCreateOverlay`）——`setState` 直接整页替换、没有转场，
  /// 同一帧外壳底栏又用 `Offstage` 瞬间让位，加上覆盖层首帧是不透明底未就绪的透明
  /// 外壳，三件事叠起来真机就读成「闪一下」。现在改走路由后与「我的」页逐帧一致。
  Future<void> _openPetEditor() async {
    FocusScope.of(context).unfocus();
    hideFurballToast();
    // 埋点：进创建宠物流程（04-A §10 `pet_create.start`，entry=guide）。本页是无宠物
    // 账号的首用首页，两个入口（普通引导卡 / 注册引导遮罩）都走这一条。
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.start,
          etype: AnalyticsEtype.click,
          pageId: AnalyticsPageId.onboardNewUserHome,
          flowId: AnalyticsFlowId.petCreate,
          params: const <String, Object?>{'entry': 'guide'},
        );
    final pet = await Navigator.of(context).push<FirstUsePet>(
      petSlideRoute<FirstUsePet>(
        pageBuilder: (_) => PetCreationFlowPage(
          repository: _repository,
          messages: _messages,
          now: ref.read(appClockProvider),
          // 无宠物毛球小屋：创建成功后直接进 `/home`，所以在庆祝页成功态里把
          // 首页首帧预热好再退出（用户 2026-12-03：不要「保存后先看到一个半成品首页」）。
          warmHomeOnSave: widget.registrationEntry,
        ),
      ),
    );
    if (!mounted || pet == null) return;
    final birthDate = pet.birthDate;
    _handlePetSaved(
      pet,
      birthDate == null ? null : PetBirthMonth.fromDateTime(birthDate),
    );
  }

  /// 上报首用引导的步骤推进（04-A §4 `guide_step`）。
  void _trackGuideStep(String step, {bool skipped = false}) {
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.guideStep,
          etype: AnalyticsEtype.step,
          pageId: AnalyticsPageId.onboardNewUserHome,
          flowId: AnalyticsFlowId.onboardGuide,
          params: <String, Object?>{'step': step, 'skipped': skipped},
        );
  }

  Future<void> _openHomeWithInitialPet(PetDemoProfile pet) {
    ref.read(homeInitialPetProvider.notifier).set(pet);
    return Navigator.of(context).pushReplacementNamed('/home');
  }

  void _openDeviceSetup() {
    FocusScope.of(context).unfocus();
    hideFurballToast();
    // 埋点：首用引导里的「添加设备」（04-A §4 `guide_device_entry`）。
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.guideDeviceEntry,
          etype: AnalyticsEtype.click,
          pageId: AnalyticsPageId.onboardNewUserHome,
          flowId: AnalyticsFlowId.onboardGuide,
          params: const <String, Object?>{'entryPoint': 'guide'},
        );
    _deviceFlowScope = Object();
    setState(() => _showDeviceSetup = true);
    _syncShellOverlay();
  }

  void _closeDeviceSetup() {
    FocusScope.of(context).unfocus();
    setState(() => _showDeviceSetup = false);
    _syncShellOverlay();
  }

  void _handleDeviceBack() {
    final state = _deviceState;
    if (state.exitConfirmationOpen) {
      _deviceFlowNotifier.dismissExitConfirmation();
      return;
    }
    if (state.wifiPickerOpen) {
      _deviceFlowNotifier.closeWifiPicker();
      return;
    }
    if (state.petPickerOpen) {
      _deviceFlowNotifier.closePetPicker();
      return;
    }
    FocusScope.of(context).unfocus();
    switch (state.flow) {
      case DeviceSetupFlowStage.scanHome:
        _closeDeviceSetup();
        return;
      case DeviceSetupFlowStage.wifiConfig:
      case DeviceSetupFlowStage.phoneQr:
      case DeviceSetupFlowStage.naming:
      case DeviceSetupFlowStage.connecting:
        _deviceFlowNotifier.openExitConfirmation();
        return;
      case DeviceSetupFlowStage.bluetoothSearching:
      case DeviceSetupFlowStage.bluetoothFound:
      case DeviceSetupFlowStage.connectionType:
        _deviceFlowNotifier.resetToScanHome();
        return;
    }
  }

  void _cancelDeviceExitConfirmation() =>
      _deviceFlowNotifier.cancelExitConfirmation();

  void _confirmDeviceExitConfirmation() {
    _deviceFlowNotifier.confirmExitConfirmation();
    FocusScope.of(context).unfocus();
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _showDeviceSetup = false);
    _syncShellOverlay();
  }

  /// 设备绑定流程收尾：关掉覆盖层并进入毛球小屋。
  ///
  /// 还没有宠物时不跳 `/home`（无宠物的首页会立刻重定向回本页，设备步骤也会被
  /// 重置成未完成）：留在引导页把设备步骤标成已完成，等用户创建宠物后再进首页。
  void _completeDeviceBinding() {
    final hasPet = _petCreated;
    setState(() {
      _deviceBound = true;
      _showDeviceSetup = false;
    });
    _syncShellOverlay();
    // 埋点：引导里的「绑定设备」这一步完成（04-A §4 `guide_step.device`）。
    _trackGuideStep('device');
    // 设备列表是跨页共享的（设备 Tab 读同一份）：绑定成功后刷新，避免之前看过
    // 空态的设备页仍停在旧清单。预览 / 测试没有设备仓储时 refresh 是安全 no-op。
    unawaited(ref.read(deviceListStateProvider.notifier).refresh());
    if (hasPet) {
      _showToast(ref.read(firstUseMessagesProvider).welcomeHomeToast);
    }
    _finishDeviceBinding(hasPet);
  }

  /// 绑定流程完全收尾：有宠物直接进毛球小屋；还没宠物就留在首用首页，
  /// 提示设备已添加并让设备步骤保持已完成。
  void _finishDeviceBinding(bool hasPet) {
    if (!mounted) return;
    if (!hasPet) {
      _showToast(ref.read(firstUseMessagesProvider).deviceAddSuccess);
      return;
    }
    unawaited(Navigator.of(context).pushReplacementNamed('/home'));
  }

  void _handlePetSaved(FirstUsePet pet, PetBirthMonth? birthMonth) {
    // 路由版只回传宠物本身（生日在 `birthDate` 里，可能为空）：有月份就用它算年龄
    // 文案，没有就交给 `FirstUsePet.ageYears` 那一档兜底。
    final resolvedBirthMonth =
        birthMonth ??
        (pet.birthDate == null
            ? null
            : PetBirthMonth.fromDateTime(pet.birthDate!));
    final homePet = _toHomePet(
      pet,
      fallbackAgeLabel: resolvedBirthMonth == null
          ? null
          : petAgeText(resolvedBirthMonth, _now, _messages.language),
    );
    // 建档页里输入的昵称回填到这里：引导卡文案与后续「绑定设备」的默认宠物名
    // （`_devicePrimaryPet`）都读这个 controller。
    _petName.text = pet.name;
    // 埋点：引导里的「创建宠物」这一步完成（04-A §4 `guide_step.pet`）。
    _trackGuideStep('pet');
    if (widget.registrationEntry) {
      // 创建的确认已经在庆祝页给过（「创建好啦！」并以「带它回家」收尾，见
      // `PetCreationFlowPage.warmHomeOnSave`）；这里**不再**弹跨页 toast：
      // 它居中 1.8s，会正好盖在首页宠物卡与「小屋」按钮上（用户 2026-12-03 截图）。
      // 首页首帧要用的 pets / dashboard / 钱包也已在庆祝页成功态里预热好。
      unawaited(_openHomeWithInitialPet(homePet));
      return;
    }
    setState(() => _petCreated = true);
    _syncShellOverlay();
  }

  PetDemoProfile _toHomePet(FirstUsePet pet, {String? fallbackAgeLabel}) {
    final messages = _messages;
    // 物种 / 品种是**落库值**（`petType` / `petBreed` 一律中文），这里只做展示映射：
    // 物种走 `PetBreedSpecies.displayLabel`，品种走 `petBreedDisplayName`
    // （命中目录按语言给名，服务端值原样返回）。
    final speciesLabel = pet.species == PetSpecies.cat
        ? PetBreedSpecies.cat.displayLabel(messages.language)
        : PetBreedSpecies.dog.displayLabel(messages.language);
    final breedLabel = pet.breed?.trim();
    final avatarUrl = pet.avatarUrl?.trim();
    final ageLabel = switch (pet.ageYears) {
      0 => messages.ageYoungLabel,
      6 when fallbackAgeLabel == messages.ageSixPlusLabel =>
        messages.ageSixPlusLabel,
      final years? => messages.ageYearsLabel(years),
      null => fallbackAgeLabel ?? messages.ageUnknownLabel,
    };
    return PetDemoProfile(
      petId: pet.petId,
      name: pet.name,
      meta:
          '${breedLabel == null || breedLabel.isEmpty ? speciesLabel : petBreedDisplayName(breedLabel, messages.language)} · $ageLabel',
      image: pet.species == PetSpecies.cat
          ? PetAssets.petCat
          : PetAssets.petSamoyed,
      networkImageUrl: avatarUrl == null || avatarUrl.isEmpty
          ? null
          : avatarUrl,
      companionDays: 0,
      weight: 0,
      waterCount: 0,
      waterTotal: messages.zeroWaterTotal,
      mealCount: 0,
      mealTotal: messages.zeroMealTotal,
      activityMinutes: 0,
      sex: pet.sex,
      sharedByDisplayName: pet.sharedByDisplayName,
    );
  }

  /// 独立路由模式下的底栏切换（内嵌主 Tab 外壳时底栏由外壳渲染，走
  /// `MainTabPage` 的 PageView 切换，不会走到这里）。
  ///
  /// 三个 Tab 必须一一对应：第 1 项是设备、第 2 项是我的。
  Future<void> _onBottomNavSelected(int index) async {
    if (index == 0) {
      if (ref.read(selectedTabProvider) != 0) {
        ref.read(selectedTabProvider.notifier).select(0);
      }
      return;
    }

    final previousIndex = ref.read(selectedTabProvider);
    ref.read(selectedTabProvider.notifier).select(index);
    final page = switch (index) {
      MainTabIndex.health => const MainTabPage(
        navEntryIndex: MainTabIndex.health,
      ),
      MainTabIndex.devices => DevicesPage(navEntryIndex: previousIndex),
      _ => ProfilePage(navEntryIndex: previousIndex),
    };
    await Navigator.of(context).push<void>(
      petSlideRoute<void>(
        animate: true,
        slideFromRight: index > previousIndex,
        pageBuilder: (_) => page,
      ),
    );
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
      ref.read(selectedTabProvider.notifier).select(0);
    }
  }

  void _showToast(String message) {
    showFurballToast(context, message: message);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // 语言变化要让整页（含顶栏语义标签与两张引导卡）跟着重建。
    final messages = ref.watch(firstUseMessagesProvider);
    // 内嵌到主 Tab 外壳时底部导航由外壳渲染，本页不监听 Tab 变化，
    // 避免切 Tab 时整页重建。
    final selectedTab = widget.tabShellBridge == null
        ? ref.watch(selectedTabProvider)
        : 0;
    final preview = ref.watch(newUserPreviewProvider);
    final page = AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFFF5F6F8),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        extendBody: true,
        backgroundColor: Colors.transparent,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final shellWidth = math.min(
              constraints.maxWidth,
              PetLayout.contentMaxWidth,
            );
            final safe = MediaQuery.paddingOf(context);
            final scaleY = constraints.maxHeight / 844;
            final navTop = constraints.maxHeight - safe.bottom - 88;
            final desiredGuideTop = safe.top + 206.607 * scaleY;
            final guideTop = math.min(desiredGuideTop, navTop - 20 - 372);
            return Center(
              child: SizedBox(
                key: const ValueKey('new-user-home-canvas'),
                width: shellWidth,
                height: constraints.maxHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Positioned.fill(
                      child: RepaintBoundary(
                        child: PetAppBackground(
                          key: ValueKey('new-user-home-background'),
                        ),
                      ),
                    ),
                    Positioned(
                      key: const ValueKey('new-user-guide'),
                      left: 20,
                      right: 20,
                      top: guideTop,
                      height: 372,
                      child: RepaintBoundary(
                        child: NewUserOnboardingGuide(
                          messages: messages,
                          petCreated: _petCreated,
                          deviceBound: _deviceBound,
                          petName: _petName.text.trim(),
                          onCreatePet: _openPetEditor,
                          onBindDevice: _openDeviceSetup,
                        ),
                      ),
                    ),
                    if (widget.tabShellBridge == null)
                      Positioned(
                        key: const ValueKey('new-user-bottom-nav'),
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: RepaintBoundary(
                          child: _NewUserBottomNav(
                            selectedIndex: selectedTab,
                            onSelected: _onBottomNavSelected,
                          ),
                        ),
                      ),
                    if (_showDeviceSetup)
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: NewUserHomeDeviceSetupOverlay(
                            scopeKey: _deviceFlowScope,
                            args: _deviceFlowArgs,
                            safeTop: safe.top,
                            safeBottom: safe.bottom,
                            preview: preview,
                            wifiName: _wifiName,
                            wifiPassword: _wifiPassword,
                            deviceName: _deviceName,
                            onBack: _handleDeviceBack,
                            onCancelExit: _cancelDeviceExitConfirmation,
                            onConfirmExit: _confirmDeviceExitConfirmation,
                            onCompleted: _completeDeviceBinding,
                            onShowToast: _showToast,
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
    );
    // 内嵌主 Tab 外壳：底栏与系统返回由外壳统一接管（见 `_shellRoutePopAllowed`
    // / `_handleShellBack`），本页不再叠一层 `PopScope`。
    if (widget.tabShellBridge != null) return page;
    return PopScope(
      canPop: !_showDeviceSetup,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleShellBack();
      },
      child: page,
    );
  }
}

class _NewUserBottomNav extends StatelessWidget {
  const _NewUserBottomNav({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return PetBottomNav(
      htmlHomeStyle: true,
      dockedStyle: true,
      showAvatar: false,
      selectedIndex: selectedIndex,
      onSelected: onSelected,
    );
  }
}
