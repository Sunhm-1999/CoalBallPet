import 'dart:async';
import 'dart:typed_data';

import 'package:coordtransform_dart/coordtransform_dart.dart';
import '../theme/pet_tokens.dart';
import '../activity/activity_map_view.dart';
import '../activity/activity_location_service.dart';
import '../activity/activity_models.dart';
import '../activity/activity_repository.dart';
import '../activity/activity_track_path.dart';
import '../activity/route_track_geometry.dart';
import '../activity/route_calendar_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../device/geofence_overlay_builder.dart';
import '../home/home_models.dart';
import '../native_amap/native_amap_models.dart';
import '../native_amap/native_amap_controller.dart';
import '../widgets/instant_scrim_bottom_sheet.dart';
import '../widgets/map_feature_button.dart';
import '../widgets/my_location_bubble_controller.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_location_pin.dart';
import '../widgets/route_timeline_playback_card.dart';
import '../widgets/pet_sticker_icon.dart';
import 'devices_common.dart';
import 'devices_collar_common.dart';
import 'devices_collar_route_controller_notifier.dart';

/// 运动轨迹页进入时的默认镜头缩放（高德约 200m 档位）。
///
/// 轨迹终点（播放位置）与「无轨迹时的最近位置」统一用这一档。用户口径
/// 2026-12-10：把默认加载流程里的 16（相机定位到播放位置）与 17（无轨迹用
/// 设备最近上报）都改成 15。
const _routeEntryZoom = 15.0;

/// 无轨迹数据时默认以手机位置为视野的缩放级别（与入口默认镜头同档）。
const _emptyRoutePhoneZoom = _routeEntryZoom;

/// 打开「运动轨迹」日期选择弹层并切换所选日期。
///
/// 共享给独立使用（毛球运动健康详情）与项圈详情 tab 容器共用，确保
/// 两个入口操作同一个 [collarRouteStateProvider] 实例。
Future<void> pickCollarRouteDate(
  BuildContext context,
  WidgetRef ref,
  (Object, CollarRouteArgs) providerKey,
) async {
  final notifier = ref.read(collarRouteStateProvider(providerKey).notifier);
  // 日历打点静默刷新（activity/days，后端待实现前为空）；本次打开先按
  // 已有快照渲染，下次打开可见最新打点。
  unawaited(notifier.loadActivityDays());
  final state = ref.read(collarRouteStateProvider(providerKey));
  final today = _dateOnly(DateTime.now());
  var calendar = RouteCalendarController(
    visibleMonth: DateTime(state.selectedDate.year, state.selectedDate.month),
    selectedDate: state.selectedDate,
    today: today,
    trackDaysUtc: state.activityDaysUtc,
  );
  final selected = await showInstantScrimBottomSheet<RouteCalendarCell>(
    context: context,
    // 遮罩第一帧就到位（与设备页 / 卡回看页的日期弹层同一口径）；统一日历弹层
    // 固定渲染 6 行日期格，面板高度超过非滚动弹层的 9/16 屏高上限，因此按内容
    // 高度展示（`showInstantScrimBottomSheet` 的 `isScrollControlled` 默认为真）。
    barrierColor: const Color(0x420F172A),
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheetState) {
          return RouteCalendarSheet(
            visibleMonth: calendar.visibleMonth,
            selectedDate: calendar.selectedDate,
            cells: calendar.buildCells(),
            onPreviousMonth: () =>
                setSheetState(() => calendar = calendar.previousMonth()),
            onNextMonth: () =>
                setSheetState(() => calendar = calendar.nextMonth()),
            onSelectDate: (cell) => Navigator.of(sheetContext).pop(cell),
          );
        },
      );
    },
  );
  if (!context.mounted) return;
  final date = selected?.date;
  if (selected == null || date == null || selected.isDisabled) return;
  if (selected.isLocked) {
    await _showHistoryTrackLockedPrompt(
      context,
      messages: ref.read(deviceMessagesProvider),
    );
    return;
  }
  ref.read(collarRouteStateProvider(providerKey).notifier).selectDate(date);
}

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

