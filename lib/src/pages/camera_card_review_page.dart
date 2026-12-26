import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/pet_walk_progress_providers.dart';
import '../camera/camera_messages.dart';
import '../config/app_log.dart';
import '../device/camera_event_models.dart';
import '../device/camera_record_models.dart';
import '../device/device_models.dart';
import '../orders/device_service_package_controller_notifier.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../webrtc/webrtc_playback_models.dart';
import '../webrtc/webrtc_playback_view.dart';
import '../widgets/back_arrow.dart';
import '../widgets/camera_offline_stage.dart';
import '../widgets/comic_icon.dart';
import '../widgets/pet_media_tap_target.dart';
import '../widgets/furball_toast.dart';
import '../widgets/instant_scrim_bottom_sheet.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_calendar_sheet.dart';
import '../widgets/pet_footer_safe_area.dart';
import '../widgets/pet_network_image.dart';
import '../widgets/pet_segment_tabs.dart';
import 'camera_card_review_events.dart';
import 'camera_card_review_models.dart';
import 'camera_card_review_timeline.dart';
import 'camera_playback_controller_notifier.dart';
import 'camera_record_controller_notifier.dart';
import 'cloud_service_page.dart';
import 'devices_camera_events_controller_notifier.dart';
import 'devices_cloud_service_widgets.dart';
import 'devices_common.dart';
import 'devices_message_detail_widgets.dart';

import '../theme/pet_typography.dart';

/// 设备 `ended` 与客户端位置时钟的结束点匹配容差（毫秒）：设备上报的
/// ended 位置与当前目标结束时刻相差超过该值视为「上一目标的迟到 ended」，
/// 不重复触发自动切换。
const int _endedMatchToleranceMs = 5000;

const _webRtcCompanyId = String.fromEnvironment(
  'WEBRTC_COMPANY_ID',
  defaultValue: 'xiaohe_paas_test',
);
const _webRtcProductId = String.fromEnvironment(
  'WEBRTC_PRODUCT_ID',
  defaultValue: 'xiaohe_paas_test',
);
const _webRtcDeviceTokenUserId = String.fromEnvironment(
  'WEBRTC_DEVICE_TOKEN_USER_ID',
  defaultValue: '15662166152',
);

/// 摄像头「卡回看」页（存储卡回看 / 云回看）。
///
/// 存储卡分签的数据来自设备直查接口（`CameraRecordRepository`）：
/// 月历并行请求录像日历 + 事件日历两套打点；选日后请求录像片段
/// （游标串行拉全）与事件列表（withCover=true），渲染时间轴色块与事件标记。
/// 打开页面即建链（StartRecord），起播/暂停/seek 在同一会话内反复下发。
///
/// 云回看分签的数据来自平台事件存储（`GET /furball_home/devices/events`）：
/// 列表展示真实事件（抓图封面 / 标题 / 时间），点事件用事件自带的
/// `videoUrl` 直接播放云存视频；没有云录像的事件给明确提示，不再用本地演示数据。
class CameraCardReviewPage extends ConsumerStatefulWidget {
  const CameraCardReviewPage({
    super.key,
    this.license = '',
    this.cameraId = 0,
    this.companyId,
    this.productId,
    this.userId,
    this.onBack,
    this.onlineStatus,
    this.cloudPlaybackActive = false,
    this.onCloudActivated,
    this.onPrewarmLive,
  });

  /// 设备物理标识；为空时页面展示空态（测试/预览兜底）。
  final String license;

  /// 镜头编号，当前单摄像头固定 0。
  final int cameraId;

  /// 设备厂商（xiaohe_paas）侧凭据；为空时回退编译期测试常量。
  final String? companyId;
  final String? productId;

  /// 当前登录用户 ID（StartRecord 建链必填）。
  final String? userId;

  final VoidCallback? onBack;

  /// 设备在线状态（由设备列表传入）；为离线时进入页面不做任何加载，
  /// 播放器不隐藏、内部展示离线毛球效果，内容区展示简洁离线文案，避免空拉一堆请求。
  final DeviceOnlineStatus? onlineStatus;

  final bool cloudPlaybackActive;
  final ValueChanged<int>? onCloudActivated;

  /// 返回直播前的预热回调：回看页退出时先触发直播建链，返回时即可出画面。
  final VoidCallback? onPrewarmLive;

  @override
  ConsumerState<CameraCardReviewPage> createState() =>
      _CameraCardReviewPageState();
}

class _CameraCardReviewPageState extends ConsumerState<CameraCardReviewPage> {
  late DateTime _selectedDate;
  late DateTime _selectedTime;

  /// 会话级 notifier 只在 initState 取一次：`dispose()` 里再用 ref.read 不安全，
  /// 而侧滑返回不会走 `_goBack`，必须在这里兜底释放回看会话（否则原生会话
  /// 持续心跳，直播再开流会被平台判为 WEBRTC_SESSION_USER_BUSY）。
  late final CameraPlaybackControllerNotifier _playbackNotifier;

  /// 已应用过初始时间轴定位的本地日期；重新选日时置空以允许重新定位。
  DateTime? _initialTimeAppliedForDay;
  late bool _cloudPlaybackActive;
  bool _cloudMode = false;

  /// 当前选中的云回看事件（真实平台事件）；null = 还没选。
  CloudPlaybackEvent? _cloudPlayingEvent;
  DeviceEventItem? _playingEvent;

  /// 最近一次起播来源：true=事件卡片（[playEvent]），false=时间轴录像。
  /// 决定自动切换时走「下一条事件」还是「下一段录像」。
  bool _playingEventSource = false;

  /// 当前播放目标的结束时刻（UTC 毫秒；0=未知，播到录像末尾）。客户端位置
  /// 时钟到达该时刻时触发自动切换下一条（设备不回 `ended` 状态的兜底）。
  int _playbackEndUtcMs = 0;

  /// 时间轴当前选中时刻本地已确认无录像（已加载窗口内无片段）；为 true 时
  /// 播放器展示「当前时间无视频」且不向设备发起起播。
  bool _noPlaybackAtSelectedTime = false;

  /// 时间轴手势是否进行中（拖动/缩放）：期间暂停播放结束自动切换，
  /// 避免与手势松手提交的 seek 竞争。
  bool _timelineDragging = false;

  /// 已经报过「游标素材解码失败」的 `breedId`：同一次进页只删一次文件、不反复重下
  /// （坏文件重下还是坏时会打转）。
  final Set<String> _cursorFilesDiscarded = <String>{};

  /// 已处理过自动切换的播放目标结束时刻（UTC 毫秒），防止时钟/ended 重复
  /// 触发同一目标的自动切换（按结束时刻去重，自动续播改目标后自然放行）。
  int _advanceHandledEndUtcMs = 0;

  // 云模式占位播放态；存储卡模式由真实 WebRTC 播放状态驱动。
  bool _videoPlaying = false;
  bool _muted = false;
  bool _landscape = false;

  CameraRecordArgs get _recordArgs =>
      (license: widget.license.trim(), cameraId: widget.cameraId);

  WebRtcPlaybackStartRequest get _playbackRequest => WebRtcPlaybackStartRequest(
    companyId: widget.companyId ?? _webRtcCompanyId,
    productId: widget.productId ?? _webRtcProductId,
    license: widget.license.trim(),
    userId: widget.userId ?? _webRtcDeviceTokenUserId,
    camId: widget.cameraId,
    streamId: 0,
    audio: true,
    timeoutMs: 10000,
  );

  /// 云回看事件列表的 provider 参数：真实平台事件（`/furball_home/devices/events`），
  /// 不走预览数据源。
  CameraEventsArgs get _cloudArgs =>
      (license: widget.license.trim(), preview: null);

  /// 云回看列表的读取口径：只有「已加载的正是当前选中日」时才采信事件，
  /// 避免切日瞬间把上一天的事件画到新日期上。
  ({List<CameraEvent> events, bool loading, bool failed})
  get _cloudEventsSnapshot {
    final state = ref.watch(cameraEventsStateProvider(_cloudArgs));
    final matchesDay =
        state.loadedDay != null && isSameDay(state.loadedDay!, _selectedDate);
    // 没有设备 license（预览 / 兜底场景）时不发请求：直接空列表，不转圈。
    if (!matchesDay) {
      return (
        events: const <CameraEvent>[],
        loading: widget.license.trim().isNotEmpty,
        failed: false,
      );
    }
    return (
      events: state.events ?? const <CameraEvent>[],
      loading: state.eventsLoading,
      failed: state.eventsFailure != null,
    );
  }

  /// 已经为哪一天发起过云回看事件请求（同一自然日不重复拉）。
  DateTime? _cloudLoadRequestedDay;

  /// 拉取选中日的云回看事件（真实平台事件；同一天重复调用命中控制器缓存）。
  void _loadCloudDay() {
    if (!_cloudMode) return;
    if (widget.license.trim().isEmpty) return;
    unawaited(
      ref
          .read(cameraEventsStateProvider(_cloudArgs).notifier)
          .loadDay(_selectedDate),
    );
  }

