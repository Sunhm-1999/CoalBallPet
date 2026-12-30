import 'dart:async';

import 'package:coordtransform_dart/coordtransform_dart.dart';
import 'package:csp_amap_flutter_map/base/csp_amap_flutter_base.dart';
import 'package:csp_amap_flutter_map/csp_amap_flutter_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../native_amap/native_amap_controller.dart';
import '../native_amap/native_amap_models.dart';
import '../native_amap/native_amap_widget.dart';
import '../native_amap/native_amap_zoom.dart';
import '../widgets/comic_icon.dart';
import '../widgets/location_permission_dialog.dart';
import '../widgets/map_location_bubble.dart';
import '../widgets/map_pulse_halo.dart';
import '../widgets/map_unavailable_placeholder.dart';
import '../widgets/route_endpoint_markers.dart';
import 'activity_amap_config.dart';
import 'activity_location_service.dart';
import 'activity_messages.dart';
import 'activity_models.dart';
import 'activity_repository.dart';
import 'activity_track_path.dart';
import 'route_track_geometry.dart';

import '../theme/pet_typography.dart';

const _defaultAmapPosition = NativeLatLng(0, 0);

/// 地图空态提示条（无轨迹数据）的文案与操作。
///
/// 默认口径由 [ActivityMapView] 从 [ActivityMessageCatalog] 取（「今日暂无轨迹点 /
/// 等待手机定位或设备轨迹」+「重试」）；页面口径不同时（如运动轨迹页要按所选
/// 日期提示「切换日期」）传入本配置整体覆盖：
/// - [subtitle] / [actionLabel] 为 null 表示**不展示**（不会回落默认文案）；
/// - [icon] 为 null 表示**不展示**左侧图标；
/// - [onAction] 为 null 时提示条不可点击。
final class ActivityMapEmptyNotice {
  const ActivityMapEmptyNotice({
    required this.title,
    this.subtitle,
    this.icon,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;

  /// 空态提示条左侧图标；为 null 时不画图标（运动轨迹页按用户口径不要图标），
  /// 与 [ActivityMapView] 默认空态的路线图标区分。
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
}

class ActivityMapView extends ConsumerStatefulWidget {
  const ActivityMapView({
    required this.loading,
    required this.track,
    required this.failure,
    required this.onRetry,
    this.interactive = true,
    this.compact = false,
    this.locationService = const ActivityLocationService(),
    this.initialPhoneLocation,
    this.onPhoneLocationChanged,
    this.requestPhoneLocation = true,
    this.showPhoneLocation = true,
    this.emptyPhoneZoom = 15,
    this.emptyTrackCenterZoom = 17,
    this.emptyFallbackCamera,
    this.showEmptyNotice = true,
    this.emptyNotice,
    this.showFailureNotice = true,
    this.showRouteEndpointLabels = false,
    this.endMarkerPetId,
    this.endMarkerPetAvatarUrl,
    this.routeEndClickable = false,
    this.emptyTrackPetPin,
    this.minZoom,
    this.onMapTap,
    this.onMapControllerCreated,
    this.visibleFixPosition,
    this.noticeTop,
    this.loadingTitle,
    this.showLoadingRetry = true,
    this.polygons = const <NativePolygon>{},
    this.circles = const <NativeCircle>{},
    this.overlayMarkers = const <NativeMarker>{},
    this.extraFitPoints = const <NativeLatLng>[],
    this.refitTick,
    this.centerOn,
    this.centerTick,
    this.haloTargets = const <MapPulseTarget>[],
    this.locationBubbles = const <MapLocationBubbleData>[],
    this.onMarkerTap,
    this.onBubbleTap,
    this.onBubbleNavigate,
    this.revealCenter,
    this.revealCenterTick,
    this.revealCenterZoom = 16,
    this.trackPath,
    this.cornerRadius = 24,
    super.key,
  });

  final bool loading;
  final ActivityGpsTrack? track;
  final ActivityFailure? failure;
  final VoidCallback onRetry;
  final bool interactive;
  final bool compact;
  final ActivityLocationService locationService;
  final PhoneLocationSnapshot? initialPhoneLocation;
  final ValueChanged<PhoneLocationSnapshot>? onPhoneLocationChanged;
  final bool requestPhoneLocation;

  /// 是否展示手机实时定位（蓝色定位点）并参与镜头逻辑；演示/模拟地图
  /// 关闭后不请求定位权限、不显示定位点，镜头只跟随轨迹与围栏。
  final bool showPhoneLocation;

  /// 轨迹为空（无数据）时以手机位置作为默认视野的缩放级别；
  /// 高德「50m」档位约为 zoom 19，默认 15。
  final double emptyPhoneZoom;

  /// 无轨迹（或轨迹不足两点、没有可框的路线）时，「最近位置」镜头的缩放级别：
  /// 既用于 [centerOn] 归位（如设备最近一次上报的 GPS），也用于只有单个取景点
  /// 的自动取景。
  ///
  /// 默认 17（工程既有口径，约 50m 近景）；项圈「运动轨迹」页按用户口径
  /// 2026-12-10 把它放宽到 15（约 200m），让进页面第一眼看到宠物周边一圈。
  /// 有轨迹时 [centerOn]（用户点「定位到毛球当前位置」）仍用 17。
  final double emptyTrackCenterZoom;

  /// 轨迹为空、手机定位也不可用（未授权 / 室内无定位）时的兜底视野。
  ///
  /// 高德在没有任何镜头锚点时会停在 (0,0) + zoom 3 的世界视图；页面给了锚点
  /// （设备最近 GPS / 围栏 / 默认城市）时，这里同时给出落点与缩放，避免出现
  /// 「中国/亚洲国际地图」。为 null 时保持历史行为（(0,0) + zoom 3）。
  final NativeCameraPosition? emptyFallbackCamera;
  final bool showEmptyNotice;

  /// 无轨迹数据时空态提示条的文案与操作覆盖；为 null 时沿用
  /// [ActivityMessageCatalog] 的默认口径（「今日暂无轨迹点 / 等待手机定位或
  /// 设备轨迹」+「重试」）。运动轨迹页按所选日期改成「没有运动数据 + 切换日期」。
  final ActivityMapEmptyNotice? emptyNotice;

  /// 是否展示「轨迹加载失败 + 重试」提示条；部分页面按产品要求隐藏该提示。
  final bool showFailureNotice;

  /// 是否用「起始/结束」白色胶囊原生 marker 替换默认的起点/终点圆点 marker。
  final bool showRouteEndpointLabels;

  /// 终点 marker 的宠物 id：真实数据一律走它（只凭 petId 取 192 档缩略图，
  /// 与宠物列表 / 签名地址轮换解耦）。
  final String? endMarkerPetId;

  /// 终点 marker 的宠物头像地址：**只有没有 petId 的演示页**才用（回退路径）。
  final String? endMarkerPetAvatarUrl;

  /// 轨迹为空时宠物大头针的位置（GCJ-02，如设备最近一次 GPS）。
  ///
  /// 与轨迹终点大头针共用同一图标：空轨迹时在该位置展示宠物大头针，
  /// 便于用户看到宠物最近所在；有轨迹时忽略该值。
  final NativeLatLng? emptyTrackPetPin;

  /// 轨迹终点宠物大头针是否可点击；开启后点按大头针会触发
  /// [onMarkerTap]（marker id 为 `route-end`），用于切换宠物位置气泡。
  final bool routeEndClickable;

  /// 轨迹取景允许的最小缩放级别；轨迹范围过大时不再继续缩小，
  /// 而是以 [minZoom] 居中展示，避免首次进入时被拉远到城市级视野。
  /// 为 null 时保持原有「完整框住轨迹」的自适应行为。
  final double? minZoom;

  /// 地图空白区域单击回调（用于整张地图可点击进入详情）。
  final ValueChanged<NativeLatLng>? onMapTap;
  final ValueChanged<NativeAmapController>? onMapControllerCreated;

  /// 播放/拖动进度：**允许小数**的原始点进度（`null` 表示整条轨迹可见）。
  ///
  /// 取小数时折线随进度「长出来」、终点大头针沿折线滑动，而不是一个原始点
  /// 一个原始点地跳（原始点间隔可达 30 秒~数分钟）。
  final double? visibleFixPosition;

  /// 顶部提示条相对地图组件顶部的纵向位置；为 null 时沿用默认 8/12。
  final double? noticeTop;

  /// 轨迹加载中提示条的标题覆盖；为 null 时沿用
  /// [ActivityMessageCatalog.trackLoading]（「轨迹加载中…」）。
  ///
  /// 项圈「运动轨迹」页把首次进入的加载态改成「地图先出、轨迹后到」，提示条
  /// 只说「正在绘制轨迹…」（2026-12-10 用户口径），不再是整页加载占位。
  final String? loadingTitle;

  /// 轨迹加载中提示条是否给「重试」按钮。
  ///
  /// 默认 true（既有页面口径）；项圈「运动轨迹」页进页面时轨迹请求已经在飞，
  /// 加载态只作纯状态提示，不再挂一枚会重复起请求的按钮。
  final bool showLoadingRetry;

  /// 外部传入的安全围栏多边形覆盖物（由调用方统一加载）。
  final Set<NativePolygon> polygons;

  /// 外部传入的安全围栏圆形覆盖物（由调用方统一加载）。
  final Set<NativeCircle> circles;

  /// 外部传入的额外原生 marker（如安全围栏区域名称标签），
  /// 叠加在轨迹起终点 marker 之上一起渲染。
  final Set<NativeMarker> overlayMarkers;

  /// 额外纳入取景范围的坐标点（GCJ-02，如安全围栏边界），
  /// 与轨迹点一起参与 [ActivityMapView] 的自动取景。
  final List<NativeLatLng> extraFitPoints;

  /// 取景信号：数值变化时重新对 [extraFitPoints] 与轨迹取景，
  /// 用于「跳转到安全围栏」等主动镜头移动；为空时不触发。
  final int? refitTick;

  /// 镜头归位坐标（GCJ-02）：与 [centerTick] 搭配使用，[centerTick] 变化时
  /// 镜头直接移动到该点并居中（用于「实时定位/回到宠物位置」一次性归位，
  /// 不影响轨迹取景）。
  final NativeLatLng? centerOn;

  /// 归位信号：变化时执行一次镜头居中到 [centerOn]。
  final int? centerTick;

  /// 定位脉冲光环目标：大头针保持静止，光环以针体为中心循环扩散淡出。
  final List<MapPulseTarget> haloTargets;

  /// 大头针上方信息气泡列表（支持多个坐标同时展示中文地址）。
  final List<MapLocationBubbleData> locationBubbles;

  /// 标记点击回调，参数为自定义标记 id。
  final ValueChanged<String>? onMarkerTap;

  /// 点击单个气泡收起回调，参数为气泡对应标记 id。
  final ValueChanged<String>? onBubbleTap;

  /// 地址气泡导航按钮回调；为 null 时气泡不展示导航按钮。
  final ValueChanged<MapLocationBubbleData>? onBubbleNavigate;

  /// 运动轨迹展示归位坐标（GCJ-02，如轨迹终点宠物大头针位置）。
  /// 与 [revealCenterTick] 搭配：tick 变化时把镜头移动到该点并以
  /// [revealCenterZoom] 居中，用于点击「运动轨迹」后把宠物头像放到地图
  /// 中间；归位优先于轨迹自动取景，避免同一帧先框整条路线再跳一次。
  final NativeLatLng? revealCenter;

  /// 运动轨迹展示归位信号：变化时执行一次镜头归位。
  final int? revealCenterTick;

  /// 运动轨迹展示归位缩放级别；默认 16（高德比例尺约 100m 档位，
  /// 与工程 zoom 17≈50m 的既有约定同源），用于查看宠物头像周边 100m。
  final double revealCenterZoom;

  /// 贴路几何（服务端 `activity/track_path` 或客户端兜底现算）。
  ///
  /// 非空且可用时，轨迹线按它的折线段绘制（更接近「沿道路走」）；为 null 或
  /// 不可用时回退本地的「去尖刺 + 圆角加密」几何。起终点 marker、气泡、
  /// 取景仍以原始点为准（贴路折线的区间端点就是原始点，二者不会错位）。
  final ActivityTrackPath? trackPath;

  /// 地图四角圆角。默认 24（卡片里的地图）；项圈「运动轨迹」页把地图铺满整屏，
  /// 传 0 让它与「地图」tab 一样直角铺到边（用户口径 2026-10-23：轨迹页地图上方
  /// 不该有圆角）。
  final double cornerRadius;

  @override
  ConsumerState<ActivityMapView> createState() => _ActivityMapViewState();
}

class _ActivityMapViewState extends ConsumerState<ActivityMapView> {
  NativeAmapController? _controller;
  Object? _lastFitKey;
  // 最后一次已执行的归位信号：控制器晚于归位请求就绪时用于补执行。
  int? _lastAppliedCenterTick;
  int? _lastAppliedRevealCenterTick;
  // 运动轨迹展示归位是否待执行：为 true 时跳过同一帧的整条路线取景，
  // 由归位（控制器就绪后）取代，避免镜头先拉远再跳回宠物头像。
  bool _revealCenterPending = false;
  NativeLocation? _phoneLocation;
  PhoneLocationSnapshot? _resolvedPhoneLocation;
  bool _centeredOnPhone = false;
  bool _locationPromptVisible = false;
  RouteEndpointMarkers _endpointMarkers = RouteEndpointMarkers.plain;
  bool _endpointRequested = false;

  // 绘制几何缓存：地图子树会因播放 tick、气泡等无关原因频繁重建，整条轨迹的
  // 去尖刺 / 加密 / 圆角只在轨迹内容变化时算一次（以输入引用 + 点数 + 首/中/尾
  // 点 id 为键；与 `_fitKey` 同一套「内容等价」判据，兜住每次 build 重建 track
  // 对象但内容相同的调用方，如首页今日轨迹卡）。
  ActivityGpsTrack? _cachedTrack;
  int _cachedTrackPointCount = -1;
  String? _cachedFirstPointId;
  String? _cachedMiddlePointId;
  String? _cachedLastPointId;
  RouteTrackGeometry? _cachedGeometry;

  @override
  void initState() {
    super.initState();
    // 请求手机位置与是否展示蓝色定位点解耦：页面可只取位置作为
    // 「无轨迹数据」时的默认视野（如运动轨迹页），而不显示定位点。
    if (widget.requestPhoneLocation) {
      // 进入地图页是**被动链路**：只静默检查权限、不弹系统权限框，也不弹权限引导卡
      // （vivo 审核场景 7 口径，2026-11-11）。用户点页面上的「我的定位」时，
      // 才由页面那条链路（`MyLocationNotifier.refresh(requestPermission: true)`）
      // 发起系统授权。
      unawaited(_resolvePhoneLocation(promptIfBlocked: false));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    unawaited(_loadEndpointMarkers());
  }

  @override
  void didUpdateWidget(covariant ActivityMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showRouteEndpointLabels && !widget.showRouteEndpointLabels) {
      _endpointMarkers = RouteEndpointMarkers.plain;
    }
    if (!oldWidget.showRouteEndpointLabels && widget.showRouteEndpointLabels) {
      _endpointRequested = false;
      unawaited(_loadEndpointMarkers());
    }
    if (oldWidget.endMarkerPetId != widget.endMarkerPetId ||
        oldWidget.endMarkerPetAvatarUrl != widget.endMarkerPetAvatarUrl) {
      _endpointRequested = false;
      _endpointMarkers = RouteEndpointMarkers.plain;
      unawaited(_loadEndpointMarkers());
    }
    final revealChanged = widget.revealCenterTick != oldWidget.revealCenterTick;
    final nextKey = _fitKey(widget.track);
    if (nextKey != _lastFitKey && nextKey != null) {
      _lastFitKey = nextKey;
      // 轨迹展示归位与取景同一帧变化：本次取景让位给归位，
      // 避免先框整条路线再跳回宠物头像。
      final skipFitForReveal = revealChanged;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (skipFitForReveal) {
          // 归位回调稍后执行：本次取景让位即可，不在这里重复归位。
          return;
        }
        _fitBounds();
      });
    }
    if (widget.centerTick != oldWidget.centerTick) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _applyCenterOn();
      });
    }
    if (revealChanged) {
      _revealCenterPending = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_applyRevealCenter()) _revealCenterPending = false;
      });
    }
    // 轨迹加载完成且无数据时，若手机位置已就绪则归位到手机位置，
    // 避免手机定位在加载期间返回后被 loading 保护拦下、空态留在 (0,0)。
    if (oldWidget.loading &&
        !widget.loading &&
        (widget.track?.points.isEmpty ?? true)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _centerOnPhone();
      });
    }
    if (widget.initialPhoneLocation != oldWidget.initialPhoneLocation) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _resolvedPhoneLocation = widget.initialPhoneLocation;
          _centerOnPhone();
        }
      });
    }
  }

  @override
  void dispose() {
    _controller = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    final messages = ref.watch(activityMessagesProvider);
    final hasRoute = (track?.points.length ?? 0) >= 2;
    final showEmpty = !widget.loading && widget.failure == null && !hasRoute;
    // 空态提示：页面传了 [ActivityMapView.emptyNotice] 就整体以它为准
    // （subtitle / actionLabel 为 null 即不展示），否则用目录默认口径。
    final emptyNotice = widget.emptyNotice;
    final emptyTitle = emptyNotice?.title ?? messages.todayEmptyTitle;
    final emptySubtitle = emptyNotice == null
        ? messages.todayEmptySubtitle
        : emptyNotice.subtitle;
    final emptyActionLabel = emptyNotice == null
        ? messages.retry
        : emptyNotice.actionLabel;
    final emptyAction = emptyNotice?.onAction ?? widget.onRetry;

    return Stack(
      fit: StackFit.expand,
      children: [
        _buildMap(track),
        if (widget.loading)
          ActivityMapNotice(
            icon: LucideIcons.hourglass,
            title: widget.loadingTitle ?? messages.trackLoading,
            actionLabel: widget.showLoadingRetry ? messages.retry : null,
            onAction: widget.showLoadingRetry ? widget.onRetry : null,
            top: widget.noticeTop,
          ),
        if (widget.failure case final failure?
            when !widget.loading && widget.showFailureNotice)
          ActivityMapNotice(
            icon: LucideIcons.cloudOff,
            title: messages.trackLoadFailedTitle,
            subtitle: _presentFailure(failure, messages),
            actionLabel: messages.retry,
            onAction: widget.onRetry,
            compact: widget.compact,
            top: widget.noticeTop,
          ),
        if (showEmpty && widget.showEmptyNotice)
          ActivityMapNotice(
            // 默认空态仍用路线图标；页面自定义空态按 `icon` 取值（null = 不画图标）。
            icon: emptyNotice == null ? LucideIcons.route : emptyNotice.icon,
            title: emptyTitle,
            subtitle: emptySubtitle,
            actionLabel: emptyActionLabel,
            onAction: emptyAction,
            compact: widget.compact,
            top: widget.noticeTop,
          ),
      ],
    );
  }

  Widget _buildMap(ActivityGpsTrack? track) {
    // 地图能力关闭：不初始化高德 SDK、不算几何、不挂 PlatformView，直接占位。
    // 放在 AMapInitializer 之前，确保 init / 隐私声明也不会执行。
    if (!ref.watch(amapAvailableProvider)) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(widget.cornerRadius),
        child: const MapUnavailablePlaceholder(),
      );
    }
    AMapInitializer.init(context, apiKey: activityAmapApiKey);
    AMapInitializer.updatePrivacyAgree(
      const AMapPrivacyStatement(
        hasContains: true,
        hasShow: true,
        hasAgree: true,
      ),
    );

    final geometry = _geometryFor(track);
    final fullGeometry = geometry.full;
    final allPoints = fullGeometry.points;
    final hasFullRoute = fullGeometry.hasRoute;
    // 进度允许小数：折线随进度长出来、终点大头针沿折线滑动（见
    // `activityTrackVisiblePolylines` / `activityTrackDrawPositionAt`）。
    final fullPosition = geometry.rawFixCount.toDouble();
    final fixPosition = (widget.visibleFixPosition ?? fullPosition).clamp(
      0.0,
      fullPosition,
    );
    // 贴路几何优先（段内沿道路，段间不连线）；贴路未覆盖的原始点区间用本地圆角
    // 几何补线——服务端缓存可能落后于当天新增的点（当天只上报到 10:35 时生成的
    // 贴路几何，11:00 之后新增的点会「能播放但没有线」）。
    final drawSegments = activityTrackDrawSegments(
      geometry: geometry,
      path: widget.trackPath,
    );
    // 入参用「可见原始点个数」口径，折线截断用进度上限（个数 - 1）。
    final maxFixIndexLimit = geometry.rawFixCount <= 1
        ? 0.0
        : (geometry.rawFixCount - 1).toDouble();
    final fixIndexLimit = (fixPosition - 1).clamp(0.0, maxFixIndexLimit);
    final polylineSegments = activityTrackVisiblePolylines(
      drawSegments,
      fixIndexLimit.toDouble(),
    );
    final visibleEnd = activityTrackDrawPositionAt(
      drawSegments,
      fixIndexLimit.toDouble(),
    );
    final points = <NativeLatLng>[
      for (final segment in polylineSegments) ...segment,
      if (visibleEnd != null) visibleEnd.toLatLng(),
    ];
    final hasRoute = hasFullRoute && fixPosition >= 2;
    final extraFitPoints = widget.extraFitPoints;
    final fallbackCamera = widget.emptyFallbackCamera;
    final phonePosition = _phoneLatLng(
      widget.initialPhoneLocation ?? _resolvedPhoneLocation,
    );
    // 轨迹为空但有额外取景点（如轨迹隐藏时的定位大头针）时，以额外点为
    // 初始镜头中心，避免地图重建后落在 (0,0) 导致大头针跑到屏幕外。
    final initialPosition = points.isEmpty
        ? (extraFitPoints.isNotEmpty
              ? extraFitPoints.first
              : (phonePosition ??
                    fallbackCamera?.target ??
                    _defaultAmapPosition))
        : points.first;
    // 空态首帧的缩放：手机定位 > 额外锚点 > 页面兜底视野。
    //
    // 不能用「没有手机定位就 zoom 3」：那会把整张中国/亚洲地图铺出来
    // （2026-12-02 用户口径：设备还没上报 GPS 时不要出现国际地图）。页面给的
    // 兜底视野通常是城市级，等手机定位回来再由 `_centerOnPhone` 接到 zoom 17。
    final initialZoom = hasRoute
        ? 16.0
        : phonePosition != null
        ? widget.emptyPhoneZoom
        : extraFitPoints.isNotEmpty
        ? 16.0
        : (fallbackCamera?.zoom ?? 3);

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.cornerRadius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          NativeAmapWidget(
            key: ValueKey(
              'activity-map-'
              // 用完整轨迹（而非当前可见点）派生 key：轨迹播放/拖动时
              // visibleFixPosition 变化不应重建原生地图，否则会重置镜头并
              // 对可见局部路线重新取景，把 100m 默认视野冲掉。
              '${hasFullRoute ? 'route' : 'empty'}-'
              '${allPoints.isEmpty ? (phonePosition?.latitude ?? 0) : allPoints.first.latitude}-'
              '${allPoints.isEmpty ? (phonePosition?.longitude ?? 0) : allPoints.first.longitude}',
            ),
            initialCameraPosition: NativeCameraPosition(
              target: initialPosition,
              zoom: initialZoom,
            ),
            options: NativeAmapOptions(
              buildingsEnabled: true,
              compassEnabled: false,
              labelsEnabled: true,
              scaleEnabled: true,
              rotateGesturesEnabled: widget.interactive,
              scrollGesturesEnabled: widget.interactive,
              tiltGesturesEnabled: false,
              touchPoiEnabled: true,
              trafficEnabled: true,
              zoomGesturesEnabled: widget.interactive,
              myLocationEnabled: widget.showPhoneLocation,
              renderFps: widget.interactive ? 0 : 2,
            ),
            markers: {
              if ((widget.showRouteEndpointLabels ? hasFullRoute : hasRoute) &&
                  _endpointMarkers.showLabels == widget.showRouteEndpointLabels)
                ..._endpointMarkers.build(
                  allPoints: allPoints,
                  visiblePoints: points,
                  visibleCount: fixPosition,
                  routeEndClickable: widget.routeEndClickable,
                ),
              if (points.isEmpty &&
                  widget.emptyTrackPetPin != null &&
                  _endpointMarkers.showLabels &&
                  _endpointMarkers.ready)
                NativeMarker(
                  id: 'route-end',
                  position: widget.emptyTrackPetPin!,
                  iconBytes: _endpointMarkers.endIcon,
                  anchor: const Offset(0.5, 1.0),
                  zIndex: 6,
                  clickable: widget.routeEndClickable,
                ),
              ...widget.overlayMarkers,
            },
            polygons: widget.polygons,
            circles: widget.circles,
            // 折线按「连续段」绘制：贴路几何（沿道路）优先，贴路未覆盖的区间
            // 用本地圆角加密曲线补齐；段与段之间是采样空档，不画跨越式直线。
            polylines: <NativePolyline>{
              for (var index = 0; index < polylineSegments.length; index++)
                NativePolyline(
                  id: 'activity-route-$index',
                  points: polylineSegments[index],
                  width: 12,
                  color: const Color(0xFF5DA4F5),
                  joinType: NativePolylineJoinType.round,
                  capType: NativePolylineCapType.round,
                ),
            },
            onMapCreated: (controller) {
              setState(() {
                _controller = controller;
                // 创建即消费当前取景键：后续普通重建不再触发整条路线取景，
                // 避免把进入轨迹页的 100m 归位/初始视野覆盖掉。
                _lastFitKey = _fitKey(widget.track);
              });
              widget.onMapControllerCreated?.call(controller);
              final hasCenter =
                  widget.centerOn != null && widget.centerTick != null;
              if (hasCenter) {
                // 有宠物定位归位目标：优先执行镜头归位。
                _applyCenterOn();
              }
              // 轨迹展示归位（含进入页面即携带默认归位目标的场景）在此执行；
              // 归位存在时跳过首次整条路线取景，避免先框全路线再跳一次。
              var revealApplied = false;
              if (_revealCenterPending ||
                  (widget.revealCenter != null &&
                      widget.revealCenterTick != null &&
                      _lastAppliedRevealCenterTick !=
                          widget.revealCenterTick)) {
                _revealCenterPending = false;
                revealApplied = _applyRevealCenter();
              }
              if (!hasCenter && !revealApplied) {
                if (points.isEmpty && widget.extraFitPoints.isEmpty) {
                  _centerOnPhone();
                } else {
                  _fitBounds();
                }
              }
            },
            onMapTap: widget.onMapTap,
            onMarkerTap: widget.onMarkerTap,
            onLocationChanged: _handleLocationChanged,
          ),
          if (widget.haloTargets.isNotEmpty)
            MapPulseHalo(controller: _controller, targets: widget.haloTargets),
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
      ),
    );
  }

  void _handleLocationChanged(NativeLocation location) {
    if (widget.track?.points.isNotEmpty ?? false) return;
    _phoneLocation = location;
    final resolved = _resolvedPhoneLocation;
    if (resolved == null) {
      final snapshot = PhoneLocationSnapshot(
        latitude: location.latLng.latitude,
        longitude: location.latLng.longitude,
        accuracyM: location.accuracy,
      );
      _resolvedPhoneLocation = snapshot;
      widget.onPhoneLocationChanged?.call(snapshot);
    }
    _centerOnPhone();
  }

  void _centerOnPhone() {
    if (_centeredOnPhone) return;
    // 轨迹加载中不抢占镜头：手机定位先于轨迹返回时不得把镜头移到手机位置，
    // 否则轨迹加载完成前后会出现两次镜头跳变。
    if (widget.loading) return;
    // 已有宠物定位归位目标时，不因手机定位回调抢占镜头。
    if (widget.centerOn != null && widget.centerTick != null) return;
    // 已有轨迹时始终把镜头框住整条线路，手机定位到位后不得再把镜头移走，
    // 否则卡片地图会只看到起点一角。
    if (widget.track?.points.isNotEmpty ?? false) return;
    final target =
        _phoneLatLng(_resolvedPhoneLocation) ?? _phoneLocation?.latLng;
    final controller = _controller;
    if (target == null || controller == null) return;
    _centeredOnPhone = true;
    unawaited(controller.moveTo(target, zoom: widget.emptyPhoneZoom));
  }

  /// 「无路线」镜头的缩放级别：轨迹不足两点（含无轨迹）时用页面下发的
  /// [emptyTrackCenterZoom]，有路线时仍用 17（约 50m 近景）。
  double get _noRouteCenterZoom => (widget.track?.points.length ?? 0) >= 2
      ? 17.0
      : widget.emptyTrackCenterZoom;

  /// 镜头直接移动到指定坐标并居中（实时定位归位，不改变轨迹取景）。
  /// 执行镜头归位：有未应用的归位信号且控制器就绪时，把镜头移动到
  /// [centerOn] 并居中（动画 250ms）。控制器未就绪时由 [onMapCreated]
  /// 补执行，避免归位请求先于控制器到达被静默丢弃。
  void _applyCenterOn() {
    final controller = _controller;
    final point = widget.centerOn;
    final tick = widget.centerTick;
    if (controller == null || point == null || tick == null) return;
    if (_lastAppliedCenterTick == tick) return;
    _lastAppliedCenterTick = tick;
    unawaited(controller.moveTo(point, zoom: _noRouteCenterZoom));
  }

  /// 执行运动轨迹展示归位：把镜头移动到轨迹终点宠物大头针并以 100m 视野
  /// 居中；控制器未就绪时返回 false，由后续补执行；没有归位坐标视为
  /// 已消费（无需归位），避免 pending 长期残留吞掉后续取景。
  bool _applyRevealCenter() {
    final point = widget.revealCenter;
    final tick = widget.revealCenterTick;
    if (point == null || tick == null) return true;
    final controller = _controller;
    if (controller == null) return false;
    if (_lastAppliedRevealCenterTick == tick) return true;
    _lastAppliedRevealCenterTick = tick;
    unawaited(controller.moveTo(point, zoom: widget.revealCenterZoom));
    return true;
  }

  NativeLatLng? _phoneLatLng(PhoneLocationSnapshot? snapshot) {
    if (snapshot == null) return null;
    // Geolocator 返回 WGS-84，高德地图为 GCJ-02，直接使用会导致
    // 手机定位点/默认视野整体偏移数百米。服务端轨迹点已按 GCJ-02 下发，
    // 不需要重复转换，此处只处理系统手机定位。
    final converted = CoordinateTransformUtil.wgs84ToGcj02(
      snapshot.longitude,
      snapshot.latitude,
    );
    return NativeLatLng(converted[1], converted[0]);
  }

  Future<void> _resolvePhoneLocation({
    bool promptIfBlocked = false,
    bool requestPermission = false,
  }) async {
    final service = widget.locationService;
    if (!service.shouldAttemptPhoneLocation) return;

    final access = await service.ensureLocationAccess(
      requestPermission: requestPermission,
    );
    if (!mounted) return;
    if (access.isBlocked) {
      if (promptIfBlocked) {
        _maybePromptLocation(access);
      }
      return;
    }
    if (!access.isReady) return;

    final position = await service.getCurrentPhoneLocation(
      requestPermission: requestPermission,
    );
    if (!mounted || position == null) return;
    _resolvedPhoneLocation = position;
    widget.onPhoneLocationChanged?.call(position);
    _centerOnPhone();
  }

  Future<void> _maybePromptLocation(ActivityLocationCheck check) async {
    if (_locationPromptVisible || !mounted) return;
    _locationPromptVisible = true;
    final service = widget.locationService;
    final messages = ref.read(activityMessagesProvider);
    final common = ref.read(commonMessagesProvider);

    // 2026-11-10 用户口径（逐字）：「需要定位权限的弹窗改为现在使用的较多的那种宠物
    // 卡片弹窗卡片，然后文案和按钮你要在卡片里适配好位置、大小」——用全 App 用得最多的
    // 那张「微笑猫狗趴白色告示牌」插画弹窗（`LocationPermissionDialog`，与申请注销 /
    // 取消订单同图同牌面）：标题 / 说明 / 「暂不 / 去设置」两枚等宽按钮全部落在牌面
    // 之内。返回 `true` = 用户点「去设置」。
    final shouldOpen =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => LocationPermissionDialog(
            key: const ValueKey('activity-location-permission-dialog'),
            title: check.needsLocationSettings
                ? messages.locationServiceOff
                : messages.locationPermissionNeeded,
            message: check.needsLocationSettings
                ? messages.locationServiceOffBody
                : messages.locationPermissionBody,
            cancelLabel: common.notNow,
            confirmLabel: common.openSettings,
          ),
        ) ??
        false;

    _locationPromptVisible = false;
    if (shouldOpen == true && mounted) {
      // 2026-11-10 用户口径（逐字）：「怎么点击去设置没有反应」——真机复现发现
      // 设置页其实被拉起来了，但**紧跟着**的「重试定位」会调
      // `Geolocator.requestPermission()` 弹系统权限框，把刚打开的设置页顶掉
      // （logcat 顺序：`InstalledAppDetails performShow` → `destroying` →
      // `REQUEST_PERMISSIONS`）。这里只负责把设置页打开，不再立即重试定位：
      // 用户从设置页返回后页面重建、`_resolvePhoneLocation` 会自己重新检查。
      await service.openSettings(check);
    }
  }

  void _fitBounds() {
    final controller = _controller;
    final track = widget.track;
    if (controller == null || track == null) return;
    final points = <NativeLatLng>[
      ..._geometryFor(track).full.points,
      // 贴路折线可能比原始折线更长（沿路绕行），取景要一起纳入。
      ...activityTrackPathPoints(widget.trackPath),
    ];
    final extra = widget.extraFitPoints;
    // 轨迹为空但给了额外取景点（如轨迹隐藏时的定位大头针）时，
    // 以额外点作为取景范围；两者都为空则不动镜头。
    final all = <NativeLatLng>[...points, ...extra];
    if (all.isEmpty) return;
    if (all.length == 1) {
      unawaited(controller.moveTo(all.single, zoom: _noRouteCenterZoom));
      return;
    }
    var minLat = all.first.latitude;
    var maxLat = all.first.latitude;
    var minLng = all.first.longitude;
    var maxLng = all.first.longitude;
    for (final point in all) {
      if (point.latitude < minLat) minLat = point.latitude;
      if (point.latitude > maxLat) maxLat = point.latitude;
      if (point.longitude < minLng) minLng = point.longitude;
      if (point.longitude > maxLng) maxLng = point.longitude;
    }
    final minZoom = widget.minZoom;
    if (minZoom != null) {
      final fitZoom = _zoomForBounds(
        minLat: minLat,
        maxLat: maxLat,
        minLng: minLng,
        maxLng: maxLng,
      );
      final zoom = fitZoom < minZoom ? minZoom : fitZoom;
      unawaited(
        controller.moveTo(
          NativeLatLng((minLat + maxLat) / 2, (minLng + maxLng) / 2),
          zoom: zoom,
        ),
      );
      return;
    }
    unawaited(
      controller.moveToBounds(
        NativeLatLng(minLat, minLng),
        NativeLatLng(maxLat, maxLng),
        padding: 72,
      ),
    );
  }

  /// 按 Web Mercator 估算把 [bounds] 完整放入当前视口所需的缩放级别；
  /// 视口不可用或范围异常时返回一个较保守的近值，避免计算出 0/负缩放。
  double _zoomForBounds({
    required double minLat,
    required double maxLat,
    required double minLng,
    required double maxLng,
  }) {
    final viewport = context.size;
    if (viewport == null || viewport.isEmpty) return 16;
    return zoomForLatLngBounds(
      southwest: NativeLatLng(minLat, minLng),
      northeast: NativeLatLng(maxLat, maxLng),
      viewportWidth: viewport.width,
      viewportHeight: viewport.height,
      // 与原有 moveToBounds 的 72 边距同口径。
      padding: 72,
    );
  }

  Future<void> _loadEndpointMarkers() async {
    if (_endpointRequested) return;
    _endpointRequested = true;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final markers = await RouteEndpointMarkers.load(
      pixelRatio: pixelRatio,
      showLabels: widget.showRouteEndpointLabels,
      avatarThumbs: ref.read(petAvatarThumbRepositoryProvider),
      endPetId: widget.endMarkerPetId,
      avatarCache: ref.read(petAvatarBytesCacheProvider),
      endAvatarUrl: widget.endMarkerPetAvatarUrl,
    );
    if (!mounted || identical(markers, _endpointMarkers)) return;
    setState(() => _endpointMarkers = markers);
  }

  /// 取（并按内容缓存）整条轨迹的绘制几何。
  RouteTrackGeometry _geometryFor(ActivityGpsTrack? track) {
    final points = track?.points ?? const <ActivityGpsPoint>[];
    final cached = _cachedGeometry;
    if (cached != null && _sameTrackContent(track, points)) return cached;
    final geometry = RouteTrackGeometry.fromFixes(<RouteTrackFix>[
      for (final point in points)
        RouteTrackFix(
          latitude: point.latitude,
          longitude: point.longitude,
          occurredAt: point.occurredAt,
        ),
    ]);
    _cachedTrack = track;
    _cachedTrackPointCount = points.length;
    _cachedFirstPointId = points.isEmpty ? null : points.first.pointId;
    _cachedMiddlePointId = points.isEmpty
        ? null
        : points[points.length ~/ 2].pointId;
    _cachedLastPointId = points.isEmpty ? null : points.last.pointId;
    _cachedGeometry = geometry;
    return geometry;
  }

  /// 轨迹内容是否与缓存一致（引用相同，或点数 + 首/中/尾点 id 相同）。
  bool _sameTrackContent(
    ActivityGpsTrack? track,
    List<ActivityGpsPoint> points,
  ) {
    if (points.length != _cachedTrackPointCount) return false;
    if (identical(track, _cachedTrack)) return true;
    if (points.isEmpty) return true;
    return points.first.pointId == _cachedFirstPointId &&
        points[points.length ~/ 2].pointId == _cachedMiddlePointId &&
        points.last.pointId == _cachedLastPointId;
  }

  Object? _fitKey(ActivityGpsTrack? track) {
    final points = track?.points;
    if (points == null || points.isEmpty) return null;
    return '${points.length}-${points.first.pointId}-${points.last.pointId}'
        '-x${widget.extraFitPoints.length}-t${widget.refitTick}';
  }

  static String _presentFailure(
    ActivityFailure failure,
    ActivityMessageCatalog messages,
  ) {
    return switch (failure.kind) {
      ActivityFailureKind.unauthenticated => messages.failureUnauthenticated,
      ActivityFailureKind.permissionDenied => messages.failurePermissionDenied,
      ActivityFailureKind.notFound => messages.failureNotFound,
      ActivityFailureKind.validation => messages.failureValidation,
      ActivityFailureKind.timeout ||
      ActivityFailureKind.connection => messages.failureConnection,
      ActivityFailureKind.serviceUnavailable =>
        messages.failureServiceUnavailable,
      _ => messages.failureUnknown,
    };
  }
}