/// 历史轨迹开通提示。当前锁定规则未定（契约缺失），
/// 弹窗文案为临时占位，待产品确认后替换。
Future<void> _showHistoryTrackLockedPrompt(
  BuildContext context, {
  DeviceMessageCatalog messages = const DeviceMessageCatalog.chinese(),
}) async {
  await showDialog<void>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: Text(messages.collarRouteLockedTitle),
        content: Text(messages.collarRouteLockedDetail),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(messages.gotItLabel),
          ),
        ],
      );
    },
  );
}

class CollarMovementRoutePage extends ConsumerStatefulWidget {
  const CollarMovementRoutePage({
    required this.petId,
    required this.license,
    this.deviceId = '',
    this.homePets,
    required this.onBack,
    this.providerScopeKey,
    this.showHeader = true,
    this.bottomBarInset = 0,
    super.key,
  });

  final String petId;
  final String license;
  final String deviceId;
  final List<HomePet>? homePets;
  final VoidCallback onBack;

  /// 由外部（项圈详情 tab 容器）注入的 provider 作用域 key，用于与容器
  /// 共享同一个 [collarRouteStateProvider] 实例；为空时页面自建。
  final Object? providerScopeKey;

  /// 是否由页面自己渲染顶栏；项圈详情 tab 容器统一渲染共享顶栏时为 false。
  final bool showHeader;

  /// 屏幕底部被**浮动导航栏**（项圈详情那条 4 项底栏）占据的高度，默认 0。
  ///
  /// 容器里本页铺满整屏（地图画到屏幕底边，让导航栏顶部圆角外侧露出地图），
  /// 于是贴底的定位按钮与播放控制卡由本参数躲开那条栏；独立使用（无底栏）时为 0，
  /// 与改造前逐值一致。
  final double bottomBarInset;

  @override
  ConsumerState<CollarMovementRoutePage> createState() =>
      _CollarMovementRoutePageState();
}