  /// 下一帧再拉：先让本帧的 build 订阅 provider，避免 autoDispose 在请求途中回收。
  void _scheduleCloudLoad() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadCloudDay();
    });
  }

  /// 按天去重地请求云回看事件；[force] 用于失败重试。
  void _requestCloudLoad({bool force = false}) {
    if (!_cloudMode) return;
    if (widget.license.trim().isEmpty) return;
    final day = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    );
    if (!force && _cloudLoadRequestedDay == day) return;
    _cloudLoadRequestedDay = day;
    _scheduleCloudLoad();
  }

  /// 设备离线：进入页面不做加载/建链，播放器内展示离线毛球效果。
  bool get _deviceOffline => widget.onlineStatus == DeviceOnlineStatus.offline;

  String? get _playingEventId =>
      _playingEvent == null ? null : '${_playingEvent!.eventId}';

  @override
  void initState() {
    super.initState();
    _playbackNotifier = ref.read(
      cameraPlaybackStateProvider(_recordArgs).notifier,
    );
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _selectedTime = _defaultTimeFor(_selectedDate);
    _cloudPlaybackActive = widget.cloudPlaybackActive;
    // 云回看默认不预选事件：真实事件要等进入云分签后拉取，选中由用户点击决定。
    _cloudPlayingEvent = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // 打开卡回看页即刷新设备套餐台账（云回看权益的唯一真实来源）。
      unawaited(
        ref
            .read(deviceServicePackageStateProvider(widget.license).notifier)
            .load(),
      );
      // 设备离线：进入页面不做任何加载/建链，播放器内展示离线毛球效果。
      if (_deviceOffline) return;
      ref
          .read(cameraRecordStateProvider(_recordArgs).notifier)
          .initialize(_selectedDate, initialCenter: _selectedTime);
      // 打开卡回看页即建链（不带起播时间戳），连接建立后由时间轴/事件卡片
      // 在同一会话内下发起播命令。
      unawaited(
        ref
            .read(cameraPlaybackStateProvider(_recordArgs).notifier)
            .connect(
              baseUrl: ref.read(appConfigProvider).gatewayBaseUrl,
              request: _playbackRequest,
            ),
      );
    });
  }

  @override
  void dispose() {
    // 兜底：iOS 侧滑返回不会走 `_goBack`，这里必须释放回看会话与原生播放器。
    unawaited(_playbackNotifier.disposePlayer());
    super.dispose();
  }

  DateTime _defaultTimeFor(DateTime day) =>
      DateTime(day.year, day.month, day.day, 8);

  /// 进入某一天时时间轴的初始位置：优先事件列表第一条（时间倒序即最新事件，
  /// 如 11:20 / 11:21 / 11:22 -> 11:22）；没有事件列表时取第一条录像的开始
  /// 时间（录像片段升序，最后一条即最新录像）；都没有则保持默认时刻。
  DateTime? _initialTimelineTime(
    List<DeviceEventItem>? events,
    List<RecordSegment>? segments,
  ) {
    if (events != null && events.isNotEmpty) {
      return events.first.startUtc.toLocal();
    }
    if (segments != null && segments.isNotEmpty) {
      return segments.last.startUtc.toLocal();
    }
    return null;
  }

  /// 对 [day] 应用一次初始时间轴定位；已应用过或暂无可定位数据时跳过。
  void _applyInitialTimelineTime({
    required DateTime day,
    required List<DeviceEventItem>? events,
    required List<RecordSegment>? segments,
  }) {
    if (_initialTimeAppliedForDay != null &&
        isSameDay(_initialTimeAppliedForDay!, day)) {
      return;
    }
    final target = _initialTimelineTime(events, segments);
    if (target == null) return;
    setState(() {
      _initialTimeAppliedForDay = day;
      _selectedTime = target;
    });
    // 进入卡回看自动播放最近一条事件的录像（每天只触发一次，与时间轴定位同源）。
    _autoPlayLatestEvent(events);
  }

  /// 自动播放最近一条**已录完**的事件（事件列表时间倒序）；云模式或设备离线
  /// 时不会自动播放。
  ///
  /// 最新一条事件往往还在录制中（`endUtc` 在未来，录像尚未落盘），设备侧对
  /// 这种目标不出流：表现为会话已建、控制已下发，但一帧 RTP 都没有。这里跳过
  /// 未结束的事件；全部未结束时索性不自动播，交给用户手动选时间轴。
  void _autoPlayLatestEvent(List<DeviceEventItem>? events) {
    if (_cloudMode || _deviceOffline) return;
    if (events == null || events.isEmpty) return;
    final now = DateTime.now();
    for (final event in events) {
      if (event.endUtc.isAfter(now)) continue;
      _playEvent(event);
      return;
    }
  }

  Future<void> _goBack() async {
    // 退出页面前先发 Action=stop 并请求平台回收会话（原生侧处理），**等它发完再返回**。
    //
    // 真机日志（11-02）：返回直播页会立刻发 StartWebRTC，而回看的
    // `playback/stop` 还在路上，平台判定「同账号正在观看该设备」直接返回
    // WEBRTC_SESSION_USER_BUSY，界面就停在「画面播放失败」。先 await 再 pop，
    // 让平台先释放回看会话；万一仍被拒，直播侧的自动重试会兜底。
    if (kDebugMode) {
      appLog('FURBALL_PLAYBACK page goBack -> dispose playback session');
    }
    await _playbackNotifier.disposePlayer();
    // 预热：回看会话已释放，先在后台把直播会话建起来，返回时直接接流（省 1s+）。
    widget.onPrewarmLive?.call();
    if (!mounted) return;
    if (widget.onBack != null) {
      widget.onBack!();
      return;
    }
    Navigator.of(context).pop();
  }

  void _showToast(String message) {
    showFurballToast(
      context,
      message: message,
      duration: const Duration(milliseconds: 2200),
    );
  }

  void _playEvent(DeviceEventItem event) {
    if (appLogEnabled) {
      appLog(
        'FURBALL_PLAYBACK page playEvent eventId=${event.eventId} '
        'startUtcMs=${event.startUtc.millisecondsSinceEpoch} '
        'endUtcMs=${event.endUtc.millisecondsSinceEpoch}',
      );
    }
    setState(() {
      _playingEvent = event;
      _playingEventSource = true;
      _selectedTime = event.startUtc.toLocal();
      _playbackEndUtcMs = event.endUtc.millisecondsSinceEpoch;
      _advanceHandledEndUtcMs = 0;
      _noPlaybackAtSelectedTime = false;
    });
    unawaited(
      ref
          .read(cameraPlaybackStateProvider(_recordArgs).notifier)
          .startPlayback(
            startUtcMs: event.startUtc.millisecondsSinceEpoch,
            endUtcMs: event.endUtc.millisecondsSinceEpoch,
          ),
    );
  }

  /// 播放结束处理：事件录像播完不自动跳跃到下一事件、也不续播录像，播放到此
  /// 结束（保留最后播放的事件高亮）；全天（连续）录像按录像片段继续向后
  /// 推进，录像播完则停止。
  void _handlePlaybackEnded() {
    if (!mounted || _cloudMode) return;
    // 时间轴手势中不自动切换：松手提交时以用户选择为准。
    if (_timelineDragging) return;
    // 当前选中时刻已确认无录像：不自动续播，保持「当前时间无视频」。
    if (_noPlaybackAtSelectedTime) return;
    final recordState = ref.read(cameraRecordStateProvider(_recordArgs));
    final stateMatchesDay =
        recordState.loadedDay != null &&
        isSameDay(recordState.loadedDay!, _selectedDate);
    if (!stateMatchesDay) return;
    final segments = recordState.segments ?? const <RecordSegment>[];
    final currentEvent = _playingEvent;
    // 按「当前播放目标结束时刻」去重：同一目标重复触发结束只处理一次，
    // 避免设备迟到/重复的 ended 或 seek 后旧位置时钟短暂停留时反复触发
    // 自动切换，导致游标在事件起点与结束点之间来回 seek。
    final endKey = _playbackEndUtcMs;
    if (endKey > 0 && _advanceHandledEndUtcMs == endKey) return;
    _advanceHandledEndUtcMs = endKey;

    if (_playingEventSource && currentEvent != null) {
      // 事件录像播完：不自动跳跃到下一事件，播放到此结束。保留最后播放的
      // 事件高亮，让选中框停留在刚播完的事件上。
      setState(() {
        _playingEventSource = false;
        _playbackEndUtcMs = 0;
      });
      return;
    }
    final currentSegment = _segmentContainingLocal(segments, _selectedTime);
    final nextTime = _playbackEndUtcMs > 0
        ? DateTime.fromMillisecondsSinceEpoch(
            _playbackEndUtcMs,
            isUtc: true,
          ).toLocal()
        : (currentSegment?.endUtc.toLocal() ?? _selectedTime);
    if (_continueRecordPlaybackFrom(nextTime, segments)) return;
    setState(() {
      // 保留最后播放的事件高亮：没有续播录像时，事件选中框不应随播放结束
      // 消失，仍停留在刚播完的事件上。
      _playingEventSource = false;
      _playbackEndUtcMs = 0;
    });
  }

  /// 从 [localTime] 继续播放下一段录像（该时刻所在片段之后的第一段）。
  /// 结束判定可能迟到（游标已越过目标时刻），从当前实际播放位置继续，
  /// 绝不 seek 回目标时刻，避免游标后退、重播同一段导致选中框来回跳。
  bool _continueRecordPlaybackFrom(
    DateTime localTime,
    List<RecordSegment> segments,
  ) {
    final utc = localTime.toUtc();
    final currentPosUtcMs = ref
        .read(cameraPlaybackStateProvider(_recordArgs))
        .positionUtcMs;
    var fromMs = utc.millisecondsSinceEpoch;
    if (currentPosUtcMs > fromMs) fromMs = currentPosUtcMs;
    final fromUtc = DateTime.fromMillisecondsSinceEpoch(fromMs, isUtc: true);
    final sorted = [...segments]
      ..sort((a, b) => a.startUtc.compareTo(b.startUtc));
    RecordSegment? next;
    for (final segment in sorted) {
      if (segment.endUtc.isAfter(fromUtc)) {
        next = segment;
        break;
      }
    }
    if (next == null) return false;
    final startUtcMs = fromMs > next.startUtc.millisecondsSinceEpoch
        ? fromMs
        : next.startUtc.millisecondsSinceEpoch;
    final startUtc = DateTime.fromMillisecondsSinceEpoch(
      startUtcMs,
      isUtc: true,
    );
    if (!startUtc.isBefore(next.endUtc)) return false;
    _playRecordAt(next, startUtc.toLocal());
    return true;
  }

  void _playRecordAt(RecordSegment segment, DateTime localStart) {
    final startUtcMs = localStart.toUtc().millisecondsSinceEpoch;
    setState(() {
      // 续播录像片段时保留事件高亮（选中框不消失），但把播放来源切回录像：
      // 续播片段播完后按片段实际末端继续向后推进，而不是按原事件末端反复
      // 续播同一段——否则游标会在事件末端附近打转，永远到不了下一条事件
      // 起点，选中框也不会跟随游标切换。
      _playingEventSource = false;
      _selectedTime = localStart;
      _playbackEndUtcMs = segment.endUtc.millisecondsSinceEpoch;
      _noPlaybackAtSelectedTime = false;
    });
    unawaited(
      ref
          .read(cameraPlaybackStateProvider(_recordArgs).notifier)
          .startPlayback(startUtcMs: startUtcMs),
    );
  }

  /// [localTime] 落在哪个录像片段内（UTC 毫秒区间，右开）。
  RecordSegment? _segmentContainingLocal(
    List<RecordSegment> segments,
    DateTime localTime,
  ) {
    final utc = localTime.toUtc();
    for (final segment in segments) {
      if (!utc.isBefore(segment.startUtc) && utc.isBefore(segment.endUtc)) {
        return segment;
      }
    }
    return null;
  }

  void _enterCloudMode() {
    if (_cloudMode) return;
    setState(() {
      _cloudMode = true;
      _landscape = false;
      _cloudPlayingEvent = null;
      _videoPlaying = false;
      _cloudLoadRequestedDay = null;
    });
    _requestCloudLoad();
    // 权益台账可能在别处开通过、或上一次请求失败：进云分签时强制刷一次，
    // 不依赖「进页那次 load 是否成功」（`load()` 幂等，失败后不会自愈）。
    _refreshCloudPlaybackLedger();
  }

  void _exitCloudMode() {
    // 已经在卡回看分签时重复点「卡回看」不做任何事（避免重复拉设备直查数据）。
    if (!_cloudMode) return;
    final recordState = ref.read(cameraRecordStateProvider(_recordArgs));
    final loadedDay = recordState.loadedDay;
    // 云回看里换过日期时，卡回看的设备直查数据还停在旧日期：切回来补拉一次，
    // 否则时间轴/事件列表会一直停在「加载中」。
    final needsCardDayLoad =
        !_deviceOffline &&
        (loadedDay == null || !isSameDay(loadedDay, _selectedDate));
    setState(() {
      _cloudMode = false;
      _cloudPlayingEvent = null;
      _videoPlaying = false;
    });
    if (needsCardDayLoad) {
      unawaited(
        ref
            .read(cameraRecordStateProvider(_recordArgs).notifier)
            .loadDay(_selectedDate, initialCenter: _selectedTime),
      );
    }
  }

  /// 点击云回看事件：有云存视频就真播；没有就给出明确反馈（不再静默无响应）。
  void _playCloudEvent(CloudPlaybackEvent event) {
    if (!event.hasVideo) {
      setState(() {
        _cloudPlayingEvent = event;
        _videoPlaying = false;
      });
      _showToast(ref.read(cameraMessagesProvider).noCloudVideoForEventHint);
      return;
    }
    setState(() {
      _cloudPlayingEvent = event;
      _videoPlaying = true;
    });
  }

  /// 刷新云回看权益台账（设备套餐台账是开通状态的唯一真实来源）。
  ///
  /// 用 `refresh()` 而不是 `load()`：后者是「每实例只拉一次」的幂等入口
  /// （`_requested` 守卫），上一次请求失败后不会重试；而本页不保证别的页面
  /// 已经预拉过同一 license 的台账，必须自己保证最终一致。
  ///
  /// 放到 post-frame：调用点都在 `setState` 附近（切云分签 / 开通页返回），
  /// 避免在构建过程中同步改 provider 状态。
  void _refreshCloudPlaybackLedger() {
    if (widget.license.trim().isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(deviceServicePackageStateProvider(widget.license).notifier)
            .refresh(),
      );
    });
  }

  /// 打开「云存储权益开通页」；开通成功返回后切到云回看事件列表。
  ///
  /// 带着当前设备的 license 进开通页：云回看权益按设备的摄像头能力绑定，
  /// 从带摄像头喂食器的回看页进来时开通目标必须落在喂食器上，不能回退到
  /// 账号下第一台摄像机。
  Future<void> _openCloudService() async {
    final activated = await Navigator.of(context).push<bool>(
      petSlideRoute<bool>(
        pageBuilder: (_) => CloudServicePage(
          preferredLicense: widget.license,
          onCloudActivated: (cost) => widget.onCloudActivated?.call(cost),
          onNotice: _showToast,
        ),
      ),
    );
    if (!mounted) return;
    // 无论开通页返回什么结果都刷一次台账：「开通成功」不保证经成功弹窗的
    // `pop(true)` 返回（用户可能按系统返回键，或在开通页里换了别的入口），
    // 只认返回值会漏掉这些**已支付**场景，回到云分签仍停在旧的「未开通」。
    _refreshCloudPlaybackLedger();
    if (activated != true) return;
    setState(() {
      _cloudPlaybackActive = true;
      _cloudMode = true;
      _cloudPlayingEvent = null;
      _videoPlaying = false;
      _cloudLoadRequestedDay = null;
    });
    _requestCloudLoad();
  }

  void _onTogglePlayPause() {
    final notifier = ref.read(
      cameraPlaybackStateProvider(_recordArgs).notifier,
    );
    switch (ref.read(cameraPlaybackStateProvider(_recordArgs)).phase) {
      case CameraPlaybackPhase.playing:
        unawaited(notifier.pause());
      case CameraPlaybackPhase.paused:
        unawaited(notifier.resume());
      default:
        // 未在播放（含结束/失败恢复）：按当前选中时间重新起播。
        unawaited(
          notifier.startPlayback(
            startUtcMs: _selectedTime.toUtc().millisecondsSinceEpoch,
          ),
        );
    }
  }

  void _onToggleMute() {
    setState(() => _muted = !_muted);
    unawaited(
      ref
          .read(cameraPlaybackStateProvider(_recordArgs).notifier)
          .setMuted(_muted),
    );
  }

  void _retryPlayback() {
    unawaited(
      ref
          .read(cameraPlaybackStateProvider(_recordArgs).notifier)
          .connect(
            baseUrl: ref.read(appConfigProvider).gatewayBaseUrl,
            request: _playbackRequest,
          ),
    );
  }

  /// 游标素材解码失败：删掉这个品种已落盘的两张图，并让 Provider 重新解析。
  ///
  /// 长度对得上 `bytes`、内容却读不出来的文件（落盘后被改坏 / 出片出了坏文件）只
  /// 把引用置空的话，下次进本页又会命中同一份坏文件；删掉它，下一次
  /// `PetWalkProgressCache.ensureDownloaded` 就会重下。同一次进页只处理一次。
  Future<void> _discardCursorFiles(String breedId) async {
    if (!_cursorFilesDiscarded.add(breedId)) return;
    appLog('Camera card review walk progress decode failed: $breedId');
    await ref.read(petWalkProgressCacheProvider).discard(breedId);
    if (!mounted) return;
    ref.invalidate(petWalkProgressCursorProvider(breedId));
  }

  void _onTimelineCommit(DateTime time) {
    // 时间轴只负责浏览/seek 录像，不影响事件列表：提交到某时刻只更新选中时间
    // 并按该时刻起播，事件列表高亮（_playingEvent）保持不变，也不跳到就近事件；
    // 高亮只由「点事件卡片」[_playEvent] 切换。
    final state = ref.read(cameraRecordStateProvider(_recordArgs));
    final stateMatchesDay =
        state.loadedDay != null && isSameDay(state.loadedDay!, _selectedDate);
    final segments = stateMatchesDay
        ? (state.segments ?? const <RecordSegment>[])
        : const <RecordSegment>[];
    final segment = _segmentContainingLocal(segments, time);
    final utcMs = time.toUtc().millisecondsSinceEpoch;
    // 只有「该时刻所在片段窗口已加载」才能本地确认无录像；窗口未加载/加载中
    // 仍交给设备（设备会回 1004 无录像）。
    final windowLoaded =
        stateMatchesDay &&
        state.loadedSegmentWindows.any(
          (window) => utcMs >= window.startUtcMs && utcMs < window.endUtcMs,
        );
    final noVideo =
        state.segmentsFailure == null && windowLoaded && segment == null;
    setState(() {
      _selectedTime = time;
      // 不改变 _playingEvent：时间轴提交不影响事件列表高亮。
      _playingEventSource = false;
      _playbackEndUtcMs = segment?.endUtc.millisecondsSinceEpoch ?? 0;
      _advanceHandledEndUtcMs = 0;
      _noPlaybackAtSelectedTime = noVideo;
    });
    final notifier = ref.read(
      cameraPlaybackStateProvider(_recordArgs).notifier,
    );
    if (noVideo) {
      // 该时间点确认无录像：停掉当前出流，播放器展示「当前时间无视频」。
      unawaited(notifier.stopPlayback());
      return;
    }
    unawaited(notifier.startPlayback(startUtcMs: utcMs));
  }

  Future<void> _pickDate() async {
    // 日期弹层的遮罩必须**第一帧就铺满**（不跟随面板入场动画），且与设备页 /
    // 轨迹页的日期弹层同一浓度口径：走共享的 `showInstantScrimBottomSheet`
    // （用户口径 2026-10-13：点击后遮罩不应从下往上出现）。
    //
    // 云回看分签传 `cloudArgs`：日期点来自平台事件存储（`QueryEventDays`），
    // 而不是设备直查的录像日历——两套数据源完全独立。
    final date = await showInstantScrimBottomSheet<DateTime>(
      context: context,
      barrierColor: const Color(0x420F172A),
      builder: (context) => _PlaybackCalendarSheet(
        args: _recordArgs,
        selected: _selectedDate,
        cloudArgs: _cloudMode ? _cloudArgs : null,
      ),
    );
    if (date == null || !mounted) return;
    setState(() {
      _selectedDate = date;
      _initialTimeAppliedForDay = null;
      _selectedTime = _defaultTimeFor(date);
      _playingEvent = null;
      _playingEventSource = false;
      _noPlaybackAtSelectedTime = false;
      _cloudPlayingEvent = null;
      _videoPlaying = false;
      _cloudLoadRequestedDay = null;
    });
    if (_cloudMode) {
      // 云回看只按新日期拉平台事件；设备直查留给卡回看，切回卡回看时再补
      // （见 `_exitCloudMode`），避免换一天还要等设备直查那几条慢接口。
      _requestCloudLoad();
      return;
    }
    await ref
        .read(cameraRecordStateProvider(_recordArgs).notifier)
        .loadDay(date, initialCenter: _selectedTime);
    // 云回看分签按同一天重新拉事件（卡回看的设备直查与云事件是两套数据源）。
    _requestCloudLoad();
  }

  @override
  Widget build(BuildContext context) {
    // 选日数据到位后，把时间轴定位到事件第一条（时间倒序）或第一条录像的
    // 开始时间；进入页面与切换日期共用该入口，每天只应用一次。事件列表先于
    // 录像片段返回时提前定位，让时间轴首帧直接落在真实窗口上。
    ref.listen(cameraRecordStateProvider(_recordArgs), (previous, next) {
      if (!mounted) return;
      final loadedDay = next.loadedDay;
      if (loadedDay == null || !isSameDay(loadedDay, _selectedDate)) return;
      // 事件列表先到：优先用最新事件提前定位，避免先以默认 08:00 渲染再
      // 跳转触发多余的录像窗口请求；无事件时仍等录像片段到齐后再定位。
      if (next.dayLoading && (next.events == null || next.events!.isEmpty)) {
        return;
      }
      _applyInitialTimelineTime(
        day: _selectedDate,
        events: next.events,
        segments: next.segments,
      );
    });
    // 播放结束自动切下一条：设备上报 ended 立即切换；设备不回 ended（事件录像
    // 播完直接断流）时，客户端位置时钟到达播放目标结束时刻后触发切换。
    ref.listen<CameraPlaybackState>(cameraPlaybackStateProvider(_recordArgs), (
      previous,
      next,
    ) {
      if (!mounted || _cloudMode) return;
      // 时间轴手势中不自动切换：松手提交时以用户选择为准，避免两次 seek
      // 竞争导致设备停流。
      if (_timelineDragging) return;
      // 设备持续录像：游标接近当前已加载录像末端时向前扩展时间轴窗口，
      // 避免播到已加载窗口尽头后游标继续滑进空白区。事件列表高亮不随播放
      // 位置跟随，只由「点事件卡片」切换。
      if ((next.phase == CameraPlaybackPhase.playing ||
              next.phase == CameraPlaybackPhase.buffering) &&
          next.positionUtcMs > 0) {
        ref
            .read(cameraRecordStateProvider(_recordArgs).notifier)
            .extendSegmentsAhead(next.positionUtcMs);
      }
      if (next.phase == CameraPlaybackPhase.ended) {
        final endedAt = next.positionUtcMs;
        final currentEnd = _playbackEndUtcMs;
        // 设备 ended 可能晚于客户端位置时钟触发：仅当 ended 位置与当前目标
        // 结束时刻吻合（或位置未知）才自动切换，避免把上一目标的迟到 ended
        // 重复处理导致跳事件。
        final matchesCurrentEnd =
            currentEnd <= 0 ||
            endedAt <= 0 ||
            (endedAt - currentEnd).abs() <= _endedMatchToleranceMs;
        if (matchesCurrentEnd) {
          _handlePlaybackEnded();
        }
        return;
      }
      final endUtcMs = _playbackEndUtcMs;
      if (endUtcMs > 0 &&
          (next.phase == CameraPlaybackPhase.playing ||
              next.phase == CameraPlaybackPhase.buffering) &&
          next.positionUtcMs >= endUtcMs) {
        _handlePlaybackEnded();
      }
    });
    final safeTop = MediaQuery.paddingOf(context).top;
    final recordState = ref.watch(cameraRecordStateProvider(_recordArgs));
    final stateMatchesDay =
        recordState.loadedDay != null &&
        isSameDay(recordState.loadedDay!, _selectedDate);
    final events = stateMatchesDay
        ? (recordState.events ?? const <DeviceEventItem>[])
        : const <DeviceEventItem>[];
    final segments = stateMatchesDay
        ? (recordState.segments ?? const <RecordSegment>[])
        : const <RecordSegment>[];
    final messages = ref.watch(deviceMessagesProvider);
    final cameraMessages = ref.watch(cameraMessagesProvider);
    // 云回看权益台账必须在 build 里**无条件** watch，不能只在 `_cloudMode` 分支里取：
    // `deviceServicePackageStateProvider` 是 autoDispose，进页时 initState 发起的
    // `load()` 若落在一个没有监听者的实例上，会在当帧结束被回收、结果被丢弃
    // （见 `DeviceServicePackageControllerNotifier._fetchOnce` 的 `_disposed` 守卫）；
    // 等用户点开云分签时 build 才第一次 watch，拿到的是一份全新的空台账实例，而且
    // 没有任何代码再对它 load —— 表现为「服务端已开通、回看页却永久显示未开通」。
    // 常驻 watch 同时让台账返回前走 pending 态，不会先闪一帧「未开通」再跳成事件列表。
    final cloudPackageState = ref.watch(
      deviceServicePackageStateProvider(widget.license),
    );
    final cloudPlaybackEffective =
        cloudPackageState.ledger?.hasCloudPlayback ?? _cloudPlaybackActive;
    final cloudPlaybackPending =
        cloudPackageState.ledger == null && cloudPackageState.isLoading;
    // 时间轴游标形象按**当前宠物品种**取云端走姿素材：包内那 230 个 webp 已从
    // pubspec 摘除（不进包），本地素材一律不再加载；素材由
    // `petWalkProgressCursorProvider` 拉清单 + 按需下载 + 校验后给本地文件，
    // 还没就绪时游标本帧不画图（进摄像头设备时会预取，见 `prefetchPetWalkProgress`）。
    final breedId = ref.watch(petWalkProgressBreedIdProvider);
    final cursor = ref.watch(petWalkProgressCursorProvider(breedId)).value;
    final dayFailure = recordState.segmentsFailure ?? recordState.eventsFailure;
    // 2026-11-25 用户口径（逐字）：「认真检查，从我手机现在的截图看，还是有
    // 那个设备状态无法同步的提示那一行」——回看页顶部的失败行原来会把服务端
    // `DEVICE_DEPENDENCY_FAILED` 渲染成「设备状态暂时无法同步，请稍后重试」。
    // 该码属于「服务端依赖暂时不可用」，按空时间轴兜底即可，不出这一行。
    final dayFailureCopy =
        dayFailure == null ||
            dayFailure.serverCode == 'DEVICE_DEPENDENCY_FAILED'
        ? ''
        : messages.presentFailure(dayFailure);
    final errorCopy = dayFailureCopy.isEmpty ? null : dayFailureCopy;
    final hasRecordings = segments.isNotEmpty;
    // 首次进入（loadedDay 尚未就位）或选日数据加载中：展示毛球加载动画，
    // 避免空时间轴/空列表先闪现一帧。
    //
    // 2026-11-25 用户口径（逐字）：「为啥没有回看视频时，进度条的那个动画没显示
    // 出来啊，跟有没有视频没关系」——`loadDay` 在**事件首页**回来后就先落
    // `dayLoading: false`，把录像窗口留给后台继续拉；于是「当天没录像 / 没事件」
    // 时首屏这段动画会一闪就没了。这里把「录像首屏尚未就位」（`segments == null`，
    // 拉到后无论有没有数据都会落成列表）也算进加载态：有没有视频都先完整走一遍
    // 毛球 + 进度条动画，等数据落定再切空态。
    final showInitialLoading =
        recordState.dayLoading ||
        !stateMatchesDay ||
        recordState.segments == null;
    // 页面只订阅播放态的「非 tick」字段（active/phase/播放器句柄/错误）；
    // 200ms 位置时钟只写 positionUtcMs，游标由 PlaybackTimeline 经
    // _TimelineTickScope 内部 select 精确重建，整页不再随 tick 重建。
    final playback = ref.watch(
      cameraPlaybackStateProvider(_recordArgs).select(
        (s) => (
          active: s.active,
          phase: s.phase,
          playerIdFuture: s.playerIdFuture,
          playerId: s.playerId,
          error: s.error,
          failureCode: s.failureCode,
        ),
      ),
    );
    final playbackPhase = playback.phase;
    // 存储卡模式用真实 WebRTC 播放状态；云模式由 `_CloudPlaybackStage` 自己管文案。
    final overlayText = _cloudMode
        ? null
        : _noPlaybackAtSelectedTime
        ? messages.playbackNoVideoAtTime
        : switch (playbackPhase) {
            CameraPlaybackPhase.playing => null,
            CameraPlaybackPhase.paused => messages.playbackPaused,
            CameraPlaybackPhase.buffering => messages.playbackBuffering,
            CameraPlaybackPhase.ended => messages.playbackEnded,
            CameraPlaybackPhase.connecting || CameraPlaybackPhase.ready =>
              _playingEvent == null
                  ? cameraMessages.chooseTimeHint
                  : messages.playbackConnecting,
            CameraPlaybackPhase.failed => null,
            CameraPlaybackPhase.idle || CameraPlaybackPhase.stopped =>
              _playingEvent == null ? cameraMessages.chooseTimeHint : null,
          };
    final playbackError = playbackPhase == CameraPlaybackPhase.failed
        ? (playback.failureCode != null
              ? messages.playbackFailureMessage(playback.failureCode!.value)
              // 失败的展示文案一律走中文目录，**不透传原生错误串**
              // （`StartRecord HTTP 500: rpc error: …` 这类设备侧原文只留在
              // controller 的 `error` 字段供排查）——用户口径 2026-10-13：
              // 「去除画面上面的英文」。
              : cameraMessages.replayFailedHint)
        : null;
    // 存储卡模式当天一条录像也没有：播放器区域走「暂无回看」毛球空态，
    // 既不显示失败文案、也不给「重连」（用户口径 2026-10-13）。
    // 列表还在加载、或设备离线时不判定——避免把「还没加载完 / 已离线」说成「没有」。
    final noRecordingsForDay =
        !_cloudMode && !_deviceOffline && !showInitialLoading && !hasRecordings;
    // 设备态失败（1004/1005/1007）是目标时间段问题，选其他时间即可，
    // 不给「重连」；仅建链/连接级失败提供重连入口。
    final playbackCanRetry =
        playbackPhase == CameraPlaybackPhase.failed &&
        playback.failureCode == null;
    // 播放游标对位（positionUtcMs → cursorTime）在 _TimelineTickScope 的
    // builder 内计算（见 PlaybackTimeline 调用处），页面不再随 tick 重建。
    // 兜底保证：云分签已开通时，当天的真实云回看事件一定被请求过（权益台账比
    // 页面晚就绪时，入口回调已经跑过一次，这里按天去重不会重复发请求）。
    if (_cloudMode && cloudPlaybackEffective) _requestCloudLoad();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(
            constraints.maxWidth,
            PetLayout.contentMaxWidth,
          );
          final videoHeight = width * 9 / 16;
          return Center(
            child: SizedBox(
              key: const ValueKey('camera-card-review-page'),
              width: width,
              height: constraints.maxHeight,
              child: Stack(
                children: [
                  const Positioned.fill(child: PetAppBackground()),
                  Positioned(
                    top: safeTop,
                    left: 0,
                    right: 0,
                    height: PetSizes.pageHeaderHeight,
                    child: _CardReviewHeader(
                      onBack: _goBack,
                      messages: cameraMessages,
                    ),
                  ),
                  Positioned(
                    top: safeTop + PetSizes.pageHeaderHeight,
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Column(
                      children: [
                        Stack(
                          children: [
                            // 云回看已开通：播放区换成真实云存视频（有地址才播），
                            // 未开通 / 存储卡模式仍用原播放器外观。
                            if (_cloudMode && cloudPlaybackEffective)
                              _CloudPlaybackStage(
                                width: width,
                                height: videoHeight,
                                event: _cloudPlayingEvent,
                                playing: _videoPlaying,
                                messages: cameraMessages,
                                onTogglePlaying: () => setState(
                                  () => _videoPlaying = !_videoPlaying,
                                ),
                              )
                            else
                              // 未开通云回看时只是占位外观：不把设备回看会话画到
                              // 云分签上，也不把设备侧建链失败当云回看错误。
                              _PlaybackVideoSurface(
                                width: width,
                                height: videoHeight,
                                playerIdFuture: _cloudMode
                                    ? null
                                    : playback.playerIdFuture,
                                playing:
                                    !_cloudMode &&
                                    playbackPhase ==
                                        CameraPlaybackPhase.playing,
                                paused:
                                    !_cloudMode &&
                                    playbackPhase == CameraPlaybackPhase.paused,
                                muted: _muted,
                                overlayText: noRecordingsForDay
                                    ? null
                                    : overlayText,
                                // 首页加载中与「当天无录像」都不展示失败文案；
                                // 展示出来的失败也一律是中文（见 `playbackError`）。
                                errorText:
                                    _cloudMode ||
                                        noRecordingsForDay ||
                                        showInitialLoading
                                    ? null
                                    : playbackError,
                                onPlayPause: _onTogglePlayPause,
                                onToggleMute: _onToggleMute,
                                // 「重连」只在有录像、且是建链/连接级失败时给。
                                onRetry:
                                    _cloudMode ||
                                        noRecordingsForDay ||
                                        !playbackCanRetry
                                    ? null
                                    : _retryPlayback,
                                onToggleLandscape: () =>
                                    setState(() => _landscape = !_landscape),
                                landscape: false,
                                // 2026-11-25 用户口径（逐字）：「进入回看页面，
                                // 不应该视频播放器直接就显示出播放、声音、全屏
                                // 图标，应该是播放出来视频了才显示」——进入时
                                // 一律隐藏三个控件（云回看占位同样隐藏，2026-11-16
                                // 口径不变），等真正播起来再亮出来。
                                controlsInitiallyVisible: false,
                                messages: cameraMessages,
                              ),
                            // 台账还没回来时不画「需要开通」：否则已开通用户会先看到
                            // 一帧营销态再跳成事件列表。
                            if (_cloudMode &&
                                !cloudPlaybackEffective &&
                                !cloudPlaybackPending)
                              Positioned.fill(
                                child: Center(
                                  child: _CloudUpsellHint(
                                    messages: cameraMessages,
                                  ),
                                ),
                              ),
                            // 存储卡回看当天没有录像：播放器区域给毛球空态，
                            // 而不是把设备侧建链失败（StartRecord 超时等）当错误
                            // 抛出来（用户口径 2026-10-13）。
                            // 2026-11-16 用户口径：「去掉当前日期暂无录像」——
                            // 播放器里只留「暂无回看」主文案，不再挂副文案；列表
                            // 空态同口径留空（见下方 `emptyCopy`）。
                            if (noRecordingsForDay)
                              Positioned.fill(
                                child: CameraOfflineStage(
                                  key: const ValueKey(
                                    'camera-card-review-no-recordings',
                                  ),
                                  title: cameraMessages.noPlaybackLabel,
                                  animationKeyPrefix:
                                      'camera-card-review-no-recordings-mascot',
                                  textScaler: deviceTextScaler,
                                ),
                              ),
                            // 卡回看设备离线：不隐藏播放器，在播放器内展示离线毛球效果。
                            if (!_cloudMode && _deviceOffline)
                              Positioned.fill(
                                child: CameraOfflineStage(
                                  key: const ValueKey(
                                    'camera-card-review-offline-stage',
                                  ),
                                  // 2026-10-30 用户口径：「设备离线文案改为，
                                  // 设备离线，请检查网络」，并删掉下面那行小文案。
                                  title: cameraMessages
                                      .deviceOfflineCheckNetworkLabel,
                                  animationKeyPrefix:
                                      'camera-card-review-offline-mascot',
                                  textScaler: deviceTextScaler,
                                ),
                              ),
                          ],
                        ),
                        _PlaybackToolbar(
                          day: _selectedDate,
                          cloudSelected: _cloudMode,
                          onPickDate: _pickDate,
                          onCloudTap: _enterCloudMode,
                          onCardTap: _exitCloudMode,
                          messages: cameraMessages,
                        ),
                        if (_cloudMode) ...[
                          if (cloudPlaybackEffective)
                            Expanded(
                              child: _buildCloudPlaybackContent(cameraMessages),
                            )
                          else if (cloudPlaybackPending)
                            // 权益台账首拉未回：先按加载态占位，不误画「未开通」。
                            Expanded(
                              child: _CardReviewLoadingState(
                                messages: cameraMessages,
                              ),
                            )
                          else ...[
                            Expanded(
                              child: _buildCloudComparisonContent(
                                cameraMessages,
                              ),
                            ),
                            // 未开通云回看：立即开通按钮固定在页面底部，附营销话术。
                            _CloudActivateBar(
                              onActivate: _openCloudService,
                              messages: cameraMessages,
                            ),
                          ],
                        ] else if (_deviceOffline) ...[
                          // 卡回看依赖设备接口，设备离线时无法使用（云回看不受影响）。
                          Expanded(
                            child: _CardReviewOfflineState(
                              messages: cameraMessages,
                            ),
                          ),
                        ] else ...[
                          // 初始数据未加载完时先展示毛球加载动画，加载完成后再展示完整界面。
                          if (showInitialLoading)
                            Expanded(
                              child: _CardReviewLoadingState(
                                messages: cameraMessages,
                              ),
                            )
                          else ...[
                            if (errorCopy != null)
                              _DayErrorBanner(
                                copy: errorCopy,
                                retryLabel: cameraMessages.retryLabel,
                                onRetry: () => unawaited(
                                  ref
                                      .read(
                                        cameraRecordStateProvider(
                                          _recordArgs,
                                        ).notifier,
                                      )
                                      .retryDay(),
                                ),
                              ),
                            _TimelineTickScope(
                              args: _recordArgs,
                              builder: (positionUtcMs, phase) {
                                // 游标对位语义与改造前页面一致（见被移除的
                                // positionTime/cursorTime 计算）：playing/
                                // buffering 期间跟随位置，仅限选中日附近，
                                // 跨日边界钳制到当天起止。
                                DateTime? cursorTime;
                                if (positionUtcMs > 0 &&
                                    (phase == CameraPlaybackPhase.playing ||
                                        phase ==
                                            CameraPlaybackPhase.buffering)) {
                                  final positionTime =
                                      DateTime.fromMillisecondsSinceEpoch(
                                        positionUtcMs,
                                        isUtc: true,
                                      ).toLocal();
                                  final dayStart = DateTime(
                                    _selectedDate.year,
                                    _selectedDate.month,
                                    _selectedDate.day,
                                  );
                                  final dayEnd = dayStart.add(
                                    const Duration(days: 1),
                                  );
                                  if (!positionTime.isBefore(dayStart) &&
                                      positionTime.isBefore(dayEnd)) {
                                    cursorTime = positionTime;
                                  } else if (!positionTime.isBefore(dayEnd) &&
                                      positionTime.isBefore(
                                        dayEnd.add(const Duration(hours: 1)),
                                      )) {
                                    cursorTime = dayEnd.subtract(
                                      const Duration(milliseconds: 1),
                                    );
                                  } else if (positionTime.isBefore(dayStart) &&
                                      !positionTime.isBefore(
                                        dayStart.subtract(
                                          const Duration(hours: 1),
                                        ),
                                      )) {
                                    cursorTime = dayStart;
                                  }
                                }
                                return PlaybackTimeline(
                                  day: _selectedDate,
                                  cursorPetImage: cursor?.walk,
                                  cursorPetIdleImage: cursor?.idle,
                                  // 本地文件解码失败：删掉坏文件，下次进页重下。
                                  onCursorImageError: () =>
                                      unawaited(_discardCursorFiles(breedId)),
                                  // 只有时间轴真在动时才让游标宠物走：播放中 / 拖动中。
                                  // 缓冲、暂停、结束都停住（时间轴没动，狗也不动）。
                                  cursorRunning:
                                      phase == CameraPlaybackPhase.playing ||
                                      _timelineDragging,
                                  segments: segments,
                                  events: events,
                                  selectedTime: cursorTime ?? _selectedTime,
                                  onCommitTime: _onTimelineCommit,
                                  onDragChanged: (dragging) {
                                    if (!mounted) return;
                                    setState(
                                      () => _timelineDragging = dragging,
                                    );
                                  },
                                  onVisibleRangeChanged: (fromUtc, toUtc) => ref
                                      .read(
                                        cameraRecordStateProvider(
                                          _recordArgs,
                                        ).notifier,
                                      )
                                      .ensureSegmentsWindow(fromUtc, toUtc),
                                );
                              },
                            ),
                            Expanded(
                              child: PlaybackEventList(
                                events: [
                                  for (final event in events)
                                    _DevicePlaybackEventRow(
                                      event,
                                      messages.cameraEventTypeLabel(
                                        event.eventType,
                                      ),
                                    ),
                                ],
                                playingEventId: _playingEventId,
                                total: stateMatchesDay
                                    ? recordState.eventsTotal
                                    : 0,
                                onTapEvent: (row) => _playEvent(row.event),
                                // 2026-11-25 用户口径（逐字）：「没有事件录像，下面
                                // 应该居中显示暂无事件录像的一行文案」——不管当天有
                                // 没有录像，只要事件列表是空的，就在列表区正中出一行
                                // 「暂无事件录像」（加载中仍留空，避免闪一下）。
                                emptyCopy: recordState.dayLoading
                                    ? ''
                                    : cameraMessages.noEventClipsLabel,
                                loading:
                                    recordState.dayLoading ||
                                    ((recordState.events?.isEmpty ?? true) &&
                                        recordState.segments == null),
                                onLoadMore: () => unawaited(
                                  ref
                                      .read(
                                        cameraRecordStateProvider(
                                          _recordArgs,
                                        ).notifier,
                                      )
                                      .loadMoreEvents(),
                                ),
                                moreLoading: recordState.eventsMoreLoading,
                                bottomPadding: 24,
                                messages: cameraMessages,
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                  // 横屏全屏只属于存储卡播放器：云回看的播放器自带全屏按钮。
                  if (_landscape && !_cloudMode)
                    Positioned.fill(
                      child: _LandscapePlaybackOverlay(
                        onBack: () => setState(() => _landscape = false),
                        messages: cameraMessages,
                        video: _PlaybackVideoSurface(
                          width: width,
                          height: videoHeight,
                          playerIdFuture: playback.playerIdFuture,
                          playing: playbackPhase == CameraPlaybackPhase.playing,
                          paused: playbackPhase == CameraPlaybackPhase.paused,
                          muted: _muted,
                          overlayText: noRecordingsForDay ? null : overlayText,
                          errorText: noRecordingsForDay || showInitialLoading
                              ? null
                              : playbackError,
                          onPlayPause: _onTogglePlayPause,
                          onToggleMute: _onToggleMute,
                          onRetry: noRecordingsForDay || !playbackCanRetry
                              ? null
                              : _retryPlayback,
                          onToggleLandscape: () =>
                              setState(() => _landscape = false),
                          landscape: true,
                          messages: cameraMessages,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// 卡回看页云分签未开通时的宠物向权益对比：标题 + 一行解释 + 短句对比表。
  ///
  /// 2026-11-12 第二版（用户口径：「表格改完之后更丑了……重新设计一下」）：上一版
  /// 标题上方压渐变饰条、表格铺整列高亮；这一版把重量还给「标题 → 解释 → 表」的
  /// 阅读顺序，对比表本身见 `CloudComparisonTable` 第二版。
  Widget _buildCloudComparisonContent(CameraMessageCatalog messages) {
    // 2026-11-25 用户口径（逐字）：「回看的下面的宠物影像那个部分改为是为什么选
    // 云回看模块的轮播，就是上面的文案就在宠物影像那一段，下面就是图片，然后滚动
    // 轮播」——原来「宠物影像 · 云回看对比存储卡」标题 + 对比表整块下线，换成
    // 开通页同一份「为什么选云回看」数据源的横向轮播。
    return const SingleChildScrollView(
      key: ValueKey('camera-card-review-cloud-comparison'),
      primary: false,
      clipBehavior: Clip.hardEdge,
      padding: EdgeInsets.fromLTRB(16, 18, 16, 24),
      child: CloudStorageBenefits(carousel: true),
    );
  }

  Widget _buildCloudPlaybackContent(CameraMessageCatalog messages) {
    final snapshot = _cloudEventsSnapshot;
    final events = <CloudPlaybackEvent>[
      for (final event in snapshot.events)
        CloudPlaybackEvent(
          event: event,
          title: _cloudEventTitle(event, messages),
        ),
    ];
    return CloudPlaybackEventList(
      key: const ValueKey('camera-card-review-cloud-playback'),
      events: events,
      playingEventId: _cloudPlayingEvent?.id,
      // 「正在播放」条只在真的能播的事件上出现，避免把没有云录像的事件也说成在播。
      playingEvent: _cloudPlayingEvent != null && _cloudPlayingEvent!.hasVideo
          ? _cloudPlayingEvent
          : null,
      onTapEvent: _playCloudEvent,
      emptyCopy: messages.noCloudEventsForDayLabel,
      title: messages.cloudEventsTitle(events.length),
      loading: snapshot.loading,
      failureCopy: snapshot.failed ? messages.cloudEventsLoadFailedLabel : null,
      onRetry: () => _requestCloudLoad(force: true),
      bottomPadding: 24,
      messages: messages,
    );
  }

  /// 云回看事件标题：全能 AI 分析标题 > 命中的关注项名称 > 兜底文案。
  String _cloudEventTitle(CameraEvent event, CameraMessageCatalog messages) {
    final analysis = event.aiAnalysis;
    if (analysis != null && analysis.hasContent) return analysis.title;
    if (event.focusTitles.isNotEmpty) return event.focusTitles.first;
    return messages.defaultEventTitle;
  }
}

/// 卡回看事件行适配器：把设备直查事件映射为事件列表通用行模型。
final class _DevicePlaybackEventRow implements PlaybackEventRow {
  const _DevicePlaybackEventRow(this.event, this.titleLabel);

  final DeviceEventItem event;
  final String titleLabel;

  @override
  String get id => '${event.eventId}';

  @override
  DateTime get time => event.startUtc.toLocal();

  @override
  String get title => titleLabel;

  @override
  String get imageUrl => event.imageUrl;
}

class _CardReviewHeader extends StatelessWidget {
  const _CardReviewHeader({required this.onBack, required this.messages});

  final VoidCallback onBack;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: devicePageHeaderPadding(context),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: 0,
            child: DevicePrototypeBackButton(
              key: const ValueKey('camera-card-review-back'),
              onTap: onBack,
            ),
          ),
          Text(
            messages.cardReviewTitle,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              // 2026-11-12：页头标题统一 20。
              fontSize: PetTextSize.pageTitle,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ],
      ),
    );
  }
}

/// 云回看播放区（真实云存视频）。
///
/// * 选中事件有云存视频 → 用全 App 统一的云视频播放器播放（自带进度/全屏/重试）；
/// * 选中事件没有云存视频 → 展示事件抓图并说明「该事件暂无云录像」；
/// * 还没选事件 → 提示「选择云回看事件开始播放」。
///
/// 云回看列表此前是本地伪随机事件：点一下只改内存高亮、播放区永远是黑块，
/// 表现为「点了没反应」。这里换成真实事件抓图 + `videoUrl` 播放。
class _CloudPlaybackStage extends StatelessWidget {
  const _CloudPlaybackStage({
    required this.width,
    required this.height,
    required this.event,
    required this.playing,
    required this.messages,
    required this.onTogglePlaying,
  });

  final double width;
  final double height;
  final CloudPlaybackEvent? event;
  final bool playing;
  final CameraMessageCatalog messages;
  final VoidCallback onTogglePlaying;

  @override
  Widget build(BuildContext context) {
    final current = event;
    if (current != null && current.hasVideo) {
      return ClipRect(
        child: SizedBox(
          width: width,
          height: height,
          child: DeviceMessageCloudVideoPreview(
            key: ValueKey('camera-card-review-cloud-video-${current.id}'),
            type: DeviceKind.camera,
            videoUrl: current.videoUrl,
            imageUrl: current.imageUrl.trim().isEmpty ? null : current.imageUrl,
            playing: playing,
            onToggle: onTogglePlaying,
          ),
        ),
      );
    }
    return SizedBox(
      width: width,
      height: height,
      child: ColoredBox(
        color: const Color(0xFF111827),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (current != null && current.imageUrl.trim().isNotEmpty)
              PetNetworkImage(
                url: current.imageUrl,
                decodeWidth: 1080,
                fallback: const _CloudStageCoverPlaceholder(),
                loadingFallback: const _CloudStageCoverPlaceholder(),
              )
            else
              const _CloudStageCoverPlaceholder(),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  current == null
                      ? messages.chooseCloudEventHint
                      : messages.noCloudVideoForEventHint,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.onCoral,
                    fontSize: PetTextSize.label,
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

/// 云回看播放区占位：无抓图 / 还没选事件。
class _CloudStageCoverPlaceholder extends StatelessWidget {
  const _CloudStageCoverPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: ComicIcon(LucideIcons.video, size: 30, color: Color(0x66827A73)),
    );
  }
}

class _PlaybackVideoSurface extends StatefulWidget {
  const _PlaybackVideoSurface({
    required this.width,
    required this.height,
    required this.playerIdFuture,
    required this.playing,
    required this.paused,
    required this.muted,
    required this.overlayText,
    required this.errorText,
    required this.onPlayPause,
    required this.onToggleMute,
    required this.onRetry,
    required this.onToggleLandscape,
    required this.landscape,
    required this.messages,
    this.controlsInitiallyVisible = true,
  });

  final double width;
  final double height;
  final Future<int>? playerIdFuture;
  final bool playing;
  final bool paused;
  final bool muted;
  final String? overlayText;
  final String? errorText;
  final VoidCallback onPlayPause;
  final VoidCallback onToggleMute;
  final VoidCallback? onRetry;
  final VoidCallback onToggleLandscape;
  final bool landscape;
  final CameraMessageCatalog messages;

  /// 播放控件（播放 / 声音 / 全屏）进入时是否可见。
  ///
  /// 2026-11-16 用户口径：「云回看的播放器上面的播放、声音、放大的 icon，
  /// 默认是隐藏状态」——云回看未开通时的播放器只是权益占位（没有可播会话，
  /// 控件也无事可做），因此传入 false，进入即隐藏。
  ///
  /// 2026-11-25 用户口径（逐字）：「进入回看页面，不应该视频播放器直接就显示出
  /// 播放、声音、全屏图标，应该是播放出来视频了才显示」——卡回看分签也改成
  /// **进入即隐藏**，等播放状态真正起来（`playing` 变 true）后再亮出来。
  final bool controlsInitiallyVisible;

  @override
  State<_PlaybackVideoSurface> createState() => _PlaybackVideoSurfaceState();
}

class _PlaybackVideoSurfaceState extends State<_PlaybackVideoSurface> {
  /// 控制栏显隐：对齐主流播放器，点击画面切换显示/隐藏，播放中显示后
  /// 2.5s 自动隐藏；暂停/缓冲/未播放时控件常驻。初始值由
  /// [widget.controlsInitiallyVisible] 决定（两个分签进入时都是隐藏），
  /// 视频真正播起来后自动亮出一次。
  bool _controlsVisible = true;
  Timer? _controlsTimer;

  /// 画面是否真的播出来过：只有已经进入播放 / 暂停（会话建好、开始出画面）才算。
  ///
  /// 加载中、当天无录像（`overlayText`）、建链失败（`errorText`）、云回看占位
  /// （没有会话）这些都不算——这些状态下播放 / 声音 / 全屏三个控件**根本不存在**，
  /// 点画面也不会把它们叫出来（用户口径 2026-11-25：「没有视频播放出来就没有，
  /// 点击视频也不要有」）。
  bool get _hasVideo => widget.playing || widget.paused;

  static const _controlsAutoHideDelay = Duration(milliseconds: 2500);

  @override
  void initState() {
    super.initState();
    _controlsVisible = widget.controlsInitiallyVisible;
    // 进入时若已经在播（自动起播 / 从推送恢复），首帧之后再把控件亮出来，
    // 与「播出来才显示」同一口径（见 didUpdateWidget）。
    if (widget.playing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !widget.playing) return;
        _showControls();
      });
    }
  }

  @override
  void didUpdateWidget(covariant _PlaybackVideoSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 云回看 ↔ 存储卡分签切换时播放器用的是同一个 State，进入口径也跟着切：
    // 两个分签现在都是「进入即隐藏」，切换时把控件收回去，等各自播放起来再亮出
    //（见下方 `playing` 分支）。
    if (oldWidget.controlsInitiallyVisible != widget.controlsInitiallyVisible) {
      _controlsTimer?.cancel();
      _controlsVisible = widget.controlsInitiallyVisible;
    }
    // 画面没了（播放结束 / 回到无录像态）就把控件彻底收回：它们本来就不该存在。
    if ((oldWidget.playing || oldWidget.paused) && !_hasVideo) {
      _controlsTimer?.cancel();
      _controlsVisible = false;
    }
    if (oldWidget.playing != widget.playing) {
      if (widget.playing) {
        // 2026-11-25 用户口径（逐字）：「进入回看页面，不应该视频播放器直接就
        // 显示出播放、声音、全屏图标，应该是播放出来视频了才显示」——控件在
        // 进入时不存在，等这一帧真正播起来（phase → playing）才亮出来，
        // 随后按主流播放器节奏 2.5s 自动收起。
        _controlsTimer?.cancel();
        _controlsVisible = true;
        _restartAutoHideTimer();
      } else {
        // 暂停 / 缓冲不主动收起，交给点击画面切换（主流播放器口径）。
        _controlsTimer?.cancel();
      }
    }
  }

  @override
  void dispose() {
    _controlsTimer?.cancel();
    super.dispose();
  }

  void _handleTap() {
    // 没有视频画面时点击不动：控件不存在，也不弹（用户口径 2026-11-25）。
    if (!_hasVideo) return;
    if (_controlsVisible) {
      _controlsTimer?.cancel();
      setState(() => _controlsVisible = false);
    } else {
      _showControls();
    }
  }

  void _showControls() {
    if (!_hasVideo) return;
    _controlsTimer?.cancel();
    setState(() => _controlsVisible = true);
    _restartAutoHideTimer();
  }

  /// 播放中显示控件后定时隐藏；非播放态（暂停/缓冲/等待选择）控件常驻。
  void _restartAutoHideTimer() {
    _controlsTimer?.cancel();
    if (!widget.playing) return;
    _controlsTimer = Timer(_controlsAutoHideDelay, () {
      if (!mounted) return;
      setState(() => _controlsVisible = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final overlayDuration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 200);
    return Container(
      width: widget.landscape ? null : widget.width,
      height: widget.landscape ? null : widget.height,
      color: const Color(0xFF111827),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 用播放器 future 作为 Key：每次重建会话都会创建全新平台视图，
          // 避免 Flutter 复用旧 AndroidView/iOS 视图导致新播放器未绑定黑屏。
          if (widget.playerIdFuture != null)
            WebRtcPlaybackView(
              key: ValueKey<Future<int>?>(widget.playerIdFuture),
              playerIdFuture: widget.playerIdFuture!,
              placeholder: const Center(
                child: ComicIcon(
                  LucideIcons.video,
                  size: 30,
                  color: Color(0x66827A73),
                ),
              ),
            )
          else
            const Center(
              child: ComicIcon(
                LucideIcons.video,
                size: 30,
                color: Color(0x66827A73),
              ),
            ),
          // 整块点击层：点击画面切换控件显隐；控件自身手势优先消费。
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _handleTap,
            ),
          ),
          if (widget.overlayText != null)
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  widget.overlayText!,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.onCoral,
                    fontSize: PetTextSize.label,
                  ),
                ),
              ),
            ),
          if (widget.errorText != null)
            Center(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.errorText!,
                      textAlign: TextAlign.center,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.onCoral,
                        fontSize: PetTextSize.label,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (widget.onRetry != null)
                      GestureDetector(
                        key: const ValueKey(
                          'camera-card-review-playback-retry',
                        ),
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.onRetry,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          child: Text(
                            widget.messages.reconnectLabel,
                            textScaler: deviceTextScaler,
                            style: const TextStyle(
                              color: PetColors.playbackAccent,
                              fontSize: PetTextSize.label,
                              fontWeight: PetTextWeight.heavy,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          // 没有画面就不渲染这一层（不是 opacity 0 的隐藏）：它不该存在，
          // 点击画面也不会让它出现。
          if (_hasVideo)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                ignoring: !_controlsVisible,
                child: ExcludeSemantics(
                  excluding: !_controlsVisible,
                  child: AnimatedOpacity(
                    opacity: _controlsVisible ? 1 : 0,
                    duration: overlayDuration,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0, 0.45, 1],
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.16),
                            Colors.black.withValues(alpha: 0.58),
                          ],
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          18,
                          16,
                          widget.landscape ? 18 : 10,
                        ),
                        child: Row(
                          children: [
                            _VideoControl(
                              semanticLabel: widget.playing
                                  ? widget.messages.pauseLabel
                                  : widget.paused
                                  ? widget.messages.resumeLabel
                                  : widget.messages.playLabel,
                              onTap: widget.onPlayPause,
                              child: ComicIcon(
                                widget.playing
                                    ? LucideIcons.pause
                                    : LucideIcons.play,
                                size: 22,
                                color: PetColors.onCoral,
                              ),
                            ),
                            const Spacer(),
                            _VideoControl(
                              semanticLabel: widget.muted
                                  ? widget.messages.unmuteLabel
                                  : widget.messages.muteLabel,
                              onTap: widget.onToggleMute,
                              child: ComicIcon(
                                widget.muted
                                    ? LucideIcons.volumeX
                                    : LucideIcons.volume2,
                                size: 22,
                                color: PetColors.onCoral,
                              ),
                            ),
                            _VideoControl(
                              semanticLabel: widget.landscape
                                  ? widget.messages.exitLandscapeLabel
                                  : widget.messages.enterLandscapeLabel,
                              onTap: widget.onToggleLandscape,
                              child: ComicIcon(
                                widget.landscape
                                    ? LucideIcons.minimize
                                    : LucideIcons.maximize,
                                size: 22,
                                color: PetColors.onCoral,
                              ),
                            ),
                          ],
                        ),
                      ),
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

class _VideoControl extends StatelessWidget {
  const _VideoControl({
    required this.semanticLabel,
    required this.child,
    this.onTap,
  });

  final String semanticLabel;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return PetMediaTapTarget(
      semanticsLabel: semanticLabel,
      onTap: onTap,
      child: child,
    );
  }
}

class _PlaybackToolbar extends StatelessWidget {
  const _PlaybackToolbar({
    required this.day,
    required this.cloudSelected,
    required this.onPickDate,
    required this.onCloudTap,
    required this.onCardTap,
    required this.messages,
  });

  final DateTime day;
  final bool cloudSelected;
  final VoidCallback onPickDate;
  final VoidCallback onCloudTap;
  final VoidCallback onCardTap;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('camera-card-review-toolbar'),
      color: PetColors.onCoral,
      height: 48,
      // 2026-11-12：工具栏右端的日期按钮与返回键同一条对称口径（12dp +
      // 横屏安全区），不再是 14。
      padding: EdgeInsets.only(
        left: 12 + MediaQuery.paddingOf(context).left,
        right: 12 + MediaQuery.paddingOf(context).right,
      ),
      child: Row(
        children: [
          _PlaybackSourceCapsule(
            cloudSelected: cloudSelected,
            onCloudTap: onCloudTap,
            onCardTap: onCardTap,
            messages: messages,
          ),
          // 2026-11-12 用户口径：「云回看分签下不要隐藏日期按钮」——卡回看 /
          // 云回看两个分签都保留右侧日期入口（云回看的日期点走平台事件日历，
          // 见 `_PlaybackCalendarSheet.cloudArgs`）。
          const Spacer(),
          Semantics(
            button: true,
            label: messages.chooseDateLabel,
            child: GestureDetector(
              key: const ValueKey('camera-card-review-date'),
              behavior: HitTestBehavior.opaque,
              onTap: onPickDate,
              // 2026-11-25 用户口径（逐字）：「删除右边的日期的图标，然后不要带框的
              // 边，就是一个日期，右边带一个下箭头」——去掉左侧那枚日历贴纸、白色
              // 胶囊底、发丝描边与暖影，只留日期文字 + 一枚下箭头（触控高度仍 34）。
              child: SizedBox(
                height: 34,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${day.year}-${twoDigits(day.month)}-${twoDigits(day.day)}',
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.label,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const ComicIcon(
                      LucideIcons.chevronDown,
                      size: 18,
                      color: PetColors.textNeutral,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 卡回看初始数据加载动画：毛球形象 + 进度条，加载完成后展示完整界面。
class _CardReviewLoadingState extends StatelessWidget {
  const _CardReviewLoadingState({required this.messages});

  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const ValueKey('camera-card-review-loading'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MaoqiuButlerOrb(
            size: 96,
            animationKeyPrefix: 'camera-card-review-loading-mascot',
          ),
          const SizedBox(height: 14),
          Text(
            messages.loadingReviewDataLabel,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              // 2026-11-25 用户口径（逐字）：「毛小球正在加载回看数据的文案咋不是
              // 灰色的文案」——原来取 `textSecondary`（#5F7568，带绿调），与全 App
              // 收敛到中性灰的次级文字不一致；改同档中性灰 `textNeutral`（#7C7671）。
              color: PetColors.textNeutral,
              fontSize: PetTextSize.label,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.medium,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: 168,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: const LinearProgressIndicator(
                key: ValueKey('camera-card-review-loading-progress'),
                minHeight: 4,
                color: PetColors.playbackAccent,
                backgroundColor: PetColors.playbackAccentSoft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 卡回看设备离线（存储卡）：内容区补充说明文案（主离线视觉在播放器内）。
class _CardReviewOfflineState extends StatelessWidget {
  const _CardReviewOfflineState({required this.messages});

  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const ValueKey('camera-card-review-offline'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Text(
          messages.offlineDetailLabel,
          textAlign: TextAlign.center,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: PetColors.textSecondary,
            fontSize: PetTextSize.label,
            height: PetTextHeight.body,
            fontWeight: PetTextWeight.medium,
          ),
        ),
      ),
    );
  }
}

/// 卡回看当日查询失败横幅：数据接口失败时展示原因与重试入口。
class _DayErrorBanner extends StatelessWidget {
  const _DayErrorBanner({
    required this.copy,
    required this.retryLabel,
    required this.onRetry,
  });

  final String copy;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('camera-card-review-day-error'),
      width: double.infinity,
      color: PetColors.playbackAccentSoft,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      child: Row(
        children: [
          const ComicIcon(
            LucideIcons.info,
            size: 15,
            color: PetColors.playbackAccent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              copy,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetTextSize.caption,
                fontWeight: PetTextWeight.medium,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            key: const ValueKey('camera-card-review-day-retry'),
            behavior: HitTestBehavior.opaque,
            onTap: onRetry,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Text(
                retryLabel,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.playbackAccent,
                  fontSize: PetTextSize.caption,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaybackSourceCapsule extends StatelessWidget {
  const _PlaybackSourceCapsule({
    required this.cloudSelected,
    required this.onCloudTap,
    required this.onCardTap,
    required this.messages,
  });

  /// 控件总高：工具栏 48dp 里居中放 34dp（上下各 7dp），与标题栏其它控件同档。
  static const _trackHeight = 34.0;

  /// 轨道总宽：两档各约 56dp，容得下「云回看 / 存储卡」（英文档由共享分段控件的
  /// 单行省略收口）。
  static const _trackWidth = 120.0;

  final bool cloudSelected;
  final VoidCallback onCloudTap;
  final VoidCallback onCardTap;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    // 2026-11-25 用户口径（逐字）：「云回看、存储卡的按钮对了，但是圆角太大了，
    // 然后不要带框」→「圆角太小了，然后高度太高了」——材质保留任务中心那枚
    // **珊瑚 3D 实体键**（`thumbDepth: 4` + 珊瑚柔影），不要轨道框
    //（`trackless: true`）；圆角取 [PetRadius.glassControl]（14，介于上一版
    // 15 与 12 之间），控件高从 44 收到 34。
    //
    // 无轨道时选中片直接用整条高度，内衬不再参与布局，故 `trackInset: 0`：
    // 共享组件按「圆角 − 内衬」算选中片圆角，传 0 才不会把 14 再扣成 10。
    return SizedBox(
      width: _trackWidth,
      child: PetSegmentTabs<bool>(
        value: cloudSelected,
        tabs: [
          (true, messages.cloudPlaybackLabel),
          (false, messages.memoryCardLabel),
        ],
        onChanged: (cloud) {
          if (cloud) {
            onCloudTap();
          } else {
            onCardTap();
          }
        },
        height: _trackHeight,
        trackless: true,
        trackInset: 0,
        radius: PetRadius.glassControl,
        thumbDepth: 4,
        // 2026-11-25 用户口径（逐字）：「为啥云回看、存储卡的切换按钮下面的阴影
        // 被裁剪了」——无轨道时选中键的珊瑚柔影（blur 13 / offset 5）会画到工具栏
        // 48dp 之外，被下面的列表内容盖掉一截，看起来像被裁。按无轨道分段控件的
        // 既有口径（「能不能吃」那三档、福利中心同款）关掉柔影，只留 4dp 底座与
        // 底座投影——体积感还在，溢出也收在工具栏内。
        thumbShadow: false,
        // 无轨道时共享组件仍会按「轨道内腔」裁一层 `ClipRRect`；这里必须关掉，
        // 否则 4dp 底座向下溢出的那截会被裁掉（上一次换皮肤时踩过）。
        clipThumbShadows: false,
      ),
    );
  }
}

/// 播放器中间未开通云回看提示：只提示用户需要开通云回看，
/// 不放「立即开通」按钮（开通入口固定在页面底部 [_CloudActivateBar]）。
class _CloudUpsellHint extends StatelessWidget {
  const _CloudUpsellHint({required this.messages});

  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: const ValueKey('camera-card-review-cloud-banner'),
      color: PetColors.cloudUpsellScrim,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 2026-11-25 用户口径（逐字，附「云回看.png」素材）：「需要开通云
                // 回看的提示上面的图标要引用这个」——原来那枚「珊瑚渐变圆 + 云朵
                // 字形」整块下线，换成这张 3D 云回看贴纸（蓝云 + 播放三角 + 橙色
                // 回看箭头）；贴纸自带立体感，不再叠底板/描边/落影。
                Image.asset(
                  PetAssets.cloudPlaybackUpsellIcon,
                  // 2026-11-25 用户口径（逐字）：「需要开通云回看的提示上面的
                  // 图标太大了」——96 → 72dp（原来那枚渐变圆是 58dp，插画留白
                  // 多一些，取 72 与下方文案的分量相当）。
                  width: 72,
                  height: 72,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true,
                ),
                const SizedBox(height: 14),
                Text(
                  messages.cloudRequiredTitle,
                  textAlign: TextAlign.center,
                  textScaler: deviceTextScaler,
                  // 2026-11-16 用户口径：「暂无回看」与「需要开通云回看」两句
                  // 播放器空态主文案统一用一个字体和字号——这里与
                  // `CameraOfflineStage` 的播放器主文案同档（`PetType.bodyLarge`
                  // = 16 / w700 / 纯白），两处不再各写一档（20/w800 → 16/w700）。
                  style: const TextStyle(
                    color: PetColors.onCoral,
                    fontSize: PetTextSize.bodyLarge,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.bold,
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

/// 页面底部「立即开通」栏：云回看未开通时固定展示。
///
/// 2026-11-12 视觉改版：去掉按钮上方的营销话术之后，这一栏只剩一枚满宽主行动按钮；
/// 材质换成全 App 唯一的 [PetPrimaryActionButton]（品牌渐变 + 柔影 + 按压缩放），
/// 与云回看开通页的「确认支付」同一档，页面底部不再是一枚孤零零的扁平色块。
/// 白底栏加了一层朝上的柔影（[PetShadows.bottomBarUp]），滚动内容从按钮下缘掠过时
/// 有明确的分层，不必靠一条硬描边。
class _CloudActivateBar extends StatelessWidget {
  const _CloudActivateBar({required this.onActivate, required this.messages});

  final VoidCallback onActivate;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final bottom = petFooterSafeBottom(context);
    return Container(
      key: const ValueKey('camera-card-review-cloud-cta'),
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + bottom),
      decoration: BoxDecoration(
        color: PetColors.surface,
        // 2026-11-25 用户口径（逐字）：「立即开通的按钮色白色卡片上面没有圆角」
        // ——底部白栏补上顶部两角圆角（原来整条是直角，和白卡体系不搭）。
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(PetRadius.card),
        ),
        border: const Border(top: BorderSide(color: PetColors.playbackDivider)),
        boxShadow: PetShadows.bottomBarUp,
      ),
      child: PetPrimaryActionButton(
        label: messages.cloudActivateShortLabel,
        semanticLabel: messages.cloudActivateLabel,
        onTap: onActivate,
        // 2026-11-25 用户口径（逐字）：「云回看里面的底部导航栏的立即开通按钮和
        // 云回看服务页一样大」——高度与开通页底栏按钮对齐（52）。
        height: 52,
        radius: PetRadius.control,
        fontSize: PetTextSize.button,
        // 2026-11-25 用户口径（逐字）：「下面的立即开通按钮不要带有图标」——原来
        // 主按钮前置一枚同色系云朵图标，现在整块去掉，只留文案。
      ),
    );
  }
}

class _LandscapePlaybackOverlay extends StatelessWidget {
  const _LandscapePlaybackOverlay({
    required this.onBack,
    required this.video,
    required this.messages,
  });

  final VoidCallback onBack;
  final Widget video;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.paddingOf(context).top;
    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: AspectRatio(aspectRatio: 16 / 9, child: video),
          ),
          Positioned(
            top: safeTop + 8,
            left: 12,
            child: Semantics(
              button: true,
              label: messages.exitLandscapeLabel,
              child: IconButton(
                key: const ValueKey('camera-card-review-landscape-back'),
                onPressed: onBack,
                icon: const BackArrowIcon(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaybackCalendarSheet extends ConsumerStatefulWidget {
  const _PlaybackCalendarSheet({
    required this.args,
    required this.selected,
    this.cloudArgs,
  });

  final CameraRecordArgs args;
  final DateTime selected;

  /// 非空 = 云回看分签的日期选择：可用日期（打点 / 可选）来自平台事件存储
  /// （`QueryEventDays`），与卡回看的设备直查录像日历完全独立。
  final CameraEventsArgs? cloudArgs;

  @override
  ConsumerState<_PlaybackCalendarSheet> createState() =>
      _PlaybackCalendarSheetState();
}

class _PlaybackCalendarSheetState
    extends ConsumerState<_PlaybackCalendarSheet> {
  late DateTime _month;
  final DateTime _today = DateTime.now();

  bool get _cloud => widget.cloudArgs != null;

  @override
  void initState() {
    super.initState();
    _month = DateTime(widget.selected.year, widget.selected.month);
    final cloudArgs = widget.cloudArgs;
    if (cloudArgs == null || cloudArgs.license.trim().isEmpty) return;
    // 云回看的事件日历一次覆盖近一年（`loadEventDays`），打开面板时按需拉一次。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = ref.read(cameraEventsStateProvider(cloudArgs));
      if (state.eventDaysUtc.isEmpty && !state.eventDaysLoading) {
        unawaited(
          ref
              .read(cameraEventsStateProvider(cloudArgs).notifier)
              .loadEventDays(),
        );
      }
    });
  }

  void _changeMonth(int delta) {
    final next = DateTime(_month.year, _month.month + delta);
    setState(() => _month = next);
    // 云回看的事件日历一次取近一年，按月切换不重新请求。
    if (_cloud) return;
    unawaited(
      ref
          .read(cameraRecordStateProvider(widget.args).notifier)
          .loadCalendarMonth(next),
    );
  }

  bool get _isCurrentMonthLoaded {
    final loaded = ref
        .watch(cameraRecordStateProvider(widget.args))
        .calendarMonth;
    return loaded != null &&
        loaded.year == _month.year &&
        loaded.month == _month.month;
  }

  @override
  Widget build(BuildContext context) {
    final cloudArgs = widget.cloudArgs;
    final state = ref.watch(cameraRecordStateProvider(widget.args));
    final cloudState = cloudArgs == null
        ? null
        : ref.watch(cameraEventsStateProvider(cloudArgs));
    final messages = ref.watch(cameraMessagesProvider);
    final monthLoaded = _isCurrentMonthLoaded;
    final calendarLoading = cloudArgs == null
        ? state.calendarLoading
        : (cloudState?.eventDaysLoading ?? false);
    final recordDays = cloudArgs == null && monthLoaded
        ? state.recordDaysUtc
        : const <DateTime>{};
    final eventDays = cloudArgs == null && monthLoaded
        ? state.eventDaysUtc
        : const <DateTime>{};
    final cloudDays = cloudArgs == null
        ? const <DateTime>{}
        : (cloudState?.eventDaysUtc ?? const <DateTime>{});
    final canGoNext =
        _month.year < _today.year ||
        (_month.year == _today.year && _month.month < _today.month);
    // 复用全项目统一日历弹层（快乐时光/宠物日记同款）：这里只渲染面板本体
    // （`overlay: false`），遮罩与点击外部关闭由调用方的
    // `showInstantScrimBottomSheet` 提供——遮罩第一帧就到位，不会跟着面板
    // 从下往上滑入；月份数据加载中只在月份标题旁出小圈，失败不再在日期格下方
    // 出重试行（见下方 2026-11-25 口径）。
    return PetCalendarSheet(
      keyPrefix: 'camera-card-review',
      overlay: false,
      closeSemanticLabel: messages.closeLabel,
      year: _month.year,
      month: _month.month,
      title: messages.chooseDateLabel,
      monthTitle: messages.calendarMonthTitle(_month),
      weekdays: messages.calendarWeekdays,
      canGoPrevious: true,
      canGoNext: canGoNext,
      loading: calendarLoading,
      // 2026-11-25 用户口径（逐字）：「选择日期的弹窗下面为啥会有加载失败的提示，
      // 删除，选择日期弹窗应该都是正常的可以来回切换，那天没数据就没数据」——
      // 不再把月份数据加载失败（`failureLabel` / `onRetry`）渲染到日期格下方；
      // 面板只保留月份切换、星期栏与日期格。
      onClose: () => Navigator.of(context).pop(),
      onPreviousMonth: () => _changeMonth(-1),
      onNextMonth: () => _changeMonth(1),
      dayCellBuilder: (context, date) {
        final dayUtc = DateTime.utc(date.year, date.month, date.day);
        // 卡回看 = 录像日历 ∪ 事件日历；云回看 = 平台事件日历（有云事件的日子）。
        final available = cloudArgs == null
            ? recordDays.contains(dayUtc) || eventDays.contains(dayUtc)
            : cloudDays.contains(dayUtc);
        return PetCalendarDayCell(
          date: date,
          selected: isSameDay(date, widget.selected),
          today: isSameDay(date, _today),
          // 有录像或事件的日期只打一个点（合并原录像/事件双点）。
          dotColors: [if (available) PetColors.playbackAccent],
          hideDotsWhenSelected: true,
          // 2026-11-25 用户口径（逐字）：「选择日期弹窗应该都是正常的可以来回
          // 切换，那天没数据就没数据」——没数据的日子不再置灰、不再不可点：
          // 整月日期一律可选，只有「有没有圆点」区分当天有没有录像 / 云事件；
          // 点进没数据的日子，播放区自己出「当前时间无视频」那套空态。
          disabled: false,
          label: messages.dateLabel(date),
          onTap: () => Navigator.of(context).pop(date),
        );
      },
    );
  }
}

/// 时间轴 tick scope：只订阅播放 tick 字段（`positionUtcMs/phase`），
/// 200ms 位置时钟只重建 PlaybackTimeline 子树（游标对位/行走动画）；
/// 时间轴静态数据（分段/事件/回调等）由页面闭包注入。
class _TimelineTickScope extends ConsumerWidget {
  const _TimelineTickScope({required this.args, required this.builder});

  final CameraRecordArgs args;

  /// 时间轴构建器：页面把 tick 无关的静态参数封进闭包，tick 变化时仅以
  /// （位置毫秒/相位）驱动本子树重建并计算游标。
  final Widget Function(int positionUtcMs, CameraPlaybackPhase phase) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tick = ref.watch(
      cameraPlaybackStateProvider(
        args,
      ).select((s) => (positionUtcMs: s.positionUtcMs, phase: s.phase)),
    );
    return builder(tick.positionUtcMs, tick.phase);
  }
}