/// 地图上的浮动提示条（加载 / 失败 / 空态 / 页面自定义说明）。
///
/// 由 [ActivityMapView] 内部使用，也供持有地图 [Stack] 的页面直接复用（例如地图页
/// 「未绑定宠物」的常驻说明）。组件本身是 [Positioned]，必须是 `Stack` 的直接子级。
class ActivityMapNotice extends StatelessWidget {
  const ActivityMapNotice({
    super.key,
    required this.title,
    required this.actionLabel,
    this.icon,
    this.subtitle,
    this.onAction,
    this.compact = false,
    this.top,
    this.subtitleMaxLines = 1,
  });

  /// 左侧图标；为 null 时整枚不画（自定义空态可不要图标）。
  final IconData? icon;
  final String title;

  /// 右侧操作按钮文案（由持有目录的父层传入）：加载/失败提示条用
  /// `ActivityMessageCatalog.retry`，空态可由页面配置成「切换日期」等。
  final String? actionLabel;
  final String? subtitle;
  final VoidCallback? onAction;
  final bool compact;
  final double? top;

  /// 副标题最多几行（默认 1，与既有调用方逐字不变）。
  ///
  /// 运动健康地图的「设备还没有上报位置」要同时说明请求进度与当前视野来源，
  /// 一行放不下；调用方传 2 让提示条自己长高，而不是把后半句截掉。
  final int subtitleMaxLines;

