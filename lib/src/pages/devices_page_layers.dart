import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../data/camera_feed_mock_data.dart';
import '../device/camera_event_models.dart';
import '../device/camera_ptz_repository.dart';
import '../device/device_control_models.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../device/feeding_record_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/common_messages.dart';
import '../widgets/pet_sticker_icon.dart';
import '../widgets/decode_size.dart';
import '../widgets/instant_scrim_bottom_sheet.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_network_image.dart';
import '../widgets/pet_status_chip.dart';
import '../widgets/pet_calendar_sheet.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/prototype_pull_to_refresh.dart';
import '../webrtc/webrtc_live_models.dart';
import 'camera_live_page.dart';
import 'devices_common.dart';
import 'devices_camera_events_controller_notifier.dart';
import 'devices_camera_pages.dart';
import 'devices_collar_function.dart';
import 'devices_collar_pages.dart';
import 'devices_detail_menu.dart';
import 'devices_feeder_daily_highlights.dart';
import 'devices_feeder_litter_providers.dart';
import 'devices_feeder_pages.dart';
import 'devices_feeder_plan_records_controller_notifier.dart';
import 'devices_feeder_plan_timeline.dart';
import 'devices_feeder_storage_controller_notifier.dart';
import 'devices_feeding_summary_controller_notifier.dart';
import 'devices_litter_pages.dart';
import 'devices_page_state_provider.dart';
import 'devices_schedules_controller_notifier.dart';
import 'devices_voice_intercom.dart';
import 'devices_water_level_controller_notifier.dart';
import 'devices_water_pages.dart';

import '../theme/pet_typography.dart';

/// 消息行点击回调：第二个参数是「今日吃播」对应的真实平台事件，
/// 非事件行（其它设备的演示动态）传 null。
typedef DeviceMessageTapCallback =
    void Function(CameraFeedMessage message, CameraEvent? event);

class DeviceDetailLayer extends ConsumerStatefulWidget {
  const DeviceDetailLayer({
    super.key,
    required this.type,
    required this.petId,
    this.deviceId = '',
    required this.deviceLicense,
    required this.cameraDeviceName,
    this.cameraDevice,
    required this.onCameraMessages,
    required this.videoReady,
    required this.videoControlsVisible,
    required this.cameraQuality,
    required this.cameraSoundEnabled,
    required this.cameraTalkActive,
    required this.cameraClarityMenuVisible,
    required this.onBack,
    required this.onSettings,
    required this.cameraLiveActive,
    required this.cameraLivePlayerIdFuture,
    required this.cameraLiveState,
    required this.cameraLiveError,
    required this.cameraLiveSoundEnabled,
    required this.cameraLiveControlsVisible,
    required this.onCameraLiveToggleSound,
    required this.onCameraLiveTap,
    required this.onCameraLiveRetry,
    required this.onVideoTap,
    required this.onCameraClarityToggle,
    required this.onCameraQualitySelected,
    required this.onCameraSoundToggle,
    required this.onCameraTalkToggle,
    required this.onCardReview,
    required this.onShareLive,
    required this.onCameraPtzStart,
    required this.onCameraPtzStop,
    required this.onCameraLandscape,
    required this.onFeature,
    required this.onMessageTap,
    required this.onPlayHighlights,
    required this.onShowHighlightsList,
    required this.onNotice,
  });

  final DeviceKind type;
  final String petId;
  final String deviceId;

  /// 设备物理标识（不是 deviceId）；项圈/喂食器等按 license 查询的接口使用。
  final String deviceLicense;
  final String cameraDeviceName;
  final DeviceSummary? cameraDevice;
  final VoidCallback onCameraMessages;
  final bool videoReady;
  final bool videoControlsVisible;
  final CameraQuality cameraQuality;
  final bool cameraSoundEnabled;
  final bool cameraTalkActive;
  final bool cameraClarityMenuVisible;
  final VoidCallback onBack;
  final VoidCallback onSettings;
  final bool cameraLiveActive;
  final Future<int>? cameraLivePlayerIdFuture;
  final WebRtcPlayerState cameraLiveState;
  final String? cameraLiveError;
  final bool cameraLiveSoundEnabled;
  final bool cameraLiveControlsVisible;
  final VoidCallback onCameraLiveToggleSound;
  final VoidCallback onCameraLiveTap;
  final VoidCallback onCameraLiveRetry;
  final VoidCallback onVideoTap;
  final VoidCallback onCameraClarityToggle;
  final ValueChanged<CameraQuality> onCameraQualitySelected;
  final VoidCallback onCameraSoundToggle;
  final VoidCallback onCameraTalkToggle;
  final VoidCallback onCardReview;
  final VoidCallback onShareLive;
  final ValueChanged<CameraPtzDirection> onCameraPtzStart;
  final VoidCallback onCameraPtzStop;
  final VoidCallback onCameraLandscape;
  final ValueChanged<String> onFeature;
  final DeviceMessageTapCallback onMessageTap;

  /// 「每日精彩」点卡片进竖屏播放页：参数是当天全部精彩视频（按精彩度排序）与
  /// 起播下标（点卡片传那张卡的下标）。上层负责直播静音 / 播放页路由。
  final void Function(List<CameraEvent> highlights, int index) onPlayHighlights;

  /// 「每日精彩」旁的「更多」进视频列表页：参数是当天整份精彩视频（未截断），
  /// 列表页自己按录制时间倒序、纯列表一行一条铺开（2026-11-25 口径）。上层负责路由。
  final void Function(List<CameraEvent> highlights) onShowHighlightsList;
  final ValueChanged<String> onNotice;

  @override
  ConsumerState<DeviceDetailLayer> createState() => DeviceDetailLayerState();
}

class DeviceDetailLayerState extends ConsumerState<DeviceDetailLayer> {
  /// 带摄像头喂食器详情：播放器与「立即喂食」同卡后，视频区高度从 224 收一档，
  /// 给卡片底部那颗按钮让出空间（2026-11-16 用户口径）。
  static const double _feederPlayerStageHeight = 190;

  final Object _scopeKey = Object();
  final ScrollController _detailScrollController = ScrollController();

  /// 无摄像头喂食器详情页的底栏 tab：0 = 设备（摘要 + 喂食记录），1 = 喂食计划。
  ///
  /// 2026-11-12 用户口径（逐字）：「底下导航栏要做成页面切换呀，点击设备就是进入
  /// 设备页面，展示详情页里面的东西，点击喂食计划就是进入喂食计划页面」。
  int _noCameraFeederTab = 0;

  /// 已经为哪台喂食器拉过「今日吃播」事件（按 license 去重，重复 didUpdateWidget
  /// 不会重复发请求）。
  String _feederEventsRequestedFor = '';

