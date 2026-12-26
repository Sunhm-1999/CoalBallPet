import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import '../native_amap/native_amap_preloader.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/controller_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../app/providers/pet_walk_progress_providers.dart';
import '../app/providers/profile_providers.dart';
import '../app/providers/realtime_providers.dart';
import '../app/screen_orientation.dart';
import '../auth/auth_models.dart';
import '../config/app_config.dart';
import '../config/app_log.dart';
import '../data/camera_feed_mock_data.dart';
import '../data/pet_demo_data.dart';
import '../device/camera_event_models.dart';
import '../device/device_control_models.dart';
import '../device/camera_ptz_controller_notifier.dart';
import '../device/camera_ptz_repository.dart';
import '../device/device_list_controller_notifier.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../device/camera_ai_models.dart';
import '../device/camera_ai_repository.dart';
import '../device/camera_message_upgrade_config.dart';
import '../home/home_controller_notifier.dart';
import '../home/home_models.dart';
import '../home/home_repository.dart';
import '../orders/device_service_package_controller_notifier.dart';
import '../orders/device_service_package_models.dart';
import '../orders/orders_repository.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_illustration_background.dart';
import '../widgets/pet_bottom_nav.dart';
import '../widgets/furball_toast.dart';
import '../widgets/prototype_pull_to_refresh.dart';
import '../widgets/tab_shell_bridge.dart';
import '../widgets/camera_live_share_sheet.dart';
import '../webrtc/webrtc_share_models.dart';
import '../webrtc/webrtc_live_models.dart';
import '../webrtc/webrtc_live_bridge.dart';
import 'camera_card_review_page.dart';
import 'camera_ai_controller_notifier.dart';
import 'camera_ai_service_page.dart';
import 'camera_ai_upgrade_page.dart';
import 'camera_message_detail_page.dart';
import 'camera_messages_page.dart';
import 'device_data_isolation.dart';
import 'device_add_flow_page.dart';
import 'main_tab_page.dart';
import 'profile_page.dart';
import 'devices_camera_live_provider.dart';
import 'devices_camera_pages.dart';
import 'devices_collar_detail_controller_notifier.dart';
import 'devices_collar_pet_binding_entry.dart';
import 'devices_collar_tabs.dart';
import 'devices_feeder_daily_highlights_list_page.dart';
import 'devices_feeder_daily_highlights_playback_page.dart';
import 'devices_feeder_litter_providers.dart';
import 'devices_feeder_plan_records_controller_notifier.dart';
import 'devices_feeder_storage_controller_notifier.dart';
import 'devices_feeding_summary_controller_notifier.dart';
import 'devices_image_precache.dart';
import 'devices_schedules_controller_notifier.dart';
import 'devices_water_level_controller_notifier.dart';
import 'devices_common.dart';
import 'devices_main_widgets.dart';
import 'devices_message_detail_layer.dart';
import 'devices_page_layers.dart';
import 'devices_page_state_provider.dart';
import 'device_home/device_home_board.dart';
import 'device_home/device_home_manager_sheet.dart';
import 'device_home/device_home_models.dart';
import 'device_home/device_home_selection_provider.dart';
import '../l10n/generated/app_localizations.dart';
import 'home_detail_pages.dart';

import '../theme/pet_typography.dart';

export 'devices_collar_pages.dart' show CollarMovementRoutePage;
export 'devices_main_widgets.dart' show homePetByPetId, devicePlayPath;

const _webRtcCompanyId = String.fromEnvironment(
  'WEBRTC_COMPANY_ID',
  defaultValue: 'xiaohe_paas_test',
);
const _webRtcProductId = String.fromEnvironment(
  'WEBRTC_PRODUCT_ID',
  defaultValue: 'xiaohe_paas_test',
);
const _webRtcLicense = String.fromEnvironment(
  'WEBRTC_LICENSE',
  defaultValue: 'xiaohe_paas_test',
);
const _webRtcDeviceTokenUserId = String.fromEnvironment(
  'WEBRTC_DEVICE_TOKEN_USER_ID',
  defaultValue: '15662166152',
);

class DevicesPage extends ConsumerStatefulWidget {
  const DevicesPage({
    this.navEntryIndex = 0,
    this.selectedPet,
    this.homePets,
    this.initialDevice,
    this.tabShellBridge,
    super.key,
  });

  final int navEntryIndex;
  final PetDemoProfile? selectedPet;
  final List<HomePet>? homePets;

  /// 指定要直接打开的设备详情。
  ///
  /// 与 [devicesInitialDetailProvider] 的区别：那个只带设备**类型**，多设备时只能
  /// 落到该类型的第一台；外部入口按 license 命中具体设备时用它，保证打开的是目标设备，
  /// 而不是同类型的另一台。
  final DeviceSummary? initialDevice;

  /// 主 Tab 外壳桥：非空表示本页作为 [MainTabPage] 的设备 Tab 内嵌，
  /// 此时不渲染自身底部导航与 PopScope，返回/回顶行为委托外壳统一处理。
  final TabShellBridge? tabShellBridge;

  @override
  ConsumerState<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends ConsumerState<DevicesPage>
    with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  final Object _scopeKey = Object();
  final ScrollController _scrollController = ScrollController();
  bool _navEntryScheduled = false;
  bool _cameraLifecyclePaused = false;

  /// 分享直播：会话以 `Mode="relay"` 起流（平台汇聚，观众可多路观看）。
  bool _cameraShareRelayRequested = false;
  Timer? _videoTimer;

  /// 配网绑定成功后的补偿刷新定时器（服务端在线状态有滞后）。
  final List<Timer> _deviceListRefreshTimers = <Timer>[];

  /// 设备清单首屏失败的自动补拉定时器（见 [_syncDeviceListRetry]）。
  Timer? _deviceListRetryTimer;

  /// 已连续补拉的次数（退避阶梯用；拿到清单结论或改走不可重试失败时归零）。
  int _deviceListRetryAttempts = 0;

  bool _initialDetailScheduled = false;
  bool _enteredWithInitialDetail = false;
  DeviceKind? _pendingInitialDetail;
  DeviceRepository _deviceRepository = const PreviewDeviceRepository();
  bool _deviceControllerResolved = false;
  bool _usesProviderDeviceList = false;
  bool _deviceProviderListenerAttached = false;

  /// 设备词表：事件回调里按需取当前语言目录（`ref.read`，不用快照字段，
  /// 避免切换语言后回调仍用旧语种）。
  DeviceMessageCatalog get _deviceMessages => ref.read(deviceMessagesProvider);

  int _handledDeviceFailureSequence = 0;

  /// 本页面实例是否已经为「跨会话残留的会话类失败态」自动补拉过一次
  /// （见 [_ensureDeviceListInitializedIfNeeded] 的闩锁说明）。
  bool _staleSessionFailureRetried = false;

  late final DevicesPageControllerNotifier _pageNotifier;
  late final DeviceCameraLiveControllerNotifier _cameraNotifier;
  late final CameraPtzControllerNotifier _ptzController;

  /// §6 P2-3 设备页图片预取（只执行一次、按展示尺寸解码）。
  late final DeviceImagePrecache _imagePrecache = DeviceImagePrecache(
    (target) => precacheImage(
      ResizeImage(AssetImage(target.asset), width: target.width),
      context,
    ),
  );

  /// 本次页面会话是否发起过真实直播：用于区分「原型/预览本地对讲」与
  /// 「真实直播连接中/后台恢复重启窗口」，避免重启空窗期被误当预览路径假成功。
  bool _cameraLiveStarted = false;

  /// 设备访问 token 是否已在后台预取；只发一次鉴权 HTTP，不建流。
  bool _cameraTokenPrefetched = false;

  /// 「每日精彩」播放页是否正在打开：挡住同一帧内的快速连点，避免压入两层播放页。
  bool _dailyHighlightOpening = false;

  /// 「每日精彩」视频列表页是否正在打开：同上，避免连点压入两层列表页。
  bool _dailyHighlightsListOpening = false;

  /// 主 Tab 外壳内嵌时需要保持页面存活（切走再切回不重建）。
  @override
  bool get wantKeepAlive => true;

  UserProfile? get _resolvedInitialUserProfile =>
      ref.read(resolvedUserProfileProvider);

  List<HomePet> get _homePets => widget.homePets ?? ref.read(homePetsProvider);

  PetDemoProfile get _selectedPet =>
      widget.selectedPet ??
      ref.read(profileSelectedPetProvider) ??
      demoPets.first;

  String get _selectedPetId {
    final selected = _selectedPet;
    if (selected.petId case final id? when id.isNotEmpty) return id;
    final homePets = _homePets;
    if (homePets.isNotEmpty) {
      for (final pet in homePets) {
        if (pet.name == selected.name) return pet.petId;
      }
      return homePets.first.petId;
    }
    return 'preview:${selected.name}';
  }