  @override
  Widget build(BuildContext context) {
    final actionLabel = this.actionLabel;
    final showAction = onAction != null && actionLabel != null;
    final textColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: const Color(0xFF374151),
            fontSize: compact ? PetTextSize.micro : PetTextSize.caption,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
        if (subtitle case final value?) ...[
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: subtitleMaxLines,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: const Color(0xFF4B5563),
              fontSize: compact ? PetTextSize.micro : PetTextSize.caption,
              height: PetTextHeight.title,
            ),
          ),
        ],
      ],
    );
    return Positioned(
      top: top ?? (compact ? 8 : 12),
      left: compact ? 8 : 12,
      right: compact ? 8 : 12,
      child: IgnorePointer(
        ignoring: !showAction,
        child: Container(
          key: const ValueKey('activity-map-notice'),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 9 : 12,
            vertical: compact ? 7 : 9,
          ),
          decoration: BoxDecoration(
            color: const Color(0xEFFFFFFF),
            border: Border.all(color: const Color(0xE6FFFFFF)),
            borderRadius: BorderRadius.circular(compact ? 12 : 16),
            boxShadow: const [
              BoxShadow(
                color: Color(0x150F172A),
                offset: Offset(0, 6),
                blurRadius: 18,
              ),
            ],
          ),
          child: Row(
            // 有操作按钮时文本列吃掉剩余空间，把按钮推到行最右侧；
            // 无操作时保持紧凑卡片。
            mainAxisSize: showAction ? MainAxisSize.max : MainAxisSize.min,
            children: [
              if (icon case final icon?) ...[
                ComicIcon(
                  icon,
                  color: const Color(0xFF4B5563),
                  size: compact ? 16 : 20,
                ),
                SizedBox(width: compact ? 6 : 8),
              ],
              if (showAction)
                Expanded(child: textColumn)
              else
                Flexible(child: textColumn),
              if (showAction) ...[
                SizedBox(width: compact ? 5 : 8),
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: compact
                        ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2)
                        : null,
                  ),
                  child: Text(
                    actionLabel,
                    style: TextStyle(
                      fontSize: compact
                          ? PetTextSize.micro
                          : PetTextSize.caption,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