  @override
  void initState() {
    super.initState();
    // 喂食器详情：进入时拉取摘要卡需要的三份真实数据——
    // 粮仓余量、当日喂食汇总、启用中的喂食计划（最近一次执行用于「下次喂食」）。
    // 已加载过的设备不重复请求；演示态无 license / deviceId 时对应控制器不发请求。
    if (widget.type == DeviceKind.feeder) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          ref
              .read(feederStorageStateProvider(widget.deviceLicense).notifier)
              .load(),
        );
        unawaited(
          ref
              .read(feedingSummaryStateProvider(widget.deviceLicense).notifier)
              .load(),
        );
        _ensureFeederPlanDataLoaded();
        // 「今日吃播」= 摄像头消息列表那份平台事件 + 云抓图（不是本地演示动态）。
        _ensureFeederEventsLoaded();
      });
    }
    // 饮水机详情：进入时拉取一次水位（已加载过的设备不重复请求；
    // 演示态无 license 时由控制器回退本地 Mock）。
    if (widget.type == DeviceKind.water) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          ref
              .read(waterLevelStateProvider(widget.deviceLicense).notifier)
              .load(),
        );
      });
    }
  }

  @override
  void didUpdateWidget(covariant DeviceDetailLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 设备清单可能晚于详情层就绪（喂食器详情先开、activeDevice 后解析）：
    // 一旦确认是带摄像头的喂食器，补拉当天的事件与计划 / 记录。计划 / 记录的
    // 加载放到本帧结束后，避免在 didUpdateWidget 的构建阶段同步改 provider 状态。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ensureFeederPlanDataLoaded();
    });
    _ensureFeederEventsLoaded();
  }

  /// 拉取时间轴计划行的数据源：今日喂食计划 + 当日喂食记录。
  ///
  /// 只有带摄像头能力的喂食器才展示计划行；无 license / deviceId 的预览态不发
  /// 请求。两个控制器各自的 `load()` 都是幂等的（只发第一次请求，刷新走
  /// `refresh()`），所以这里每次都补一次：计划 / 记录的状态按 `license` /
  /// 设备 ID 分档且是 `autoDispose`，一旦被回收重建（例如设备清单晚到时的
  /// 一帧没有监听），旧实现按 license / deviceId 去重就再也不会触发加载，
  /// provider 停在 `loading`，「今日吃播」的计划行要退出详情再进一次才出得来。
  void _ensureFeederPlanDataLoaded() {
    if (widget.type != DeviceKind.feeder) return;
    if (widget.cameraDevice?.cameraAbility != true) return;
    final license = widget.deviceLicense.trim();
    if (license.isEmpty) return;
    unawaited(
      ref.read(feederPlanRecordsStateProvider(license).notifier).load(),
    );
    final deviceId = widget.deviceId.trim();
    if (deviceId.isEmpty) return;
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
          .load(),
    );
  }

  /// 带摄像头喂食器详情整页下拉刷新：「今日吃播」时间轴、每日精彩、计划行、
  /// 播放器卡片摘要用的是同一批真实数据源，一次刷新全部重拉。
  ///
  /// 「今日吃播」= 当天平台事件（与摄像头消息列表同源，走 [refreshDay] 绕开
  /// 当天缓存）+ 今日计划 / 计划执行记录；播放器底栏的「今日出粮 / 今日进食」
  /// 分别来自今日喂食汇总与同一份事件。
  Future<void> _refreshFeederDetail() async {
    final license = widget.deviceLicense.trim();
    final deviceId = widget.deviceId.trim();
    final now = ref.read(appClockProvider)();
    final today = DateTime(now.year, now.month, now.day);
    final pending = <Future<void>>[];
    if (license.isNotEmpty) {
      pending
        ..add(ref.read(feedingSummaryStateProvider(license).notifier).refresh())
        ..add(
          ref.read(feederPlanRecordsStateProvider(license).notifier).refresh(),
        );
      if (widget.cameraDevice?.cameraAbility == true) {
        pending.add(
          ref
              .read(
                cameraEventsStateProvider((
                  license: license,
                  preview: null,
                )).notifier,
              )
              .refreshDay(today),
        );
      }
    }
    if (deviceId.isNotEmpty) {
      pending.add(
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
    await Future.wait(pending);
  }

  /// 带摄像头喂食器详情是否支持整页下拉刷新（「今日吃播」/ 每日精彩 / 计划行
  /// 用的是同一批真实数据源）；其它设备类型不套指示器、滚动物理也不变。
  bool get _feederPullRefreshEnabled =>
      widget.type == DeviceKind.feeder &&
      widget.cameraDevice?.cameraAbility == true;

  /// 带摄像头喂食器详情套一层整页下拉刷新（毛小球指示器，与首页 / 设备页 /
  /// 好物页同一份实现）；其它设备类型原样返回，不改变它们的滚动手感。
  Widget _wrapFeederPullToRefresh({
    required Widget child,
    required DeviceMessageCatalog messages,
  }) {
    if (!_feederPullRefreshEnabled) return child;
    return PrototypePullToRefresh(
      key: const ValueKey('feeder-detail-pull-refresh'),
      keyPrefix: 'feeder-detail-pull-refresh',
      indicatorTopInset: 8,
      messages: CommonMessageCatalog(messages.language),
      onRefresh: _refreshFeederDetail,
      child: child,
    );
  }

  /// 拉取「今日吃播」用的当天平台事件（与摄像头消息列表同源：
  /// `GET /furball_home/devices/events`，`withCover=true`）。
  ///
  /// 只有带摄像头能力的喂食器才发请求；无 license（预览/演示态）不发。
  void _ensureFeederEventsLoaded() {
    if (widget.type != DeviceKind.feeder) return;
    if (widget.cameraDevice?.cameraAbility != true) return;
    final license = widget.deviceLicense.trim();
    if (license.isEmpty || license == _feederEventsRequestedFor) return;
    _feederEventsRequestedFor = license;
    final now = ref.read(appClockProvider)();
    unawaited(
      ref
          .read(
            cameraEventsStateProvider((
              license: license,
              preview: null,
            )).notifier,
          )
          .loadDay(DateTime(now.year, now.month, now.day)),
    );
  }

  DeviceDetailUiKey get _uiKey => (scope: _scopeKey, type: widget.type);

  void _handleDetailAction(String label) {
    // 2026-11-12：无摄像头喂食器的底栏两格做成页内 tab 切换——「设备」回设备内容、
    // 「功能」切到功能页（立即喂食 / 喂食计划，不再打开覆盖式功能层）。
    if (widget.type == DeviceKind.feeder &&
        widget.cameraDevice?.cameraAbility != true) {
      if (label == '喂食器') {
        setState(() => _noCameraFeederTab = 0);
        return;
      }
      if (label == '功能') {
        setState(() => _noCameraFeederTab = 1);
        return;
      }
    }
    widget.onFeature(label);
  }

  /// 功能页的一行两张独立白卡：喂食 / 喂食计划。
  ///
  /// 2026-11-12 用户口径（逐字）：「一行两个卡片要是分开的呀」。
  Widget _buildFunctionCards(DeviceMessageCatalog messages) {
    return Row(
      children: [
        Expanded(
          child: _buildFunctionTile(
            key: const ValueKey('feeder-detail-feed-entry'),
            iconAsset: PetAssets.deviceFeedBowlIcon,
            // 2026-11-12 用户口径（逐字）：「喂食文案要是四个字：立即喂食」。
            label: messages.feedNowTitle,
            onTap: () => widget.onFeature('立即喂食'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildFunctionTile(
            key: const ValueKey('feeder-detail-plan-entry'),
            iconAsset: PetAssets.deviceFeedPlanIcon,
            label: messages.feederPlansTitle,
            onTap: () => widget.onFeature('喂食计划'),
          ),
        ),
      ],
    );
  }

  /// 功能页的单张入口卡：白底、圆角、描边，内部图标 + 文案居中。
  Widget _buildFunctionTile({
    required Key key,
    required String iconAsset,
    required String label,
    required VoidCallback onTap,
  }) {
    return DeviceTapTarget(
      key: key,
      onTap: onTap,
      semanticLabel: label,
      color: PetColors.onCoral,
      pressedColor: const Color(0xFFFFF5F0),
      borderRadius: 16,
      border: Border.all(color: const Color(0xFFE5E7EB)),
      child: SizedBox(
        height: 84,
        // 2026-11-12 用户口径（逐字）：「排列是上面是图标，下面是文案」。
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PetStickerIcon(iconAsset, size: 30),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.body,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 真实 WebRTC 实时播放器：摄像头详情与 cameraAbility=1 喂食器详情共用。
  ///
  /// [height] 是视频区高度（默认 224）；喂食器详情把播放器与「立即喂食」合成
  /// 同一张卡片后沿用这里传一档更矮的高度（见 [_feederPlayerStageHeight]）。
  Widget _buildCameraLivePlayer({double height = 224}) {
    return CameraLivePlayerVideo(
      playerIdFuture: widget.cameraLivePlayerIdFuture!,
      state: widget.cameraLiveState,
      error: widget.cameraLiveError,
      soundEnabled: widget.cameraLiveSoundEnabled,
      talkActive: widget.cameraTalkActive,
      controlsVisible: widget.cameraLiveControlsVisible,
      cameraQuality: widget.cameraQuality,
      cameraClarityMenuVisible: widget.cameraClarityMenuVisible,
      onToggleSound: widget.onCameraLiveToggleSound,
      onToggleControls: widget.onCameraLiveTap,
      onCameraClarityToggle: widget.onCameraClarityToggle,
      onCameraQualitySelected: widget.onCameraQualitySelected,
      onCameraLandscape: widget.onCameraLandscape,
      onRetry: widget.onCameraLiveRetry,
      height: height,
    );
  }

  /// 直播未建立前的占位视频区（静态实况图 + 加载态），与原有详情视频一致。
  Widget _buildDetailVideoPlaceholder({double height = 224}) {
    return _DeviceDetailVideo(
      type: widget.type,
      ready: widget.videoReady,
      controlsVisible: widget.videoControlsVisible,
      cameraQuality: widget.cameraQuality,
      cameraSoundEnabled: widget.cameraSoundEnabled,
      cameraClarityMenuVisible: widget.cameraClarityMenuVisible,
      onTap: widget.onVideoTap,
      onCameraClarityToggle: widget.onCameraClarityToggle,
      onCameraQualitySelected: widget.onCameraQualitySelected,
      onCameraSoundToggle: widget.onCameraSoundToggle,
      talkActive: widget.cameraTalkActive,
      onCameraLandscape: widget.onCameraLandscape,
      onFeature: widget.onFeature,
      messages: ref.read(deviceMessagesProvider),
      height: height,
    );
  }

  /// 带摄像头喂食器详情：播放器卡片（底部两列当日出粮 / 进食摘要）。
  ///
  /// 2026-11-16 用户口径：播放器与喂食入口同卡时把视频区从 224 收到
  /// [_feederPlayerStageHeight]；第三轮反馈把「立即喂食」改成底栏中间的突起圆钮
  /// 后，卡片底栏只留摘要，不再放按钮。
  ///
  /// 同日参考图口径（本轮）：① 播放器自己要有 **4 个圆角**——此前只有卡片顶部
  /// 两角随卡片裁圆，视频下缘是直角；② 底栏从一行连排文字改成两列
  /// 「指标名 + 大号数字 + 单位」，两列中间一条发丝分隔线（见
  /// [_buildFeederPlayerStat]）；③ 视频区底缘压一层很轻的投影，让它与白色底栏
  /// 之间有一点层级（[PetShadows.feederPlayerStageShadow]）。
  Widget _buildFeederPlayerCard(
    Widget stage,
    DeviceMessageCatalog messages,
    int? todayFeedCount,
    int? todayIntakeCount,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s4),
      child: Container(
        key: const ValueKey('feeder-player-card'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: PetColors.surface,
          border: Border.all(color: PetColors.surfaceBorder),
          borderRadius: BorderRadius.circular(PetRadius.card),
          boxShadow: PetShadows.deviceCardShell,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 2026-11-16（本轮）：播放器自己再裁一次 4 个圆角。卡片只负责外轮廓，
            // 视频区下缘此前贴着底栏、是直角；参考图里视频四角都是圆的，白色底栏
            // 从下缘两个圆角下露出来。
            //
            // 同一轮加一层**底缘投影**（用户口径：「播放器的底部边框增加一下阴影
            // 效果有一点就可以了」）：影子画在视频背后、贴着同样的圆角，左右与上方
            // 都被卡片裁掉，实际可见的只有落在白底栏上的那一小条。
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(PetRadius.card),
                boxShadow: PetShadows.feederPlayerStageShadow,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(PetRadius.card),
                child: stage,
              ),
            ),
            // 2026-11-16（第三轮反馈）：「立即喂食……在底部 bar 突出一块」——
            // 喂食入口移到底栏中间那枚突起圆钮（见 `DeviceDetailMenu` 的
            // raisedAction），卡片底栏只保留一行当日摘要，不再放按钮。
            // 2026-11-16 用户口径：「在播放器卡片上增加一个三角号，点击后可以
            // 进入喂食记录界面」——整条摘要行可点；同日再改「今日进食右边的 >
            // 三角标去掉」，行尾箭头已下线，入口只剩整行点击。
            DeviceTapTarget(
              onTap: () => widget.onFeature('喂食记录'),
              semanticLabel: messages.feederRecordsTitle,
              borderRadius: PetRadius.card,
              pressedColor: PetColors.peach,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  PetSpacing.s4,
                  PetSpacing.s4,
                  PetSpacing.s4,
                  PetSpacing.s4,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildFeederPlayerStat(
                        label: messages.feedTodayPortionsLabel,
                        value: messages.feedTodayCountValue(todayFeedCount),
                        unit: messages.feedTodayPortionsUnit(todayFeedCount),
                      ),
                    ),
                    const SizedBox(width: PetSpacing.s2),
                    // 参考图里两列指标之间的那一条浅灰竖线：只到字高的高度，
                    // 不贯穿整条底栏。
                    Container(
                      width: 1,
                      height: PetSpacing.s3,
                      color: PetColors.surfaceBorder,
                    ),
                    const SizedBox(width: PetSpacing.s2),
                    Expanded(
                      child: _buildFeederPlayerStat(
                        label: messages.feedTodayIntakeLabel,
                        value: messages.feedTodayCountValue(todayIntakeCount),
                        unit: messages.feedTodayIntakeUnit(todayIntakeCount),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 播放器底栏的单列指标：`指标名` + `大号数字` + `单位`，整列居中。
  ///
  /// 三段写成**同一段富文本**而不是 Row：字号不同时 Row 只能对齐盒子中线，数字
  /// 会跟指标名错位；富文本天然共用一条基线，与参考图的「今日出粮 1 份」一致。
  /// 指标名 / 单位取 [PetType.label]（14 / w600 次级色），数字取
  /// [PetType.section]（20 / w800 主文字色），字号对比与参考图实测一致。
  Widget _buildFeederPlayerStat({
    required String label,
    required String value,
    required String unit,
  }) {
    const labelStyle = TextStyle(
      color: PetColors.textNeutral,
      fontSize: PetTextSize.label,
      height: PetTextHeight.title,
      fontWeight: PetTextWeight.medium,
    );
    const valueStyle = TextStyle(
      color: PetColors.text,
      fontSize: PetTextSize.section,
      height: PetTextHeight.single,
      fontWeight: PetTextWeight.heavy,
    );
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: label, style: labelStyle),
          const TextSpan(text: ' ', style: labelStyle),
          TextSpan(text: value, style: valueStyle),
          const TextSpan(text: ' ', style: labelStyle),
          TextSpan(text: unit, style: labelStyle),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      textScaler: deviceTextScaler,
    );
  }

  @override
  void dispose() {
    _detailScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    final language = messages.language;
    final feederState = ref.watch(feederUiStateProvider);
    final litterState = ref.watch(litterUiStateProvider);
    final detailUi = ref.watch(devicesDetailUiStateProvider(_uiKey));
    // 播放器卡片底栏的「今日出粮 N 份」：与喂食记录 / 摘要同一份数据
    //（立即喂食关层后由 `DevicesPage._closeFeature` 刷新）。
    final feederTodayCount = widget.type == DeviceKind.feeder
        ? ref
              .watch(feedingSummaryStateProvider(widget.deviceLicense))
              .summary
              ?.todayCount
        : null;
    // 「今日吃播」数据源（2026-11-12 用户口径）：带摄像头能力的喂食器取
    // **摄像头消息列表同一份**平台事件 + 云抓图，只是沿用现在这块吃播 UI；
    // 无摄像头能力 / 预览态仍用本地演示动态。
    final feederEventsEnabled =
        widget.type == DeviceKind.feeder &&
        widget.cameraDevice?.cameraAbility == true &&
        widget.deviceLicense.trim().isNotEmpty;
    final now = ref.watch(appClockProvider)();
    final todayLocal = _localDayOf(now);
    final feederEventsState = feederEventsEnabled
        ? ref.watch(
            cameraEventsStateProvider((
              license: widget.deviceLicense.trim(),
              preview: null,
            )),
          )
        : null;
    // 时间轴计划行：今日启用的喂食计划 + 当日计划执行记录。计划来源与「喂食计划」
    // 页同一个 provider（按 deviceId 分档），计划改动会同步反映到计划行；执行记录
    // 走本页专用的 `feederPlanRecordsStateProvider`（固定只取 kind=PLAN，避免
    // 记录页切到「手动」筛选后把计划行误判成未执行）。
    final feederSchedulesState =
        feederEventsEnabled && widget.deviceId.trim().isNotEmpty
        ? ref.watch(
            deviceSchedulesStateProvider(
              DeviceScheduleQuery(
                deviceId: widget.deviceId.trim(),
                kind: DeviceScheduleKind.feeding,
              ),
            ),
          )
        : null;
    final feederRecordsState = feederEventsEnabled
        ? ref.watch(feederPlanRecordsStateProvider(widget.deviceLicense.trim()))
        : null;
    // 刷新（下拉 / 计划页关闭后同步）期间 phase 会回到 loading：只要不是「没有
    // 数据源」，就继续用手里这份计划渲染，计划行不会先整列消失再冒出来；失败态
    // 保留已加载的计划也是同一口径。
    final feederPlanEntries =
        feederEventsEnabled &&
            feederSchedulesState != null &&
            feederSchedulesState.phase != DeviceSchedulesPhase.unavailable
        ? buildFeederPlanTimelineEntries(
            schedules: feederSchedulesState.schedules,
            records: feederRecordsState?.records ?? const <FeedingRecord>[],
            recordsReady: feederRecordsState?.loaded ?? false,
            now: now,
          )
        : const <FeederPlanTimelineEntry>[];
    // 只有「全部」Tab 展示计划行；喂食器当前也只有这一格，后续若加筛选 Tab，
    // 计划不该混进进食 / 出粮分类里。
    final visiblePlanEntries = detailUi.selectedTab == 0
        ? feederPlanEntries
        : const <FeederPlanTimelineEntry>[];
    final feederEventsReady =
        feederEventsState != null &&
        feederEventsState.loadedDay != null &&
        _sameLocalDay(feederEventsState.loadedDay!, todayLocal);
    final feederEventList = feederEventsEnabled && feederEventsReady
        ? (feederEventsState.events ?? const <CameraEvent>[])
        : const <CameraEvent>[];
    final feederEventMessages = <CameraFeedMessage>[
      for (final event in feederEventList)
        _feederMessageFromEvent(
          event,
          fallbackTitle: ref.watch(cameraMessagesProvider).defaultEventTitle,
        ),
    ];
    // 今日进食：今日吃播里的真实摄像头事件数（事件未就绪时留占位，不把 0 当成
    // 「今天没吃」）。
    final feederTodayIntake = feederEventsEnabled && feederEventsReady
        ? feederEventMessages.length
        : null;
    // 每日精彩：今天带云回看视频的事件（挑选 / 排序口径见 [_rankDailyHighlights]）。
    // 2026-11-17 用户口径（逐字）：「然后每日精彩组件，只保留最新生成的最后一个」
    // ——区块只出**最新生成**的那条云回看视频（按事件录制时间 `startUtc` 取最新），
    // 不再横滑展示前几条；「更多」仍进竖屏播放页，可上下滑动看当天整份列表。
    // 与「今日吃播」同一份平台事件，不额外发请求。
    //
    // 用户口径（2026-11-16）：「回看接口没有数据返回也要有每日精彩的组件显示，
    // 只不过没有视频而已」——接口加载中 / 空结果 / 失败时区块都保留，内容区由
    // `FeederDailyHighlights` 自己的占位卡说明状态。
    final feederHighlightVideos = feederEventsEnabled && feederEventsReady
        ? _rankDailyHighlights(
            feederEventsState.events ?? const <CameraEvent>[],
          )
        : const <CameraEvent>[];
    final feederDailyHighlights = feederHighlightVideos.isEmpty
        ? const <CameraEvent>[]
        : <CameraEvent>[_latestDailyHighlight(feederHighlightVideos)];
    final feederHighlightsLoading =
        feederEventsEnabled &&
        (!feederEventsReady || feederEventsState.eventsLoading);
    final feederHighlightsFailure = feederEventsEnabled && feederEventsReady
        ? feederEventsState.eventsFailure
        : null;
    final sourceMessages = widget.type == DeviceKind.feeder
        ? (feederEventsEnabled
              ? feederEventMessages
              : <CameraFeedMessage>[
                  for (final item in feederState.events)
                    (
                      time: item.time,
                      title: item.title,
                      detail: item.detail,
                      avatar: item.avatar,
                      imageUrl: null,
                      videoUrl: null,
                    ),
                ])
        : widget.type.detailMessagesFor(language);
    final visibleMessages = detailUi.selectedTab == 0
        ? sourceMessages
        : [sourceMessages[math.min(detailUi.selectedTab - 1, 2)]];
    // 「今日吃播」行与平台事件一一对应（同一份列表顺序），随筛选 Tab 一起截取，
    // 供点击行时直接拿到真实事件（时间 / 抓图 / 云视频 / AI 分析）。
    final sourceEvents = feederEventsEnabled ? feederEventList : null;
    final visibleMessageEvents = sourceEvents == null
        ? null
        : detailUi.selectedTab == 0
        ? sourceEvents
        : <CameraEvent>[sourceEvents[math.min(detailUi.selectedTab - 1, 2)]];
    final safeTop = math.max(MediaQuery.paddingOf(context).top, 24.0);
    // 带摄像头能力的喂食器（`cameraAbility=1`）：底部动作栏最左侧多一格「回看」，
    // 点开就是摄像头设备那份卡回看页（见 `DevicesPage._openFeature` 的「回看」分支）。
    // 无摄像头的喂食器与其它设备类型不出现这一格。
    final feederShowsPlayback =
        widget.type == DeviceKind.feeder &&
        widget.cameraDevice?.cameraAbility == true;
    // 2026-11-12 用户口径（逐字）：「删除无摄像头喂食器详情页的今日吃播模块，改为
    // 一个喂食记录模块，底部导航栏的喂食记录就不要了」——无摄像头喂食器的记录
    // 直接常驻在详情页内容区，底栏只保留「喂食器 / 喂食计划」。
    final isNoCameraFeeder =
        widget.type == DeviceKind.feeder &&
        widget.cameraDevice?.cameraAbility != true;
    // 2026-11-12 用户口径（逐字）：「立即喂食改为设备，然后所有东西都在设备页面，
    // 然后立即喂食按钮放在顶部的两个圆形中间」——无摄像头喂食器底栏第一格从
    // 「立即喂食」改成「设备」（立即喂食移进顶部两圆中间那枚圆按钮），
    // 「喂食记录」已常驻页面内容、不再占格。
    //
    // 2026-11-12 用户口径（逐字）：「喂食按钮不要放在喂食器页面，而是底部菜单栏增加
    // 第三个功能，然后功能里面有个喂食按钮」——无摄像头喂食器底栏：设备 / 功能
    // （功能页里即立即喂食，含喂食按钮）。
    //
    // 2026-11-12 用户口径（逐字）：「把底部bar的立即喂食抽离出来，抽成一个方便用户
    // 点击使用，一眼就能看到的按钮，方便用户在默认的详情界面可以直接点击立即投喂」
    // ——带摄像头能力的喂食器同样不再让「立即喂食」占底栏一格。
    //
    // 2026-11-16 用户口径（逐字）：「这个界面的喂食按钮不要悬空了，放到摄像器的
    // 播放卡片下面新增一个喂食的按钮 点击后进行喂食」——先移到播放卡片底部；
    // 同日第三轮再改：「把立即喂食，用…核销按钮这样的效果，在底部 bar 突出一块」，
    // 最终入口是底栏中间的突起圆钮（`DeviceDetailMenu.raisedActionLabel`）。
    //
    // 同日第四轮：「再去掉喂食记录的底部 bar，这样立即喂食左右两边就协调了」——
    // 带摄像头喂食器底栏只剩 回看 / 立即喂食（圆钮）/ 喂食计划；喂食记录
    // 改由播放器卡片摘要行右侧的入口进入（见 `_buildFeederPlayerCard`）。
    final isFeeder = widget.type == DeviceKind.feeder;
    final baseActions = isNoCameraFeeder
        ? const <String>['喂食器', '功能']
        : <String>[
            for (final action in widget.type.detailActions)
              // 2026-11-16 用户口径：「再去掉喂食记录的底部 bar，这样立即喂食
              // 左右两边就协调了」——带摄像头喂食器底栏只剩「回看 / 喂食计划」
              // 两格，中间突起圆钮正好居中；喂食记录改从播放器卡片的入口进入。
              if (action != '立即喂食' && action != '喂食记录') action,
          ];
    final detailActions = feederShowsPlayback
        ? <String>['回看', ...baseActions]
        : baseActions;
    final hasDetailMenu = detailActions.isNotEmpty;
    final detailContentBottom = hasDetailMenu ? 82.0 : 0.0;
    final cameraStage = widget.type == DeviceKind.camera
        ? widget.cameraLiveActive
              ? _buildCameraLivePlayer()
              : _buildDetailVideoPlaceholder()
        : null;
    // 服务端标记 cameraAbility=1 的喂食器：详情顶部展示摄像头实时播放器，
    // 开流方式与摄像头设备一致；无摄像头能力的喂食器不展示视频区。
    final feederLiveStage =
        widget.type == DeviceKind.feeder &&
            widget.cameraDevice?.cameraAbility == true
        ? widget.cameraLiveActive
              ? _buildCameraLivePlayer(height: _feederPlayerStageHeight)
              : _buildDetailVideoPlaceholder(height: _feederPlayerStageHeight)
        : null;
    return Stack(
      children: [
        const Positioned.fill(child: PetAppBackground()),
        if (cameraStage != null)
          Positioned(
            top: safeTop + PetSizes.pageHeaderHeight,
            right: 0,
            bottom: 0,
            left: 0,
            child: CameraLivePage(
              stage: cameraStage,
              cameraDevice: widget.cameraDevice,
              talkActive: widget.cameraTalkActive,
              onTalkToggle: widget.onCameraTalkToggle,
              onCardReview: widget.onCardReview,
              onMessagesTap: widget.onCameraMessages,
              onShareLive: widget.onShareLive,
              onPtzStart: widget.onCameraPtzStart,
              onPtzStop: widget.onCameraPtzStop,
              onQualitySelected: widget.onCameraQualitySelected,
              cameraQuality: widget.cameraQuality,
              onNotice: widget.onNotice,
            ),
          )
        else if (isNoCameraFeeder)
          Positioned(
            top: safeTop + PetSizes.pageHeaderHeight,
            right: 0,
            bottom: detailContentBottom,
            left: 0,
            // 底栏三格 = 页内三个 tab：设备（摘要 + 喂食记录）/ 喂食计划 / 功能
            //（立即喂食，含喂食按钮）。
            child: _noCameraFeederTab == 1
                ? ListView(
                    key: const ValueKey('feeder-detail-tab-functions-scroll'),
                    // 2026-11-17 吸底适配复核：这一列已抬到底栏（82dp）之上，
                    // 底部安全区由底栏自己让，列表再补一次会多出一条空带。
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
                    children: [
                      // 2026-11-12 用户口径（逐字）：「一行两个卡片要是分开的呀」——
                      // 一行两张独立白卡：喂食 / 喂食计划。
                      _buildFunctionCards(messages),
                    ],
                  )
                : ListView(
                    key: const ValueKey('feeder-detail-device-scroll'),
                    padding: const EdgeInsets.only(bottom: 8),
                    children: [
                      _DeviceDetailSummary(
                        type: widget.type,
                        deviceLicense: widget.deviceLicense,
                        deviceId: widget.deviceId,
                        feederRoundedOnly: true,
                      ),
                      // 2026-11-12：记录模块嵌入为 shrinkWrap 列表，滚动交给本页。
                      FeederFeatureContent(
                        key: const ValueKey('feeder-detail-tab-device'),
                        kind: DeviceFeatureKind.feedingRecord,
                        embedded: true,
                        safeBottom: 0,
                        onClose: widget.onBack,
                        onNotice: widget.onNotice,
                        onUnbound: () async => false,
                        device: widget.cameraDevice,
                      ),
                    ],
                  ),
          )
        else
          Positioned(
            top: safeTop + PetSizes.pageHeaderHeight,
            right: 0,
            bottom: detailContentBottom,
            left: 0,
            child: _wrapFeederPullToRefresh(
              messages: messages,
              child: ListView(
                key: const ValueKey('devices-detail-scroll'),
                controller: _detailScrollController,
                // 带摄像头喂食器：内容再短也要能下拉出毛小球指示器（与设备页
                // 列表同一档物理：Clamping 让出 overscroll 通知，不走安卓拉伸
                // 过冲）。其它设备类型保持原物理不变。
                physics: _feederPullRefreshEnabled
                    ? const AlwaysScrollableScrollPhysics(
                        parent: ClampingScrollPhysics(),
                      )
                    : null,
                padding: EdgeInsets.only(
                  // 2026-11-25 用户口径（逐字）：「这个喂食器详情页下拉加载的
                  // 毛小球的加载模块离下面的视频卡片距离有点近，参考毛球小屋的
                  // 下拉加载」。毛球小屋（首页）首项上方有 7dp 列表顶距，下拉时
                  // 毛球底边与首卡顶边还能留出 6dp；本页原来是 0（视频卡片直接
                  // 顶着页头），指示器窗口的底边就压在卡片顶边上，毛球看着是
                  // 贴住的。这里补同档留白（取尺度表 `PetSpacing.s2` = 8dp，与
                  // 首页的 7dp 差 1dp 不可感）：毛球 ↔ 首卡的距离回到与毛球小屋
                  // 同一档（首页同样不传 `contentTopInset`，此处保持一致，否则
                  // 这段留白会被指示器补偿掉）。
                  // 只对套了整页下拉刷新的带摄像头喂食器生效；其它设备类型顶距
                  // 仍为 0，版式不变。
                  top: _feederPullRefreshEnabled ? PetSpacing.s2 : 0,
                  // 2026-11-16：悬浮圆钮的 96dp 底部预留早已下线；带摄像头喂食器的
                  // 底栏中间圆钮向上突出一截，内容区底部再补 24dp，最后一条消息滚动
                  // 到底时不被圆钮压住。
                  bottom: widget.type == DeviceKind.collar
                      ? 28
                      : hasDetailMenu
                      ? (feederShowsPlayback ? 46 : 22)
                      : 22 + MediaQuery.paddingOf(context).bottom,
                ),
                children: widget.type == DeviceKind.collar
                    ? [
                        CollarDetailMapCard(
                          petId: widget.petId,
                          deviceId: widget.deviceId,
                          license: widget.deviceLicense,
                          onTap: () => widget.onFeature('地图'),
                        ),
                        CollarActivityCard(
                          petId: widget.petId,
                          license: widget.deviceLicense,
                        ),
                      ]
                    : [
                        // 2026-11-16 用户口径（逐字）：「这个立即喂食和播放器是一个卡片
                        // 组件，可以把播放器的高度稍微缩小一些，然后给立即喂食让出一些
                        // 空间」——播放器与「立即喂食」合成同一张卡（见
                        // `_buildFeederPlayerCard`）。
                        if (isFeeder && feederLiveStage != null)
                          _buildFeederPlayerCard(
                            feederLiveStage,
                            messages,
                            feederTodayCount,
                            feederTodayIntake,
                          ),
                        if (widget.type != DeviceKind.water &&
                            widget.type != DeviceKind.feeder)
                          _DeviceDetailVideo(
                            type: widget.type,
                            ready: widget.videoReady,
                            controlsVisible: widget.videoControlsVisible,
                            cameraQuality: widget.cameraQuality,
                            cameraSoundEnabled: widget.cameraSoundEnabled,
                            cameraClarityMenuVisible:
                                widget.cameraClarityMenuVisible,
                            onTap: widget.onVideoTap,
                            onCameraClarityToggle: widget.onCameraClarityToggle,
                            onCameraQualitySelected:
                                widget.onCameraQualitySelected,
                            onCameraSoundToggle: widget.onCameraSoundToggle,
                            talkActive: widget.cameraTalkActive,
                            onCameraLandscape: widget.onCameraLandscape,
                            onFeature: widget.onFeature,
                            messages: messages,
                          ),
                        // 2026-11-16：播放器与下方「今日吃播」之间保留 16dp 呼吸。
                        if (isFeeder) const SizedBox(height: PetSpacing.s4),
                        // 2026-11-16 用户口径：播放器卡片下面新增「每日精彩」——
                        // 2026-11-17 起区块只展示「最新生成」的 1 段云回看视频；
                        // 点卡片进竖屏播放页；「更多」进「每日精彩」视频列表页
                        // （2026-11-25 起纯列表排列：一行一条、按时间倒序）；
                        // 接口没有数据时区块照常显示
                        //（内容区是空态占位）。
                        if (isFeeder && feederEventsEnabled) ...[
                          FeederDailyHighlights(
                            key: const ValueKey('feeder-daily-highlights'),
                            highlights: feederDailyHighlights,
                            messages: messages,
                            loading: feederHighlightsLoading,
                            failed: feederHighlightsFailure != null,
                            onRetry: () => unawaited(
                              ref
                                  .read(
                                    cameraEventsStateProvider((
                                      license: widget.deviceLicense.trim(),
                                      preview: null,
                                    )).notifier,
                                  )
                                  .loadDay(todayLocal),
                            ),
                            // 2026-11-25 用户反馈（逐字）：「为啥现在点击每日精彩
                            // 无法进入一个列表页面呢」——原先加载中 / 加载失败时
                            // 「更多」只弹一句状态提示、不跳页，用户读起来就是
                            // 「点了没反应」。现在**总是进列表页**：页面自己有空态
                            // （今天还没有精彩视频），失败时也能看到列表骨架与返回。
                            onMore: () => widget.onShowHighlightsList(
                              feederHighlightVideos,
                            ),
                            onPlay: (event) => widget.onPlayHighlights(
                              feederHighlightVideos,
                              math.max(0, feederHighlightVideos.indexOf(event)),
                            ),
                          ),
                          const SizedBox(height: PetSpacing.s4),
                        ],
                        _DeviceDetailSummary(
                          type: widget.type,
                          deviceLicense: widget.deviceLicense,
                          deviceId: widget.deviceId,
                        ),
                        DeviceMessagesSection(
                          type: widget.type,
                          sectionTitle: widget.type.detailSectionLabel(
                            language,
                          ),
                          tabLabels: widget.type.detailTabLabels(language),
                          selectedTab: detailUi.selectedTab,
                          visibleMessages: visibleMessages,
                          planEntries: visiblePlanEntries,
                          messageEvents: visibleMessageEvents,
                          onTabSelected: (index) {
                            // 详情 tab 切换（04-A §15 `tab_switch`）。
                            ref
                                .read(analyticsClientProvider)
                                .track(
                                  AnalyticsEventKey.tabSwitch2,
                                  etype: AnalyticsEtype.click,
                                  pageId: AnalyticsPageId.deviceDetail,
                                  flowId: AnalyticsFlowId.deviceManage,
                                  params: <String, Object?>{
                                    'deviceType': widget.type.name,
                                    'tab': index,
                                  },
                                );
                            ref
                                .read(
                                  devicesDetailUiStateProvider(_uiKey).notifier,
                                )
                                .selectTab(index);
                          },
                          onMessageTap:
                              widget.type == DeviceKind.feeder ||
                                  widget.type == DeviceKind.litter
                              ? widget.onMessageTap
                              : null,
                          // 今日吃播的真实事件：所有行都能点进详情，加载中 / 失败 /
                          // 当天没吃播都有独立状态（与摄像头消息列表同一份数据）。
                          allMessagesTappable: feederEventsEnabled,
                          loading:
                              feederEventsEnabled &&
                              (!feederEventsReady ||
                                  feederEventsState.eventsLoading),
                          errorCopy:
                              feederEventsEnabled &&
                                  feederEventsReady &&
                                  feederEventsState.eventsFailure != null &&
                                  // 2026-11-25 用户口径（逐字）：「从我手机现在的
                                  // 截图看，还是有那个设备状态无法同步的提示那一
                                  // 行」——详情页「今日吃播」这块的失败行原来会把
                                  // 服务端 `DEVICE_DEPENDENCY_FAILED` 原样渲染成
                                  // 「设备状态暂时无法同步，请稍后重试」。该码属于
                                  // 「服务端依赖暂时不可用」，按空态兜底即可，不
                                  // 再出这一行。
                                  feederEventsState.eventsFailure!.serverCode !=
                                      'DEVICE_DEPENDENCY_FAILED'
                              ? messages.presentFailure(
                                  feederEventsState.eventsFailure!,
                                )
                              : null,
                          onRetry: feederEventsEnabled
                              ? () => unawaited(
                                  ref
                                      .read(
                                        cameraEventsStateProvider((
                                          license: widget.deviceLicense.trim(),
                                          preview: null,
                                        )).notifier,
                                      )
                                      .loadDay(todayLocal),
                                )
                              : null,
                          emptyCopy: feederEventsEnabled
                              ? messages.feedEmptyTitle
                              : null,
                          messages: messages,
                        ),
                      ],
              ),
            ),
          ),
        Positioned(
          top: safeTop,
          right: 0,
          left: 0,
          child: Container(
            key: const ValueKey('devices-detail-header'),
            height: PetSizes.pageHeaderHeight,
            padding: devicePageHeaderPadding(context),
            child: Row(
              children: [
                DevicePrototypeBackButton(onTap: widget.onBack),
                Expanded(
                  child: Text(
                    switch (widget.type) {
                      DeviceKind.feeder => feederState.deviceName,
                      DeviceKind.litter => litterState.deviceName,
                      DeviceKind.camera => widget.cameraDeviceName,
                      _ => widget.type.displayName(language),
                    },
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      // 2026-11-12 用户口径（逐字）：「设备的标题名称没改，就是设备详情
                      // 页顶部」——与设备设置页标题同档 20 / 1.3。
                      fontSize: PetTextSize.pageTitle,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ),
                SizedBox.square(
                  key: const ValueKey('devices-detail-settings'),
                  dimension: 42,
                  child: DeviceTapTarget(
                    onTap: widget.onSettings,
                    semanticLabel: messages.deviceSettingsSemantics(
                      switch (widget.type) {
                        DeviceKind.feeder => feederState.deviceName,
                        DeviceKind.litter => litterState.deviceName,
                        DeviceKind.camera => widget.cameraDeviceName,
                        _ => widget.type.displayName(language),
                      },
                    ),
                    borderRadius: 12,
                    pressedColor: const Color(0xFFF3F4F6),
                    // 2026-11-09 用户口径（逐字）：「点击进入的详情页的右上角的设置
                    // 按钮怎么没有使用跟我的页面右上角的一样的设置」——原先只有摄像头
                    // 详情是成品 3D 齿轮，喂食器 / 猫砂盆 / 项圈 / 饮水机仍是**线框**
                    // `SettingsPainter`（21dp），和「我的」页右上角那张 `settingsGear`
                    // 贴纸不是一套。现在所有设备详情统一用「我的」页同一份素材
                    // `PetAssets.settingsGear`，尺寸仍取本页图标档 **30dp**（与消息 /
                    // 回看同档、触控区 42dp 不变）。摄像头专用那张 `cameraSettingsGear`
                    // 一并下线，素材与常量保留以便随时回退。
                    child: Center(
                      child: Image.asset(
                        PetAssets.settingsGear,
                        width: 30,
                        height: 30,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (hasDetailMenu)
          Positioned(
            right: 0,
            bottom: 0,
            left: 0,
            child: DeviceDetailMenu(
              // 菜单的图标映射 / ValueKey / 回传值都按中文字面值匹配（见
              // `devices_detail_menu.dart` 的 `_DetailMenuIconPainter`），因此
              // `labels` / `onSelected` 仍传中文值；展示文案单独走 displayLabels。
              labels: detailActions,
              displayLabels: <String>[
                for (final label in detailActions)
                  // 2026-11-16 用户口径（本轮）：「底部 bar 的精彩回看改名字叫回看」——
                  // 展示名回到 `回看`（回传值本来就是 `回看`，图标映射 / 卡回看路由
                  // 不变）。
                  deviceActionLabel(label, language),
              ],
              selectedLabel: isNoCameraFeeder
                  ? (_noCameraFeederTab == 1 ? '功能' : '喂食器')
                  : null,
              // 2026-11-12 用户口径（逐字）：「功能图标怎么那么大呀」——无摄像头
              // 喂食器底栏的「功能」位图从 34 收到 28（其它底栏仍用默认 34）。
              flatGlyphSize: isNoCameraFeeder ? 28 : 34,
              // 2026-11-16 用户口径（逐字）：「把立即喂食，用如图所示的核销按钮
              // 这样的效果，在底部 bar 突出一块，用作立即喂食的按钮」——只有带
              // 摄像头能力的喂食器（3 格底栏）出现中间突起圆钮。
              raisedActionLabel: feederShowsPlayback ? '立即喂食' : null,
              raisedActionDisplayLabel: feederShowsPlayback
                  ? messages.feedNowTitle
                  : null,
              onSelected: _handleDetailAction,
            ),
          ),
      ],
    );
  }
}

class _DeviceDetailVideo extends StatelessWidget {
  const _DeviceDetailVideo({
    required this.type,
    required this.ready,
    required this.controlsVisible,
    required this.cameraQuality,
    required this.cameraSoundEnabled,
    required this.cameraClarityMenuVisible,
    required this.onTap,
    required this.onCameraClarityToggle,
    required this.onCameraQualitySelected,
    required this.onCameraSoundToggle,
    required this.onCameraLandscape,
    required this.talkActive,
    required this.onFeature,
    required this.messages,
    this.height = 224,
  });

  final DeviceKind type;
  final bool ready;
  final bool controlsVisible;
  final CameraQuality cameraQuality;
  final bool cameraSoundEnabled;
  final bool cameraClarityMenuVisible;
  final VoidCallback onTap;
  final VoidCallback onCameraClarityToggle;
  final ValueChanged<CameraQuality> onCameraQualitySelected;
  final VoidCallback onCameraSoundToggle;
  final VoidCallback onCameraLandscape;
  final bool talkActive;
  final ValueChanged<String> onFeature;
  final DeviceMessageCatalog messages;

  /// 视频区高度（默认 224；喂食器详情与「立即喂食」同卡后收一档）。
  final double height;

  @override
  Widget build(BuildContext context) {
    final hasLiveControls =
        type == DeviceKind.camera ||
        type == DeviceKind.feeder ||
        type == DeviceKind.litter;
    return Semantics(
      button: ready,
      label: ready ? '显示实时画面控制' : '毛小球正在加载画面',
      expanded: controlsVisible,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          key: const ValueKey('devices-detail-video'),
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 2026-11-11 用户口径（逐字）：「播放视频画面的背景是一张卡通图片，
              // 应该就是黑色的呀」——视频区在未出流时不再铺静态实况图（那枚卡通
              // 萨摩耶），改成播放器黑底；画面到达后由上层播放器 / 实时图层覆盖。
              const ColoredBox(color: Color(0xFF111827)),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x120F172A),
                      Color(0x00291F1B),
                      Color(0x260F172A),
                    ],
                    stops: [0, 0.38, 1],
                  ),
                ),
              ),
              _DeviceVideoLoaderTransition(ready: ready),
              if (talkActive)
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 60,
                  child: IgnorePointer(
                    child: Center(child: CameraTalkingBadge()),
                  ),
                ),
              AnimatedPositioned(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                right: 18,
                bottom: controlsVisible ? 14 : 6,
                left: 18,
                child: IgnorePointer(
                  ignoring: !controlsVisible,
                  child: AnimatedOpacity(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    opacity: controlsVisible ? 1 : 0,
                    child: Row(
                      children: [
                        Expanded(
                          child: DeviceVideoControl(
                            key: const ValueKey('camera-control-quality'),
                            index: 0,
                            label: type == DeviceKind.camera
                                ? messages.clarityControlLabel
                                : hasLiveControls
                                ? cameraQuality.displayLabel(messages.language)
                                : messages.clarityControlLabel,
                            onTap: hasLiveControls
                                ? onCameraClarityToggle
                                : () => onFeature('切换清晰度'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DeviceVideoControl(
                            key: const ValueKey('camera-control-sound'),
                            index: 1,
                            label: type == DeviceKind.camera
                                ? messages.soundControlLabel
                                : hasLiveControls
                                ? cameraSoundEnabled
                                      ? messages.soundOnControlLabel
                                      : messages.soundOffControlLabel
                                : messages.soundControlLabel,
                            active: hasLiveControls && cameraSoundEnabled,
                            activeColor: Colors.white,
                            soundEnabled: cameraSoundEnabled,
                            onTap: hasLiveControls
                                ? onCameraSoundToggle
                                : () => onFeature('切换声音'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DeviceVideoControl(
                            key: const ValueKey('camera-control-landscape'),
                            index: 2,
                            label: messages.landscapeControlLabel,
                            onTap: hasLiveControls
                                ? onCameraLandscape
                                : () => onFeature('横屏查看'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (hasLiveControls && cameraClarityMenuVisible)
                Positioned(
                  key: const ValueKey('camera-clarity-menu'),
                  left: 18,
                  bottom: 68,
                  child: CameraQualityMenu(
                    quality: cameraQuality,
                    onSelected: onCameraQualitySelected,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 内嵌在摄像机详情页视频区的实时播放器。
///
/// 承载原生 `WebRtcLiveView`，底部只保留实时声音控制，
/// 播放状态由设备页统一持有。

class _DeviceDetailSummary extends StatelessWidget {
  const _DeviceDetailSummary({
    required this.type,
    required this.deviceLicense,
    required this.deviceId,
    this.feederRoundedOnly = false,
  });

  final DeviceKind type;
  final String deviceLicense;
  final String deviceId;

  /// 无摄像头喂食器详情页：顶部只留三枚圆（余量 / 今日喂食 / 下次喂食），
  /// 不带白色卡片背景；带摄像头能力的喂食器不再挂摘要卡（2026-11-16 起智能喂食
  /// 状态卡也整块下线，顶部信息带为空）。
  final bool feederRoundedOnly;

  @override
  Widget build(BuildContext context) {
    return switch (type) {
      DeviceKind.camera => const SizedBox.shrink(),
      // 2026-11-12 用户口径（逐字）：「去掉播放器下面的今日进食、当前余量、今日喂食、
      // 下次喂食」——带摄像头能力的喂食器详情不再挂四列摘要卡；2026-11-16 用户口径：
      // 开启 / 关闭智能喂食的状态卡也从详情页下线，顶部信息带不再有任何卡片。
      // 无摄像头喂食器仍保留三枚圆（余量 / 今日喂食 / 下次喂食）。
      DeviceKind.feeder =>
        feederRoundedOnly
            ? FeederDetailSummary(license: deviceLicense, deviceId: deviceId)
            : const SizedBox.shrink(),
      DeviceKind.litter => const LitterDetailSummary(),
      DeviceKind.water => WaterDetailSummary(license: deviceLicense),
      DeviceKind.collar => const SizedBox.shrink(),
    };
  }
}

class DeviceMessagesSection extends StatelessWidget {
  const DeviceMessagesSection({
    super.key,
    required this.type,
    required this.selectedTab,
    required this.visibleMessages,
    required this.onTabSelected,
    required this.onMessageTap,
    this.planEntries = const <FeederPlanTimelineEntry>[],
    this.messageEvents,
    this.sectionTitle,
    this.tabLabels,
    this.emptyCopy,
    this.onDateTap,
    this.dateButtonLabel,
    this.loading = false,
    this.errorCopy,
    this.onRetry,
    this.allMessagesTappable = false,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final DeviceKind type;
  final int selectedTab;
  final List<CameraFeedMessage> visibleMessages;

  /// 今日喂食计划行（「今日吃播」时间轴）：与 [visibleMessages] 一起按时间倒序
  /// 合并展示。其它设备 / 无摄像头喂食器为空。
  final List<FeederPlanTimelineEntry> planEntries;

  /// 与 [visibleMessages] 一一对应的真实平台事件（仅「今日吃播」有值）。
  final List<CameraEvent>? messageEvents;
  final ValueChanged<int> onTabSelected;
  final DeviceMessageTapCallback? onMessageTap;
  final String? sectionTitle;
  final List<String>? tabLabels;
  final String? emptyCopy;
  final VoidCallback? onDateTap;
  final String? dateButtonLabel;
  final bool loading;
  final String? errorCopy;
  final VoidCallback? onRetry;

  /// 是否每一行都能点进消息详情。
  ///
  /// 默认沿用旧口径（摄像机每行可点、其它设备只有第一行可点）；「今日吃播」
  /// 接了真实事件后每一条都是独立事件，需要整列可点。
  final bool allMessagesTappable;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final language = messages.language;
    final rows = _timelineRows();
    return Padding(
      key: const ValueKey('devices-detail-messages'),
      // 2026-11-12 用户口径（逐字）：「像选择日期按钮这样的在页面右上角的按钮也要
      // 统一位置，要是跟返回按钮在页面对称的，像现在的选择日期按钮有点偏左」——
      // 标题行右端的「选择日期」按钮右缘从 16dp 收到 **12dp + 横屏右安全区**，
      // 与页头返回键的左缘（12dp + 左安全区）左右对称。
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        12 + MediaQuery.paddingOf(context).right,
        22,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // 2026-11-16 用户口径（逐字）：「然后今日吃播旁边的icon图片图标也去掉」
              // ——撤掉 2026-11-11 加在喂食器标题前的那枚「小狗埋头吃粮」贴纸（连同
              // 它右侧 8dp 留白），标题回到行首，与「每日精彩」标题左缘对齐。
              Expanded(
                child: Text(
                  sectionTitle ?? type.detailSectionLabel(language),
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.section,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
              if (onDateTap != null)
                Semantics(
                  button: true,
                  label: messages.selectMessageDateSemantics(
                    dateButtonLabel ?? '',
                  ),
                  child: GestureDetector(
                    key: const ValueKey('device-detail-date-button'),
                    behavior: HitTestBehavior.opaque,
                    onTap: onDateTap,
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xE6FFFCF9),
                        border: Border.all(color: const Color(0xD1E6D5CD)),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x0F533C32),
                            offset: Offset(0, 3),
                            blurRadius: 9,
                          ),
                        ],
                      ),
                      // 2026-10-27 用户口径：日期选择器按钮统一换成日历成品贴纸
                      // （44dp 白底按钮 / 描边 / 落影 / 语义都不动，只换图形）。
                      child: const PetStickerIcon(
                        PetAssets.calendarEntryIcon,
                        // 2026-10-30 用户口径：统一成 32dp（原 26）。
                        size: 32,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            key: const ValueKey('devices-detail-feed-card'),
            padding: const EdgeInsets.fromLTRB(13, 14, 13, 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFFFF),
              border: Border.all(color: const Color(0xFFE5E7EB)),
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A0F172A),
                  offset: Offset(0, 8),
                  blurRadius: 20,
                ),
              ],
            ),
            child: Column(
              children: [
                // 摄像机无动态时与 HTML 一致隐藏筛选 Tab 行。
                if (!(type == DeviceKind.camera &&
                    visibleMessages.isEmpty)) ...[
                  SizedBox(
                    height: 32,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: EdgeInsets.zero,
                      itemCount: tabLabels?.length ?? type.detailTabs.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 7),
                      itemBuilder: (context, index) {
                        return DevicePrototypePillButton(
                          key: ValueKey('devices-detail-tab-$index'),
                          label: tabLabels != null
                              ? tabLabels![index]
                              : type.detailTabLabels(language)[index],
                          selected: selectedTab == index,
                          onTap: () => onTabSelected(index),
                        );
                      },
                    ),
                  ),
                  // 2026-11-17 用户口径（逐字）：「全部和第一条数据间距有点大，
                  // 稍微缩小一些间距」——筛选行到首条从 10dp 收到 2dp（首条自身
                  // 还有 14dp 纵向内边距 + 标题行内居中留白，视觉间距约 22dp）。
                  const SizedBox(height: 2),
                ],
                if (loading)
                  _CameraFeedLoadingState(messages: messages)
                else if (errorCopy != null && errorCopy!.isNotEmpty)
                  _CameraFeedErrorState(
                    copy: errorCopy!,
                    onRetry: onRetry,
                    messages: messages,
                  )
                else if (rows.isEmpty && emptyCopy != null)
                  _CameraFeedEmptyState(copy: emptyCopy!)
                else
                  for (var i = 0; i < rows.length; i++)
                    _buildTimelineRow(rows[i], i, rows.length),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 把「平台事件行」与「今日喂食计划行」合并成一份按时间倒序的时间轴。
  ///
  /// 没有计划行时**不排序**，摄像机 / 其它设备的既有顺序逐条保持原样；喂食器
  /// 有计划行时才按 `HH:mm` 归并，同一分钟计划行在前（计划到点后才会有进食事件）。
  List<_DeviceTimelineRow> _timelineRows() {
    final rows = <_DeviceTimelineRow>[
      for (var i = 0; i < visibleMessages.length; i++)
        _DeviceTimelineRow.message(
          message: visibleMessages[i],
          event: messageEvents != null && i < messageEvents!.length
              ? messageEvents![i]
              : null,
          messageIndex: i,
        ),
      for (final plan in planEntries) _DeviceTimelineRow.plan(plan),
    ];
    if (planEntries.isEmpty) return rows;
    rows.sort(_compareTimelineRows);
    return rows;
  }

  Widget _buildTimelineRow(_DeviceTimelineRow row, int index, int total) {
    final plan = row.plan;
    final message = row.message ?? _planMessage(plan!);
    final messageIndex = row.messageIndex;
    return _DeviceDetailMessage(
      item: message,
      index: messageIndex,
      imageUrl: message.imageUrl,
      // 摄像机每条动态都带消息缩略图（HTML item[4] 均为 true）。
      // 2026-11-13 用户口径：喂食器「今日吃播」接了真实事件 + 云抓图后
      // 也不再有「只给首条」的限制，每行都展示该事件自己的抓图
      //（每行 +160dp 图 + 10dp 间距；无抓图的行仍保持纯文字）。
      // 计划行没有抓图，不占媒体位。
      showMedia:
          plan == null &&
          (type == DeviceKind.camera ||
              type == DeviceKind.feeder ||
              (messageIndex == 0 && type != DeviceKind.water)),
      type: type,
      showLine: index != total - 1,
      messages: messages,
      plan: plan,
      onTap:
          plan == null &&
              onMessageTap != null &&
              (allMessagesTappable ||
                  type == DeviceKind.camera ||
                  messageIndex == 0)
          ? () => onMessageTap!(row.message!, row.event)
          : null,
    );
  }

  /// 计划行复用事件行的排版：时间列取计划时刻，标题 / 正文由计划状态生成。
  CameraFeedMessage _planMessage(FeederPlanTimelineEntry plan) => (
    time: plan.clock,
    title: messages.feederPlanTimelineTitle(plan.name),
    detail: feederPlanTimelineDetail(plan, messages),
    avatar: null,
    imageUrl: null,
    videoUrl: null,
  );
}

/// 时间轴的一行：平台事件或今日喂食计划。
final class _DeviceTimelineRow {
  const _DeviceTimelineRow.message({
    required this.message,
    required this.event,
    required this.messageIndex,
  }) : plan = null;

  const _DeviceTimelineRow.plan(this.plan)
    : message = null,
      event = null,
      messageIndex = 0;

  final CameraFeedMessage? message;
  final CameraEvent? event;
  final int messageIndex;
  final FeederPlanTimelineEntry? plan;

  bool get isPlan => plan != null;

  int get minuteOfDay =>
      plan?.minuteOfDay ?? _timelineClockMinuteOfDay(message?.time ?? '');
}

int _compareTimelineRows(_DeviceTimelineRow a, _DeviceTimelineRow b) {
  final byMinute = b.minuteOfDay.compareTo(a.minuteOfDay);
  if (byMinute != 0) return byMinute;
  if (a.isPlan != b.isPlan) return a.isPlan ? -1 : 1;
  if (a.isPlan) {
    return a.plan!.scheduleId.compareTo(b.plan!.scheduleId);
  }
  return a.messageIndex.compareTo(b.messageIndex);
}

/// `HH:mm` → 当日分钟数；无法解析（如演示行的「昨天」）返回 -1，排在最后。
int _timelineClockMinuteOfDay(String raw) {
  final parts = raw.trim().split(':');
  if (parts.length != 2) return -1;
  final hour = int.tryParse(parts.first);
  final minute = int.tryParse(parts.last);
  if (hour == null ||
      minute == null ||
      hour < 0 ||
      hour > 23 ||
      minute < 0 ||
      minute > 59) {
    return -1;
  }
  return hour * 60 + minute;
}

/// 「今日吃播」空态：只剩一行灰色小字。
///
/// 2026-11-16 用户口径（逐字）：「今日吃播的暂无动态上面的毛球形象去掉，不要了。
/// 然后只保留一行暂无动态的灰色小字」——原先的 112dp 毛球 + 18dp 加粗标题一并下线，
/// 卡片高度同步收到与加载 / 失败态同档（min-height 112），不再留大片空白。
///
/// 2026-11-17 用户口径（逐字）：「这个暂无动态的小字文字字体和字号与今天还没有精彩
/// 视频保持一致」——排版逐项对齐「每日精彩」空态（`devices_feeder_daily_highlights.dart`
/// 的 `dailyHighlightsEmptyTitle`）：[PetColors.textNeutralTertiary] + [PetType.compactButton]
/// （13）+ `height 1.3` + `w700`；此前是本页自己写的暖灰 #98877F / 12 / 常规字重。
class _CameraFeedEmptyState extends StatelessWidget {
  const _CameraFeedEmptyState({required this.copy});

  final String copy;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('devices-detail-feed-empty'),
      constraints: const BoxConstraints(minHeight: 112),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
      child: Text(
        copy,
        textAlign: TextAlign.center,
        textScaler: deviceTextScaler,
        style: const TextStyle(
          color: PetColors.textNeutralTertiary,
          fontSize: PetTextSize.label,
          height: PetTextHeight.title,
          fontWeight: PetTextWeight.bold,
        ),
      ),
    );
  }
}

/// 摄像机动态加载态：与空态卡片同容器内的轻量加载行。
class _CameraFeedLoadingState extends StatelessWidget {
  const _CameraFeedLoadingState({required this.messages});

  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('devices-detail-feed-loading'),
      constraints: const BoxConstraints(minHeight: 112),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: Color(0xFF1978E4),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            messages.feedLoadingLabel,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF4B5563),
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
            ),
          ),
        ],
      ),
    );
  }
}

/// 摄像机动态加载失败态：文案 + 重试，复用空态卡容器。
class _CameraFeedErrorState extends StatelessWidget {
  const _CameraFeedErrorState({
    required this.copy,
    required this.messages,
    this.onRetry,
  });

  final String copy;
  final VoidCallback? onRetry;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('devices-detail-feed-error'),
      constraints: const BoxConstraints(minHeight: 112),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            copy,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF4B5563),
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            DevicePrototypePillButton(
              key: const ValueKey('devices-detail-feed-retry'),
              label: messages.feedReloadLabel,
              selected: false,
              onTap: onRetry!,
            ),
          ],
        ],
      ),
    );
  }
}

/// 摄像机事件抓图：有图时加载真实抓图，无图/加载中/失败时回退原型画面。
class _CameraEventThumbnail extends StatelessWidget {
  const _CameraEventThumbnail({required this.type, this.imageUrl});

  final DeviceKind type;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    return PetNetworkImage(
      url: imageUrl ?? '',
      fallback: DeviceLiveImage(type: type, detail: true),
      loadingFallback: DeviceLiveImage(type: type, detail: true),
      // 抓图行显示盒约 280dp 宽（喂食器「今日吃播」高 160dp、其它设备 112dp），
      // 按显示宽 × DPR 解码降采样。
      decodeWidth: 720,
    );
  }
}

class _DeviceVideoLoader extends StatefulWidget {
  const _DeviceVideoLoader();

  @override
  State<_DeviceVideoLoader> createState() => _DeviceVideoLoaderState();
}

class _DeviceVideoLoaderTransition extends StatefulWidget {
  const _DeviceVideoLoaderTransition({required this.ready});

  final bool ready;

  @override
  State<_DeviceVideoLoaderTransition> createState() =>
      _DeviceVideoLoaderTransitionState();
}

class _DeviceVideoLoaderTransitionState
    extends State<_DeviceVideoLoaderTransition> {
  bool _mounted = true;

  @override
  void didUpdateWidget(covariant _DeviceVideoLoaderTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ready && !widget.ready) _mounted = true;
  }

  @override
  Widget build(BuildContext context) {
    if (!_mounted) return const SizedBox.shrink();
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      ignoring: widget.ready,
      child: AnimatedOpacity(
        key: const ValueKey('devices-video-loader-opacity'),
        duration: reducedMotion
            ? Duration.zero
            : const Duration(milliseconds: 280),
        curve: Curves.ease,
        opacity: widget.ready ? 0 : 1,
        onEnd: widget.ready
            ? () {
                if (mounted) setState(() => _mounted = false);
              }
            : null,
        child: const _DeviceVideoLoader(),
      ),
    );
  }
}

class _DeviceVideoLoaderState extends State<_DeviceVideoLoader>
    with TickerProviderStateMixin {
  late final AnimationController _primaryRingController;
  late final AnimationController _secondaryRingController;
  Timer? _secondaryRingDelay;
  bool _secondaryRingStarted = false;
  bool? _animationsDisabled;

  @override
  void initState() {
    super.initState();
    _primaryRingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    );
    _secondaryRingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (_animationsDisabled == disabled) return;
    _animationsDisabled = disabled;
    _secondaryRingDelay?.cancel();
    if (disabled) {
      _primaryRingController
        ..stop()
        ..value = 0;
      _secondaryRingController
        ..stop()
        ..value = 0;
      _secondaryRingStarted = false;
      return;
    }
    _primaryRingController.value = 0;
    unawaited(_primaryRingController.repeat());
    _secondaryRingController
      ..stop()
      ..value = 0;
    _secondaryRingStarted = false;
    _secondaryRingDelay = Timer(const Duration(milliseconds: 680), () {
      if (!mounted || (_animationsDisabled ?? false)) return;
      setState(() => _secondaryRingStarted = true);
      unawaited(_secondaryRingController.repeat());
    });
  }

  @override
  void dispose() {
    _secondaryRingDelay?.cancel();
    _primaryRingController.dispose();
    _secondaryRingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _primaryRingController,
        _secondaryRingController,
      ]),
      builder: (context, child) {
        return Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              key: const ValueKey('devices-video-loader-rings'),
              size: const Size.square(152),
              painter: _LoaderRingsPainter(
                primaryProgress: _primaryRingController.value,
                secondaryProgress: _secondaryRingStarted
                    ? _secondaryRingController.value
                    : null,
              ),
            ),
            child!,
          ],
        );
      },
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MaoqiuButlerOrb(
            key: ValueKey('devices-video-loader-mascot'),
            size: 94,
            animationKeyPrefix: 'devices-video-loader-mascot',
          ),
          SizedBox(height: 10),
          Text(
            '毛小球正在加载画面',
            textScaler: deviceTextScaler,
            style: TextStyle(
              // 2026-11-11 用户口径（逐字）：「毛小球正在加载画面的文案应该是白色」——
              // 视频区底色改成播放器黑底后，这行原来是棕色字（0xFF80665C），
              // 在黑色上几乎读不出来；改为纯白。
              color: Color(0xFFFFFFFF),
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ],
      ),
    );
  }
}