  String _collarPetIdFor(DeviceSummary? device) {
    if (device == null) return _selectedPetId;
    final petId = device.petId?.trim();
    return petId == null || petId.isEmpty ? '' : petId;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageNotifier = ref.read(devicesPageStateProvider(_scopeKey).notifier);
    _cameraNotifier = ref.read(
      deviceCameraLiveStateProvider(_scopeKey).notifier,
    );
    _ptzController = ref.read(cameraPtzControllerProvider.notifier);
    final bridge = widget.tabShellBridge;
    if (bridge != null) {
      bridge.attach(
        scrollToTop: () {
          if (!mounted) return;
          unawaited(
            _scrollController.animateTo(
              0,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : PetMotion.normal,
              curve: Curves.easeOutCubic,
            ),
          );
        },
        handleBack: _handleBack,
        routePopAllowed: _pageRoutePopAllowed,
      );
      // 详情/功能/横屏等浮层打开时让主 Tab 导航让位，交给内嵌页自身底部导航。
      ref.listenManual<DevicesPageState>(
        devicesPageStateProvider(_scopeKey),
        (previous, next) => bridge.setOverlayOpen(next.hasOverlay),
        fireImmediately: true,
      );
    }
    // 刻意用空回调「钉住」两个 autoDispose 状态：喂食器/猫砂盆的 UI 状态由
    // 设备页与各自设置子页共用，页面存活期内不能因为无人监听而被回收重置
    // （回调为空是设计，不是漏写）。
    ref.listenManual(feederUiStateProvider, (_, _) {});
    ref.listenManual(litterUiStateProvider, (_, _) {});
    // 同理由：实时流控制器是 autoDispose.family，页面只在 initState 抓一次
    // notifier；没有订阅时 provider 会被回收，捕获到的实例随之失效，起流/音控
    // 全部变成静默空操作（现象：进摄像头详情一直停在静态占位）。
    ref.listenManual(deviceCameraLiveStateProvider(_scopeKey), (_, _) {});
    final initialDevice = widget.initialDevice;
    final initialDeviceId = ref.read(devicesInitialDetailProvider);
    _enteredWithInitialDetail =
        initialDevice != null || initialDeviceId != null;
    _pendingInitialDetail = initialDevice != null
        ? _deviceTypeFromDomain(initialDevice.type)
        : _deviceTypeForId(initialDeviceId);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _pageNotifier.initialize(_pendingInitialDetail, device: initialDevice);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ensureDeviceController();
    if (_usesProviderDeviceList && !_deviceProviderListenerAttached) {
      _deviceProviderListenerAttached = true;
      ref.listenManual<DeviceListState>(
        deviceListStateProvider,
        _handleDeviceProviderChanged,
        fireImmediately: true,
      );
    }
    // §6 P2-3：设备页图片预取只在首次进入时按展示尺寸执行一次（策略见
    // `devices_image_precache.dart`）。
    _imagePrecache.warmOnce(petImage: _selectedPet.image);
    final activeDetail = _pendingInitialDetail;
    if (!_initialDetailScheduled && activeDetail != null) {
      _initialDetailScheduled = true;
      final startsCameraLive = switch (activeDetail) {
        DeviceKind.camera => _cameraDeviceSummary() != null,
        DeviceKind.feeder => _cameraLiveTargetDevice()?.cameraAbility == true,
        _ => false,
      };
      if (startsCameraLive) {
        // 进摄像头设备 / 带摄像头能力的设备详情：提前把当前宠物的走姿素材
        // 拉到本地，进卡回看时游标大概率已经就绪（失败静默，回看页会再试）。
        prefetchPetWalkProgress(ref);
        unawaited(_startCameraLivePlayer());
        return;
      }
      if (MediaQuery.disableAnimationsOf(context)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _pageNotifier.markVideoReady();
        });
      } else {
        final initialDetail = activeDetail;
        _videoTimer = Timer(const Duration(seconds: 3), () {
          if (!mounted) return;
          if (ref.read(devicesPageStateProvider(_scopeKey)).activeDetail !=
              initialDetail) {
            return;
          }
          _pageNotifier.markVideoReady();
        });
      }
    }
    // 主 Tab 外壳内嵌时由外壳负责当前 Tab，避免与 PageView 竞争；
    // 独立路由进入时仍保持「设备 Tab 1」的原有行为。
    //
    // 「带初始详情进入」（首页宠物卡设备入口 / 小屋设备入口）例外：这种路由是
    // 盖在来源页上的设备详情层，自身底栏在详情期间不展示、关闭详情即整页 pop，
    // 并不代表用户切到了「设备」Tab；此时切外壳 Tab 会把被不透明路由盖住的
    // 外壳 PageView 拖到设备 Tab（返回时露出错误页面，且与底栏高亮不一致）。
    if (widget.tabShellBridge == null && !_enteredWithInitialDetail) {
      if (_navEntryScheduled) return;
      _navEntryScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(selectedTabProvider.notifier).select(MainTabIndex.devices);
        }
      });
    }
  }

  @override
  void dispose() {
    widget.tabShellBridge?.detach();
    _videoTimer?.cancel();
    for (final timer in _deviceListRefreshTimers) {
      timer.cancel();
    }
    _deviceListRefreshTimers.clear();
    _deviceListRetryTimer?.cancel();
    _deviceListRetryTimer = null;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_cameraNotifier.disposePlayer());
    unawaited(_ptzController.release());
    if (_pageNotifier.cameraLandscapeVisible) _restoreCameraSystemUi();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 切后台再回前台时，Android 会销毁并重建视频渲染 surface，
    // 播放器连接虽存活（音频正常），但画面无法恢复。这里直接重启直播会话，
    // 让平台视图/渲染器/解码器随新会话重建；设备端已支持会话抢占与关键帧反馈，
    // 重连恢复快，无需用户手动点重试。
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _cameraLifecyclePaused = true;
      // 切后台补发 StopPTZ，防止手指仍按住时电机一直运转。
      unawaited(_ptzController.release());
      return;
    }
    if (state != AppLifecycleState.resumed || !mounted) return;
    if (!_cameraLifecyclePaused) return;
    _cameraLifecyclePaused = false;
    if (!ref.read(deviceCameraLiveStateProvider(_scopeKey)).active) return;
    unawaited(_restartCameraLiveAfterResume());
  }

  /// 后台恢复：先销毁旧会话，留出设备端释放 ICE/TURN 资源的时间，再重建直播会话。
  Future<void> _restartCameraLiveAfterResume() async {
    await _restartCameraLiveAttempt();
  }

  Future<void> _restartCameraLiveAttempt() async {
    await _cameraNotifier.disposePlayer();
    if (!mounted) return;
    // 设备端快速替换会话时 ICE 偶发连不上，留出旧会话释放资源的时间。
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    if (ref.read(deviceCameraLiveStateProvider(_scopeKey)).active) {
      return; // 已有其它路径重建。
    }
    await _startCameraLivePlayer();
  }

  void _ensureDeviceController() {
    if (_deviceControllerResolved) return;
    _deviceControllerResolved = true;
    final providerRepository = ref.read(deviceRepositoryProvider);
    _deviceRepository = providerRepository ?? const PreviewDeviceRepository();
    if (providerRepository == null) {
      _usesProviderDeviceList = false;
      return;
    }
    _usesProviderDeviceList = true;
  }

  List<DeviceSummary> _providerDeviceList() {
    if (!_usesProviderDeviceList) return const <DeviceSummary>[];
    return ref.read(deviceListStateProvider).devices;
  }

  void _handleDeviceProviderChanged(
    DeviceListState? previous,
    DeviceListState next,
  ) {
    if (!mounted) return;
    _ensureDeviceListInitializedIfNeeded(next);
    // 首屏清单是可重试的失败（超时 / 连接 / 服务暂不可用）时排一次退避补拉；
    // 返回值说明「这一发失败正在被自动补拉」，此时不弹失败 toast。
    final deviceListAutoRetrying = _syncDeviceListRetry(next);
    _prefetchCameraAccessToken();
    if (next.devices.any(
          (device) => _deviceTypeFromDomain(device.type) == DeviceKind.collar,
        ) &&
        ref.read(mapEnabledProvider)) {
      // 地图能力关闭时不预热原生地图：预热会提前创建地图容器，属于地图 SDK 调用。
      unawaited(NativeAmapPreloader.warmUp());
    }
    if (next.failureSequence > _handledDeviceFailureSequence) {
      _handledDeviceFailureSequence = next.failureSequence;
      final failure = next.lastFailure;
      // 会话失效不弹 toast（与主页同口径）：登录态问题统一交给 app.dart 的全局
      // 失效弹窗兜底；主动退出登录后在途请求的 401 更不该弹——toast 走根 Overlay，
      // 会挂到退出之后的登录/注册主页上（用户 2026-09-23 二次反馈）。
      if (failure != null &&
          failure.kind != DeviceFailureKind.unauthenticated &&
          // 首屏清单空 + 可重试失败：页面停在「正在同步设备…」并按退避自己补拉，
          // 不是用户此刻需要处理的错误。若不拦，每个退避周期都会再弹一次同一句
          // 「设备同步超时，请稍后重试」。
          !deviceListAutoRetrying) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          // 2026-11-25 用户口径（逐字）：「为啥页面还有设备状态暂时无法同步，请
          // 稍后重试的提示模块，不要哦」——上一轮删掉的是列表首屏那块错误态，这句
          // 仍会以页面中间 toast 的形式出现（`DEVICE_DEPENDENCY_FAILED` 在
          // [DeviceMessageCatalog.presentFailure] 的映射）。该码属于「服务端依赖
          // 暂时不可用」，列表按空态 / 旧数据兜底即可，这里直接静默、不弹。
          if (failure.serverCode == 'DEVICE_DEPENDENCY_FAILED') return;
          final message = _deviceMessages.presentFailure(failure);
          if (message.isNotEmpty) _showToast(message);
        });
      }
    }
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    if (pageState.activeDetail != null) {
      final activeDevice = pageState.activeDevice;
      if (activeDevice == null) {
        for (final device in next.devices) {
          if (_deviceTypeFromDomain(device.type) == pageState.activeDetail) {
            _pageNotifier.resolveActiveDevice(device);
            break;
          }
        }
      } else {
        // 项圈在设置页绑定 / 换绑宠物后，共享清单里的 petId 会变；详情层与功能页
        // 读的是 activeDevice 快照，这里同步一次，避免语音 / 运动仍指向旧宠物。
        for (final device in next.devices) {
          if (device.deviceId == activeDevice.deviceId &&
              (device.petId ?? '') != (activeDevice.petId ?? '')) {
            _pageNotifier.resolveActiveDevice(device);
            break;
          }
        }
      }
    }
    // 摄像头详情早于设备清单落地打开时补起流：首页宠物卡的摄像机入口按
    // **账号设备清单**判定（快照里可能没有这台设备），点进来那一刻清单若还在
    // 飞，`didChangeDependencies` 的起流判定拿不到摄像机设备，详情页会停在
    // 静态占位；清单到手后在这里补一次，与设备 Tab 点卡片进详情（清单已在手）
    // 的行为对齐。只在「摄像机详情已打开且还没起过流」时触发，正常链路里
    // `_cameraLiveStarted` 已为 true，不重复建流。
    if (pageState.activeDetail == DeviceKind.camera &&
        !_cameraLiveStarted &&
        _cameraDeviceSummary() != null) {
      _refreshServicePackagesForActiveDevice();
      unawaited(_startCameraLivePlayer());
    }
  }

  /// Provider 被会话或依赖重建后会回到 [DeviceListPhase.initialLoading]。
  /// 页面只在首次挂载时初始化一次，若没有这个恢复入口就会永久停在转圈态。
  /// `initialize()` 自带在飞合并，因此这里允许重复请求，只按当前状态幂等兜底。
  ///
  /// 第二种要自愈的情况是**上一次会话留下的会话类失败态**（`blockingError` +
  /// `unauthenticated`）：退出登录 / 改密码 / 会话过期都会把这份共享清单打回空态，
  /// 而「本地已无会话」窗口里的补拉会拿到鉴权层合成的 401（见
  /// `RemoteAuthRepository` 的会话收尾标记）。那时若设备页还活着，这条失败就会
  /// 落进共享 provider，并跨会话留到重新登录之后——用户看到整页「登录状态已失效，
  /// 请重新登录」+ 重试，可实际上会话是好的（用户 2026-10-10 真机复现：改密码 →
  /// 重新登录 → 进设备页即见此提示，点重试才恢复）。
  ///
  /// 每个页面实例只自动补拉一次：`blockingError` 的失败序列每次都会推进，不设闩锁
  /// 会在服务端持续 401 时变成请求循环。补拉仍失败时保持原错误态与重试入口。
  void _ensureDeviceListInitializedIfNeeded(DeviceListState state) {
    if (state.devices.isNotEmpty) return;
    final isInitialLoading = state.phase == DeviceListPhase.initialLoading;
    final isStaleSessionFailure =
        state.phase == DeviceListPhase.blockingError &&
        state.lastFailure?.kind == DeviceFailureKind.unauthenticated;

    if (!isInitialLoading && !isStaleSessionFailure) return;
    if (isStaleSessionFailure) {
      if (_staleSessionFailureRetried) return;
      _staleSessionFailureRetried = true;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_usesProviderDeviceList) return;
      final current = ref.read(deviceListStateProvider);
      if (current.devices.isNotEmpty) return;
      if (current.phase == DeviceListPhase.initialLoading) {
        unawaited(ref.read(deviceListStateProvider.notifier).initialize());
        return;
      }
      if (current.phase == DeviceListPhase.blockingError &&
          current.lastFailure?.kind == DeviceFailureKind.unauthenticated) {
        unawaited(ref.read(deviceListStateProvider.notifier).refresh());
      }
    });
  }

  /// 首屏设备清单失败后的**自动补拉**：指数退避 2s → 4s → 8s → 16s → 30s
  /// （封顶、不设次数上限），拿到清单结论或改走不可重试失败后停表并归零。
  ///
  /// 为什么需要（2026-12-03 真机复现）：冷启动首页预取的 `GET /furball_home/devices`
  /// 撞上客户端超时，共享清单落成 `blockingError` + 空清单；用户随后进设备页看到
  /// 的是「还没有设备 + 添加设备」的空态。2026-11-25 按用户口径删掉了首屏错误模块
  /// 与重试按钮，空态那条分支又没有下拉刷新，[_ensureDeviceListInitializedIfNeeded]
  /// 也只认 `initialLoading` / 会话失效——页面于是停在**假的空态**（账号明明绑着
  /// 设备），除杀进程外没有恢复入口。
  ///
  /// 只兜「等一会儿再试可能就好」的几档失败（超时 / 连接 / 服务暂不可用 /
  /// 服务端 408 取消，见 [_isRetryableDeviceListFailure]）；鉴权、权限、契约类失败
  /// 重试也不会变好，交给全局会话兜底与重进页。不设次数上限与
  /// `pet_motion_realtime_notifier` 的建连退避同口径：给了上限，上限之后进程内就
  /// 再无恢复时机。
  ///
  /// 返回 true 表示这一发失败已在自动补拉中 —— 调用方据此不弹失败 toast，否则每个
  /// 退避周期都会再弹一次同一句提示。
  bool _syncDeviceListRetry(DeviceListState state) {
    final failure = state.lastFailure;
    final isRetryableBlockingFailure =
        _usesProviderDeviceList &&
        state.devices.isEmpty &&
        state.phase == DeviceListPhase.blockingError &&
        failure != null &&
        _isRetryableDeviceListFailure(failure);
    if (!isRetryableBlockingFailure) {
      _deviceListRetryTimer?.cancel();
      _deviceListRetryTimer = null;
      // 只在「已拿到清单结论」或「失败改判为不可重试」时把阶梯归零：请求仍在飞
      // （`initialLoading` / `refreshing`）时继续沿用上一轮次数，否则每次补拉都退回 2s。
      if (state.phase == DeviceListPhase.content ||
          state.phase == DeviceListPhase.empty ||
          state.phase == DeviceListPhase.blockingError) {
        _deviceListRetryAttempts = 0;
      }
      return false;
    }
    if (_deviceListRetryTimer != null) return true; // 已排期，等它跑
    _deviceListRetryTimer = Timer(
      _deviceListRetryDelay(_deviceListRetryAttempts),
      () {
        _deviceListRetryTimer = null;
        if (!mounted || !_usesProviderDeviceList) return;
        // 排期期间可能已被别的入口补上（签到页 / 小屋 / 下拉刷新 / 会话重建），
        // 这里再确认一次，避免重复发请求。
        final current = ref.read(deviceListStateProvider);
        if (current.devices.isNotEmpty ||
            current.phase != DeviceListPhase.blockingError) {
          return;
        }
        _deviceListRetryAttempts += 1;
        unawaited(ref.read(deviceListStateProvider.notifier).refresh());
      },
    );
    return true;
  }

  /// 退避阶梯：2s × 2^n，封顶 30s。
  static Duration _deviceListRetryDelay(int attempt) {
    const base = Duration(seconds: 2);
    const max = Duration(seconds: 30);
    // 2^4 = 16 → 32s 已越过封顶；再左移既无收益也会让 Duration 溢出。
    final delay = base * (1 << math.min(attempt, 4));
    return delay > max ? max : delay;
  }

  /// 设备管理域事件入口（04-A §15）。
  void _trackManage(
    String eventKey, {
    required AnalyticsEtype etype,
    String pageId = AnalyticsPageId.deviceList,
    Map<String, Object?> params = const <String, Object?>{},
  }) {
    ref
        .read(analyticsClientProvider)
        .track(
          eventKey,
          etype: etype,
          pageId: pageId,
          flowId: AnalyticsFlowId.deviceManage,
          params: params,
        );
  }

  /// 刷新结果（04-A §15 `list_refresh_result`）。
  void _trackRefreshResult({required bool ok, required DateTime startedAt}) {
    _trackManage(
      AnalyticsEventKey.listRefreshResult,
      etype: AnalyticsEtype.result,
      params: <String, Object?>{
        'ok': ok,
        'costMs': ref
            .read(appClockProvider)()
            .difference(startedAt)
            .inMilliseconds,
      },
    );
  }

  Future<void> _refreshDevices() async {
    final startedAt = ref.read(appClockProvider)();
    var ok = true;
    if (_usesProviderDeviceList) {
      final succeeded = await ref
          .read(deviceListStateProvider.notifier)
          .refresh();
      if (!succeeded) {
        ok = false;
        // 设备清单刷新结果（04-A §15 `list_refresh_result`）。
        _trackRefreshResult(ok: false, startedAt: startedAt);
        throw const PrototypeRefreshFailure();
      }
    }
    _trackRefreshResult(ok: ok, startedAt: startedAt);
    // 下拉刷新时一并刷新摄像头设备权益（全能 AI 徽标 / 云回看入口）。
    for (final device in _providerDeviceList()) {
      if (device.type != DeviceType.camera) continue;
      final license = device.license;
      if (license == null || license.trim().isEmpty) continue;
      unawaited(
        ref.read(deviceServicePackageStateProvider(license).notifier).refresh(),
      );
      unawaited(
        ref
            .read(
              cameraAiStateProvider((license: license, preview: null)).notifier,
            )
            .refreshDeviceState(),
      );
    }
    // 喂食器卡片：下拉刷新把「当前余粮」（设备上报）与「今日喂食」（服务端自然日
    // 汇总）各重拉一次，与卡片首次挂载时的两份数据口径保持一致。
    for (final device in _providerDeviceList()) {
      if (device.type != DeviceType.feeder) continue;
      final license = device.license;
      if (license == null || license.trim().isEmpty) continue;
      unawaited(
        ref.read(feederStorageStateProvider(license).notifier).refresh(),
      );
      unawaited(
        ref.read(feedingSummaryStateProvider(license).notifier).refresh(),
      );
    }
    // 饮水机水位：只在设备上报时更新，下拉刷新重新拉取一次即可。
    for (final device in _providerDeviceList()) {
      if (device.type != DeviceType.waterFountain) continue;
      final license = device.license;
      if (license == null || license.trim().isEmpty) continue;
      unawaited(ref.read(waterLevelStateProvider(license).notifier).refresh());
    }
  }

  List<_DeviceCardData> _visibleDeviceCards({
    required List<DeviceSummary> devices,
    required int inventoryDeviceCount,
    required String feederDeviceName,
    required String litterDeviceName,
  }) {
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    if (_usesProviderDeviceList) {
      final cards = devices
          .map((device) {
            final type = _deviceTypeFromDomain(device.type);
            if (type == null) return null;
            return (
              cardKey: device.deviceId,
              type: type,
              // 服务端 name 为空时的兜底设备名是值（保持中文），展示按语言映射。
              displayName: _deviceMessages.sharedDeviceNameLabel(device.name),
              onlineStatus: device.onlineStatus,
              device: device,
            );
          })
          .whereType<_DeviceCardData>()
          .where(
            (device) =>
                device.type != DeviceKind.feeder || pageState.feederBound,
          )
          .where(
            (device) =>
                device.type != DeviceKind.litter || pageState.litterBound,
          )
          .toList(growable: false);
      return cards;
    }
    return DeviceKind.values
        .take(inventoryDeviceCount)
        .where((type) => type != DeviceKind.feeder || pageState.feederBound)
        .where((type) => type != DeviceKind.litter || pageState.litterBound)
        .map(
          (type) => (
            cardKey: type.id,
            type: type,
            displayName: type == DeviceKind.feeder
                ? feederDeviceName
                : type == DeviceKind.litter
                ? litterDeviceName
                : type.name,
            onlineStatus: DeviceOnlineStatus.online,
            device: null,
          ),
        )
        .toList(growable: false);
  }

  void _showToast(String message) {
    showFurballToast(
      context,
      message: message,
      duration: const Duration(milliseconds: 2200),
    );
  }

  void _openDetail(
    DeviceKind type, {
    DeviceSummary? device,
    int? collarInitialTab,
    DeviceLocation? collarInitialLocation,
    DeviceFailure? collarInitialLocationFailure,
  }) {
    // 换页内层级（列表 → 详情）：上一层的 toast 不能跟着进详情页。
    hideFurballToast();
    // 2026-11-12 用户口径（逐字）：「能够点击进入的呀，然后进入的默认是功能页面，
    // 然后底部菜单栏就是设备、喂食计划和喂食记录」——取消 2026-11-11 的
    // 「无摄像头喂食器卡片不响应点击」拦截：无摄像头喂食器同样进入详情页（顶部不
    // 出现视频区、也不拉直播），底栏仍是「立即喂食 / 喂食计划 / 喂食记录」三格。
    _videoTimer?.cancel();
    unawaited(_ptzController.release());
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    _pageNotifier.openDetail(
      type,
      device: device,
      videoReady: reduceMotion,
      collarInitialTab: collarInitialTab,
      collarInitialLocation: collarInitialLocation,
      collarInitialLocationFailure: collarInitialLocationFailure,
    );
    // openDetail 之后 activeDetail/activeDevice 才写回；喂食器 cameraAbility
    // 的判断必须用写回后的目标，否则卡片回调没带 device 时会误判为“无摄像头”
    // 并停在加载态。
    final liveTarget = _cameraLiveTargetDevice() ?? device;
    final startsCameraLive = switch (type) {
      DeviceKind.camera => _cameraDeviceSummary() != null,
      DeviceKind.feeder => liveTarget?.cameraAbility == true,
      _ => false,
    };
    if (!startsCameraLive) {
      unawaited(_cameraNotifier.disposePlayer());
      _cameraLiveStarted = false;
      if (reduceMotion) return;
      _videoTimer = Timer(const Duration(seconds: 3), () {
        if (!mounted) return;
        if (ref.read(devicesPageStateProvider(_scopeKey)).activeDetail !=
            type) {
          return;
        }
        _pageNotifier.markVideoReady();
      });
      return;
    }
    // 进摄像头设备 / 带摄像头能力的设备详情：提前把当前宠物的走姿素材
    // 拉到本地，进卡回看时游标大概率已经就绪（失败静默，回看页会再试）。
    prefetchPetWalkProgress(ref);
    _refreshServicePackagesForActiveDevice();
    unawaited(_startCameraLivePlayer());
  }

  void _closeDetail() {
    final closingDetail = ref
        .read(devicesPageStateProvider(_scopeKey))
        .activeDetail;
    hideFurballToast();
    _videoTimer?.cancel();
    unawaited(_ptzController.release());
    unawaited(_cameraNotifier.disposePlayer());
    _cameraLiveStarted = false;
    if (ref.read(devicesPageStateProvider(_scopeKey)).cameraLandscapeVisible) {
      _restoreCameraSystemUi();
    }
    if (_enteredWithInitialDetail && Navigator.of(context).canPop()) {
      _pageNotifier.clearActiveDevice();
      if (closingDetail == DeviceKind.collar) {
        ref.read(collarMapPreviewRefreshProvider.notifier).bump();
      }
      Navigator.of(context).pop();
      return;
    }
    _pageNotifier.closeDetail();
    // 项圈地图 tab 里可能刚触发过实时定位 / 刚收到设备的第一条位置上报：
    // 返回设备列表时让卡片重读一次 `last_report`，卡片与地图才不会出现
    // 「内外位置不一致」——卡片只读一次、地图读一次，两份结果会差一个上报周期。
    if (closingDetail == DeviceKind.collar) {
      ref.read(collarMapPreviewRefreshProvider.notifier).bump();
    }
  }

  void _openMessageDetail(
    DeviceKind type,
    CameraFeedMessage item,
    CameraEvent? event,
  ) {
    hideFurballToast();
    // 「今日吃播」每一行都对应一条真实平台事件：直接进与摄像机消息列表同一个
    // 消息详情页（媒体 + 摘要 + 云回看营销位 + 底部开通条），布局与开通流程
    // 完全复用；没有事件数据的旧演示行仍走设备页内的详情层。
    if (type == DeviceKind.feeder && event != null) {
      unawaited(_openFeederMessageDetail(event));
      return;
    }
    _pageNotifier.openMessageDetail(type, item);
  }

  /// 喂食器「今日吃播」→ 摄像机同款消息详情页。
  Future<void> _openFeederMessageDetail(CameraEvent event) async {
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    final device = pageState.activeDevice;
    final license = (device?.license ?? '').trim();
    final deviceId = (device?.deviceId ?? '').trim();
    final resolvedName = (device?.name ?? '').trim();
    final deviceName = resolvedName.isEmpty
        ? DeviceKind.feeder.displayName(
            ref.read(deviceMessagesProvider).language,
          )
        : resolvedName;
    final messages = ref.read(cameraMessagesProvider);
    // 与摄像机消息列表同口径：进详情前按套餐台账解析云回看开通状态，
    // 台账未加载时回退页面本地状态，避免营销位与真实权益不符。
    final hasCloudPlayback = await resolveDeviceCloudPlayback(
      ref,
      license: license,
      fallback: _cloudPlaybackActiveFor(license),
    );
    if (!mounted) return;
    final wasSoundOn = ref
        .read(devicesPageStateProvider(_scopeKey))
        .cameraSoundEnabled;
    // 与摄像机消息列表同一链路：进详情前真静音直播（不销毁会话），返回后
    // 按进入前的状态恢复，避免详情里的云回看视频与直播声音叠音。
    if (wasSoundOn) {
      await _cameraNotifier.setMuted(true);
    }
    try {
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CameraMessageDetailPage(
            event: aiMessageEventFromCameraEvent(
              event,
              fallbackTitle: messages.defaultEventTitle,
              useFocusTitleFallback: true,
            ),
            license: license,
            deviceId: deviceId,
            deviceName: deviceName,
            hasCloudPlayback: hasCloudPlayback,
            // 喂食器没有全能 AI 权益：摘要走基础面板，营销位只推云回看。
            hasAi: false,
            supportsAiUpgrade: false,
            onCloudActivated: (_) => _refreshCloudPlaybackLedger(),
          ),
        ),
      );
    } finally {
      if (mounted && wasSoundOn) {
        await _cameraNotifier.setMuted(false);
      }
    }
  }

  void _closeMessageDetail() {
    hideFurballToast();
    _pageNotifier.closeMessageDetail();
  }

  /// 「每日精彩」进竖屏播放页：点卡片 / 点列表里的某一项，都从选中那条开始播。
  ///
  /// 2026-11-16 用户口径（附参考图）：「点击每日精彩的更多之后，现在进入的页面
  /// 不对，应该是如图所示的一个直接竖着播放的页面」——点卡片与列表项都进竖屏
  /// 播放页，不再跳卡回看（日历 / 云回看）页；当天没有带视频的事件时只给一句提示。
  /// 2026-11-17 用户口径：「每日精彩旁边的更多，点击后，应该是一个每日精彩的视频
  /// 的列表」——「更多」先进列表页（见 [_openDailyHighlightsList]），列表项再走
  /// 本方法进播放页。
  ///
  /// 直播会话不销毁（返回详情还要接着看），但进入播放页前把直播静音：云回看
  /// 视频自带声音，两路同时出声会叠音。返回后按进入前的开关状态恢复，
  /// 不改变用户看到的「声音」开关。
  ///
  /// 2026-11-17 用户口径（逐字）：「摄像头喂食器的每日精彩，点击后不应该是消息
  /// 界面，应该是直接一个播放界面，直接就能播放视频」——点卡片 / 列表项都**直接进
  /// 竖屏播放页**，不再按云回看权益先落到消息详情页（消息详情自己的「未开通只出抓图 +
  /// 开通引导」口径不变，仍由 `_openFeederMessageDetail` 负责）。
  Future<void> _playDailyHighlights(
    List<CameraEvent> highlights,
    int index,
  ) async {
    if (highlights.isEmpty) {
      _showToast(_deviceMessages.dailyHighlightsEmptyTitle);
      return;
    }
    if (_dailyHighlightOpening) return;
    _dailyHighlightOpening = true;
    try {
      final wasSoundOn = ref
          .read(devicesPageStateProvider(_scopeKey))
          .cameraSoundEnabled;
      if (wasSoundOn) {
        await _cameraNotifier.setMuted(true);
      }
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        petSlideRoute<void>(
          pageBuilder: (_) => FeederDailyHighlightsPlaybackPage(
            highlights: highlights,
            initialIndex: index,
          ),
        ),
      );
      if (!mounted) return;
      if (wasSoundOn) {
        await _cameraNotifier.setMuted(false);
      }
    } finally {
      _dailyHighlightOpening = false;
    }
  }

  /// 「每日精彩」旁的「更多」进视频列表页：纯列表一行一条、按录制时间倒序。
  ///
  /// 2026-11-17 用户口径（逐字）：「每日精彩旁边的更多，点击后，应该是一个每日
  /// 精彩的视频的列表，列表一行放2个，按时间倒序排放即可」。
  ///
  /// 2026-11-25 用户口径（逐字）：「就进入一个纯列表排列的页面就好了，暂时不要
  /// 分组」——版式改成一行一条的纯列表，数据范围不变（当天整份精彩视频）。
  ///
  /// 列表页点其中一条仍回本页的 [_playDailyHighlights]（直播静音 / 恢复的收尾
  /// 只有这一份），从选中那条开始播。
  Future<void> _openDailyHighlightsList(List<CameraEvent> highlights) async {
    // 2026-11-25：空列表也进列表页（页面自己出「今天还没有精彩视频」空态），
    // 不再用 toast 把入口挡在详情页。
    if (_dailyHighlightsListOpening) return;
    _dailyHighlightsListOpening = true;
    try {
      await Navigator.of(context).push<void>(
        petSlideRoute<void>(
          pageBuilder: (_) => FeederDailyHighlightsListPage(
            highlights: highlights,
            onPlay: _playDailyHighlights,
          ),
        ),
      );
    } finally {
      _dailyHighlightsListOpening = false;
    }
  }

  /// 云回看开通成功后的统一收尾：只刷新设备套餐台账（权益唯一真实来源）。
  ///
  /// 此前这里还会调用 `_pageNotifier.activateCloudPlayback(cost)` 做一份本地毛球
  /// 扣减，那是与共享钱包平行的「可漂移余额副本」——入口页本地减、钱包不减，真机
  /// 上会出现余额显示不一致并影响后续「余额不足」判断。本地扣减已删除，开通只以
  /// 服务端结果为准。
  void _refreshCloudPlaybackLedger() {
    final license = ref
        .read(devicesPageStateProvider(_scopeKey))
        .activeDevice
        ?.license;
    if (license != null && license.trim().isNotEmpty) {
      // 云回看开通成功回调后主动刷新设备套餐台账。
      unawaited(
        ref.read(deviceServicePackageStateProvider(license).notifier).refresh(),
      );
    }
  }

  void _toggleVideoControls() {
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    final cameraLiveState = ref.read(deviceCameraLiveStateProvider(_scopeKey));
    // 摄像头详情与「cameraAbility=1」喂食器详情的顶部播放器都可切换控制条。
    final isLiveDetail =
        (pageState.activeDetail == DeviceKind.camera ||
            (pageState.activeDetail == DeviceKind.feeder &&
                pageState.activeDevice?.cameraAbility == true)) &&
        cameraLiveState.active;
    if (!isLiveDetail && !pageState.videoReady) return;
    _pageNotifier.toggleVideoControls();
  }

  void _toggleCameraClarityMenu() {
    _pageNotifier.toggleCameraClarityMenu();
  }

  void _selectCameraQuality(CameraQuality quality) {
    // TODO: 后续接入 WebRTC 码流分辨率切换；当前仅更新菜单选中态并提示，作为 mock 占位。
    _pageNotifier.selectCameraQuality(quality);
    _showToast(
      _deviceMessages.cameraQualitySwitched(
        quality.displayLabel(_deviceMessages.language),
      ),
    );
  }

  void _toggleCameraSound() {
    _pageNotifier.toggleCameraSound();
    final enabled = ref
        .read(devicesPageStateProvider(_scopeKey))
        .cameraSoundEnabled;
    _showToast(
      enabled
          ? _deviceMessages.cameraSoundEnabledNotice
          : _deviceMessages.cameraSoundDisabledNotice,
    );
  }

  Future<void> _toggleCameraTalk() async {
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    final cameraLiveState = ref.read(deviceCameraLiveStateProvider(_scopeKey));
    if (cameraLiveState.playerId == null) {
      if (_cameraLiveStarted) {
        // 真实直播已发起但会话尚未就绪（连接中/后台恢复重启窗口）：
        // 不切本地状态、不提示成功，明确提示等待建连后再试。
        if (kDebugMode) {
          appLog('camera talk unavailable: live restart window, playerId=null');
        }
        _showToast(_cameraTalkErrorMessage('TALK_UNAVAILABLE'));
        return;
      }
      // 原型/预览路径没有真实直播会话，仅切换本地状态。
      _pageNotifier.toggleCameraTalk();
      final active = ref
          .read(devicesPageStateProvider(_scopeKey))
          .cameraTalkActive;
      _showToast(
        active
            ? _deviceMessages.cameraTalkConnectedNotice
            : _deviceMessages.cameraTalkEndedNotice,
      );
      return;
    }
    final target = !pageState.cameraTalkActive;
    final errorCode = await _cameraNotifier.setTalkEnabled(target);
    if (!mounted) return;
    if (errorCode != null) {
      _showToast(_cameraTalkErrorMessage(errorCode));
      return;
    }
    _pageNotifier.toggleCameraTalk();
    _showToast(
      target
          ? _deviceMessages.cameraTalkStartedNotice
          : _deviceMessages.cameraTalkEndedNotice,
    );
  }

  /// 按住方向键：向当前摄像机下发一次 StartPTZ。
  Future<void> _handleCameraPtzStart(CameraPtzDirection direction) async {
    final battery = _cameraDeviceSummary()?.batteryPercent;
    if (battery != null && battery <= 35) {
      _showToast(_deviceMessages.cameraPtzLowBatteryNotice);
      return;
    }
    if (ref.read(cameraPtzRepositoryProvider) == null) {
      _showToast(_deviceMessages.cameraPtzUnavailableNotice);
      return;
    }
    // 预览模式没有真实设备列表时沿用工程约定（参考 'preview-collar'），
    // 让 mock 演示链路可用；生产装配始终有真实 deviceId。
    final deviceId =
        _cameraDeviceSummary()?.deviceId.trim() ?? 'preview-camera';
    final result = await _ptzController.press(
      deviceId: deviceId,
      direction: direction,
    );
    if (!mounted) return;
    final failure = ref.read(cameraPtzControllerProvider).lastFailure;
    if (result == null) {
      if (failure != null) {
        _showToast(_cameraPtzErrorMessage(failure));
      }
    }
  }

  /// 松开方向键 / 关闭云台 / 离开页面：补发一次 StopPTZ（幂等）。
  void _handleCameraPtzStop() {
    unawaited(_ptzController.release());
  }

  String _cameraPtzErrorMessage(DeviceFailure failure) =>
      _deviceMessages.cameraPtzFailureMessage(failure);

  String _cameraTalkErrorMessage(String code) =>
      _deviceMessages.cameraTalkFailureMessage(code);

  void _openCameraLandscape() {
    hideFurballToast();
    _pageNotifier.openCameraLandscape();
    unawaited(
      SystemChrome.setPreferredOrientations(appFullscreenLandscapeOrientations),
    );
    unawaited(
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
    );
  }

  void _closeCameraLandscape() {
    hideFurballToast();
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    if (!pageState.cameraLandscapeVisible) return;
    _pageNotifier.closeCameraLandscape();
    _restoreCameraSystemUi();
  }

  void _restoreCameraSystemUi() {
    unawaited(SystemChrome.setPreferredOrientations(appPortraitOrientations));
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  }

  void _toggleLandscapeClarityMenu() {
    _pageNotifier.toggleLandscapeClarityMenu();
  }

  void _toggleLandscapeTalk() {
    _pageNotifier.toggleLandscapeTalk();
    final active = ref
        .read(devicesPageStateProvider(_scopeKey))
        .cameraLandscapeTalkActive;
    _showToast(
      active
          ? _deviceMessages.cameraTalkTapAgainNotice
          : _deviceMessages.cameraTalkEndedNotice,
    );
  }

  void _openSettings(DeviceKind type, {DeviceSummary? device}) {
    hideFurballToast();
    _pageNotifier.openSettings(type, device: device, petId: _selectedPetId);
  }

  /// 打开「全部设备」管理面板：一次看完产品线、代际、在线状态，点选原地切换。
  void _openDeviceManager() {
    final List<_DeviceCardData> cards = _visibleDeviceCards(
      devices: _usesProviderDeviceList
          ? ref.read(deviceListStateProvider).devices
          : const <DeviceSummary>[],
      inventoryDeviceCount: ref.read(deviceInventoryStateProvider).deviceCount,
      feederDeviceName: ref.read(feederUiStateProvider).deviceName,
      litterDeviceName: ref.read(litterUiStateProvider).deviceName,
    );
    final List<DeviceHomeDevice> devices = _deviceHomeDevices(cards);
    if (devices.isEmpty) return;
    String currentId = devices.first.id;
    final String? selectedId = ref.read(deviceHomeSelectionProvider);
    if (selectedId != null) {
      for (final DeviceHomeDevice device in devices) {
        if (device.id == selectedId) {
          currentId = selectedId;
          break;
        }
      }
    }
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        constraints: const BoxConstraints(maxWidth: 600),
        builder: (BuildContext sheetContext) => DeviceHomeManagerSheet(
          devices: devices,
          currentId: currentId,
          onSelect: (DeviceHomeDevice device) {
            ref.read(deviceHomeSelectionProvider.notifier).select(device.id);
            Navigator.of(sheetContext).pop();
          },
          onAdd: () {
            Navigator.of(sheetContext).pop();
            unawaited(_openDeviceSetup());
          },
        ),
      ),
    );
  }

  void _openFeature(DeviceKind type, String label, {DeviceSummary? device}) {
    hideFurballToast();
    // 功能入口点击（04-A §15 `feature_click`）：标签来自页面词表，上报用稳定枚举名。
    _trackManage(
      AnalyticsEventKey.featureClick,
      etype: AnalyticsEtype.click,
      pageId: AnalyticsPageId.deviceDetail,
      params: <String, Object?>{
        'deviceType': type.name,
        'feature': DeviceFeatureKind.fromLabel(label)?.name ?? 'other',
        'entryPoint': 'devices_page',
      },
    );
    // 摄像头卡片快捷入口：消息 → 消息列表；回看 → 卡回看页。
    // 消息列表从卡片快速进入时不连接直播（只有进入实时视频界面才拉起直播）。
    if (type == DeviceKind.camera && label == '消息') {
      unawaited(_pushCameraMessages(device));
      return;
    }
    // 「回看」直接进卡回看页：摄像头设备的卡片 / 详情入口，以及 2026-11-11 起
    // 带摄像头能力的喂食器详情底栏那一格（`cameraAbility=1` 才出现）共用同一条链路，
    // 回看界面就是摄像头设备那份 `CameraCardReviewPage`。
    if ((type == DeviceKind.camera || type == DeviceKind.feeder) &&
        label == '回看') {
      _openCardReview(device: device);
      return;
    }
    if (type == DeviceKind.camera && label == '全能AI') {
      unawaited(_openAllRoundAi(device));
      return;
    }
    final kind = DeviceFeatureKind.fromLabel(label);
    if (kind == null) {
      // `label` 是值（中文），提示里显示的展示名按语言取。
      _showToast(
        _deviceMessages.deviceFeatureOpened(
          deviceActionLabel(label, _deviceMessages.language),
        ),
      );
      return;
    }
    if (type == DeviceKind.feeder && kind == DeviceFeatureKind.voice) {
      unawaited(_toggleCameraTalk());
      return;
    }
    final activeDevice = ref
        .read(devicesPageStateProvider(_scopeKey))
        .activeDevice;
    // 饮水记录：与「毛球小屋 → 饮水卡片 → 饮水详情」打开同一个真实记录页
    // （[HomeDailyDetailPage] 走首页真实记录链路），不再进本地演示列表页。
    if (type == DeviceKind.water && kind == DeviceFeatureKind.waterRecords) {
      unawaited(_openWaterRecords(device ?? activeDevice));
      return;
    }
    // 喂食记录：**按设备 license** 进页内喂食记录功能层，两台喂食器各看各的记录。
    //
    // 页内记录的 `FeedingRecordsState` 以 license 为 family key，服务端
    // `GET /devices/items/{license}/feeding_records` 也按 `f.license` 精确过滤；
    // 不能再用宠物维度的 [HomeDailyDetailPage]（`/devices/pets/{petId}/metrics/food`
    // 会聚合该账号**全部**喂食器，两台喂食器因此看到同一份数据）。
    // 服务端设备列表只给项圈回填 `petId`，喂食器恒为空，回落「当前选中宠物」后
    // 两台还会命中同一个 petId，所以必须用 license 区分设备。
    if (type == DeviceKind.feeder && kind == DeviceFeatureKind.feedingRecord) {
      final target = device ?? activeDevice;
      // 预览态 / 设备清单未就绪时没有真实 license：按设备查不了记录，沿用宠物
      // 维度的进食详情页（此时本来也没有「两台不同设备」可言）。
      if ((target?.license?.trim() ?? '').isEmpty) {
        unawaited(_openFeedingRecords(target));
        return;
      }
      _pageNotifier.openFeature(
        type,
        kind,
        device: target,
        petId: _selectedPetId,
      );
      return;
    }
    if (type == DeviceKind.collar) {
      // 项圈卡片快捷入口统一进入项圈详情 tab 容器：地图先预取实时位置，
      // 运动轨迹/安全围栏直接带对应 tab 打开，不再走独立功能页。
      if (kind == DeviceFeatureKind.location) {
        unawaited(_openCollarLocation(device ?? activeDevice));
      } else {
        final initialTab = switch (kind) {
          DeviceFeatureKind.activity => 1,
          DeviceFeatureKind.fence => 2,
          _ => 0,
        };
        _openDetail(
          DeviceKind.collar,
          device: device ?? activeDevice,
          collarInitialTab: initialTab,
        );
      }
      return;
    }
    // 喂食器「立即喂食」：设备已离线时不打开份数弹层，直接提示离线。
    // 只拦这一条入口，喂食计划 / 喂食记录不受影响；弹层打开后设备才掉线的情况
    // 仍由功能页自己的下发前预检与网关失败复查兜底。
    if (type == DeviceKind.feeder && kind == DeviceFeatureKind.immediateFeed) {
      final target = _feedEntryDevice(device ?? activeDevice);
      if (target?.onlineStatus == DeviceOnlineStatus.offline) {
        _showToast(_deviceMessages.deviceOfflineNotice);
        return;
      }
    }
    // 项圈的功能页（「宠物在说话」/ 快捷功能）按**设备绑定的宠物**取数，不用首页当前
    // 选中的宠物：换绑 / 先绑设备后绑宠物之后，语音与运动都必须跟着项圈自己的关系走。
    // 未绑定宠物时传空串，由功能页给出「请先给项圈绑定宠物」的引导。
    final featurePetId = type == DeviceKind.collar
        ? _collarPetIdFor(device ?? activeDevice)
        : _selectedPetId;
    _pageNotifier.openFeature(type, kind, device: device, petId: featurePetId);
  }

  /// 立即喂食入口用的最新设备快照：优先取设备清单里的在线状态，
  /// 清单里没有该 license 时回退到调用方传入的设备（预览态可能为空）。
  DeviceSummary? _feedEntryDevice(DeviceSummary? device) {
    final license = device?.license?.trim() ?? '';
    if (license.isEmpty) return device;
    for (final candidate in _providerDeviceList()) {
      if (candidate.license?.trim() == license) return candidate;
    }
    return device;
  }

  /// 饮水记录：进入与毛球小屋「饮水卡片 → 饮水详情」完全一致的页面。
  ///
  /// 用同一个 [HomeDailyDetailPage]（首页真实记录链路）、同一个
  /// [petSlideRoute] 转场与同一套数据源；陪宠人：优先取该饮水机绑定的毛球，
  /// 设备未绑定毛球时回退当前选中的毛球（与首页/小屋的口径一致）。
  Future<void> _openWaterRecords(DeviceSummary? device) async {
    final boundPetId = device?.petId?.trim() ?? '';
    await Navigator.of(context).push(
      petSlideRoute<void>(
        pageBuilder: (_) => HomeDailyDetailPage(
          metric: HomeDailyMetric.water,
          petId: boundPetId.isEmpty ? _selectedPetId : boundPetId,
          repository:
              ref.read(homeRepositoryProvider) ?? const PreviewHomeRepository(),
          messages: ref.read(homeMessagesProvider),
        ),
      ),
    );
  }

  /// 喂食记录（**无真实 license 时的兜底**）：进入与毛球小屋「进食卡片 → 进食详情」
  /// 一致的宠物维度页面。
  ///
  /// 只给预览态 / 设备清单还没就绪的入口用：这条链路是
  /// `/devices/pets/{petId}/metrics/food`，聚合该账号全部喂食器，**不能区分设备**。
  /// 正常设备一律走页内喂食记录功能层（`FeedingRecordsState` 按 license 分开），
  /// 见 [_openFeature] 里的 feeder + feedingRecord 分支。
  Future<void> _openFeedingRecords(DeviceSummary? device) async {
    final boundPetId = device?.petId?.trim() ?? '';
    await Navigator.of(context).push(
      petSlideRoute<void>(
        pageBuilder: (_) => HomeDailyDetailPage(
          metric: HomeDailyMetric.food,
          petId: boundPetId.isEmpty ? _selectedPetId : boundPetId,
          repository:
              ref.read(homeRepositoryProvider) ?? const PreviewHomeRepository(),
          messages: ref.read(homeMessagesProvider),
        ),
      ),
    );
  }

  Future<void> _openCollarLocation(DeviceSummary? device) async {
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    if (pageState.collarLocationLoading) return;
    final targetDevice = device ?? pageState.activeDevice;
    // 入口不再同步等待实时定位：这条接口会真的触发设备定位，几米 A64 类设备要等
    // 搜星超时再回落基站/WiFi，实测 7~9 秒（2026-09-18 真机日志 8909ms），
    // 在入口 await 它会把「点进地图」变成近 10 秒的白屏 + 一次性加载态。
    //
    // 现在改为立刻进页面：地图页先用 GET /devices/last_report/license/:license
    // （纯读库，实测 ~300ms）把最后一次已知位置铺出来，实时定位在后台刷新，
    // 拿到新点后再更新大头针（见 CollarLocationControllerNotifier）。
    _openDetail(DeviceKind.collar, device: targetDevice, collarInitialTab: 0);
  }

  WebRtcStartRequest _cameraLiveRequestFor(DeviceSummary? device) {
    return WebRtcStartRequest(
      // 设备域提供厂商凭据时优先使用真实值，否则回退编译期测试常量。
      companyId: device?.companyId ?? _webRtcCompanyId,
      productId: device?.productId ?? _webRtcProductId,
      license: device?.license ?? _webRtcLicense,
      userId: _resolvedInitialUserProfile?.userId ?? _webRtcDeviceTokenUserId,
      // camId 暂固定为 0，厂商凭据以设备列表返回的 companyId/productId/license 为准。
      camId: 0,
      streamId: 0,
      audio: true,
      timeoutMs: 10000,
      mode: _cameraShareRelayRequested ? webRtcModeRelay : null,
    );
  }

  WebRtcStartRequest get _cameraLiveRequest =>
      _cameraLiveRequestFor(_cameraLiveTargetDevice());

  /// 设备列表一拿到可直播设备就预取访问 token；不建立 WebRTC 会话。
  ///
  /// 首帧前的 7s 主要耗在 native StartWebRTC 之前，其中包含同步的设备访问
  /// token HTTP。预取只发一次鉴权请求，随后 startPlayback 直接命中缓存。
  void _prefetchCameraAccessToken() {
    if (_cameraTokenPrefetched) return;
    DeviceSummary? target;
    for (final device in _providerDeviceList()) {
      if (device.onlineStatus != DeviceOnlineStatus.online) continue;
      if (device.type == DeviceType.camera ||
          (device.type == DeviceType.feeder && device.cameraAbility == true)) {
        target = device;
        break;
      }
    }
    if (target == null) return;
    _cameraTokenPrefetched = true;
    unawaited(
      WebRtcLiveBridge().prefetchDeviceAccessToken(
        baseUrl: AppConfig.fromEnvironment().gatewayBaseUrl,
        request: _cameraLiveRequestFor(target),
      ),
    );
  }

  Future<void> _startCameraLivePlayer() async {
    appLog('[camera-live] start_camera_live_player');
    // 不再用设备列表里的 onlineStatus 提前拦截起流：该状态来自平台心跳，
    // 可能滞后/短暂 offline，但设备实际仍可直连。拦截会让直播停在“正在加载
    // 画面”且永不重试；这里直接尝试建链，真离线由原生错误/重连 UI 处理。
    _cameraLiveStarted = true;
    await _cameraNotifier.start(
      baseUrl: AppConfig.fromEnvironment().gatewayBaseUrl,
      request: _cameraLiveRequest,
      deviceId: _cameraLiveTargetDevice()?.deviceId ?? '',
    );
    if (!mounted) return;
    // 原生播放器每次起流/重试都是新建的（`muted` 默认 false）：把界面上「声音」
    // 开关的当前状态再下发一次，否则静音后重连会把声音一起带回来。
    await _cameraNotifier.setMuted(
      !ref.read(devicesPageStateProvider(_scopeKey)).cameraSoundEnabled,
    );
  }

  /// 分享直播：会话切到 relay 后把设备身份封装成分享链接展示。
  Future<void> _shareCameraLive() async {
    final request = _cameraLiveRequest;
    final identity = WebRtcShareDeviceIdentity(
      companyId: request.companyId,
      productId: request.productId,
      license: request.license,
      camId: request.camId,
      streamId: request.streamId,
    );
    final current = ref.read(deviceCameraLiveStateProvider(_scopeKey));
    if (!current.active || current.mode != webRtcModeRelay) {
      _cameraShareRelayRequested = true;
      _cameraLiveStarted = true;
      await _startCameraLivePlayer();
    }
    if (!mounted) return;
    final after = ref.read(deviceCameraLiveStateProvider(_scopeKey));
    final notice = after.mode == webRtcModeRelay
        ? null
        : _deviceMessages.relayServiceUpgrading;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => CameraLiveShareSheet(
        link: WebRtcLiveSharePayload(device: identity).link,
        notice: notice,
        messages: _deviceMessages,
      ),
    );
  }

  /// 详情页「声音」开关：真静音直播下行声音。
  ///
  /// 走 `setMuted`（原生禁用远端音轨 + 播放器输出静音），**不是**切换扬声器/
  /// 听筒路由——旧实现调 `setSpeakerEnabled` 只是把声音换个出口，界面上却已经
  /// 显示静音图标，用户会听到「关了还有声」。
  Future<void> _toggleCameraLiveSound() async {
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    final nextValue = !pageState.cameraSoundEnabled;
    final applied = await _cameraNotifier.setMuted(!nextValue);
    // 桥接失败时不翻转界面状态：宁可开关不动，也不要显示「已静音」而实际在放音。
    if (!mounted || !applied) return;
    _pageNotifier.setCameraSoundEnabled(nextValue);
    // 2026-11-25 用户口径（逐字）：「点击清晰度切换后或者点击声音开关开关后，要有
    // 页面中间的toast提示的呀」——实时播放器的声音开关此前只翻本地状态、不弹提示；
    // 这里与占位视频区的 [_toggleCameraSound] 对齐，用同一组文案弹居中的
    // `FurballToast`（摄像头详情与带摄像头喂食器详情共用本方法）。
    _showToast(
      nextValue
          ? _deviceMessages.cameraSoundEnabledNotice
          : _deviceMessages.cameraSoundDisabledNotice,
    );
  }

  /// 返回当前详情页对应的摄像头设备摘要。
  ///
  /// 多摄像头时以用户点击进入详情的 `activeDevice` 为准；
  /// 预览/初始详情尚未解析设备时回退到设备列表中的第一台摄像头。
  DeviceSummary? _cameraDeviceSummary() {
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    final active = pageState.activeDevice;
    if (active != null && active.type == DeviceType.camera) return active;
    // 指定具体设备进入、详情状态还没在 post-frame 写回时，先按入参兜底，
    // 避免 didChangeDependencies 的起流逻辑回退到同类型第一台摄像头。
    final initial = widget.initialDevice;
    if (initial != null && initial.type == DeviceType.camera) return initial;
    for (final device in _providerDeviceList()) {
      if (device.type == DeviceType.camera) return device;
    }
    return null;
  }

  /// 返回当前详情页要开摄像头直播的设备。
  ///
  /// 喂食器仅当服务端下发 `cameraAbility=true` 时才具备摄像头能力；
  /// 其它设备类型维持原有行为（摄像头设备从设备列表取）。
  DeviceSummary? _cameraLiveTargetDevice() {
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    final detail = pageState.activeDetail ?? _pendingInitialDetail;
    if (detail == DeviceKind.feeder) {
      final active = pageState.activeDevice;
      if (active?.cameraAbility == true) return active;
      final initial = widget.initialDevice;
      if (initial != null &&
          initial.type == DeviceType.feeder &&
          initial.cameraAbility == true) {
        return initial;
      }
      for (final device in _providerDeviceList()) {
        if (device.type == DeviceType.feeder && device.cameraAbility == true) {
          return device;
        }
      }
      return null;
    }
    return _cameraDeviceSummary();
  }

  String get _cameraDeviceName =>
      _cameraDeviceSummary()?.name ?? DeviceKind.camera.name;

  void _closeFeature() {
    hideFurballToast();
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    final feature = pageState.activeFeature;
    _pageNotifier.closeFeature();
    // 立即喂食成功后会写一条真实喂食记录、计划页也可能改过计划：关闭功能页时
    // 刷新摘要的「今日喂食」（计划变更由同一份计划状态自己同步给摘要）。
    if (feature == null ||
        feature.type != DeviceKind.feeder ||
        pageState.activeDetail != DeviceKind.feeder) {
      return;
    }
    final license = feature.device?.license?.trim() ?? '';
    if (license.isEmpty) return;
    unawaited(
      ref.read(feedingSummaryStateProvider(license).notifier).refresh(),
    );
    // 「喂食计划」页可能新增 / 编辑 / 删除 / 开关过计划：关闭时重拉计划与计划
    // 执行记录，让「今日吃播」时间轴立刻反映这次改动，不必退回设备清单再进一次
    // 详情（用户口径 2026-11-18）。两个控制器刷新期间都会保留已加载数据，
    // 计划行不会先整列消失再冒出来。
    if (feature.kind == DeviceFeatureKind.feedingPlan &&
        feature.device?.cameraAbility == true) {
      final deviceId = feature.device?.deviceId.trim() ?? '';
      if (deviceId.isNotEmpty) {
        unawaited(
          ref
              .read(
                deviceSchedulesStateProvider(
                  DeviceScheduleQuery(
                    deviceId: deviceId,
                    kind: DeviceScheduleKind.feeding,
                  ),
                ).notifier,
              )
              .refresh(),
        );
      }
      unawaited(
        ref.read(feederPlanRecordsStateProvider(license).notifier).refresh(),
      );
    }
  }

  Future<bool> _unbindFeeder() async {
    final name =
        ref
            .read(devicesPageStateProvider(_scopeKey))
            .activeFeature
            ?.device
            ?.name ??
        ref.read(feederUiStateProvider).deviceName;
    return _unbindDevice(DeviceType.feeder, name);
  }

  Future<bool> _unbindLitter() async {
    final name =
        ref
            .read(devicesPageStateProvider(_scopeKey))
            .activeFeature
            ?.device
            ?.name ??
        ref.read(litterUiStateProvider).deviceName;
    return _unbindDevice(DeviceType.litterBox, name);
  }

  Future<bool> _unbindCollar() {
    return _unbindDevice(DeviceType.collar, null);
  }

  Future<bool> _unbindDevice(DeviceType type, String? name) async {
    // 优先使用当前设置页对应设备自己的 license，避免多设备时误解绑其他设备。
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    final device = pageState.activeFeature?.device;
    final license = device?.license ?? _licenseForDevice(type);
    final isOwner = device?.isOwner ?? true;
    if (license != null && isOwner) {
      final result = await _deviceRepository.unbindDevice(license: license);
      if (!mounted) return false;
      return _finishUnbind(result, name);
    }
    if (device != null && device.deviceId.trim().isNotEmpty) {
      if (!isOwner) {
        final result = await _deviceRepository.leaveDevice(
          deviceId: device.deviceId,
        );
        if (!mounted) return false;
        return _finishLeave(result, name);
      }
      final result = await _deviceRepository.unbindDeviceById(
        deviceId: device.deviceId,
      );
      if (!mounted) return false;
      return _finishUnbind(result, name);
    }
    if (license == null) {
      // 原型/预览模式没有真实 license，保持原有假成功行为。
      if (name != null) {
        _pageNotifier.markUnbound(type);
        hideFurballToast();
        _pageNotifier.closeAllLayers();
      }
      return true;
    }
    return true;
  }

  bool _finishUnbind(DeviceResult<DeviceUnbindResult> result, String? name) {
    switch (result) {
      case DeviceSucceeded<DeviceUnbindResult>():
        _trackManage(
          AnalyticsEventKey.unbindResult,
          etype: AnalyticsEtype.result,
          pageId: AnalyticsPageId.deviceDetail,
          params: const <String, Object?>{'ok': true},
        );
        // 有名称的入口（喂食器/猫砂盆）由这里关闭详情；
        // 项圈/饮水机/摄像头由设置页自己负责关闭。
        //
        // 2026-12-03 用户口径（逐字）：「解绑成功可以不弹，直接从列表消息即确认」——
        // 设备从列表消失就是确认，不再把「已解绑」留到设备页上盖住空态。
        if (name != null) {
          hideFurballToast();
          _pageNotifier.closeAllLayers();
        }
        _clearDeviceDataCaches();
        _refreshDeviceListAfterMutation();
        return true;
      case DeviceFailed<DeviceUnbindResult>(failure: final failure):
        _trackManage(
          AnalyticsEventKey.unbindResult,
          etype: AnalyticsEtype.result,
          pageId: AnalyticsPageId.deviceDetail,
          params: <String, Object?>{
            'ok': false,
            'code': failure.serverCode ?? failure.kind.name,
          },
        );
        if (failure.kind == DeviceFailureKind.notFound) {
          // 服务端已经没有这条绑定关系：本地旧数据同样不能留。
          _clearDeviceDataCaches();
          _refreshDeviceListAfterMutation();
        }
        _showToast(_unbindFailureMessage(failure));
        return false;
    }
  }

  bool _finishLeave(DeviceResult<DeviceLeaveResult> result, String? name) {
    switch (result) {
      case DeviceSucceeded<DeviceLeaveResult>():
        // 同解绑：退出共享成功直接回设备列表，设备消失即确认，不跨页弹 toast。
        if (name != null) {
          hideFurballToast();
          _pageNotifier.closeAllLayers();
        }
        _clearDeviceDataCaches();
        _refreshDeviceListAfterMutation();
        return true;
      case DeviceFailed<DeviceLeaveResult>(failure: final failure):
        if (failure.kind == DeviceFailureKind.notFound) {
          // 关系已经不存在：本地旧数据同样不能留。
          _clearDeviceDataCaches();
          _refreshDeviceListAfterMutation();
        }
        _showToast(_leaveFailureMessage(failure));
        return false;
    }
  }

  String _unbindFailureMessage(DeviceFailure failure) =>
      _deviceMessages.deviceUnbindFailureMessage(failure);

  String _leaveFailureMessage(DeviceFailure failure) =>
      _deviceMessages.deviceLeaveFailureMessage(failure);

  String? _licenseForDevice(DeviceType type) {
    for (final device in _providerDeviceList()) {
      if (device.type == type) return device.license;
    }
    return null;
  }

  /// 设备绑定关系变化后清掉本地设备数据缓存。
  ///
  /// 服务端已按设备所有者过滤；这里清的是上一个账号/上一次绑定留在内存里的
  /// 记录、图片与权益状态，避免换绑后短暂显示旧数据。
  void _clearDeviceDataCaches() {
    invalidateDeviceDataCaches(
      ProviderScope.containerOf(context, listen: false),
    );
  }

  /// 设备增删/解绑成功后的统一刷新。
  ///
  /// 除设备清单外**必须一并刷新首页快照**：首页各卡（饮水/进食、快乐时光入口、
  /// 项圈运动）接入与否读的是快照里的 `deviceCapabilities`（`home_page.dart`
  /// 的 `_connectedDeviceIds`），而首页是保活的主 Tab 页、切 Tab 不会重取；
  /// 只刷设备清单会出现「加了饮水机，切回毛球小屋仍显示未接入」直到手动下拉。
  ///
  /// 同时**确保实时会话在线**：项圈新增后设备开始上报 MQTT 事件，而实时会话只在
  /// 冷启动/进首页、回前台这几处建连，配网期间失败或断链的会话若不在这里补一次，
  /// 本进程内就再没有订阅时机——用户会看到「事件收不到、首页宠物卡不联动，必须
  /// 大退重启」。`connect()` 幂等（已连接/正在建连直接返回），因此增删设备都调用
  /// 它只是保证在线，不会打断已有连接。
  void _refreshDeviceListAfterMutation() {
    if (_usesProviderDeviceList) {
      unawaited(ref.read(deviceListStateProvider.notifier).refresh());
      // 真实后端链路才需要（也才可能）建连：预览/测试模式没有设备仓储，也没有
      // 可用会话，保持零副作用。
      unawaited(ref.read(petMotionRealtimeStateProvider.notifier).connect());
    }
    unawaited(ref.read(homePageStateProvider.notifier).refresh());
  }

  void _handleBack() {
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    if (pageState.cameraLandscapeVisible) {
      _closeCameraLandscape();
    } else if (pageState.activeFeature != null) {
      _closeFeature();
    } else if (pageState.activeMessageDetail != null) {
      _closeMessageDetail();
    } else if (pageState.activeDetail != null) {
      _closeDetail();
    }
  }

  /// 设备页内部是否有未关闭的浮层（详情/功能/横屏/定位加载），
  /// 有浮层时系统返回应先关闭浮层而不是切换 Tab 或 pop 路由。
  bool _pageRoutePopAllowed() {
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    return pageState.activeDetail == null &&
        pageState.activeFeature == null &&
        !pageState.cameraLandscapeVisible &&
        !pageState.collarLocationLoading;
  }

  /// 打开摄像头「消息」列表（独立路由页）。
  ///
  /// 实时视频页在消息页下层仍保持出流：进入前先真静音直播声音
  /// （不销毁 WebRTC 链路），返回实时视频页后再按进入前的声音状态恢复，
  /// 避免消息页停留期间继续外放直播声音。
  Future<void> _openCameraMessages() async {
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    final license = pageState.activeDevice?.license ?? '';
    unawaited(
      ref.read(deviceServicePackageStateProvider(license).notifier).load(),
    );
    final soundEnabledBefore = pageState.cameraSoundEnabled;
    final navigator = Navigator.of(context);
    // 进消息页前先真静音直播（不销毁 WebRTC 链路）；用户本来就静音时保持静音。
    await _cameraNotifier.setMuted(true);
    try {
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => CameraMessagesPage(
            license: license,
            deviceId:
                (pageState.activeDevice?.deviceId.trim().isNotEmpty ?? false)
                ? pageState.activeDevice!.deviceId.trim()
                : 'preview-camera',
            deviceName:
                (pageState.activeDevice?.name.trim().isNotEmpty ?? false)
                ? pageState.activeDevice!.name
                : _cameraDeviceName,
            cloudPlaybackActive: _cloudPlaybackActiveFor(license),
            // 分享成员只读：自定义关注编辑入口不授予管理权限；未知/预览态按可管理处理。
            canManage: pageState.activeDevice?.isOwner ?? true,
          ),
        ),
      );
    } finally {
      if (mounted && soundEnabledBefore) {
        await _cameraNotifier.setMuted(false);
      }
    }
  }

  Future<void> _pushCameraMessages(DeviceSummary? device) async {
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    final target = device ?? pageState.activeDevice;
    final license = target?.license ?? '';
    unawaited(
      ref.read(deviceServicePackageStateProvider(license).notifier).load(),
    );
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CameraMessagesPage(
          license: license,
          deviceId: (target?.deviceId.trim().isNotEmpty ?? false)
              ? target!.deviceId.trim()
              : 'preview-camera',
          deviceName: (target?.name.trim().isNotEmpty ?? false)
              ? target!.name
              : _cameraDeviceName,
          cloudPlaybackActive: _cloudPlaybackActiveFor(license),
          // 分享成员只读：自定义关注编辑入口不授予管理权限；未知/预览态按可管理处理。
          canManage: target?.isOwner ?? true,
        ),
      ),
    );
  }

  /// 目标设备的云回看开通状态：优先取设备套餐台账（权益唯一真实来源），
  /// 台账未加载（预览/测试无数据源）时回退页面本地状态。
  bool _cloudPlaybackActiveFor(String license) {
    final ledger = ref.read(deviceServicePackageStateProvider(license));
    if (ledger.ledger != null) return ledger.ledger!.hasCloudPlayback;
    return ref.read(devicesPageStateProvider(_scopeKey)).cloudPlaybackActive;
  }

  /// 进入设备详情/首页时拉取设备套餐台账（仅真实摄像头链路）。
  void _refreshServicePackagesForActiveDevice() {
    final license = ref
        .read(devicesPageStateProvider(_scopeKey))
        .activeDevice
        ?.license;
    if (license == null || license.trim().isEmpty) return;
    unawaited(
      ref.read(deviceServicePackageStateProvider(license).notifier).load(),
    );
  }

  /// 打开摄像头卡片「全能 AI」：已开通进服务页，未开通进购买落地页。
  ///
  /// 设备 AI 权益状态以设备套餐台账为准（生产链路）；预览/测试无台账数据源
  /// 时回退 `cameraAiStateProvider` 的演示态判断；
  /// 与 xiaohe 卡片三态相比，免费试用态按需求不做。
  Future<void> _openAllRoundAi(DeviceSummary? device) async {
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    final target = device ?? pageState.activeDevice;
    final license = target?.license ?? '';
    final deviceId = (target?.deviceId.trim().isNotEmpty ?? false)
        ? target!.deviceId.trim()
        : 'preview-camera';
    final deviceName = (target?.name.trim().isNotEmpty ?? false)
        ? target!.name
        : _cameraDeviceName;

    final hasAi = await _deviceHasAllRoundAi(license);
    if (!mounted) return;
    final Widget page = hasAi
        ? CameraAiServicePage(
            license: license,
            deviceId: deviceId,
            deviceName: deviceName,
            // 分享成员只读：只展示头卡与“请联系属主用户”提示，不显示关注配置管理入口。
            canManage: target?.isOwner ?? true,
          )
        : CameraAiUpgradePage(
            license: license,
            deviceId: deviceId,
            deviceName: deviceName,
          );
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
    if (!mounted) return;
    // 全能 AI 开通/续费成功后返回列表时刷新台账，徽标与入口保持最新。
    unawaited(
      ref.read(deviceServicePackageStateProvider(license).notifier).refresh(),
    );
  }

  Future<bool> _deviceHasAllRoundAi(String license) async {
    // 入口事件回调直接查询设备权益（不依赖 autoDispose provider 的生命周期）；
    // 生产链路走设备套餐台账，页面打开后各自再走 provider 加载最新状态。
    final ledgerRepository = ref.read(deviceServicePackageRepositoryProvider);
    if (ledgerRepository != null) {
      final result = await ledgerRepository.getServicePackages(
        license: license,
      );
      return result is OrdersSucceeded<DeviceServicePackageLedger> &&
          result.value.hasAllRoundAi;
    }
    final repository =
        ref.read(cameraAiRepositoryProvider) ??
        MockCameraAiRepository(language: ref.read(appLanguageProvider));
    final result = await repository.queryDeviceState(license: license);
    return result is DeviceSucceeded<AiDeviceState> && result.value.hasAi;
  }

  Future<void> _openDeviceSetup() async {
    final result = await Navigator.of(context).push<DeviceAddFlowResult>(
      petSlideRoute<DeviceAddFlowResult>(
        pageBuilder: (_) => const DeviceAddFlowPage(),
      ),
    );
    // 流程已经退出、设备页重新可见：从这里开始的所有收尾都发生在设备页上。
    if (!mounted) return;
    final added = result?.added == true;
    if (added) {
      // 同一台 license 可能在上一个账号/上一次绑定里留下缓存；新绑定成功后
      // 先清一次，再让设备页按当前关系重新拉取。
      _clearDeviceDataCaches();
      _refreshDeviceListAfterMutation();
      // 服务端的设备在线状态有明显滞后：刚绑定完成时列表里可能还显示"离线"，
      // 实测平台要过几秒才把新绑定的设备标成在线。这里补两次延迟刷新，
      // 避免用户看到"添加成功却显示离线"。
      for (final delay in const <Duration>[
        Duration(seconds: 4),
        Duration(seconds: 10),
      ]) {
        _deviceListRefreshTimers.add(
          Timer(delay, () {
            if (!mounted) return;
            _refreshDeviceListAfterMutation();
          }),
        );
      }
    }
    // 2026-12-02 用户口径：零宠物先绑项圈时**不再**自动拉起建档 / 拍照流程——
    // 命名页已经提示过「绑定完成后再添加宠物」，回到设备页只以添加成功 toast 收尾，
    // 之后补绑走项圈设置的「绑定宠物」入口。
    // 2026-11-25 用户口径（逐字）：「完成进入设备页面，要有页面中间的toast提示呀，
    // 就是设备添加成功就好了」——绑定成功、回到设备页后弹全 App 统一的居中
    // `FurballToast`（暖白卡 + 爪印，1.8s 自收）。
    if (added) {
      showFurballToast(context, message: _deviceMessages.deviceAddedToast);
    }
  }

  /// 打开摄像头「卡回看」页，并携带云存储状态供云回看入口使用。
  ///
  /// 从设备卡片快捷入口进入时传入 `device`；从摄像头详情进入时无该参数，
  /// 回退到当前打开的详情设备。
  ///
  /// 从实时详情进入时保留详情层在回看页下层（直播会话进入回看前销毁，
  /// 避免回看期间继续推流/渲染），返回后按全新开流重新拉流；
  /// 从设备列表快捷入口进入时无详情层，返回仍回到设备列表。
  void _openCardReview({DeviceSummary? device}) {
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    final target = device ?? pageState.activeDevice;
    final license = target?.license ?? '';
    unawaited(
      ref.read(deviceServicePackageStateProvider(license).notifier).load(),
    );
    final returnToLiveDetail = _openedFromCameraLiveDetail();
    // 进入卡回看即离开实时画面：先销毁直播会话，避免卡回看期间继续推流/渲染。
    _videoTimer?.cancel();
    unawaited(_ptzController.release());
    unawaited(_cameraNotifier.disposePlayer());
    _cameraLiveStarted = false;
    if (!returnToLiveDetail) {
      _pageNotifier.closeDetail();
    }
    unawaited(
      _pushCardReview(
        target: target,
        license: license,
        returnToLiveDetail: returnToLiveDetail,
      ),
    );
  }

  /// 是否从「实时详情页」进入卡回看。
  ///
  /// 摄像头详情（含预览占位）与带摄像头能力的喂食器详情都保留详情层，
  /// 回看返回时落回实时详情页并重新开流；设备列表卡片快捷入口没有详情层。
  bool _openedFromCameraLiveDetail() {
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    return switch (pageState.activeDetail) {
      DeviceKind.camera => true,
      DeviceKind.feeder => _cameraLiveTargetDevice() != null,
      _ => false,
    };
  }

  /// 回看页退出前的直播预热：后台把会话建起来（不阻塞返回动画）。
  ///
  /// 返回后 [_pushCardReview] 按 canReuseLive 直接复用这条预热中的会话，
  /// 省掉"返回后再 StartWebRTC + 重新协商"的 1s 以上等待。
  bool _cameraLivePrewarming = false;

  /// 回看页退出前的直播预热：后台把会话建起来（不阻塞返回动画）。
  Future<void> _prewarmCameraLive() async {
    if (!mounted) return;
    if (_cameraLiveTargetDevice() == null) return;
    final liveState = ref.read(deviceCameraLiveStateProvider(_scopeKey));
    if (liveState.active && liveState.playerId != null) return;
    if (_cameraLivePrewarming) return;
    _cameraLivePrewarming = true;
    if (kDebugMode) {
      appLog("camera live prewarm start");
    }
    try {
      await _startCameraLivePlayer();
    } finally {
      _cameraLivePrewarming = false;
    }
  }

  /// 打开卡回看页；从实时详情进入时等路由返回后按全新开流重新拉流。
  Future<void> _pushCardReview({
    required DeviceSummary? target,
    required String license,
    required bool returnToLiveDetail,
  }) async {
    // 回看与直播不能并存：设备侧同一 TURN 凭证并发两路 ICE 会互相抢端口，
    // 实测（11-02 15:03）会导致回看 ICE FAILED / 0 字节。进回看前先释放直播会话，
    // 并把「先停直播再开回看」的顺序固定下来。
    await _cameraNotifier.disposePlayer();
    if (!mounted) return;

    await Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => CameraCardReviewPage(
          license: license,
          cameraId: 0,
          companyId: target?.companyId ?? _webRtcCompanyId,
          productId: target?.productId ?? _webRtcProductId,
          userId:
              _resolvedInitialUserProfile?.userId ?? _webRtcDeviceTokenUserId,
          onlineStatus: target?.onlineStatus,
          cloudPlaybackActive: _cloudPlaybackActiveFor(license),
          onCloudActivated: (_) => _refreshCloudPlaybackLedger(),
          // 回看页退出时后台先建直播会话，返回即可出画面（比返回后再建快 1s 以上）。
          onPrewarmLive: returnToLiveDetail
              ? () => unawaited(_prewarmCameraLive())
              : null,
        ),
      ),
    );
    if (!mounted || !returnToLiveDetail) return;
    // 回看停留期间详情层仍在设备页下层，返回时仍应落回同一台设备的详情。
    final pageState = ref.read(devicesPageStateProvider(_scopeKey));
    if (pageState.activeDetail == null) return;
    if (target?.deviceId != null &&
        target!.deviceId.isNotEmpty &&
        pageState.activeDevice?.deviceId != target.deviceId) {
      return;
    }
    // 预览占位等无真实直播目标的场景保持详情页即可，不空拉流。
    if (_cameraLiveTargetDevice() == null) return;
    // 回看期间直播会话已销毁：先确保 notifier 复位，再按全新开流从头拉流。
    // 若回看期间直播播放器仍在正常出流（进回看时没释放直播），直接复用它，
    // 省掉 StartWebRTC + 重新协商约 2 s 的起流时间；会话确实断了才重建。
    final liveState = ref.read(deviceCameraLiveStateProvider(_scopeKey));
    // 预热/复用：只要会话已建立（有 playerId）且没有失败，就等它自己出流，
    // 不再 dispose + 重建；失败或已停止才走重建。
    final canReuseLive =
        liveState.active &&
        liveState.playerId != null &&
        liveState.playerState != WebRtcPlayerState.failed &&
        liveState.playerState != WebRtcPlayerState.stopped;
    // 预热中的会话也算「可以复用」：让它自己连完，别再并行发一次 StartWebRTC。
    if (canReuseLive || _cameraLivePrewarming) {
      if (kDebugMode) {
        appLog(
          "camera live reused after review playerId=${liveState.playerId}",
        );
      }
      return;
    }
    await _cameraNotifier.disposePlayer();
    if (!mounted) return;
    await _startCameraLivePlayer();
  }

  void _onNavSelected(int index) {
    if (index == MainTabIndex.health) {
      ref.read(selectedTabProvider.notifier).select(MainTabIndex.health);
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        unawaited(
          Navigator.of(context).pushReplacement<void, void>(
            petSlideRoute<void>(
              animate: true,
              pageBuilder: (_) =>
                  const MainTabPage(navEntryIndex: MainTabIndex.health),
            ),
          ),
        );
      }
      return;
    }
    if (index == MainTabIndex.devices) {
      if (ref.read(selectedTabProvider) != MainTabIndex.devices) {
        ref.read(selectedTabProvider.notifier).select(MainTabIndex.devices);
      }
      unawaited(
        _scrollController.animateTo(
          0,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : PetMotion.normal,
          curve: Curves.easeOutCubic,
        ),
      );
      return;
    }
    if (index == 0) {
      ref.read(selectedTabProvider.notifier).select(0);
      if (Navigator.of(context).canPop()) {
        // 返回毛球小屋：pop 自动反向播放入场转场（从右推出、小屋从左推入）。
        Navigator.of(context).pop();
      } else {
        // 一次性初始宠物必须在导航前写入（路由 pageBuilder 在 build 期执行，
        // 在其中写 provider 会抛「Tried to modify a provider while the widget
        // tree was building」）。
        ref.read(homeInitialPetProvider.notifier).set(_selectedPet);
        unawaited(
          Navigator.of(context).pushReplacement<void, void>(
            petSlideRoute<void>(
              animate: true,
              // 设备页(1) → 毛球小屋(0) 为向左切换，小屋从左侧推入。
              slideFromRight: false,
              pageBuilder: (_) => const MainTabPage(),
            ),
          ),
        );
      }
      return;
    }
    final previousIndex = ref.read(selectedTabProvider);
    ref.read(selectedTabProvider.notifier).select(MainTabIndex.profile);
    ref.read(profileSelectedPetProvider.notifier).set(_selectedPet);
    unawaited(
      Navigator.of(context).pushReplacement<void, void>(
        petSlideRoute<void>(
          animate: true,
          slideFromRight: MainTabIndex.profile > previousIndex,
          pageBuilder: (_) => ProfilePage(navEntryIndex: previousIndex),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final deviceMessages = ref.watch(deviceMessagesProvider);
    // 横屏层要拿到实时播放器：这里订阅直播状态（字段变化频率低，不会造成整页抖动）。
    final cameraLive = ref.watch(deviceCameraLiveStateProvider(_scopeKey));
    // 页面外壳按字段 select（记录是结构相等）：`DevicesPageState` 共 20 个字段，
    // 外壳只消费下列 17 个；云回看开关（cloudPlaybackActive）、毛球余额与
    // feeder/litter 绑定态等无关写入不再重建整个设备页外壳。
    // 记录字段名与原字段名一致，页面内既有 `pageState.xxx` 用法保持不变；
    // 将来外壳若要用到新字段，漏加会在编译期报错，不会静默不更新。
    final pageState = ref.watch(
      devicesPageStateProvider(_scopeKey).select(
        (state) => (
          activeDetail: state.activeDetail,
          activeDevice: state.activeDevice,
          activeFeature: state.activeFeature,
          activeMessageDetail: state.activeMessageDetail,
          videoReady: state.videoReady,
          videoControlsVisible: state.videoControlsVisible,
          cameraClarityMenuVisible: state.cameraClarityMenuVisible,
          cameraSoundEnabled: state.cameraSoundEnabled,
          cameraTalkActive: state.cameraTalkActive,
          cameraLandscapeVisible: state.cameraLandscapeVisible,
          cameraLandscapeClarityMenuVisible:
              state.cameraLandscapeClarityMenuVisible,
          cameraLandscapeTalkActive: state.cameraLandscapeTalkActive,
          cameraQuality: state.cameraQuality,
          collarLocationLoading: state.collarLocationLoading,
          collarDetailInitialTab: state.collarDetailInitialTab,
          collarDetailInitialLocation: state.collarDetailInitialLocation,
          collarDetailInitialLocationFailure:
              state.collarDetailInitialLocationFailure,
        ),
      ),
    );
    // cameraLive 状态只被详情层（DeviceDetailLayer）消费：由
    // _DevicesLiveDetailScope 内部 watch，直播流事件（active/playerId/
    // playerState/error）只重建详情层子树，不再驱动整页（列表/头部/导航）
    // 重建；事件处理侧仍按需 ref.read。
    // 内嵌到主 Tab 外壳时底部导航由外壳渲染，本页不监听 Tab 变化，
    // 避免切 Tab 时整页重建。
    final selectedTab = widget.tabShellBridge == null
        ? ref.watch(selectedTabProvider)
        : 0;
    final feederDeviceName = ref.watch(
      feederUiStateProvider.select((state) => state.deviceName),
    );
    final litterDeviceName = ref.watch(
      litterUiStateProvider.select((state) => state.deviceName),
    );
    // 设备列表数据（devices/phase/failure/inventory）的订阅下沉到列表子树
    // `_DevicesListArea`（§4 P2-5 第二步）：设备状态刷新/列表增删只重建列表
    // 区域，不再重建详情/功能/横屏等浮层与页面外壳。
    //
    // 这里**只**补订阅顶栏「+」可见性需要的两枚最小读数（枚举 phase / 库存台数，
    // 都是结构相等的轻量字段，不是设备清单本身）：列表增删仍不会重建外壳。
    //
    // 顶栏「+」（添加 / 绑定设备）只在**这一页确实有设备可管**时出现（用户口径
    // 2026-10-14：「没有设备的设备页面应该只有页面中间的添加设备按钮，左上角的
    // 加号应该没有，应该有设备后才有」）。判定只看 `phase == DeviceListPhase.empty`
    // 这一档——它是服务端「这个账号没有设备」的明确结论；`initialLoading` /
    // `refreshing` / `blockingError` 都还没有结论，此时保留「+」（同步失败时用户
    // 反而更需要一个添加入口）；演示档不走 provider，按库存台数判。
    final deviceListPhase = _usesProviderDeviceList
        ? ref.watch(deviceListStateProvider.select((state) => state.phase))
        : null;
    final inventoryDeviceCount = ref.watch(
      deviceInventoryStateProvider.select((state) => state.deviceCount),
    );
    final showsHeaderAdd = _usesProviderDeviceList
        ? deviceListPhase != DeviceListPhase.empty
        : inventoryDeviceCount > 0;
    final hasOverlay = !_pageRoutePopAllowed();
    final page = AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: pageState.cameraLandscapeVisible
            ? Brightness.light
            : Brightness.dark,
        statusBarBrightness: pageState.cameraLandscapeVisible
            ? Brightness.dark
            : Brightness.light,
        systemStatusBarContrastEnforced: false,
        systemNavigationBarColor: pageState.cameraLandscapeVisible
            ? const Color(0xFF111827)
            : Colors.transparent,
        systemNavigationBarIconBrightness: pageState.cameraLandscapeVisible
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        extendBody: true,
        extendBodyBehindAppBar: true,
        // 与登录/添加设备页一致：关闭 body 随键盘逐帧 resize，避免键盘动画期间
        // 整页重排重绘导致卡顿；各输入浮层自行用 viewInsets 上移。
        resizeToAvoidBottomInset: false,
        backgroundColor: Colors.transparent,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final shellWidth = pageState.cameraLandscapeVisible
                ? constraints.maxWidth
                : math.min(constraints.maxWidth, PetLayout.contentMaxWidth);
            final systemSafeTop = MediaQuery.paddingOf(context).top;
            final safeTop = math.max(systemSafeTop, 24.0);
            final safeBottom = MediaQuery.paddingOf(context).bottom;

            return Center(
              child: SizedBox(
                key: const ValueKey('devices-page'),
                width: shellWidth,
                height: constraints.maxHeight,
                child: Stack(
                  children: [
                    // 页面底：草坪插画做高斯模糊后铺满、再叠一层暖白蒙层（用户口径
                    // 2026-10-15：「把设备页面的背景换成图片背景加模糊效果」）。原先是
                    // 全 App 通用的极光底 [PetAppBackground]。
                    //
                    // 底图资产、模糊半径（16）与蒙层渐变由
                    // [FurballBlurredIllustrationBackground] 统一实现，这里只绑定
                    // 这张底图（AGENTS §56：同一套背景只有一份实现，不再另写一遍模糊）。
                    const Positioned.fill(
                      child: PetIllustrationBackground(
                        key: ValueKey('devices-background'),
                      ),
                    ),
                    _DevicesListArea(
                      systemSafeTop: systemSafeTop,
                      safeTop: safeTop,
                      safeBottom: safeBottom,
                      maxHeight: constraints.maxHeight,
                      scrollController: _scrollController,
                      usesProviderDeviceList: _usesProviderDeviceList,
                      deviceMessages: deviceMessages,
                      feederDeviceName: feederDeviceName,
                      litterDeviceName: litterDeviceName,
                      onRefresh: _usesProviderDeviceList
                          ? _refreshDevices
                          : null,
                      buildCards: _visibleDeviceCards,
                      collarPetIdFor: _collarPetIdFor,
                      onOpenSettings: (type, device) =>
                          _openSettings(type, device: device),
                      onOpenDetail: (type, device) =>
                          _openDetail(type, device: device),
                      onOpenFeature: (type, label, device) =>
                          _openFeature(type, label, device: device),
                      onAddDevice: _openDeviceSetup,
                    ),
                    // 状态栏那一条不再单独挂一层 `PetTopSolidSurface`（2026-11-17）：
                    // 它铺的是「按视口对齐的同一张底」，与上面的
                    // `PetIllustrationBackground`（`Positioned.fill`，同一视口顶端）
                    // 逐像素重合；设备列表区从 `systemSafeTop + 76` 起排，滚动内容
                    // 进不到这条带子里。删掉后本页从两张整屏模糊降到一张。
                    Positioned(
                      left: 0,
                      right: 0,
                      top: systemSafeTop,
                      child: DevicePageHeader(
                        onAdd: _openDeviceSetup,
                        // 空态（服务端明确回了空清单）时摘掉顶栏这枚「+」：
                        // 那一屏已经有居中的「添加设备」按钮（见 [DeviceEmptyState]）。
                        showAdd: showsHeaderAdd,
                        onManage: showsHeaderAdd ? _openDeviceManager : null,
                        manageLabel: AppLocalizations.of(
                          context,
                        ).deviceHomeManage,
                        messages: deviceMessages,
                      ),
                    ),
                    if (widget.tabShellBridge == null)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Offstage(
                          // 详情等浮层打开时仅隐藏导航栏而不卸载，保留其选中态与
                          // 入场动画进度，避免从摄像头详情返回设备列表时重放
                          // 「毛球小屋→设备」入场动画。
                          offstage: hasOverlay,
                          child: PetBottomNav(
                            key: const ValueKey('devices-bottom-nav'),
                            // 设备页本身即「设备」Tab：入场起点固定为当前 Tab，
                            // 不再按进入前的 Tab（如毛球小屋）重放「毛球小屋→设备」
                            // 入场动画，返回设备列表时导航栏始终停在「设备」。
                            entryIndex: selectedTab,
                            petName: _selectedPet.name,
                            petImage: _selectedPet.image,
                            petImageUrl: _selectedPet.networkImageUrl,
                            htmlHomeStyle: true,
                            dockedStyle: true,
                            pairAvatarStyle: true,
                            selectedIndex: selectedTab,
                            onSelected: _onNavSelected,
                          ),
                        ),
                      ),
                    if (pageState.activeDetail case final detail?)
                      Positioned(
                        key: const ValueKey('devices-detail-layer'),
                        left: 0,
                        right: 0,
                        top: 0,
                        bottom: 0,
                        child: detail == DeviceKind.collar
                            ? CollarDetailTabs(
                                key: const ValueKey('collar-detail-tabs'),
                                device: pageState.activeDevice,
                                petId: _collarPetIdFor(pageState.activeDevice),
                                initialIndex: pageState.collarDetailInitialTab,
                                initialLocation:
                                    pageState.collarDetailInitialLocation,
                                initialLocationFailure: pageState
                                    .collarDetailInitialLocationFailure,
                                onBack: _closeDetail,
                                onSettings: () => _openSettings(
                                  detail,
                                  device: pageState.activeDevice,
                                ),
                                onBindPet: () {
                                  unawaited(
                                    openCollarPetBindingEntry(
                                      context: context,
                                      ref: ref,
                                      device: pageState.activeDevice,
                                      messages: deviceMessages,
                                      onNotice: _showToast,
                                      onOpenSettings: () => _openSettings(
                                        detail,
                                        device: pageState.activeDevice,
                                      ),
                                    ),
                                  );
                                },
                                onNotice: _showToast,
                              )
                            : _DevicesLiveDetailScope(
                                providerKey: _scopeKey,
                                builder: (live) => IgnorePointer(
                                  ignoring:
                                      pageState.activeMessageDetail != null,
                                  child: ExcludeSemantics(
                                    excluding:
                                        pageState.activeMessageDetail != null,
                                    child: DeviceDetailLayer(
                                      type: detail,
                                      petId: _collarPetIdFor(
                                        pageState.activeDevice,
                                      ),
                                      deviceId:
                                          pageState.activeDevice?.deviceId ??
                                          '',
                                      deviceLicense:
                                          pageState.activeDevice?.license ?? '',
                                      cameraDeviceName: _cameraDeviceName,
                                      cameraDevice: pageState.activeDevice,
                                      videoReady: pageState.videoReady,
                                      videoControlsVisible:
                                          pageState.videoControlsVisible,
                                      cameraQuality: pageState.cameraQuality,
                                      cameraSoundEnabled:
                                          pageState.cameraSoundEnabled,
                                      cameraTalkActive:
                                          pageState.cameraTalkActive,
                                      cameraClarityMenuVisible:
                                          pageState.cameraClarityMenuVisible,
                                      onBack: _closeDetail,
                                      onSettings: () => _openSettings(
                                        detail,
                                        device: pageState.activeDevice,
                                      ),
                                      onCameraMessages: _openCameraMessages,
                                      cameraLiveActive: live.active,
                                      cameraLivePlayerIdFuture:
                                          live.playerIdFuture,
                                      cameraLiveState: live.playerState,
                                      cameraLiveError: live.error,
                                      cameraLiveSoundEnabled:
                                          pageState.cameraSoundEnabled,
                                      cameraLiveControlsVisible:
                                          pageState.videoControlsVisible,
                                      onCameraLiveToggleSound:
                                          _toggleCameraLiveSound,
                                      onCameraLiveTap: _toggleVideoControls,
                                      onCameraLiveRetry: _startCameraLivePlayer,
                                      onVideoTap: _toggleVideoControls,
                                      onCameraClarityToggle:
                                          _toggleCameraClarityMenu,
                                      onCameraQualitySelected:
                                          _selectCameraQuality,
                                      onCameraSoundToggle: _toggleCameraSound,
                                      onCameraTalkToggle: _toggleCameraTalk,
                                      onCardReview: _openCardReview,
                                      onShareLive: _shareCameraLive,
                                      onCameraPtzStart: _handleCameraPtzStart,
                                      onCameraPtzStop: _handleCameraPtzStop,
                                      onCameraLandscape: _openCameraLandscape,
                                      onFeature: (label) => _openFeature(
                                        detail,
                                        label,
                                        device: pageState.activeDevice,
                                      ),
                                      onMessageTap: (item, event) =>
                                          _openMessageDetail(
                                            detail,
                                            item,
                                            event,
                                          ),
                                      onPlayHighlights: _playDailyHighlights,
                                      onShowHighlightsList:
                                          _openDailyHighlightsList,
                                      onNotice: _showToast,
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    if (pageState.activeMessageDetail case final message?)
                      Positioned(
                        key: const ValueKey('devices-message-detail-layer'),
                        left: 0,
                        right: 0,
                        top: safeTop,
                        bottom: 0,
                        child: DeviceMessageDetailLayer(
                          type: message.type,
                          time: message.time,
                          title: message.title,
                          avatar: message.avatar,
                          detail: message.detail,
                          license: pageState.activeDevice?.license,
                          cloudPlaybackActive: _cloudPlaybackActiveFor(
                            pageState.activeDevice?.license ?? '',
                          ),
                          imageUrl: message.imageUrl,
                          videoUrl: message.videoUrl,
                          onBack: _closeMessageDetail,
                          onCloudActivated: (_) =>
                              _refreshCloudPlaybackLedger(),
                          onNotice: _showToast,
                        ),
                      ),
                    if (pageState.activeFeature case final feature?)
                      Positioned(
                        key: const ValueKey('devices-feature-layer'),
                        left: 0,
                        right: 0,
                        top:
                            // 「设备设置」二级页统一从系统顶部开始，由页面内 AppBar 自行
                            // 预留状态栏安全区；避免父层 safeTop 与页面标题栏 topInset 叠加
                            // 导致标题离顶部过远。其余功能页沿用原 top 偏移。
                            //
                            // 2026-11-10 用户口径（逐字）：「为啥点击立即喂食，出现的弹窗的
                            // 遮罩没有盖满全屏」——立即喂食 / 语音对讲是**底部弹层**（遮罩
                            // 铺满整层），原来这一层从 safeTop 起，状态栏那一条没被遮罩盖住；
                            // 弹层类也改成从系统顶部开始（弹层本身贴底，不受影响）。
                            feature.kind == DeviceFeatureKind.settings ||
                                feature.kind ==
                                    DeviceFeatureKind.immediateFeed ||
                                feature.kind == DeviceFeatureKind.voice ||
                                feature.type == DeviceKind.collar ||
                                (feature.type == DeviceKind.litter &&
                                    (feature.kind ==
                                            DeviceFeatureKind.immediateClean ||
                                        feature.kind ==
                                            DeviceFeatureKind.settings))
                            ? 0
                            : safeTop,
                        bottom: 0,
                        child: DeviceFeatureLayer(
                          key: ValueKey(
                            'devices-feature-${feature.type.id}-${feature.kind.name}',
                          ),
                          request: feature,
                          safeBottom: safeBottom,
                          onClose: _closeFeature,
                          onNotice: _showToast,
                          onFeederUnbound: _unbindFeeder,
                          onLitterUnbound: _unbindLitter,
                          onCollarUnbound: _unbindCollar,
                          onUnbindDevice: (type) =>
                              _unbindDevice(_domainTypeOf(type), null),
                          onOpenSettings: () => _openSettings(
                            feature.type,
                            device: feature.device,
                          ),
                        ),
                      ),
                    if (pageState.collarLocationLoading)
                      Positioned.fill(
                        child: AbsorbPointer(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              const ColoredBox(color: Color(0x40111827)),
                              Center(
                                child: Container(
                                  constraints: const BoxConstraints(
                                    maxWidth: 220,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 22,
                                    vertical: 20,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFDFFFE),
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x230F172A),
                                        offset: Offset(0, 12),
                                        blurRadius: 30,
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const SizedBox.square(
                                        dimension: 28,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 3,
                                          color: Color(0xFF4397F7),
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      Text(
                                        deviceMessages.locationLoadingTitle,
                                        textScaler: deviceTextScaler,
                                        style: const TextStyle(
                                          color: PetColors.text,
                                          fontSize: PetTextSize.body,
                                          height: PetTextHeight.title,
                                          fontWeight: PetTextWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        deviceMessages.locationLoadingDetail,
                                        textScaler: deviceTextScaler,
                                        style: const TextStyle(
                                          color: Color(0xFF4B5563),
                                          fontSize: PetTextSize.caption,
                                          height: PetTextHeight.title,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (pageState.cameraLandscapeVisible)
                      Positioned.fill(
                        child: CameraLandscapeView(
                          type: pageState.activeDetail ?? DeviceKind.camera,
                          title: pageState.activeDetail == DeviceKind.feeder
                              ? feederDeviceName
                              : _cameraDeviceName,
                          quality: pageState.cameraQuality,
                          soundEnabled: pageState.cameraSoundEnabled,
                          talkActive: pageState.cameraLandscapeTalkActive,
                          clarityMenuVisible:
                              pageState.cameraLandscapeClarityMenuVisible,
                          batteryPercent:
                              pageState.activeDevice?.batteryPercent,
                          // 2026-11-11 用户反馈（逐字）：「播放器现在的横屏是一张图片，
                          // 不是现在的视频流呢」——开流成功时把实时播放器交给横屏层，
                          // 未开流 / 失败时横屏层自己回退静态实况图。
                          liveStage:
                              cameraLive.active &&
                                  cameraLive.playerIdFuture != null
                              ? CameraLivePlayerVideo(
                                  playerIdFuture: cameraLive.playerIdFuture!,
                                  state: cameraLive.playerState,
                                  error: cameraLive.error,
                                  soundEnabled: pageState.cameraSoundEnabled,
                                  talkActive:
                                      pageState.cameraLandscapeTalkActive,
                                  controlsVisible: false,
                                  cameraQuality: pageState.cameraQuality,
                                  cameraClarityMenuVisible: pageState
                                      .cameraLandscapeClarityMenuVisible,
                                  onToggleSound: _toggleCameraSound,
                                  onToggleControls: () {},
                                  onCameraClarityToggle:
                                      _toggleLandscapeClarityMenu,
                                  onCameraQualitySelected: _selectCameraQuality,
                                  onCameraLandscape: _closeCameraLandscape,
                                  onRetry: _startCameraLivePlayer,
                                  showLandscapeControl: false,
                                )
                              : null,
                          onBack: _closeCameraLandscape,
                          onClarityToggle: _toggleLandscapeClarityMenu,
                          onQualitySelected: _selectCameraQuality,
                          onSoundToggle: _toggleCameraSound,
                          onTalkToggle: _toggleLandscapeTalk,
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
    final Widget content = widget.tabShellBridge == null
        ? PopScope(
            canPop: !hasOverlay,
            onPopInvokedWithResult: (didPop, result) {
              if (!didPop) _handleBack();
            },
            child: page,
          )
        : page;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: deviceTextScaler),
      child: content,
    );
  }
}

typedef _DeviceCardData = ({
  String cardKey,
  DeviceKind type,
  String displayName,
  DeviceOnlineStatus onlineStatus,
  DeviceSummary? device,
});

/// 设备卡片数据 → 设备主页（v2 产品主页）的展示模型。
List<DeviceHomeDevice> _deviceHomeDevices(List<_DeviceCardData> cards) =>
    <DeviceHomeDevice>[
      for (final _DeviceCardData card in cards)
        DeviceHomeDevice(
          id: card.cardKey,
          type: card.type,
          displayName: card.displayName,
          onlineStatus: card.onlineStatus,
          device: card.device,
        ),
    ];

/// 设备清单失败里「等一会儿再试可能就好」的那几档。
///
/// [DevicesPage] 的自动补拉（`_syncDeviceListRetry`）与列表区「失败也先按
/// 正在同步渲染」的判定（`_DeviceListArea`）共用这一份口径，避免两处漂移：
/// 只要一边认为可重试、另一边认为该回落空态，页面就会出现「转圈 + 空态」互相打架。
///
/// `cancelled` 在这里算可重试：设备清单链路里它只可能来自服务端 408
/// `REQUEST_CANCELED`——客户端自己取消的那一发在 `_load` 里会被整段还原、根本
/// 落不成 `blockingError`（见 `DeviceListControllerNotifier._load` 的注释）。
bool _isRetryableDeviceListFailure(DeviceFailure failure) {
  return switch (failure.kind) {
    DeviceFailureKind.timeout ||
    DeviceFailureKind.connection ||
    DeviceFailureKind.serviceUnavailable ||
    DeviceFailureKind.cancelled => true,
    _ => false,
  };
}

/// 设备列表首次加载/刷新期间（设备为空时）的居中加载态。
///
/// 此前设备为空且阶段非 empty 时页面主体完全空白，用户看不到任何反馈，
/// 也无法通过下拉刷新恢复；这里补充轻量加载提示，视觉沿用本页既有
/// 定位加载弹层的配色与字号。
class _DeviceListLoadingState extends StatelessWidget {
  const _DeviceListLoadingState({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('devices-list-loading'),
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox.square(
          dimension: 28,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: Color(0xFF4397F7),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          label,
          textAlign: TextAlign.center,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetTextSize.body,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.bold,
            letterSpacing: 0,
          ),
        ),
      ],
    );
  }
}

DeviceKind? _deviceTypeForId(String? id) => switch (id) {
  'camera' => DeviceKind.camera,
  'feeder' => DeviceKind.feeder,
  'litter' => DeviceKind.litter,
  'collar' => DeviceKind.collar,
  'water' => DeviceKind.water,
  _ => null,
};

DeviceKind? _deviceTypeFromDomain(DeviceType type) => switch (type) {
  DeviceType.camera => DeviceKind.camera,
  DeviceType.feeder => DeviceKind.feeder,
  DeviceType.litterBox => DeviceKind.litter,
  DeviceType.collar => DeviceKind.collar,
  DeviceType.waterFountain => DeviceKind.water,
  DeviceType.unknown => null,
};

DeviceType _domainTypeOf(DeviceKind type) => switch (type) {
  DeviceKind.camera => DeviceType.camera,
  DeviceKind.feeder => DeviceType.feeder,
  DeviceKind.litter => DeviceType.litterBox,
  DeviceKind.collar => DeviceType.collar,
  DeviceKind.water => DeviceType.waterFountain,
};

/// 详情层直播 scope：只订阅设备相机直播状态（active/playerIdFuture/
/// playerState/error），直播流事件只重建 DeviceDetailLayer 子树，不再驱动
/// 设备页整页（列表/头部/导航）重建；页面其它直播相关决策仍走 ref.read。
class _DevicesLiveDetailScope extends ConsumerWidget {
  const _DevicesLiveDetailScope({
    required this.providerKey,
    required this.builder,
  });

  final Object providerKey;

  /// 详情层构建器：页面把 tick 无关的静态参数（pageState 字段/回调等）
  /// 封进闭包，直播状态变化时以最新 DeviceCameraLiveState 驱动本子树重建。
  final Widget Function(DeviceCameraLiveState live) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(deviceCameraLiveStateProvider(providerKey));
    return builder(live);
  }
}

/// 设备主列表子树（§4 P2-5 第二步）：在子树内订阅设备列表数据
/// （devices / phase / failure / inventory），设备状态刷新与列表增删只重建
/// 本区域；详情/功能/横屏等浮层与页面外壳不再随列表数据变化重建。
/// 卡片构建、回调与缩略图逻辑仍复用页面实现（经闭包/方法 tear-off 传入），
/// 几何与空/载入/错误分支与改造前逐字一致。
class _DevicesListArea extends ConsumerWidget {
  const _DevicesListArea({
    required this.systemSafeTop,
    required this.safeTop,
    required this.safeBottom,
    required this.maxHeight,
    required this.scrollController,
    required this.usesProviderDeviceList,
    required this.deviceMessages,
    required this.feederDeviceName,
    required this.litterDeviceName,
    required this.onRefresh,
    required this.buildCards,
    required this.collarPetIdFor,
    required this.onOpenSettings,
    required this.onOpenDetail,
    required this.onOpenFeature,
    required this.onAddDevice,
  });

  final double systemSafeTop;
  final double safeTop;
  final double safeBottom;
  final double maxHeight;
  final ScrollController scrollController;
  final bool usesProviderDeviceList;
  final DeviceMessageCatalog deviceMessages;
  final String feederDeviceName;
  final String litterDeviceName;
  final Future<void> Function()? onRefresh;
  final List<_DeviceCardData> Function({
    required List<DeviceSummary> devices,
    required int inventoryDeviceCount,
    required String feederDeviceName,
    required String litterDeviceName,
  })
  buildCards;
  final String Function(DeviceSummary? device) collarPetIdFor;
  final void Function(DeviceKind type, DeviceSummary? device) onOpenSettings;
  final void Function(DeviceKind type, DeviceSummary? device) onOpenDetail;
  final void Function(DeviceKind type, String label, DeviceSummary? device)
  onOpenFeature;
  final VoidCallback onAddDevice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final providerDevices = usesProviderDeviceList
        ? ref.watch(deviceListStateProvider.select((s) => s.devices))
        : const <DeviceSummary>[];
    final deviceListPhase = usesProviderDeviceList
        ? ref.watch(deviceListStateProvider.select((s) => s.phase))
        : DeviceListPhase.initialLoading;
    // 失败原因只用来区分「可重试的网络类失败」与「鉴权 / 权限 / 契约类失败」，
    // 不参与文案渲染（2026-11-25 用户口径已删掉首屏错误模块）。
    final deviceListFailure = usesProviderDeviceList
        ? ref.watch(deviceListStateProvider.select((s) => s.lastFailure))
        : null;
    final inventoryDeviceCount = ref.watch(
      deviceInventoryStateProvider.select((s) => s.deviceCount),
    );
    final visibleDevices = buildCards(
      devices: providerDevices,
      inventoryDeviceCount: inventoryDeviceCount,
      feederDeviceName: feederDeviceName,
      litterDeviceName: litterDeviceName,
    );
    if (visibleDevices.isNotEmpty) {
      return Positioned(
        left: 0,
        right: 0,
        top: systemSafeTop + 76,
        bottom: 0,
        child: DeviceHomeBoard(
          devices: _deviceHomeDevices(visibleDevices),
          scrollController: scrollController,
          deviceMessages: deviceMessages,
          onRefresh: onRefresh,
          onOpenSettings: onOpenSettings,
          onOpenDetail: onOpenDetail,
          onOpenFeature: onOpenFeature,
        ),
      );
    }
    // 首屏清单失败且这一发失败还在自动补拉时，继续按「正在同步设备…」渲染，**不**
    // 回落到空态：空态是「服务端明确说这个账号没有设备」的结论，拿它兜网络失败
    // 会让用户看到「设备不见了」（2026-12-03 真机反馈：冷启动 `/devices` 超时后
    // 设备页只剩空态，且空态没有下拉刷新、页面也不自愈，只能杀进程恢复）。
    // 鉴权 / 权限 / 契约类失败（不可重试）仍按 2026-11-25 的口径回落到空态。
    final deviceListAutoRetrying =
        usesProviderDeviceList &&
        deviceListPhase == DeviceListPhase.blockingError &&
        deviceListFailure != null &&
        _isRetryableDeviceListFailure(deviceListFailure);
    if (usesProviderDeviceList &&
        (deviceListPhase == DeviceListPhase.initialLoading ||
            deviceListPhase == DeviceListPhase.refreshing ||
            deviceListAutoRetrying)) {
      return Positioned(
        left: 20,
        right: 20,
        top: systemSafeTop + 76,
        bottom: 130 + safeBottom,
        child: Center(
          child: _DeviceListLoadingState(label: deviceMessages.devicesSyncing),
        ),
      );
    }
    // 2026-11-25 用户口径（逐字）：「设备状态暂时无法同步，请稍后重试的提示模块
    // 删除」——列表首次加载失败（`blockingError`）时不再渲染页面中间那块「设备
    // 状态暂时无法同步… + 重试」错误模块（`_DeviceListErrorState` 随之下线）。
    // 可重试的失败已在上面的加载态里按退避自动补拉，不可重试的失败回落到本空态。
    final emptyTop =
        safeTop + maxHeight / 2 - 48 - DeviceEmptyState.height * 0.45;
    return Positioned(
      left: 20,
      right: 20,
      top: emptyTop,
      child: DeviceEmptyState(onAdd: onAddDevice, messages: deviceMessages),
    );
  }
}
