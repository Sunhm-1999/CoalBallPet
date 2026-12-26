// ignore_for_file: unused_element, unused_field, unused_element_parameter, prefer_final_fields

import 'dart:async';
import 'dart:math' as math;
import 'package:coordtransform_dart/coordtransform_dart.dart';
import '../activity/activity_map_view.dart';
import '../activity/activity_location_service.dart';
import '../activity/activity_models.dart';
import '../native_amap/native_amap_models.dart';
import '../native_amap/native_amap_controller.dart';
import '../native_amap/native_amap_widget.dart';
import 'package:csp_amap_flutter_map/base/csp_amap_flutter_base.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:csp_amap_flutter_map/csp_amap_flutter_map.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../device/geofence_overlay_builder.dart';
import '../device/map_navigation.dart';
import '../theme/pet_tokens.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../home/home_models.dart';
import '../widgets/comic_icon.dart';
import '../widgets/map_location_bubble.dart';
import '../widgets/map_feature_button.dart';
import '../widgets/map_locating_chip.dart';
import '../widgets/map_pulse_halo.dart';
import '../widgets/furball_toast.dart';
import '../widgets/safety_fence_icon.dart';
import '../widgets/my_location_bubble_controller.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/pet_location_pin.dart';
import '../widgets/prototype_dialog_close_button.dart';
import 'devices_common.dart';
import 'devices_collar_common.dart';
import 'devices_collar_location_controller_notifier.dart';
import 'devices_collar_maps.dart';
import 'devices_collar_temperature_card.dart';

import '../theme/pet_typography.dart';

/// 地图界面的默认缩放级别：比全局城市级 zoom 12 稍近一档，
/// 让宠物位置第一眼更突出。
const _collarLiveLocationZoom = 14.0;

class CollarLocationPage extends ConsumerStatefulWidget {
  const CollarLocationPage({
    super.key,
    required this.deviceId,
    required this.petId,
    required this.license,
    required this.onBack,
    required this.onNotice,
    this.homePets,
    this.initialLocation,
    this.initialLocationFailure,
    this.showHeader = true,
    this.onOpenTrack,
    this.onBindPet,
    this.bottomBarInset = 0,
  });

  final String deviceId;
  final String petId;
  final String license;
  final VoidCallback onBack;
  final ValueChanged<String> onNotice;
  final List<HomePet>? homePets;
  final DeviceLocation? initialLocation;
  final DeviceFailure? initialLocationFailure;

  /// 是否由页面自己渲染顶栏；项圈详情 tab 容器统一渲染共享顶栏时为 false。
  final bool showHeader;

  /// 点击「运动轨迹」按钮时切到项圈详情底部 bar 的「运动轨迹」tab；
  /// 独立地图页没有该 tab，传 null 则不展示「运动轨迹」按钮。
  final VoidCallback? onOpenTrack;

  /// 未绑定宠物时，空态/提示条上的「去绑定宠物」动作。
  ///
  /// 由宿主页接到自己的「绑定宠物」入口（项圈设置页 / 设备详情），地图页不自己
  /// 复制一份绑定流程。为空时不展示该按钮（预览等没有绑定入口的场景），只留说明。
  final VoidCallback? onBindPet;

  /// 屏幕底部被**浮动导航栏**（项圈详情那条 4 项底栏）占据的高度，默认 0。
  ///
  /// 项圈详情 tab 容器里，本页铺满整屏（地图要一直画到屏幕底边，让导航栏顶部圆角
  /// 外侧露出的是地图而不是页面背景），于是页内那些「贴底」的元件必须自己躲开这
  /// 条栏——[bottomBarInset] 由容器传入栏高（含折算后的安全区）。
  /// 独立使用（showHeader = true，没有底栏）时为 0，与改造前逐值一致。
  final double bottomBarInset;

  @override
  ConsumerState<CollarLocationPage> createState() => CollarLocationPageState();
}