class _LoaderRingsPainter extends CustomPainter {
  const _LoaderRingsPainter({
    required this.primaryProgress,
    required this.secondaryProgress,
  });

  final double primaryProgress;
  final double? secondaryProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    void paintPulse(double? progress) {
      if (progress == null) {
        canvas.drawCircle(
          center,
          56,
          Paint()
            ..color = const Color(0x40EA795C)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
        return;
      }
      final eased = Curves.easeOut.transform(progress);
      final scale = 0.65 + (0.7 * eased);
      final opacity = 0.7 * (1 - eased);
      canvas.drawCircle(
        center,
        56 * scale,
        Paint()
          ..color = Color.fromRGBO(234, 121, 92, 0.25 * opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }

    paintPulse(primaryProgress);
    paintPulse(secondaryProgress);
  }

  @override
  bool shouldRepaint(covariant _LoaderRingsPainter oldDelegate) {
    return oldDelegate.primaryProgress != primaryProgress ||
        oldDelegate.secondaryProgress != secondaryProgress;
  }
}

class _DeviceDetailMessage extends StatelessWidget {
  const _DeviceDetailMessage({
    required this.item,
    required this.index,
    required this.showMedia,
    required this.type,
    required this.showLine,
    required this.onTap,
    required this.messages,
    this.imageUrl,
    this.plan,
  });

  /// 时间列宽（时间与标题同一行后，标题后的内容按它 + [_timeTitleGap] 缩进）。
  static const double _timeColumnWidth = 48;

  /// 时间列与标题之间的列间距。
  static const double _timeTitleGap = 9;

  /// 标题之后的正文 / 抓图统一缩进 = 时间列宽 + 列间距。
  static const double _contentIndent = _timeColumnWidth + _timeTitleGap;

  /// 抓图显示盒高度基准档（摄像机 / 其它设备沿用原口径）。
  static const double _mediaHeight = 112;

  /// 喂食器「今日吃播」抓图高度：2026-11-17 用户口径（逐字）：「这个宠物出现了
  /// 下面的图片或者视频高度增加一些，现在太低了」——卡片内容宽约 280dp 时按
  /// 16:9 取 160dp（原 112dp 太扁，抓图只剩一条横带）；其它设备的列表不动。
  static const double _feederMediaHeight = 160;

  double _mediaHeightFor(DeviceKind type) =>
      type == DeviceKind.feeder ? _feederMediaHeight : _mediaHeight;

  final CameraFeedMessage item;
  final int index;
  final bool showMedia;
  final DeviceKind type;
  final bool showLine;
  final VoidCallback? onTap;
  final DeviceMessageCatalog messages;
  final String? imageUrl;

  /// 非空表示这一行是「今日喂食计划」：标题 / 正文已由计划状态生成，行尾再补
  /// 一枚执行状态徽标（待出粮 / 已出粮 / 已跳过 / 执行失败 / 待同步）。
  final FeederPlanTimelineEntry? plan;

  @override
  Widget build(BuildContext context) {
    final plan = this.plan;
    final message = ConstrainedBox(
      key: plan != null
          ? ValueKey(
              'devices-detail-plan-'
              '${plan.scheduleId}-${plan.minuteOfDay}',
            )
          : index == 0
          ? const ValueKey('devices-detail-primary-message')
          : ValueKey('devices-detail-message-${index + 1}'),
      constraints: const BoxConstraints(minHeight: 72),
      child: Stack(
        children: [
          if (showLine)
            const Positioned(
              top: 45,
              bottom: -10,
              left: 23,
              child: ColoredBox(
                color: Color(0xFFEEE7E2),
                child: SizedBox(width: 1),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 2026-11-17 用户口径（逐字）：「09：20 和宠物出现了不在一行，
                // 没有行级别对齐」——时间与标题原来分属两列（时间贴顶 + 多 1dp、
                // 标题在 32dp 盒里垂直居中），基线差约 5dp。改成同一行、同一
                // 行高（13 / 1.5）居中，两段文字基线严格对齐；标题后的正文与
                // 抓图仍按时间列宽 + 列间距（57dp）缩进，视觉位置不变。
                SizedBox(
                  height: 32,
                  child: Row(
                    children: [
                      SizedBox(
                        width: _timeColumnWidth,
                        child: ColoredBox(
                          color: const Color(0xFFFFFFFF),
                          child: Text(
                            item.time,
                            textScaler: deviceTextScaler,
                            style: const TextStyle(
                              color: Color(0xFF352F2C),
                              fontSize: PetTextSize.label,
                              height: PetTextHeight.body,
                              fontWeight: PetTextWeight.heavy,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: _timeTitleGap),
                      if (item.avatar case final avatar?) ...[
                        _DeviceMessageAvatar(type: avatar),
                        const SizedBox(width: 9),
                      ],
                      Expanded(
                        child: Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.label,
                            height: PetTextHeight.body,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (item.detail.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Padding(
                    padding: const EdgeInsets.only(left: _contentIndent),
                    child: Text(
                      item.detail,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: Color(0xFF4B5563),
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.body,
                      ),
                    ),
                  ),
                ],
                if (plan != null) ...[
                  const SizedBox(height: PetSpacing.s1),
                  Padding(
                    padding: const EdgeInsets.only(left: _contentIndent),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _FeederPlanStatusChip(
                        state: plan.state,
                        messages: messages,
                      ),
                    ),
                  ),
                ],
                // if (showMedia) ...[
                // 2026-11-13：今日吃播每行都展示该事件自己的云抓图缩略图
                //（此前只给首条）；演示动态 / 事件没带 cover 时保持纯文字，
                // 喂食器不铺通用占位图。
                if (showMedia &&
                    (type != DeviceKind.feeder ||
                        (imageUrl?.trim().isNotEmpty ?? false))) ...[
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.only(left: _contentIndent),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: _mediaHeightFor(type),
                        width: double.infinity,
                        child: _CameraEventThumbnail(
                          type: type,
                          imageUrl: imageUrl,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return message;
    return Semantics(
      button: true,
      label: messages.messageDetailSemantics(item.title),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: message,
      ),
    );
  }
}

/// 计划行底部的执行状态徽标。
///
/// 颜色沿用喂食记录状态徽标同一套语义色：待出粮 / 跳过用暖橙、已出粮用成功绿、
/// 执行失败用危险红、结果未知用信息蓝；「未执行 / 待同步」是中性灰。
class _FeederPlanStatusChip extends StatelessWidget {
  const _FeederPlanStatusChip({required this.state, required this.messages});

  final FeedingPlanExecutionState state;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final (face, ink) = switch (state) {
      FeedingPlanExecutionState.pending => (PetColors.peach, PetColors.warning),
      FeedingPlanExecutionState.missed => (
        PetColors.surfaceMuted,
        PetColors.textNeutral,
      ),
      FeedingPlanExecutionState.dispensed => (
        PetColors.successSoft,
        PetColors.success,
      ),
      FeedingPlanExecutionState.skipped => (PetColors.peach, PetColors.warning),
      FeedingPlanExecutionState.failed => (
        PetColors.dangerSoft,
        PetColors.danger,
      ),
      FeedingPlanExecutionState.unknown => (PetColors.infoSoft, PetColors.info),
      FeedingPlanExecutionState.syncing => (
        PetColors.surfaceMuted,
        PetColors.textNeutralTertiary,
      ),
    };
    return PetStatusChip(
      label: messages.feederPlanTimelineStatus(state),
      face: face,
      ink: ink,
    );
  }
}

class _DeviceMessageAvatar extends StatelessWidget {
  const _DeviceMessageAvatar({required this.type});

  /// 展示盒逻辑边长（设计稿固定值，勿改）。
  static const double _boxSize = 32;

  /// 盒内封面放大倍率：`Transform.scale` 放大后由外层 `Clip.antiAlias`
  /// 裁回 [_boxSize] 见方 ⇒ 可见区域实际取用源图 [_boxSize] × [_zoom] 的像素。
  static const double _zoom = 1.55;

  final String type;

  @override
  Widget build(BuildContext context) {
    final asset = type == 'cat'
        ? deviceLitterDetailAsset
        : PetAssets.homeSamoyedIdle;
    return Container(
      width: _boxSize,
      height: _boxSize,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFEEF0F4),
        border: Border.all(color: PetColors.surface, width: 2),
        borderRadius: BorderRadius.circular(11),
        boxShadow: const [
          BoxShadow(
            color: Color(0x245C392B),
            offset: Offset(0, 2),
            blurRadius: 6,
          ),
        ],
      ),
      child: Transform.scale(
        scale: _zoom,
        child: Image.asset(
          asset,
          fit: BoxFit.cover,
          alignment: const Alignment(0.44, -0.52),
          // 解码宽度按放大后的视觉宽 × 设备像素比推导。此前写死 100
          // （≈ DPR3 下的 32dp 盒宽），未计入 [_zoom] ⇒ DPR > 2.0 时欠解码，
          // 放大后偏软。宽高比由引擎保持，`fit` / `alignment` / 布局盒不动。
          cacheWidth: decodeWidthFor(context, _boxSize * _zoom),
        ),
      ),
    );
  }
}

class DeviceFeatureLayer extends ConsumerWidget {
  const DeviceFeatureLayer({
    required this.request,
    required this.safeBottom,
    required this.onClose,
    required this.onNotice,
    required this.onFeederUnbound,
    required this.onLitterUnbound,
    required this.onCollarUnbound,
    required this.onUnbindDevice,
    required this.onOpenSettings,
    super.key,
  });

  final DeviceFeatureRequest request;
  final double safeBottom;
  final VoidCallback onClose;
  final ValueChanged<String> onNotice;
  final Future<bool> Function() onFeederUnbound;
  final Future<bool> Function() onLitterUnbound;
  final Future<bool> Function() onCollarUnbound;
  final Future<bool> Function(DeviceKind type) onUnbindDevice;

  /// 打开设备设置页：未绑定宠物时地图空态的「去绑定宠物」用它。
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (request.type == DeviceKind.feeder) {
      return FeederFeatureContent(
        kind: request.kind,
        safeBottom: safeBottom,
        onClose: onClose,
        onNotice: onNotice,
        onUnbound: onFeederUnbound,
        device: request.device,
      );
    }
    if (request.type == DeviceKind.litter) {
      return switch (request.kind) {
        DeviceFeatureKind.cleaningPlan => LitterCleaningPlanPage(
          onBack: onClose,
          onNotice: onNotice,
          device: request.device,
        ),
        DeviceFeatureKind.toiletRecords => LitterToiletRecordsPage(
          onBack: onClose,
        ),
        DeviceFeatureKind.settings => LitterSettingsPage(
          safeBottom: safeBottom,
          onBack: onClose,
          onNotice: onNotice,
          onUnbound: onLitterUnbound,
          device: request.device,
        ),
        _ => _buildGenericFeature(),
      };
    }
    if (request.type == DeviceKind.collar) {
      return switch (request.kind) {
        DeviceFeatureKind.location => CollarLocationPage(
          deviceId: request.deviceId,
          petId: request.petId,
          license: request.device?.license ?? '',
          onBack: onClose,
          onNotice: onNotice,
          initialLocation: request.location,
          initialLocationFailure: request.locationFailure,
          onBindPet: onOpenSettings,
        ),
        DeviceFeatureKind.activity => CollarMovementRoutePage(
          petId: request.petId,
          license: request.device?.license ?? '',
          deviceId: request.deviceId,
          onBack: onClose,
        ),
        DeviceFeatureKind.fence => CollarFencePage(
          deviceId: request.deviceId.isEmpty
              ? 'preview-collar'
              : request.deviceId,
          petId: request.petId,
          license: request.device?.license ?? '',
          canManage: request.device?.isOwner ?? true,
          onBack: onClose,
          onNotice: onNotice,
        ),
        DeviceFeatureKind.functions => CollarFunctionPage(
          device: request.device,
          onBack: onClose,
          onNotice: onNotice,
        ),
        DeviceFeatureKind.settings => CollarSettingsPage(
          safeBottom: safeBottom,
          onBack: onClose,
          onNotice: onNotice,
          onUnbound: onCollarUnbound,
          initialDeviceName: request.device?.name,
          device: request.device,
        ),
        _ => _buildGenericFeature(),
      };
    }
    return _buildGenericFeature();
  }

  Widget _buildGenericFeature() {
    return switch (request.kind) {
      DeviceFeatureKind.voice => VoiceIntercomPage(
        safeBottom: safeBottom,
        onClose: onClose,
        onNotice: onNotice,
      ),
      DeviceFeatureKind.immediateClean => LitterImmediateCleanPage(
        safeBottom: safeBottom,
        onClose: onClose,
        onNotice: onNotice,
        device: request.device,
      ),
      // 饮水记录不走页内功能层：由 `DevicesPage._openWaterRecords` 推送与
      // 「毛球小屋 → 饮水卡片 → 详情」一致的首页真实记录页（HomeDailyDetailPage），
      // 因此落到下面的默认空分支。
      // 喂食记录由本文件顶部的 feeder 分支统一渲染（`FeederFeatureContent` 按
      // request.kind 分发，记录按设备 license 拉取），只有非喂食器才会落到默认空分支。
      DeviceFeatureKind.settings => switch (request.type) {
        DeviceKind.camera => CameraSettingsPage(
          device: request.device,
          safeBottom: safeBottom,
          onClose: onClose,
          onNotice: onNotice,
          onUnbindDevice: onUnbindDevice,
        ),
        DeviceKind.water => WaterSettingsPage(
          device: request.device,
          safeBottom: safeBottom,
          onClose: onClose,
          onNotice: onNotice,
          onUnbindDevice: onUnbindDevice,
        ),
        _ => const SizedBox.expand(),
      },
      _ => const SizedBox.expand(),
    };
  }
}

/// 打开全项目统一的「选择日期」日历弹层。
///
/// 遮罩第一帧就到位（见 `showInstantScrimBottomSheet`），面板照常从下往上滑入。
/// 这里是日期弹层唯一的开口：遮罩色 / 最大宽度 / 滚动受控等口径只定义一次，
/// 各调用点不再各自拼 `showModalBottomSheet`。
Future<DateTime?> showDeviceDateCalendarSheet({
  required BuildContext context,
  required DateTime today,
  required DateTime selectedDate,
  required bool Function(DateTime date) hasMessages,
  DeviceMessageCatalog messages = const DeviceMessageCatalog.chinese(),
}) {
  return showInstantScrimBottomSheet<DateTime>(
    context: context,
    barrierColor: const Color(0x420F172A),
    constraints: const BoxConstraints(maxWidth: 600),
    builder: (_) => DeviceDateCalendarSheet(
      today: today,
      selectedDate: selectedDate,
      hasMessages: hasMessages,
      messages: messages,
    ),
  );
}

class DeviceDateCalendarSheet extends StatefulWidget {
  const DeviceDateCalendarSheet({
    super.key,
    required this.today,
    required this.selectedDate,
    required this.hasMessages,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final DateTime today;

  /// 当前生效日期（默认今天）：弹层打开即作为选中日填充描边，
  /// 与快乐时光日历首次打开默认选中“今天”一致。
  final DateTime selectedDate;
  final bool Function(DateTime date) hasMessages;
  final DeviceMessageCatalog messages;

  @override
  State<DeviceDateCalendarSheet> createState() =>
      DeviceDateCalendarSheetState();
}

class DeviceDateCalendarSheetState extends State<DeviceDateCalendarSheet> {
  late int _year;
  late int _month;

  @override
  void initState() {
    super.initState();
    final base = widget.selectedDate;
    _year = base.year;
    _month = base.month;
  }

  void _shiftMonth(int delta) {
    final date = DateTime(_year, _month + delta, 1);
    setState(() {
      _year = date.year;
      _month = date.month;
    });
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    final isCurrentMonth =
        _year == widget.today.year && _month == widget.today.month;
    // 复用全项目统一日历弹层（快乐时光/宠物日记同款）：只渲染面板本体
    // （`overlay: false`），遮罩第一帧就到位与点击外部关闭仍由调用方的
    // `showInstantScrimBottomSheet` 提供。
    return PetCalendarSheet(
      keyPrefix: 'device',
      overlay: false,
      year: _year,
      month: _month,
      title: messages.pickDateTitle,
      monthTitle: messages.monthTitle(_year, _month),
      weekdays: messages.calendarWeekdays,
      canGoPrevious: true,
      canGoNext: !isCurrentMonth,
      onClose: () => Navigator.of(context).pop(),
      onPreviousMonth: () => _shiftMonth(-1),
      onNextMonth: () => _shiftMonth(1),
      dayCellBuilder: (context, date) {
        final hasMessages = widget.hasMessages(date);
        // 未来日期默认不可选；mock 演示日（如 8 月 21 日）保持可选，
        // 接入真实接口后按服务端可用日期约束。
        final selectable = !date.isAfter(widget.today) || hasMessages;
        return PetCalendarDayCell(
          date: date,
          selected: _sameDay(date, widget.selectedDate),
          today: _sameDay(date, widget.today),
          hasPosts: hasMessages,
          disabled: !selectable,
          label: messages.calendarDayLabel(date),
          onTap: selectable ? () => Navigator.of(context).pop(date) : null,
        );
      },
    );
  }
}

/// 平台事件 → 「今日吃播」行：时间 / 标题 / 云抓图 / 云视频。
///
/// 与摄像头消息列表同源（`GET /furball_home/devices/events`，`withCover=true`）：
/// 标题优先全能 AI 分析标题，其次命中的关注项名称，最后用默认事件文案。
CameraFeedMessage _feederMessageFromEvent(
  CameraEvent event, {
  required String fallbackTitle,
}) {
  final local = event.startUtc.toLocal();
  final analysis = event.aiAnalysis;
  final imageUrl = event.imageUrl.trim();
  final videoUrl = event.videoUrl.trim();
  return (
    time:
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}',
    title: analysis != null && analysis.hasContent
        ? analysis.title
        : (event.focusTitles.isNotEmpty
              ? event.focusTitles.first
              : fallbackTitle),
    detail: analysis?.content ?? '',
    avatar: null,
    imageUrl: imageUrl.isEmpty ? null : imageUrl,
    videoUrl: videoUrl.isEmpty ? null : videoUrl,
  );
}

bool _sameLocalDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

DateTime _localDayOf(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// 「每日精彩」区块只保留「最新生成」的那一条：在整份精彩列表里按事件录制时间
/// （`startUtc`）取最新，与精彩度排序无关（区块只出 1 条，「更多」看整份）。
CameraEvent _latestDailyHighlight(List<CameraEvent> ranked) =>
    ranked.reduce((a, b) => b.startUtc.isAfter(a.startUtc) ? b : a);

/// 「每日精彩」排序：只留带云视频的事件，按精彩度排好（**不截断**）。
///
/// 事件列表按时间倒序返回，但接口没有「精彩度」字段：客户端先按
/// 「命中重点关注的（`focusTitles` 非空）> 有全能 AI 分析的 > 其余」排一档，
/// 同档再按发生时间倒序。后端后续提供精彩度分值时可只替换这里的排序。
///
/// 调用方决定取几条：区块只取最新 1 条（见 [_latestDailyHighlight]）；「更多」进
/// 视频列表页拿整份列表（列表页自己按录制时间倒序铺开），点卡片进竖屏播放页。
List<CameraEvent> _rankDailyHighlights(List<CameraEvent> events) {
  int weight(CameraEvent event) {
    var score = 0;
    if (event.focusTitles.isNotEmpty) score += 2;
    final analysis = event.aiAnalysis;
    if (analysis != null && analysis.hasContent) score += 1;
    return score;
  }

  final clips = events
      .where((event) => event.videoUrl.trim().isNotEmpty)
      .toList(growable: false);
  if (clips.length <= 1) return clips;
  final ranked = [...clips]
    ..sort((a, b) {
      final byWeight = weight(b).compareTo(weight(a));
      if (byWeight != 0) return byWeight;
      return b.startUtc.compareTo(a.startUtc);
    });
  return ranked;
}