class _CollarMovementRoutePageState
    extends ConsumerState<CollarMovementRoutePage>
    with MyLocationBubbleController<CollarMovementRoutePage> {
  late final Object _scopeKey = widget.providerScopeKey ?? Object();
  bool _started = false;
  Uint8List? _myLocationIconBytes;
  NativeLatLng? _myLocationGcj02;
  NativeLatLng? _locateCenter;
  int _locateTick = 0;
  // 轨迹页默认视野归位：进入页面后以 200m 视野把轨迹终点宠物大头针居中，
  // 与「定位到毛球当前位置」（50m 近景）相互独立；只在首次可渲染时触发。
  NativeLatLng? _revealCenter;
  int _revealTick = 0;
  bool _revealAttempted = false;
  NativeAmapController? _mapController;

  /// 播放/拖动时每个 tick 都要取绘制几何与折线，按内容缓存避免重算。
  final ActivityTrackDrawCache _drawCache = ActivityTrackDrawCache();

  /// 首次手机定位请求是否已结束（成功或确认不可用）。
  ///
  /// 它**不再阻塞地图首帧**（无定位时地图直接按北京兜底视野渲染）；这里只为
  /// 「确认这一天没有轨迹、设备也没有最近 GPS 后，补一次带授权的手机定位」
  /// 这条一次性重试把关。
  bool _initialPhoneAttemptDone = false;

  /// 空态是否已经补过一次带授权的手机定位（每个页面实例只申请一次）。
  bool _autoLocationRequested = false;

  static const String _petTrackPinMarkerId = 'route-end';

  CollarRouteArgs get _args =>
      (petId: widget.petId, license: widget.license, deviceId: widget.deviceId);

  (Object, CollarRouteArgs) get _providerKey => (_scopeKey, _args);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    ref.listenManual<CollarRouteState>(collarRouteStateProvider(_providerKey), (
      previous,
      next,
    ) {
      _syncPetLocationBubble(next);
      _maybeInitDeviceAnchor(next);
    });
    if (_started) return;
    _started = true;
    // 只在「开始播放」这一下归位镜头：单独订阅 playing，避免挂到每次状态变更
    // （播放 tick）上都去算一遍大头针坐标。
    ref.listenManual<bool>(
      collarRouteStateProvider(_providerKey).select((s) => s.playing),
      (previous, next) {
        if (next && previous != true) _focusPlaybackPin();
      },
    );
    unawaited(_renderMyLocationIcon());
    unawaited(
      ref.read(myLocationProvider.notifier).refresh().whenComplete(() {
        if (!mounted || _initialPhoneAttemptDone) return;
        setState(() => _initialPhoneAttemptDone = true);
      }),
    );
    ref.read(collarRouteStateProvider(_providerKey).notifier).initialize();
  }

  /// 空轨迹且拿到设备最近 GPS 时，把它作为初始视野（复用归位中心机制，
  /// 同时阻止手机定位回调抢占镜头）；有轨迹时无需设备定位兜底。
  void _maybeInitDeviceAnchor(CollarRouteState state) {
    // 入口解析（设备定位 + 轨迹）完成后才判定：此时轨迹是否为空已是最终值，
    // 避免设备定位先返回时误判空轨迹。
    if (!state.entryLoaded || state.loading) return;
    if (_locateCenter != null) return;
    final device = state.deviceLocation;
    if (device == null) return;
    if (state.track?.points.isNotEmpty ?? false) return;
    setState(() {
      _locateCenter = NativeLatLng(device.latitude, device.longitude);
      _locateTick++;
    });
  }

  /// 播放开始时把镜头归位到当前宠物大头针（与右侧「宠物定位」按钮同一套归位机制）。
  ///
  /// 用户口径 2026-12-10：「地图镜头不在轨迹的宠物大头针位置时，点播放不会自动
  /// 把镜头移过去，必须手点右侧按钮才归位」——播放一开始就自动归位一次；播放
  /// 过程中不持续抢镜头（用户拖图后仍以手动按钮为准）。
  void _focusPlaybackPin() {
    final state = ref.read(collarRouteStateProvider(_providerKey));
    // 播放刚起步（进度 0，前两点还画不成线）时大头针还没有坐标，退到轨迹起点，
    // 保证首次点播放也能把镜头带到路线上，而不是留在原地。
    final target = _petPinPositionGcj02(state) ?? _trackStartPointGcj02(state);
    if (target == null) return;
    setState(() {
      _locateCenter = target;
      _locateTick++;
    });
  }

  /// 轨迹起点（GCJ-02）：接口按高德坐标系下发，直接使用。
  NativeLatLng? _trackStartPointGcj02(CollarRouteState state) {
    final points = state.track?.points ?? const <ActivityGpsPoint>[];
    if (points.isEmpty) return null;
    final first = points.first;
    return NativeLatLng(first.latitude, first.longitude);
  }

  Future<void> _renderMyLocationIcon() async {
    final bytes = await renderMyLocationIcon(
      pixelRatio: MediaQuery.devicePixelRatioOf(context),
    );
    if (!mounted || bytes == null) return;
    setState(() => _myLocationIconBytes = bytes);
  }

  /// 空态（无轨迹、无设备最近 GPS）时，地图只能靠手机定位撑住视野。
  ///
  /// 2026-12-02 用户口径：设备还没上报 GPS 时，地图要落到手机当前位置，不能停在
  /// 默认城市/世界视图。进页面与定时刷新按 vivo 场景 7 口径不弹系统权限框，拿不到
  /// 定位就只能停在兜底城市视野；因此在**确认这一天没有任何轨迹、设备也没有最近
  /// GPS** 之后补一次带授权的手机定位。每个页面实例只申请一次，拒绝后不再打扰。
  void _maybeRequestPhoneLocationForEmptyMap({
    required _RouteStaticSnapshot state,
    required PhoneLocationSnapshot? phoneSnapshot,
    required bool emptyTrack,
  }) {
    if (_autoLocationRequested || !_initialPhoneAttemptDone) return;
    // 地图能力关掉时不建高德地图，申请定位只会白弹权限框。
    if (!collarShouldUseAmap || !ref.read(mapEnabledProvider)) return;
    if (!state.entryLoaded || state.loading) return;
    if (!emptyTrack || state.deviceLocation != null) return;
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

  /// 手机定位（WGS-84）转 GCJ-02，更新「我的」标记并让气泡跟随。
  void _handleMyLocationChanged(PhoneLocationSnapshot snapshot) {
    final converted = CoordinateTransformUtil.wgs84ToGcj02(
      snapshot.longitude,
      snapshot.latitude,
    );
    final position = NativeLatLng(converted[1], converted[0]);
    setState(() {
      _myLocationGcj02 = position;
      // 已展开的气泡跟随手机位置移动；默认不自动展开（只有用户点按圆点才展开）。
      final bubble = myLocationBubble;
      if (bubble != null) {
        myLocationBubble = bubble.copyWith(position: position);
      }
    });
  }

  Future<void> _handleMapMarkerTap(String markerId) {
    if (markerId == _petTrackPinMarkerId) {
      return togglePetLocationBubble(
        markerId: markerId,
        position: _petPinPositionGcj02(
          ref.read(collarRouteStateProvider(_providerKey)),
        ),
        ref: ref,
        color: petLiveAccentColor,
        fallbackText: ref.read(deviceMessagesProvider).collarPetCurrentLocation,
        offsetAboveAnchor: petPinHeightAboveAnchor(logicalSize: 32) + 6,
      );
    }
    return toggleMyLocationBubble(
      markerId: markerId,
      position: _myLocationGcj02,
      ref: ref,
      color: myLocationOrange,
    );
  }

  void _handleBubbleTap(String markerId) {
    if (markerId == _petTrackPinMarkerId) {
      hidePetLocationBubble();
      return;
    }
    hideMyLocationBubble();
  }

  /// 轨迹终点宠物大头针当前坐标（GCJ-02）：播放中沿绘制折线滑动（贴路几何
  /// 优先、本地补线兜底），与 [ActivityMapView] 的 `visibleFixPosition` 一致；
  /// 前两点不成线时大头针隐藏，返回 null。
  NativeLatLng? _petPinPositionGcj02(CollarRouteState state) {
    final points = state.track?.points ?? const <ActivityGpsPoint>[];
    if (points.isEmpty) {
      // 无轨迹时回退到设备最近一次 GPS（空轨迹大头针位置）。
      final device = state.deviceLocation;
      if (device == null) return null;
      return NativeLatLng(device.latitude, device.longitude);
    }
    final position = state.playbackActive
        ? state.playbackPosition
        : points.length.toDouble();
    if (position < 2) return null;
    final geometry = _drawCache.geometryFor(<RouteTrackFix>[
      for (final point in points)
        RouteTrackFix(
          latitude: point.latitude,
          longitude: point.longitude,
          occurredAt: point.occurredAt,
        ),
    ]);
    final drawPoint = activityTrackDrawPositionAt(
      _drawCache.drawSegmentsFor(geometry, state.trackPath),
      position,
    );
    if (drawPoint != null) {
      // 轨迹接口按高德 GCJ-02 下发，直接使用，不再二次转换。
      return NativeLatLng(drawPoint.latitude, drawPoint.longitude);
    }
    final last = points.last;
    return NativeLatLng(last.latitude, last.longitude);
  }

  /// 轨迹页宠物位置气泡默认收起，仅在用户点按大头针后展示；大头针不可见
  /// （无轨迹/无宠物头像/播放未成线）时收起并跟随可见终点更新位置。
  void _syncPetLocationBubble(CollarRouteState state) {
    final position = _petPinPositionGcj02(state);
    // 有 petId 就按「有宠物大头针」处理：头像字节由缩略图仓储按需取，
    // 取不到时大头针退成默认珊瑚色圆点，不影响气泡位置。
    final hasPetPin =
        (state.track?.points.isNotEmpty ?? false) &&
        widget.petId.trim().isNotEmpty;
    final bubble = petLocationBubble;
    if (position == null || !hasPetPin) {
      if (bubble != null) hidePetLocationBubble();
      return;
    }
    if (bubble == null) return;
    if (bubble.position.latitude != position.latitude ||
        bubble.position.longitude != position.longitude) {
      petLocationBubble = bubble.copyWith(position: position);
    }
  }

  Future<void> _pickRouteDate() async {
    await pickCollarRouteDate(context, ref, _providerKey);
  }

  /// 宠物归位：把宠物大头针（播放中为当前可见终点）移动到屏幕中央；
  /// 无宠物数据时回退到手机当前位置，都没有则不动作。
  void _locatePet() {
    final state = ref.read(collarRouteStateProvider(_providerKey));
    final target = _petPinPositionGcj02(state) ?? _myLocationGcj02;
    if (target == null) return;
    setState(() {
      _locateCenter = target;
      _locateTick++;
    });
  }

  @override
  Widget build(BuildContext context) {
    // 页面只订阅「非播放 tick」静态字段（相等时不通知，见 _RouteStaticSnapshot）；
    // 50ms 播放 tick 只写 playback* 字段，地图与进度卡各自通过 _TrackMapTickScope /
    // _PlaybackTickScope 内部 select 精确重建，整页不再随 tick 重建。
    final state = ref.watch(
      collarRouteStateProvider(_providerKey).select(
        (s) => _RouteStaticSnapshot(
          selectedDate: s.selectedDate,
          entryLoaded: s.entryLoaded,
          loading: s.loading,
          track: s.track,
          failure: s.failure,
          deviceLocation: s.deviceLocation,
          activityRanges: s.activityRanges,
          pointCount: s.pointCount,
          trackPath: s.trackPath,
        ),
      ),
    );
    final safeTop = MediaQuery.paddingOf(context).top;
    final messages = ref.watch(deviceMessagesProvider);
    final phoneSnapshot = ref.watch(myLocationProvider);
    final emptyTrack = state.track?.points.isEmpty ?? true;
    final needsPhoneForEmpty = emptyTrack && state.deviceLocation == null;
    // 没有轨迹时的空态提示（2026-10-30 用户口径：「放在顶部……一条一行」）：
    // 地图顶部一条单行提示条——按所选日期给出「今天 / M/D 没有运动轨迹」，
    // 右侧「切换日期」打开本页既有的日期选择弹层；按此前口径不带左侧图标。
    //
    // 用户口径 2026-11-19（后一条）：恢复成之前的样式与交互——提示条常驻不淡出，
    // 右侧重新挂回「切换日期」按钮，点它打开日期选择弹层。
    final emptyNotice = ActivityMapEmptyNotice(
      title: _dateOnly(state.selectedDate) == _dateOnly(DateTime.now())
          ? messages.collarRouteEmptyTodayTitle
          : messages.collarRouteEmptyDateTitle(state.selectedDate),
      icon: null,
      actionLabel: messages.collarRouteEmptySwitchDateAction,
      onAction: _pickRouteDate,
    );

    // 首次进入**不再整页挡加载占位**：地图先出（有设备最近 GPS 就落到设备位置，
    // 都没有就落到 [collarAmapFallbackCamera] 的城市视野），轨迹接口慢的时候只在地图
    // 顶部给一条「正在绘制轨迹…」提示条，轨迹回来后再画线并归位镜头。
    // 用户口径 2026-12-10：「先加载地图，如果轨迹接口响应慢就提示一个正在绘制轨迹，
    // 不要是一个白屏加载的界面效果」——此前 `gps_track` 实测 11s，用户要盯着整页
    // 加载占位看十几秒。
    // 空轨迹初始视野：设备最近 GPS 优先；都没有时用手机定位 / 页面兜底视野
    // （[collarAmapFallbackCamera]），避免落到 (0,0) 世界地图。
    final deviceAnchor = state.deviceLocation == null || !emptyTrack
        ? null
        : NativeLatLng(
            state.deviceLocation!.latitude,
            state.deviceLocation!.longitude,
          );
    final emptyFitPoints = deviceAnchor != null
        ? <NativeLatLng>[deviceAnchor]
        : const <NativeLatLng>[];
    // 设备没有位置、也没有轨迹：补一次带授权的手机定位，让镜头落到用户当前位置。
    _maybeRequestPhoneLocationForEmptyMap(
      state: state,
      phoneSnapshot: phoneSnapshot,
      emptyTrack: emptyTrack,
    );
    // 入口数据（设备定位 + 轨迹）真正就绪后，默认以 200m 视野（zoom 15）把轨迹终点
    // 宠物大头针居中；空轨迹用设备定位/手机定位兜底视野（同为 15 档）。地图首帧
    // 已经先出，这里必须等 `entryLoaded`，否则首次进入会在轨迹还没回来时就把
    // 归位机会用掉。
    if (state.entryLoaded && !state.loading && !_revealAttempted) {
      _revealAttempted = true;
      if (state.track?.points.isNotEmpty ?? false) {
        // 归位只发生一次且不在播放中；tick 字段不在页面快照内，这里直接
        // 读一次完整状态（不随 tick 重建，无额外开销）。
        final pin = _petPinPositionGcj02(
          ref.read(collarRouteStateProvider(_providerKey)),
        );
        if (pin != null) {
          _revealCenter = pin;
          _revealTick = 1;
        }
      }
    }
    return ColoredBox(
      // 透明：页面底由本页自己的 `PetAppBackground`（下面 Stack 第一层）与
      // `CollarDetailTabs` 那层统一的「草坪插画 + 模糊」背景共同兜住；地图本身
      // 仍铺满，只有加载 / 空态时才看得到这层底。
      color: Colors.transparent,
      // 页面根节点不用 Scaffold，必须包一层透明 Material，让文字继承正常
      // 主题样式；否则 MaterialApp 会对未包在 Material 里的文字套用 fallback
      // 样式（monospace + 双黄色下划线）。
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            // 页面底：与「功能 / 安全围栏」两页同一份口径——**页面自己**铺一张
            // 「草坪插画 + 高斯模糊」底（[PetAppBackground]）。
            //
            // 用户口径 2026-11-19：「地图和运动轨迹页面的顶部 action bar 背景颜色，
            // 与功能和安全通知顶部 action bar 的背景颜色要保持一致」：原来轨迹页
            // 只靠 tab 容器那层兜底（`devices_collar_tabs.dart`），而功能 / 围栏
            // 两页各自在页内铺了这张底——顶栏透明时，轨迹页透出的是容器那层的暖白
            // 底色（纯米色横条），功能 / 围栏透出的才是插画模糊底（蓝灰调）。
            const Positioned.fill(
              child: PetAppBackground(paintBaseWhileLoading: false),
            ),
            Positioned(
              // 地图从顶栏下方铺到底边，**入口加载期也照常渲染**（2026-12-10 用户
              // 口径：不要白屏/整页占位）；轨迹还在返回时由地图自己顶部的
              // 「正在绘制轨迹…」提示条承接。
              top: safeTop + PetSizes.pageHeaderHeight,
              right: 0,
              bottom: 0,
              left: 0,
              child: Stack(
                key: const ValueKey('collar-movement-route-map'),
                children: [
                  Positioned.fill(
                    child: GeofenceOverlayBuilder(
                      deviceId: widget.deviceId,
                      mapController: _mapController,
                      builder: (context, polygons, circles, markers) {
                        return _TrackMapTickScope(
                          providerKey: _providerKey,
                          builder: (visibleFixPosition) => ActivityMapView(
                            // 进入页面到首份轨迹落地之间都算「正在绘制轨迹」：
                            // 入口还没解析完时 `entryLoaded=false`（此时 `loading`
                            // 可能还没被 `initialize` 置真），不能让它落进空态，
                            // 否则首帧会闪一下「今天没有运动轨迹」。
                            loading:
                                state.track == null &&
                                (state.loading || !state.entryLoaded),
                            // 地图先出、轨迹后到：加载中只在地图顶部给一条
                            // 「正在绘制轨迹…」，不再整页白屏占位。
                            loadingTitle: messages.collarRouteDrawingTrack,
                            showLoadingRetry: false,
                            track: state.track,
                            // 轨迹页的地图铺满整屏（顶栏下方到底边），
                            // 四角不再要卡片式圆角（用户口径 2026-10-23：
                            // 「运动轨迹页面……地图区域的上面会有圆角」）。
                            cornerRadius: 0,
                            failure: state.failure,
                            onRetry: () => ref
                                .read(
                                  collarRouteStateProvider(
                                    _providerKey,
                                  ).notifier,
                                )
                                .retry(),
                            interactive: true,
                            // 轨迹页不展示手机定位点，也不让手机定位抢轨迹镜头；
                            // 但拿不到轨迹数据时，默认视野使用手机当前位置，
                            // 缩放约为高德 50m 档位；手机定位不可用时退到
                            // [collarAmapFallbackCamera] 的城市级视野。
                            requestPhoneLocation: true,
                            showPhoneLocation: false,
                            emptyPhoneZoom: _emptyRoutePhoneZoom,
                            // 无轨迹时「设备最近上报」的归位 / 单点取景也落到
                            // 同一档 15（有轨迹时手动「定位到宠物」仍是 17）。
                            emptyTrackCenterZoom: _routeEntryZoom,
                            initialPhoneLocation: needsPhoneForEmpty
                                ? phoneSnapshot
                                : null,
                            emptyFallbackCamera: collarAmapFallbackCamera,
                            extraFitPoints: emptyFitPoints,
                            onPhoneLocationChanged: _handleMyLocationChanged,
                            onMarkerTap: _handleMapMarkerTap,
                            onBubbleTap: _handleBubbleTap,
                            locationBubbles: [
                              ?myLocationBubble,
                              ?petLocationBubble,
                            ],
                            visibleFixPosition: visibleFixPosition,
                            trackPath: state.trackPath,
                            showFailureNotice: false,
                            showRouteEndpointLabels: true,
                            endMarkerPetId: widget.petId,
                            routeEndClickable: true,
                            emptyTrackPetPin: deviceAnchor,
                            onMapControllerCreated: (controller) {
                              setState(() => _mapController = controller);
                            },
                            centerOn: _locateCenter,
                            centerTick: _locateTick,
                            revealCenter: _revealCenter,
                            revealCenterTick: _revealTick,
                            // 轨迹终点（播放位置）默认镜头：200m 档位。
                            revealCenterZoom: _routeEntryZoom,
                            overlayMarkers: {
                              ...markers,
                              if (_myLocationIconBytes != null &&
                                  _myLocationGcj02 != null)
                                NativeMarker(
                                  id: 'track-my-location',
                                  position: _myLocationGcj02!,
                                  iconBytes: _myLocationIconBytes,
                                  anchor: const Offset(0.5, 0.5),
                                  zIndex: 12,
                                  clickable: true,
                                  fitToBounds: false,
                                ),
                            },
                            // 无轨迹时地图顶部显示单行空态提示条（标题 +
                            // 「切换日期」），加载中 / 加载失败提示不受影响。
                            emptyNotice: emptyNotice,
                            polygons: polygons,
                            circles: circles,
                          ),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    right: 14,
                    // 贴地图底部：14dp 基础留白 + 容器里那条浮动底栏的高度。
                    bottom: 14 + widget.bottomBarInset,
                    left: 14,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          // 与项圈地图右侧那排同一枚按钮 + 同一行中文说明：
                          // 以前这里只有一枚白底准星圆、没有文字，用户不知道它
                          // 是干什么的（用户口径 2026-12-10）。
                          child: MapFeatureButton(
                            key: const ValueKey('collar-route-locate'),
                            icon: LucideIcons.locateFixed,
                            label: messages.collarRouteRecenterPetLabel,
                            active: false,
                            pending: false,
                            activeColor: petLiveAccentColor,
                            semanticLabel: messages.collarRouteLocateSemantics,
                            onTap: _locatePet,
                          ),
                        ),
                        SizedBox(
                          width: double.infinity,
                          child: _PlaybackTickScope(
                            providerKey: _providerKey,
                            builder: (minute, playing, speed) =>
                                RouteTimelinePlaybackCard(
                                  currentMinute: minute,
                                  activityRanges: state.activityRanges,
                                  playing: playing,
                                  speed: speed,
                                  playEnabled: state.pointCount >= 2,
                                  onPlayToggle: ref
                                      .read(
                                        collarRouteStateProvider(
                                          _providerKey,
                                        ).notifier,
                                      )
                                      .togglePlay,
                                  onReplay: ref
                                      .read(
                                        collarRouteStateProvider(
                                          _providerKey,
                                        ).notifier,
                                      )
                                      .replay,
                                  onSeekStart: ref
                                      .read(
                                        collarRouteStateProvider(
                                          _providerKey,
                                        ).notifier,
                                      )
                                      .pauseForScrub,
                                  onTimeChanged: ref
                                      .read(
                                        collarRouteStateProvider(
                                          _providerKey,
                                        ).notifier,
                                      )
                                      .seekToMinute,
                                  onSpeedChanged: ref
                                      .read(
                                        collarRouteStateProvider(
                                          _providerKey,
                                        ).notifier,
                                      )
                                      .setPlaybackSpeed,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (widget.showHeader)
              Positioned(
                top: 0,
                right: 0,
                left: 0,
                child: CollarCareHeader(
                  title: messages.collarRouteTitle,
                  onBack: widget.onBack,
                  topInset: safeTop,
                  trailing: DeviceTapTarget(
                    onTap: _pickRouteDate,
                    semanticLabel: messages.selectCollarRouteDateSemantics,
                    borderRadius: 12,
                    // 与 tab 容器里的日期入口同一份口径：整枚图标直接坐在 42dp 槽位里，
                    // 不再套白底 / 描边。2026-10-27 用户口径「所有页面日期选择器按钮的
                    // 图标」统一换成日历成品贴纸——贴纸自带底色，不再需要 `plate`。
                    color: Colors.transparent,
                    pressedColor: PetColors.peach,
                    child: const Center(
                      child: PetStickerIcon(
                        PetAssets.calendarEntryIcon,
                        // 2026-10-30 用户口径：36 太大 → 28；同日「稍微大一些」→ **32dp**。
                        size: 32,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 页面构建期「非播放 tick」的静态字段快照（由顶层 `select` 产生）。
///
/// 播放 tick 只改 `playback*` 字段，快照的 `==` 在这些字段上稳定 → 50ms tick
/// 不再触发整页重建；轨迹/设备定位等加载结果变化时快照不等，页面照常重建。
/// （`activityRanges` 使用与 `CollarRouteState.activityRanges` 相同的几何，
/// 直接复用真实状态 getter 计算，避免两处实现漂移。）
final class _RouteStaticSnapshot {
  const _RouteStaticSnapshot({
    required this.selectedDate,
    required this.entryLoaded,
    required this.loading,
    required this.track,
    required this.failure,
    required this.deviceLocation,
    required this.activityRanges,
    required this.pointCount,
    required this.trackPath,
  });

  /// 当前查看的日期：空态提示按它区分「今天」与历史日期。
  final DateTime selectedDate;
  final bool entryLoaded;
  final bool loading;
  final ActivityGpsTrack? track;
  final ActivityFailure? failure;
  final DeviceLocation? deviceLocation;
  final List<({double start, double end})> activityRanges;
  final int pointCount;
  final ActivityTrackPath? trackPath;

  @override
  bool operator ==(Object other) {
    if (other is! _RouteStaticSnapshot) return false;
    return other.selectedDate == selectedDate &&
        other.entryLoaded == entryLoaded &&
        other.loading == loading &&
        identical(other.track, track) &&
        identical(other.failure, failure) &&
        identical(other.deviceLocation, deviceLocation) &&
        other.pointCount == pointCount &&
        identical(other.trackPath, trackPath) &&
        _sameRanges(other.activityRanges, activityRanges);
  }

  static bool _sameRanges(
    List<({double start, double end})> a,
    List<({double start, double end})> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].start != b[i].start || a[i].end != b[i].end) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    selectedDate,
    entryLoaded,
    loading,
    track,
    failure,
    deviceLocation,
    activityRanges.length,
    pointCount,
    trackPath,
  );
}

/// 地图 scope：只订阅播放 tick 字段（`playbackActive/playbackPosition`），
/// tick 只重建地图子树（`visibleFixPosition` 可见进度）。
class _TrackMapTickScope extends ConsumerWidget {
  const _TrackMapTickScope({required this.providerKey, required this.builder});

  final (Object, CollarRouteArgs) providerKey;

  /// 地图子树构建器：页面把（tick 无关的）其余参数封进闭包，
  /// 播放 tick 变化时仅以可见终点数驱动本子树重建。
  final Widget Function(double? visibleFixPosition) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tick = ref.watch(
      collarRouteStateProvider(
        providerKey,
      ).select((s) => (active: s.playbackActive, position: s.playbackPosition)),
    );
    final active = tick.active;
    return builder(active ? tick.position : null);
  }
}

/// 进度卡 scope：只订阅播放字段（`playing/playbackSpeed/currentPlaybackMinute`），
/// tick 只重建底部播放卡子树（进度/播放按钮/倍速/时刻）。
class _PlaybackTickScope extends ConsumerWidget {
  const _PlaybackTickScope({required this.providerKey, required this.builder});

  final (Object, CollarRouteArgs) providerKey;

  /// 进度卡构建器：页面把（tick 无关的）静态参数封进闭包，
  /// 播放 tick 变化时仅以（当前分钟/播放态/倍速）驱动本子树重建。
  final Widget Function(double? minute, bool playing, double speed) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tick = ref.watch(
      collarRouteStateProvider(providerKey).select(
        (s) => (
          minute: s.currentPlaybackMinute,
          playing: s.playing,
          speed: s.playbackSpeed,
        ),
      ),
    );
    return builder(tick.minute, tick.playing, tick.speed);
  }
}