class CollarLocationPageState extends ConsumerState<CollarLocationPage>
    with MyLocationBubbleController<CollarLocationPage> {
  late final Object _scopeKey;
  bool _started = false;
  NativeAmapController? _liveMapController;
  NativeAmapController? _fallbackMapController;
  int _handledNoticeSequence = 0;
  bool _listening = false;
  Timer? _myLocationTimer;
  Uint8List? _myLocationIconBytes;
  bool _petLocationBubbleAutoShown = false;

  /// 安全围栏区域是否在地图上展示（右上角「安全围栏」按钮切换）。
  ///
  /// 初值 **false**：进入页面先不预亮这枚按钮。首帧默认高亮（绿）会在围栏加载完、
  /// 发现没有启用围栏时被回退成常态，用户看到的就是「安全围栏先绿一下再恢复」；
  /// 现在改为等加载结果回来再决定默认态（有围栏才亮），见 [_handleEnabledFencesChanged]。
  bool _fenceVisible = false;

  /// 是否已经拿到过一次围栏加载结果；false = 首次加载还没回来，默认态待定。
  bool _fenceVisibilityKnown = false;

  /// 设备是否有可展示（启用中）的安全围栏；null 表示围栏尚未加载完成。
  bool? _hasEnabledFences;

  /// 声光报警：报警命令是否发送中（防连点）由 controller 的 [state.alarmPending]
  /// 承接；页面仅维护报警大头针位图与报警开启态。
  Uint8List? _alarmPinBytes;
  bool _alarmFlashing = false;

  /// 一次性「宠物定位 / 我的定位」按钮高亮反馈（短暂点亮，不保留选中态）。
  bool _petFlash = false;
  Timer? _petFlashTimer;
  bool _myFlash = false;
  Timer? _myFlashTimer;

  /// 首次手机定位请求是否已结束（成功或确认不可用）。
  ///
  /// 它**不再阻塞地图首帧**（无定位时地图直接按北京兜底视野渲染）；这里只为
  /// 「确认设备没有任何位置后，补一次带授权的手机定位」这条一次性重试把关，
  /// 避免静默检查与授权申请同时在飞。
  bool _initialPhoneAttemptDone = false;

  /// 空态是否已经补过一次带授权的手机定位（每个页面实例只申请一次）。
  bool _autoLocationRequested = false;

  static const String _petLivePinMarkerId = 'fence-pet-pin';
  static const String _petTrackPinMarkerId = 'route-end';

  List<HomePet> get _homePets => widget.homePets ?? ref.read(homePetsProvider);

  CollarLocationArgs get _args => (
    petId: widget.petId,
    license: widget.license,
    initialLocation: widget.initialLocation,
    initialLocationFailure: widget.initialLocationFailure,
  );

  (Object, CollarLocationArgs) get _providerKey => (_scopeKey, _args);

  /// 这台项圈是否还没绑定宠物。
  ///
  /// 未绑定不是错误：位置仍按设备取（`last_report` 是 license 维度），只是没有
  /// 今日轨迹与实时触发（服务端这两条接口目前要求 petId）。页面据此隐藏宠物
  /// 专属入口，并把大头针文案改成「设备位置」。
  bool get _noPet => widget.petId.trim().isEmpty;

  String? get _petAvatarUrl {
    final petId = widget.petId;
    if (petId.isEmpty) return null;
    for (final pet in _homePets) {
      if (pet.petId == petId) return pet.avatarUrl;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _scopeKey = Object();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_listening) {
      _listening = true;
      ref.listenManual<CollarLocationState>(
        collarLocationStateProvider(_providerKey),
        _handleStateChanged,
        fireImmediately: true,
      );
    }
    if (_started) return;
    _started = true;
    ref
        .read(collarLocationStateProvider(_providerKey).notifier)
        .initialize(pixelRatio: MediaQuery.devicePixelRatioOf(context));
    _startMyLocationRefresh();
    unawaited(_renderAlarmPin());
  }

  @override
  void dispose() {
    _myLocationTimer?.cancel();
    _petFlashTimer?.cancel();
    _myFlashTimer?.cancel();
    super.dispose();
  }

  /// 地图页展示「我的定位」：进入页面先获取一次，之后每 10 秒刷新。
  ///
  /// 这里（以及下面的定时器）都是被动链路：`refresh()` 默认只静默检查权限，
  /// 不弹系统定位权限框；用户点「我的定位」按钮才带 `requestPermission: true`
  /// （vivo 审核场景 7 口径，2026-11-11）。
  void _startMyLocationRefresh() {
    if (_myLocationTimer != null) return;
    unawaited(
      ref.read(myLocationProvider.notifier).refresh().whenComplete(() {
        if (!mounted || _initialPhoneAttemptDone) return;
        setState(() => _initialPhoneAttemptDone = true);
      }),
    );
    unawaited(_renderMyLocationIcon());
    _myLocationTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!mounted) return;
      // §4 P1-1 前台门：App 后台不再触发 10s GPS 定位刷新（电量），
      // 回前台后下一 tick 自动恢复，周期语义不变。
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      unawaited(ref.read(myLocationProvider.notifier).refresh());
    });
  }

  Future<void> _renderMyLocationIcon() async {
    final bytes = await renderMyLocationIcon(
      pixelRatio: MediaQuery.devicePixelRatioOf(context),
    );
    if (!mounted || bytes == null) return;
    setState(() => _myLocationIconBytes = bytes);
  }

  /// 空态（设备没有位置、也没有今日轨迹）时，地图只能靠手机定位撑住视野。
  ///
  /// 2026-12-02 用户口径：设备刚绑定、还没上报 GPS 时，地图要落到手机当前位置，
  /// 不能停在默认城市/世界视图。进页面与 10s 定时刷新按 vivo 场景 7 口径不弹系统
  /// 权限框，拿不到定位就只能停在兜底城市视野；因此在**确认设备没有任何位置**之后
  /// 补一次带授权的手机定位。用户此刻正在看定位地图，属于使用中授权；每个页面实例
  /// 只申请一次，拒绝后不再打扰（仍可点「我的定位」重试）。
  void _maybeRequestPhoneLocationForEmptyMap({
    required CollarLocationState state,
    required PhoneLocationSnapshot? phoneSnapshot,
    required bool useAmap,
  }) {
    if (_autoLocationRequested || !_initialPhoneAttemptDone) return;
    // 地图能力关掉时不建高德地图，申请定位只会白弹权限框。
    if (!useAmap) return;
    if (state.loading || state.liveLocation != null) return;
    if (state.track?.points.isNotEmpty ?? false) return;
    if (phoneSnapshot != null) return;
    _autoLocationRequested = true;
    // 不在 build 里直接改 Provider：排到本帧之后再发起（仍受页面 mounted 约束）。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(myLocationProvider.notifier).refresh(requestPermission: true),
      );
    });
  }

  /// 手机定位（WGS-84）转 GCJ-02，用于地图 marker 与光晕。
  NativeLatLng? get _myLocationGcj02 {
    final location = ref.watch(myLocationProvider);
    if (location == null) return null;
    final converted = CoordinateTransformUtil.wgs84ToGcj02(
      location.longitude,
      location.latitude,
    );
    return NativeLatLng(converted[1], converted[0]);
  }

  void _handleStateChanged(
    CollarLocationState? previous,
    CollarLocationState next,
  ) {
    if (!mounted) return;
    final notice = next.notice;
    if (next.noticeSequence > _handledNoticeSequence && notice != null) {
      _handledNoticeSequence = next.noticeSequence;
      widget.onNotice(notice);
    }
    _syncPetLocationBubble(next);
  }

  Future<void> _handleMapMarkerTap(String markerId) {
    if (markerId == _petLivePinMarkerId || markerId == _petTrackPinMarkerId) {
      return togglePetLocationBubble(
        markerId: markerId,
        position: _petPinPositionGcj02(),
        ref: ref,
        color: petLiveAccentColor,
        fallbackText: _petBubbleFallbackText(),
        offsetAboveAnchor: petPinHeightAboveAnchor(logicalSize: 32) + 6,
        showNavigate: true,
      );
    }
    return toggleMyLocationBubble(
      markerId: markerId,
      position: _myLocationGcj02,
      ref: ref,
      color: myLocationOrange,
      showNavigate: false,
    );
  }

  void _handleBubbleTap(String markerId) {
    if (markerId == _petLivePinMarkerId || markerId == _petTrackPinMarkerId) {
      hidePetLocationBubble();
      return;
    }
    hideMyLocationBubble();
  }

  /// 宠物大头针气泡右侧的导航入口：唤起系统地图 App 选择弹层并跳转。
  Future<void> _handleBubbleNavigate(MapLocationBubbleData data) async {
    final options = await const MapNavigationService().availableOptions(
      latitude: data.position.latitude,
      longitude: data.position.longitude,
      destinationName: data.text,
    );
    if (!mounted) return;
    final messages = ref.read(deviceMessagesProvider);
    if (options.isEmpty) {
      showFurballToast(
        context,
        message: messages.mapNavigationAppMissingNotice,
      );
      return;
    }
    final selected = await showModalBottomSheet<MapNavigationOption>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) =>
          _MapAppPickerSheet(options: options, messages: messages),
    );
    if (selected == null || !mounted) return;
    final opened = await const MapNavigationService().open(selected);
    if (!opened && mounted) {
      showFurballToast(
        context,
        message: ref.read(deviceMessagesProvider).mapNavigationOpenFailedNotice,
      );
    }
  }

  /// 宠物大头针当前坐标（GCJ-02）：优先实时定位，否则轨迹终点。
  NativeLatLng? _petPinPositionGcj02() {
    final state = ref.read(collarLocationStateProvider(_providerKey));
    final location = state.liveLocation;
    if (location != null) {
      // 实时定位接口按高德 GCJ-02 下发，直接使用，不再二次转换。
      return NativeLatLng(location.latitude, location.longitude);
    }
    return _trackEndPinGcj02(state);
  }

  /// 宠物气泡逆地理编码失败时的兜底文案：优先已解析的城市名。
  ///
  /// 未绑定宠物时，大头针落的是项圈本体，文案必须是「设备位置」而不是「宠物位置」。
  String _petBubbleFallbackText() {
    final messages = ref.read(deviceMessagesProvider);
    if (_noPet) return messages.collarMapDeviceLocationLabel;
    final state = ref.read(collarLocationStateProvider(_providerKey));
    return state.liveCityName ??
        state.deviceCityName ??
        messages.collarPetCurrentLocation;
  }

  /// 地图页拿到 GPS 数据且存在宠物大头针时，默认展开宠物位置气泡；
  /// 拿不到位置（无实时定位且无轨迹）时收起。
  void _syncPetLocationBubble(CollarLocationState state) {
    final position = _petPinPositionGcj02();
    final liveLocation = state.liveLocation;
    // 实时地图恒有宠物大头针；轨迹地图仅在配置了宠物头像时用大头针。
    final hasTrackPin =
        (state.track?.points.isNotEmpty ?? false) && _petAvatarUrl != null;
    final showable = position != null && (liveLocation != null || hasTrackPin);
    if (!showable) {
      _petLocationBubbleAutoShown = false;
      if (petLocationBubble != null) hidePetLocationBubble();
      return;
    }
    final bubble = petLocationBubble;
    if (bubble != null) {
      if (bubble.position.latitude != position.latitude ||
          bubble.position.longitude != position.longitude) {
        petLocationBubble = bubble.copyWith(position: position);
      }
      return;
    }
    if (_petLocationBubbleAutoShown) return;
    _petLocationBubbleAutoShown = true;
    unawaited(
      showPetLocationBubble(
        markerId: liveLocation != null
            ? _petLivePinMarkerId
            : _petTrackPinMarkerId,
        position: position,
        ref: ref,
        color: petLiveAccentColor,
        fallbackText: _petBubbleFallbackText(),
        offsetAboveAnchor: petPinHeightAboveAnchor(logicalSize: 32) + 6,
        showNavigate: true,
      ),
    );
  }

  void _locatePet() {
    final state = ref.read(collarLocationStateProvider(_providerKey));
    final location = state.liveLocation;
    final controller = _liveMapController ?? _fallbackMapController;
    if (controller == null) return;
    final position = location == null
        ? _trackEndPinGcj02(state)
        : NativeLatLng(location.latitude, location.longitude);
    if (position == null) return;
    unawaited(controller.moveTo(position, zoom: _collarLiveLocationZoom));
  }

  /// 一次性「我的定位」：镜头移动到手机当前位置并居中。手机位置未就绪时
  /// 先刷新一次；不可用则静默不动镜头。
  ///
  /// 只有这个用户主动动作会弹系统定位权限框（`requestPermission: true`）；
  /// 进入页面与 10s 定时刷新都是静默检查（vivo 审核场景 7 口径，2026-11-11）。
  Future<void> _locateMyPosition() async {
    var snapshot = ref.read(myLocationProvider);
    if (snapshot == null) {
      await ref
          .read(myLocationProvider.notifier)
          .refresh(requestPermission: true);
      snapshot = ref.read(myLocationProvider);
    }
    if (snapshot == null || !mounted) return;
    final position = _myLocationGcj02;
    final controller = _liveMapController ?? _fallbackMapController;
    if (position == null || controller == null) return;
    unawaited(controller.moveTo(position, zoom: _collarLiveLocationZoom));
  }

  /// 「宠物定位」按钮：点亮 + 镜头回到宠物位置，并真的向设备要一次实时定位。
  ///
  /// 触发接口返回受理即由 controller 提示「定位已刷新」（用户口径 2026-12-02），
  /// 设备随后上报的新坐标由后台轮询静默更新大头针；触发/轮询失败仍按错误码弹结果，
  /// 定位期间地图上有「正在定位设备…」提示条。
  void _flashPetButton() {
    _petFlashTimer?.cancel();
    setState(() => _petFlash = true);
    _petFlashTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => _petFlash = false);
    });
    _locatePet();
    unawaited(
      ref
          .read(collarLocationStateProvider(_providerKey).notifier)
          .refreshLiveLocation(),
    );
  }

  /// 一次性「我的定位」按钮：短暂点亮反馈，并让镜头回到手机位置。
  void _flashMyLocationButton() {
    _myFlashTimer?.cancel();
    setState(() => _myFlash = true);
    _myFlashTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => _myFlash = false);
    });
    unawaited(_locateMyPosition());
  }

  /// 渲染声光报警红色大头针位图（宠物头像圆 + 报警红强调色描边，不内嵌光环）。
  Future<void> _renderAlarmPin() async {
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    // 只凭 petId 取 192 档缩略图：不再依赖宠物列表、也不受签名地址轮换影响。
    final avatarBytes = await ref
        .read(petAvatarThumbRepositoryProvider)
        .bytesFor(widget.petId);
    if (!mounted) return;
    final bytes = await renderPetLocationPinIcon(
      pixelRatio: pixelRatio,
      avatarBytes: avatarBytes,
      logicalSize: 34,
      accentColor: petAlarmAccentColor,
      showHaloRing: false,
    );
    if (!mounted || bytes == null) return;
    setState(() => _alarmPinBytes = bytes);
  }

  /// 红色报警大头针位置：优先跟随实时定位点（无论是否开启实时定位模式）；
  /// 没有实时定位数据时回退到轨迹最后一个可见点。
  NativeLatLng? _alarmPinPosition(CollarLocationState state) {
    final live = state.liveLocation;
    if (live != null) {
      return NativeLatLng(live.latitude, live.longitude);
    }
    return _trackEndPinGcj02(state);
  }

  /// 声光报警开关：第一下发送真实设备报警命令并展示红色报警大头针；
  /// 成功后静默拉取一次设备 GPS 用于红针定位置。第二下关闭报警并移除红针。
  Future<void> _toggleAlarm() async {
    if (_alarmFlashing) {
      _stopAlarmFlash();
      return;
    }
    final notifier = ref.read(
      collarLocationStateProvider(_providerKey).notifier,
    );
    final succeeded = await notifier.playAlarm();
    if (!mounted || !succeeded) return;
    // 报警后静默拉取一次设备 GPS：成功则红针停在真实设备位置，
    // 失败时红针回退到轨迹终点。
    unawaited(notifier.refreshLiveLocation());
    setState(() => _alarmFlashing = true);
  }

  void _stopAlarmFlash() {
    if (!_alarmFlashing) return;
    setState(() => _alarmFlashing = false);
  }

  /// 围栏加载完成回调：记录设备是否存在启用中的安全围栏，
  /// 供「安全围栏」按钮在无围栏时展示引导提示。
  ///
  /// 首次回调就是「默认态」的来源：有围栏才把地图上的围栏与按钮高亮打开，
  /// 没有就保持关闭——不再像以前那样先按初值 true 点亮、加载完再回退。
  void _handleEnabledFencesChanged(List<Geofence> fences) {
    if (!mounted) return;
    final hasFences = fences.isNotEmpty;
    if (_hasEnabledFences == hasFences && _fenceVisibilityKnown) return;
    setState(() {
      _hasEnabledFences = hasFences;
      if (!_fenceVisibilityKnown) {
        _fenceVisibilityKnown = true;
        _fenceVisible = hasFences;
        return;
      }
      // 没有任何启用围栏时地图上无可展示内容，自动回到「未开启」态，
      // 避免按钮一直高亮却无围栏可看；首次点开时由 [_toggleFenceVisibility]
      // 改为 toast 引导。
      if (!hasFences && _fenceVisible) {
        _fenceVisible = false;
      }
    });
  }

  /// 安全围栏显示开关：设备没有任何可展示的安全围栏时，点开不切换高亮，
  /// 改为弹出卡通引导提示；已有围栏时维持原有「显示/隐藏」切换。
  void _toggleFenceVisibility() {
    if (!_fenceVisible && _hasEnabledFences == false) {
      showFurballToast(
        context,
        message: ref.read(deviceMessagesProvider).noSafetyFenceHint,
      );
      return;
    }
    setState(() => _fenceVisible = !_fenceVisible);
  }

  NativeLatLng? _trackEndPinGcj02(CollarLocationState state) {
    final points = state.track?.points ?? const <ActivityGpsPoint>[];
    if (points.isEmpty) return null;
    final point = points.last;
    // 轨迹接口按高德 GCJ-02 下发，直接使用，不再二次转换。
    return NativeLatLng(point.latitude, point.longitude);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(collarLocationStateProvider(_providerKey));
    final location = state.liveLocation;
    final messages = ref.watch(deviceMessagesProvider);
    // 地图能力关闭时也按「不建地图」处理：不等待高德大头针位图，也不为地图兜底初始视野。
    final useAmap = collarShouldUseAmap && ref.watch(mapEnabledProvider);
    final safeTop = MediaQuery.paddingOf(context).top;
    final phoneSnapshot = ref.watch(myLocationProvider);
    final myLocation = _myLocationGcj02;
    final trackEndPin = _trackEndPinGcj02(state);
    // 设备没有位置、也没有今日轨迹时，补一次带授权的手机定位：拿到后镜头会落到
    // 手机当前位置（见 [ActivityMapView.emptyFallbackCamera] 与 _centerOnPhone）。
    _maybeRequestPhoneLocationForEmptyMap(
      state: state,
      phoneSnapshot: phoneSnapshot,
      useAmap: useAmap,
    );
    // 声光报警红针位置与光晕：报警开启时展示，优先实时定位点，否则轨迹终点。
    final alarmPinPosition = _alarmFlashing && _alarmPinBytes != null
        ? _alarmPinPosition(state)
        : null;
    // 初始加载门禁：只等**地图自己要画的数据**——实时定位/轨迹首帧、Amap 大头针
    // 图标位图。空轨迹回退用的手机定位**不再阻塞地图**：首帧直接按
    // [collarAmapFallbackCamera] 落到北京城区，手机定位一旦回来由
    // `ActivityMapView.didUpdateWidget` 把镜头接到手机位置。以前这里等手机定位
    // 出结果（室内无 GPS 时每次进页面都要等满定位超时），表现就是每次进地图都
    // 先看几秒「地图加载中…」（2026-12-03 用户口径）。
    final showInitialLoading =
        (state.loading && !state.refreshing) ||
        (useAmap && location != null && !state.pinIconResolved);
    // 项圈详情 tab 内（共享顶栏透明）：地图从顶栏下方开始，顶栏那块要有底可透——
    // 用户口径 2026-10-23：「地图页面顶部都没有背景了……应该跟运动轨迹一样」。
    // 独立地图页（自己画不透明顶栏）保持地图铺满到顶、实色占位底。
    final mapTop = widget.showHeader ? 0.0 : safeTop + 72;
    // 未绑定宠物说明条：放在温度胶囊（屏幕 safeTop+84、高 48）下方 10dp。
    // 内层地图 Stack 的 top 从 [mapTop] 起算，这里换算成它的局部坐标。
    final noPetNoticeTop = math.max(0.0, safeTop + 142 - mapTop);
    // 「正在定位宠物…」→「宠物位置已刷新」→ 隐藏：阶段由 controller 驱动，
    // 后端接口返回 200（设备受理）后先改文案、停留一小段再收起，每次点击宠物
    // 定位都重来一遍（用户口径 2026-12-02：以前点完就闪没了，还弹一条 toast）。
    // 放在体表温度胶囊正下方（胶囊 48 高 + 8 间距），不挡宠物大头针和右侧按钮。
    final livePhase = state.liveLocationPhase;
    final locatingChipTop =
        safeTop + (widget.license.trim().isEmpty ? 84.0 : 140.0);
    return ColoredBox(
      color: widget.showHeader ? collarCareMapColor : Colors.transparent,
      child: Stack(
        children: [
          // 页面底：与「功能 / 安全围栏」两页同一份口径——**页面自己**铺一张
          // 「草坪插画 + 高斯模糊」底（[PetAppBackground]）。
          //
          // 用户口径 2026-11-19：「地图和运动轨迹页面的顶部 action bar 背景颜色，
          // 与功能和安全通知顶部 action bar 的背景颜色要保持一致」：原来地图 / 轨迹
          // 两页只靠 tab 容器那层兜底（`devices_collar_tabs.dart`），而功能 / 围栏
          // 两页各自在页内铺了这张底——顶栏透明时，地图 / 轨迹透出的是容器那层的
          // 暖白底色（纯米色横条），功能 / 围栏透出的才是插画模糊底（蓝灰调）。
          // 这里补上同一张底，四个 tab 的顶栏透出的就是同一层画面。
          if (!widget.showHeader)
            const Positioned.fill(
              child: PetAppBackground(paintBaseWhileLoading: false),
            ),
          Positioned(
            top: mapTop,
            right: 0,
            bottom: 0,
            left: 0,
            child: showInitialLoading
                ? CollarCardMapLoading(messages: messages, backdrop: true)
                : LayoutBuilder(
                    builder: (context, constraints) {
                      return Stack(
                        key: const ValueKey('devices-location-map'),
                        children: [
                          if (location != null)
                            Positioned.fill(
                              child: _CollarLiveLocationMap(
                                location: location,
                                deviceId: widget.deviceId,
                                messages: messages,
                                petAvatarUrl: _petAvatarUrl,
                                pinIconBytes: state.pinIconBytes,
                                iconResolved: state.pinIconResolved,
                                myLocation: myLocation,
                                myLocationIconBytes: _myLocationIconBytes,
                                alarmPinPosition: alarmPinPosition,
                                alarmPinBytes: _alarmPinBytes,
                                showAlarm: _alarmFlashing,
                                onMarkerTap: _handleMapMarkerTap,
                                onBubbleTap: _handleBubbleTap,
                                onBubbleNavigate: _handleBubbleNavigate,
                                showFences: _fenceVisible,
                                locationBubbles: [
                                  ?myLocationBubble,
                                  ?petLocationBubble,
                                ],
                                onMapController: (controller) {
                                  _liveMapController = controller;
                                },
                                onEnabledFencesChanged:
                                    _handleEnabledFencesChanged,
                              ),
                            )
                          else
                            Positioned.fill(
                              child: GeofenceOverlayBuilder(
                                deviceId: widget.deviceId,
                                mapController: _fallbackMapController,
                                onEnabledFencesChanged:
                                    _handleEnabledFencesChanged,
                                builder: (context, polygons, circles, markers) {
                                  return ActivityMapView(
                                    loading:
                                        state.loading && state.track == null,
                                    track: state.track,
                                    failure: state.failure,
                                    onRetry: () => ref
                                        .read(
                                          collarLocationStateProvider(
                                            _providerKey,
                                          ).notifier,
                                        )
                                        .retry(),
                                    interactive: true,
                                    showRouteEndpointLabels: true,
                                    endMarkerPetId: widget.petId,
                                    routeEndClickable: true,
                                    showPhoneLocation: false,
                                    // 地图页空轨迹时不再展示「今日暂无轨迹点」空态，
                                    // 默认视野落在手机位置，避免遮挡地图。
                                    showEmptyNotice: false,
                                    // 无轨迹数据时默认视野使用手机当前位置
                                    // （zoom 17）；手机定位不可用（未授权 / 室内
                                    // 无定位）时退到 [collarAmapFallbackCamera] 的
                                    // 城市级视野，不再出现世界地图。
                                    requestPhoneLocation: true,
                                    emptyPhoneZoom: 17,
                                    initialPhoneLocation: phoneSnapshot,
                                    emptyFallbackCamera:
                                        collarAmapFallbackCamera,
                                    onMapControllerCreated: (controller) {
                                      setState(
                                        () =>
                                            _fallbackMapController = controller,
                                      );
                                    },
                                    onMarkerTap: _handleMapMarkerTap,
                                    onBubbleTap: _handleBubbleTap,
                                    onBubbleNavigate: _handleBubbleNavigate,
                                    locationBubbles: [
                                      ?myLocationBubble,
                                      ?petLocationBubble,
                                    ],
                                    noticeTop:
                                        safeTop +
                                        PetSizes.pageHeaderHeight +
                                        15,
                                    // 轨迹范围过大时不继续缩小，城市级视野收到 zoom 14。
                                    minZoom: _collarLiveLocationZoom,
                                    polygons: _fenceVisible
                                        ? polygons
                                        : const <NativePolygon>{},
                                    circles: _fenceVisible
                                        ? circles
                                        : const <NativeCircle>{},
                                    overlayMarkers: <NativeMarker>{
                                      if (myLocation != null &&
                                          _myLocationIconBytes != null)
                                        NativeMarker(
                                          id: 'collar-my-location',
                                          position: myLocation,
                                          iconBytes: _myLocationIconBytes,
                                          anchor: const Offset(0.5, 0.5),
                                          zIndex: 12,
                                          clickable: true,
                                          fitToBounds: false,
                                        ),
                                      if (alarmPinPosition != null)
                                        NativeMarker(
                                          id: 'collar-alarm-pin',
                                          position: alarmPinPosition,
                                          iconBytes: _alarmPinBytes,
                                          anchor: const Offset(0.5, 1.0),
                                          zIndex: 10,
                                          clickable: true,
                                          fitToBounds: false,
                                        ),
                                      if (_fenceVisible) ...markers,
                                    },
                                    haloTargets: <MapPulseTarget>[
                                      // 声光报警时隐藏蓝色定位光晕，仅保留红色报警光晕。
                                      if (trackEndPin != null &&
                                          !_alarmFlashing)
                                        livePinHaloTarget(
                                          id: 'collar-pet-end',
                                          position: trackEndPin,
                                          pinLogicalSize: 32,
                                        ),
                                      if (alarmPinPosition != null)
                                        alarmPinHaloTarget(
                                          id: 'collar-alarm',
                                          position: alarmPinPosition,
                                          pinLogicalSize: 34,
                                        ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          // 未绑定宠物：设备位置仍然可用（`last_report` 是 license
                          // 维度），但轨迹、轨迹日历、轨迹入口都是宠物维度，实时触发
                          // 也要求 petId。这里给一条顶部常驻说明（只占一条，不铺满
                          // 地图、不弹错误 toast）：有位置时是轻提示，没位置时是空态。
                          if (!showInitialLoading && _noPet)
                            ActivityMapNotice(
                              top: noPetNoticeTop,
                              compact: state.liveLocation != null,
                              icon: state.liveLocation == null
                                  ? LucideIcons.mapPinOff
                                  : LucideIcons.pawPrint,
                              title: state.liveLocation == null
                                  ? messages.collarMapDeviceNoPositionTitle
                                  : messages.collarMapNoPetTrackHint,
                              subtitle: state.liveLocation == null
                                  ? messages.collarMapDeviceNoPositionSubtitle
                                  : null,
                              actionLabel: messages.collarMapBindPetAction,
                              onAction: widget.onBindPet,
                            ),
                          // 右侧竖排功能按钮：宠物定位 / 安全围栏 / 我的定位，
                          // 贴地图底部靠右展示，避开顶部标题栏与底部 tab 栏
                          // （tab 栏在容器里是**浮动**的，栏高走 [widget.bottomBarInset]）。
                          // 运动轨迹由底部 bar 单独切换，故地图不放该按钮。
                          Positioned(
                            bottom:
                                MediaQuery.paddingOf(context).bottom +
                                24 +
                                widget.bottomBarInset,
                            right: 14,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                // 声光报警入口暂时下线（设备侧能力就绪后再加回）：
                                // 下面的按钮与红色报警大头针渲染链（`_toggleAlarm`
                                // / `_alarmFlashing` / `_renderAlarmPin` 等）都保留，
                                // 取消注释即可恢复地图上的「声光报警」按钮。
                                // MapFeatureButton(
                                //   key: const ValueKey('collar-location-alarm'),
                                //   icon: LucideIcons.bellRing,
                                //   label: '声光报警',
                                //   active: _alarmFlashing,
                                //   pending: state.alarmPending,
                                //   activeColor: petAlarmAccentColor,
                                //   semanticLabel: _alarmFlashing
                                //       ? '关闭声光报警'
                                //       : '开启声光报警',
                                //   onTap: _toggleAlarm,
                                // ),
                                // const SizedBox(height: 10),
                                if (!_noPet)
                                  MapFeatureButton(
                                    key: const ValueKey('collar-location-live'),
                                    // 用户口径 2026-10-23：「项圈设备地图的侧面的一竖排
                                    // 按钮改为跟高德一样的白色按钮，里面黑色图案」——
                                    // 回到默认档：44dp 圆面（白底 + 发丝暖描边）+ 深墨
                                    // 线条字形，高德那类地图悬浮按钮的读感。
                                    icon: LucideIcons.locateFixed,
                                    label: messages.collarMapPetLocateLabel,
                                    active: _petFlash,
                                    pending: false,
                                    activeColor: petLiveAccentColor,
                                    semanticLabel:
                                        messages.collarMapPetLocateSemantics,
                                    onTap: _flashPetButton,
                                  ),
                                // 「运动轨迹」跳转底部 bar 的轨迹 tab，仅在有该
                                // tab 的容器（项圈详情）里展示；独立地图页没有
                                // 底部 bar 则不展示该按钮。
                                if (!_noPet && widget.onOpenTrack != null) ...[
                                  const SizedBox(height: 10),
                                  MapFeatureButton(
                                    key: const ValueKey(
                                      'collar-location-track',
                                    ),
                                    icon: LucideIcons.route,
                                    // 动作名（`运动轨迹`）是值，展示按语言取。
                                    label: deviceActionLabel(
                                      '运动轨迹',
                                      messages.language,
                                    ),
                                    active: false,
                                    pending: false,
                                    activeColor: collarTrackControl,
                                    semanticLabel:
                                        messages.collarMapTrackSemantics,
                                    onTap: () => widget.onOpenTrack!(),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                MapFeatureButton(
                                  key: const ValueKey('collar-location-fence'),
                                  // 白色圆面上的黑色线条：与底栏四格位图不同，
                                  // 这排统一走「白底 + 深墨图形」的高德式按钮；
                                  // 围栏仍用统一的房屋 + 护栏字形。
                                  iconBuilder: (color) =>
                                      SafetyFenceIcon(color: color, size: 21),
                                  // 动作名（`安全围栏`）是值，展示按语言取。
                                  label: deviceActionLabel(
                                    '安全围栏',
                                    messages.language,
                                  ),
                                  active: _fenceVisible,
                                  pending: false,
                                  // 与底部「安全围栏」tab、围栏列表同一支绿：
                                  // 三处图标必须是同一枚字形 + 同一档底板色。
                                  activeColor: PetColors.iconFaceGreen,
                                  semanticLabel: _fenceVisible
                                      ? messages.collarMapFenceHideSemantics
                                      : messages.collarMapFenceShowSemantics,
                                  onTap: _toggleFenceVisibility,
                                ),
                                const SizedBox(height: 10),
                                MapFeatureButton(
                                  key: const ValueKey(
                                    'collar-location-my-location',
                                  ),
                                  icon: LucideIcons.navigation,
                                  label: messages.collarMapMyLocateLabel,
                                  active: _myFlash,
                                  pending: false,
                                  activeColor: myLocationOrange,
                                  semanticLabel:
                                      messages.collarMapMyLocateSemantics,
                                  onTap: _flashMyLocationButton,
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
          // 2026-11-17：项圈体表温度——地图第一眼可见的紧凑读数。
          // 只做展示（失败态可点重试），不接管地图手势；完整卡片在
          // 首页「毛球运动健康」看板，两处共用同一个 controller。
          // license 为空（预览/未绑定）时不请求也不展示，避免永久停在「正在同步」。
          if (widget.license.trim().isNotEmpty)
            Positioned(
              top: safeTop + 84,
              left: 16,
              child: CollarTemperaturePill(license: widget.license),
            ),
          // 触发 + 轮询期间给出明确反馈：设备实测 7~9 秒才上报新位置，
          // 没有提示的话用户会以为「宠物定位」按钮没反应。后端受理后文案
          // 切到「宠物位置已刷新」，停留一小段再淡出；三个阶段都走同一个
          // AnimatedSwitcher，避免闪烁。
          if (!showInitialLoading)
            Positioned(
              top: locatingChipTop,
              left: 16,
              right: 16,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                child: livePhase == CollarLiveLocationPhase.idle
                    ? const SizedBox.shrink()
                    : Align(
                        key: ValueKey<CollarLiveLocationPhase>(livePhase),
                        alignment: Alignment.centerLeft,
                        child: IgnorePointer(
                          child: MapLocatingChip(
                            label: livePhase == CollarLiveLocationPhase.locating
                                ? messages.collarMapLocatingLabel
                                : messages.collarMapLocationRefreshed,
                          ),
                        ),
                      ),
              ),
            ),
          if (widget.showHeader)
            Positioned(
              top: 0,
              right: 0,
              left: 0,
              child: CollarCareHeader(
                title: deviceActionLabel('地图', messages.language),
                onBack: widget.onBack,
                topInset: safeTop,
              ),
            ),
        ],
      ),
    );
  }
}

class _CollarLiveLocationMap extends ConsumerStatefulWidget {
  const _CollarLiveLocationMap({
    required this.location,
    this.deviceId = '',
    this.messages = const DeviceMessageCatalog.chinese(),
    this.petAvatarUrl,
    this.pinIconBytes,
    this.iconResolved = false,
    this.myLocation,
    this.myLocationIconBytes,
    this.alarmPinPosition,
    this.alarmPinBytes,
    this.showAlarm = false,
    this.onMarkerTap,
    this.onBubbleTap,
    this.onBubbleNavigate,
    this.showFences = true,
    this.locationBubbles = const <MapLocationBubbleData>[],
    this.onMapController,
    this.onEnabledFencesChanged,
  });

  final DeviceLocation location;
  final String deviceId;

  /// 展示文案目录（地图加载占位）。
  final DeviceMessageCatalog messages;

  final String? petAvatarUrl;
  final Uint8List? pinIconBytes;
  final bool iconResolved;
  final NativeLatLng? myLocation;
  final Uint8List? myLocationIconBytes;

  /// 声光报警红色大头针位置与位图（报警开启时渲染）。
  final NativeLatLng? alarmPinPosition;
  final Uint8List? alarmPinBytes;
  final bool showAlarm;

  final ValueChanged<String>? onMarkerTap;
  final ValueChanged<String>? onBubbleTap;
  final ValueChanged<MapLocationBubbleData>? onBubbleNavigate;
  final bool showFences;
  final List<MapLocationBubbleData> locationBubbles;
  final ValueChanged<NativeAmapController>? onMapController;
  final ValueChanged<List<Geofence>>? onEnabledFencesChanged;

  @override
  ConsumerState<_CollarLiveLocationMap> createState() =>
      _CollarLiveLocationMapState();
}

class _CollarLiveLocationMapState
    extends ConsumerState<_CollarLiveLocationMap> {
  NativeAmapController? _controller;

  @override
  void didUpdateWidget(covariant _CollarLiveLocationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.location;
    final previous = oldWidget.location;
    if (next.latitude != previous.latitude ||
        next.longitude != previous.longitude) {
      final controller = _controller;
      if (controller == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          controller.moveTo(
            NativeLatLng(next.latitude, next.longitude),
            zoom: _collarLiveLocationZoom,
          ),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final myLocation = widget.myLocation;
    final position = LatLng(
      widget.location.latitude,
      widget.location.longitude,
    );
    if (!collarShouldUseAmap || !ref.watch(mapEnabledProvider)) {
      return ColoredBox(
        color: collarCareMapColor,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const RepaintBoundary(
              child: CustomPaint(painter: CollarMapPainter(tall: true)),
            ),
            Center(
              child: _CollarLiveLocationMarker(avatarUrl: widget.petAvatarUrl),
            ),
          ],
        ),
      );
    }
    AMapInitializer.init(context, apiKey: collarAmapApiKey);
    AMapInitializer.updatePrivacyAgree(collarAmapPrivacyStatement);
    if (!widget.iconResolved) {
      // 整页地图的大头针位图还没就绪：同样铺「插画 + 模糊」的页面底，不再露绿底。
      return CollarCardMapLoading(messages: widget.messages, backdrop: true);
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        GeofenceOverlayBuilder(
          deviceId: widget.deviceId,
          mapController: _controller,
          onEnabledFencesChanged: widget.onEnabledFencesChanged,
          builder: (context, polygons, circles, markers) {
            return NativeAmapWidget(
              initialCameraPosition: NativeCameraPosition(
                target: NativeLatLng(position.latitude, position.longitude),
                zoom: _collarLiveLocationZoom,
              ),
              options: const NativeAmapOptions(
                buildingsEnabled: true,
                compassEnabled: false,
                labelsEnabled: true,
                scaleEnabled: true,
                rotateGesturesEnabled: true,
                scrollGesturesEnabled: true,
                tiltGesturesEnabled: false,
                touchPoiEnabled: true,
                trafficEnabled: true,
                zoomGesturesEnabled: true,
                myLocationEnabled: false,
                // 交互地图**不限帧**（0 = 用高德默认帧率）。原值 4 会把地图绘制
                // 锁在 4fps，拖动/缩放明显发涩（用户口径 2026-10-13：「项圈设备的
                // 地图页面，拖动地图的时候，有点卡」）。口径与活动轨迹地图一致
                //（`activity_map_view.dart` 是 `interactive ? 0 : 2`）：能拖的页面
                // 给 0，纯展示的页面才降到 2。
                renderFps: 0,
              ),
              polygons: widget.showFences ? polygons : const <NativePolygon>{},
              circles: widget.showFences ? circles : const <NativeCircle>{},
              markers: <NativeMarker>{
                NativeMarker(
                  id: 'fence-pet-pin',
                  position: NativeLatLng(
                    widget.location.latitude,
                    widget.location.longitude,
                  ),
                  zIndex: 5,
                  iconBytes: widget.pinIconBytes,
                  clickable: true,
                ),
                if (myLocation != null && widget.myLocationIconBytes != null)
                  NativeMarker(
                    id: 'collar-my-location',
                    position: myLocation,
                    iconBytes: widget.myLocationIconBytes,
                    anchor: const Offset(0.5, 0.5),
                    zIndex: 12,
                    clickable: true,
                    fitToBounds: false,
                  ),
                if (widget.showAlarm && widget.alarmPinPosition != null)
                  NativeMarker(
                    id: 'collar-alarm-pin',
                    position: widget.alarmPinPosition!,
                    iconBytes: widget.alarmPinBytes,
                    anchor: const Offset(0.5, 1.0),
                    zIndex: 10,
                    clickable: true,
                    fitToBounds: false,
                  ),
                if (widget.showFences) ...markers,
              },
              onMarkerTap: widget.onMarkerTap,
              onMapCreated: (controller) {
                setState(() => _controller = controller);
                widget.onMapController?.call(controller);
              },
            );
          },
        ),
        MapPulseHalo(
          controller: _controller,
          targets: <MapPulseTarget>[
            // 声光报警时隐藏蓝色定位光晕，仅保留红色报警光晕，避免双色光圈。
            if (!widget.showAlarm)
              livePinHaloTarget(
                id: 'collar-pet-pin',
                position: NativeLatLng(
                  widget.location.latitude,
                  widget.location.longitude,
                ),
                pinLogicalSize: 32,
              ),
            if (widget.showAlarm && widget.alarmPinPosition != null)
              alarmPinHaloTarget(
                id: 'collar-alarm',
                position: widget.alarmPinPosition!,
                pinLogicalSize: 34,
              ),
          ],
        ),
        for (final data in widget.locationBubbles)
          MapLocationBubble(
            key: ValueKey('location-bubble-${data.markerId}'),
            controller: _controller,
            data: data,
            onTap: widget.onBubbleTap == null
                ? null
                : () => widget.onBubbleTap!(data.markerId),
            onNavigate: widget.onBubbleNavigate,
          ),
      ],
    );
  }
}

class _CollarLiveLocationMarker extends StatefulWidget {
  const _CollarLiveLocationMarker({this.avatarUrl});

  final String? avatarUrl;

  @override
  State<_CollarLiveLocationMarker> createState() =>
      _CollarLiveLocationMarkerState();
}

class _CollarLiveLocationMarkerState extends State<_CollarLiveLocationMarker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_disableMarkerAnimation(context)) {
      _controller
        ..stop()
        ..value = 0.34;
      return;
    }
    if (!_started) {
      _started = true;
      unawaited(_controller.repeat());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _disableMarkerAnimation(BuildContext context) {
    return MediaQuery.disableAnimationsOf(context) ||
        WidgetsBinding.instance.runtimeType.toString().contains(
          'TestWidgetsFlutterBinding',
        );
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final progress = _controller.value;
          final bounce = math.sin(progress * math.pi * 2) * -7;
          return SizedBox.square(
            dimension: 132,
            child: Stack(
              alignment: Alignment.center,
              children: [
                RepaintBoundary(
                  child: CustomPaint(
                    size: const Size.square(132),
                    painter: _LiveLocationRingsPainter(progress: progress),
                  ),
                ),
                Transform.translate(
                  offset: Offset(0, bounce),
                  child: PetLocationPin(size: 32, avatarUrl: widget.avatarUrl),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LiveLocationRingsPainter extends CustomPainter {
  const _LiveLocationRingsPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final baseRadius = size.width * 0.31;

    void drawRing(double phase, Color color) {
      final eased = Curves.easeOut.transform(phase);
      final radius = baseRadius + (size.width * 0.34 * eased);
      final opacity = (1 - eased).clamp(0.0, 1.0);
      final paint = Paint()
        ..color = color.withValues(alpha: opacity * 0.48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 - (eased * 2);
      canvas.drawCircle(center, radius, paint);
    }

    drawRing(progress, const Color(0xFFFA775A));
    drawRing((progress + 0.34) % 1, const Color(0xFFFA9872));
    drawRing((progress + 0.67) % 1, const Color(0xFFFA6649));
  }

  @override
  bool shouldRepaint(covariant _LiveLocationRingsPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}

class _MapAppPickerSheet extends StatefulWidget {
  const _MapAppPickerSheet({
    required this.options,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final List<MapNavigationOption> options;
  final DeviceMessageCatalog messages;

  @override
  State<_MapAppPickerSheet> createState() => _MapAppPickerSheetState();
}

class _MapAppPickerSheetState extends State<_MapAppPickerSheet> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    // 2026-11-19 吸底适配复核：底部安全区必须折进白面**之内**的内距。改前是在
    // `PetBottomSheetSurface` 外面套 `Padding(bottom: 安全区)`，白面板的下沿停在
    // 安全区上沿，下面漏一条被遮罩压暗的地图（弹层底色是 `Colors.transparent`），
    // 读起来就是「弹层没贴底」。
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return PetBottomSheetSurface(
      key: const ValueKey('collar-map-app-picker'),
      padding: EdgeInsets.fromLTRB(20, 18, 20, 16 + safeBottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 标题居中 + 右上角关闭（用户口径 2026-10-30：「选择导航地图的底部弹窗
          // 怎么没有右上角的叉号按钮，大小要统一的叉号哦」）——与分享设备等弹层
          // 同一套顶栏：左侧等宽占位 + 居中标题 + `PrototypeDialogCloseButton`
          // （40dp 槽位 / 视觉 34dp），标题真正居中。
          Row(
            children: [
              const SizedBox(width: PetSizes.controlSmall),
              Expanded(
                child: Text(
                  widget.messages.mapNavigationPickerTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: collarCareText,
                    fontSize: PetTextSize.bodyLarge,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
              PrototypeDialogCloseButton(
                key: const ValueKey('collar-map-app-picker-close'),
                semanticLabel: widget.messages.mapPickerCloseSemantics,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (var index = 0; index < widget.options.length; index++) ...[
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _selected = index),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  // 方案 A（用户 2026-11-23）：选中 = 极淡暖粉面 +
                  // 1.5dp 珊瑚实边；行尾原有单选/勾选指示器保留，文字不变。
                  color: index == _selected
                      ? PetOptionSelectStyle.face
                      : Colors.white,
                  border: index == _selected
                      ? PetOptionSelectStyle.border
                      : Border.all(color: const Color(0xFFF0E6E1)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    if (widget.options[index].iconAsset != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: Image.asset(
                          widget.options[index].iconAsset!,
                          // 2026-10-28 用户口径「继续统一整个项圈设备的」——36dp。
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                        ),
                      )
                    else
                      Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: widget.options[index].color,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          // App 名是中文值，展示按语言取。
                          widget.messages.mapAppShortLabel(
                            widget.options[index].shortName,
                          ),
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: PetColors.onCoral,
                            fontSize: PetTextSize.label,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.messages.mapAppNameLabel(
                          widget.options[index].name,
                        ),
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: collarCareText,
                          fontSize: PetTextSize.body,
                          height: PetTextHeight.single,
                          fontWeight: PetTextWeight.medium,
                        ),
                      ),
                    ),
                    ComicIcon(
                      index == _selected
                          ? LucideIcons.circleCheck
                          : LucideIcons.circle,
                      size: 20,
                      color: index == _selected
                          ? collarCarePrimary
                          : const Color(0xFFE5E7EB),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 4),
          SizedBox(
            height: 48,
            child: DeviceTapTarget(
              onTap: () => Navigator.of(context).pop(widget.options[_selected]),
              semanticLabel: widget.messages.mapNavigationStartLabel,
              color: collarCarePrimary,
              pressedColor: const Color(0xFFD4634A),
              borderRadius: 14,
              child: Center(
                child: Text(
                  widget.messages.mapNavigationStartLabel,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.onCoral,
                    fontSize: PetTextSize.cardTitle,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
