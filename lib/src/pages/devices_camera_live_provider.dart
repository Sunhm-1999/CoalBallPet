import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../analytics/analytics_sampler.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/realtime_providers.dart';
import '../config/app_log.dart';
import '../media/network_change_monitor.dart';
import '../webrtc/webrtc_live_bridge.dart';
import '../webrtc/webrtc_live_models.dart';
import 'devices_camera_snapshot_provider.dart';

final class DeviceCameraLiveState {
  const DeviceCameraLiveState({
    this.active = false,
    this.playerIdFuture,
    this.playerId,
    this.playerState = WebRtcPlayerState.idle,
    this.error,
    this.mode,
    this.talkActive = false,
    this.talkBusy = false,
  });

  final bool active;
  final Future<int>? playerIdFuture;
  final int? playerId;
  final WebRtcPlayerState playerState;
  final String? error;

  /// 当前会话请求的 `Mode`（`"relay"` / `"p2p"` / null）。
  final String? mode;

  final bool talkActive;
  final bool talkBusy;

  DeviceCameraLiveState copyWith({
    bool? active,
    Object? playerIdFuture = _unset,
    Object? playerId = _unset,
    WebRtcPlayerState? playerState,
    Object? error = _unset,
    Object? mode = _unset,
    bool? talkActive,
    bool? talkBusy,
  }) {
    return DeviceCameraLiveState(
      active: active ?? this.active,
      playerIdFuture: identical(playerIdFuture, _unset)
          ? this.playerIdFuture
          : playerIdFuture as Future<int>?,
      playerId: identical(playerId, _unset) ? this.playerId : playerId as int?,
      playerState: playerState ?? this.playerState,
      error: identical(error, _unset) ? this.error : error as String?,
      mode: identical(mode, _unset) ? this.mode : mode as String?,
      talkActive: talkActive ?? this.talkActive,
      talkBusy: talkBusy ?? this.talkBusy,
    );
  }

  static const Object _unset = Object();
}

final class DeviceCameraLiveControllerNotifier
    extends Notifier<DeviceCameraLiveState> {
  /// 设备端「会话被占用/尚未就绪」这类错误的自动重试次数。
  ///
  /// 设备只允许有限路 WebRTC 会话（当前 3 路），回看/返回直播频繁切换时，
  /// StartWebRTC 可能被设备以 `Code -3/-4` 拒绝；这类错误重试即可恢复，
  /// 不需要用户手动点「刷新」。
  ///
  /// 设备整机断网时平台回 `device response timed out`（单次最长 10s），恢复后
  /// 重发即可；按 3.2s 间隔重试 12 次，快速失败场景也能覆盖约 40s 的断网窗口
  /// （真机 11-05 13:48：设备 30s 后回来，App 只发了一次就停手）。
  static const int _maxTransientRestarts = 12;
  static const Duration _firstTransientRetryDelay = Duration(
    milliseconds: 1200,
  );
  static const Duration _secondTransientRetryDelay = Duration(
    milliseconds: 3200,
  );

  /// 设备把会话关掉（例如被新会话替换）后自动重开的延迟。
  static const Duration _stoppedRestartDelay = Duration(milliseconds: 600);

  WebRtcLiveBridge? _bridge;
  // ignore: cancel_subscriptions — 见 _disposeResources：先取本地副本再 cancel（防重入），lint 只认字段直接调用
  StreamSubscription<WebRtcPlayerEvent>? _subscription;
  int? _playerId;
  bool _disposed = false;
  String _deviceId = '';
  bool _snapshotCapturedOnce = false;

  /// 自动重开的定时器与计数：只在**非用户主动**的失败/断流上使用。
  Timer? _restartTimer;
  int _transientRestarts = 0;

  /// 起流队列与代次，见 [_startWithFallback]。
  Future<void> _startQueue = Future<void>.value();
  int _startSeq = 0;

  /// 最近一次起流参数，用于自动重试（等价于用户点一次「刷新」）。
  Uri? _lastBaseUrl;
  WebRtcStartRequest? _lastRequest;

  /// 网络变化监听（Wi‑Fi ↔ 蜂窝）：切网络后必须重建播放器，
  /// 旧 PeerConnection 的 socket 绑在旧网卡上，重试多少次都连不通。
  StreamSubscription<String>? _networkSub;

  /// 网络抖动合并：最后一次网络变化后静默 [_networkSettleDelay] 再重建。
  ///
  /// 切网时系统会连续抛多条回调（lost → wifi/cellular 可能隔几百毫秒到几秒），
  /// 若在抖动中就重建，新建的 PeerConnection 正好在 ICE 起步阶段撞上后一条网络
  /// 变化，libwebrtc 会在 signaling 线程 abort（真机 11-05 15:30 / 15:38 两次复现：
  /// 建 PC 后 0.4~1 s 再来一条 wifi 回调即 SIGABRT）。实测抖动会持续 2 s 左右，
  /// 这里取 3 s 静默窗口，等网络真正稳定再起流。
  Timer? _networkRestartTimer;
  static const Duration _networkSettleDelay = Duration(milliseconds: 3000);

  AppLifecycleListener? _lifecycleListener;
  DateTime? _hiddenAt;
  bool _lastAllowP2pFallback = true;

  /// 直播下行声音的静音意图（`true` = 已静音）。
  ///
  /// 与详情页「声音」开关一一对应，且**不随播放器重建漂移**：起流、中继回退
  /// p2p、失败重试都会 new 一个原生播放器（原生 `muted` 默认 `false`），所以
  /// 每次拿到新 `playerId` 都要用它重放一次，否则「静音后重连」声音会一起回来。
  bool _muted = false;

  /// 本次观看的起点：各阶段 `costMs` 一律从 `open` 起算（04-A §23）。
  DateTime? _liveOpenedAt;

  /// 直播域事件入口（04-A §23）。
  void _trackLive(
    String eventKey, {
    required AnalyticsEtype etype,
    Map<String, Object?> params = const <String, Object?>{},
  }) {
    ref
        .read(analyticsClientProvider)
        .track(
          eventKey,
          etype: etype,
          pageId: AnalyticsPageId.liveWatch,
          flowId: AnalyticsFlowId.liveWatch,
          params: params,
        );
  }

  /// 距 `open` 的毫秒数（没有起点时为 0）。
  int get _liveCostMs {
    final startedAt = _liveOpenedAt;
    return startedAt == null
        ? 0
        : DateTime.now().difference(startedAt).inMilliseconds;
  }

  @override
  DeviceCameraLiveState build() {
    _lifecycleListener = AppLifecycleListener(
      onHide: () => _hiddenAt = DateTime.now(),
      onPause: () => _hiddenAt = DateTime.now(),
      onResume: _handleAppResumed,
    );
    ref.onDispose(() {
      _disposed = true;
      _cancelRestartTimer();
      _networkRestartTimer?.cancel();
      _networkRestartTimer = null;
      unawaited(_networkSub?.cancel());
      _lifecycleListener?.dispose();
      unawaited(_disposeResources());
    });
    return const DeviceCameraLiveState();
  }

  Future<void> start({
    required Uri baseUrl,
    required WebRtcStartRequest request,
    required String deviceId,
    bool allowP2pFallback = true,
  }) {
    // 用户主动起流（进入详情页/点刷新）：重置自动重试预算。
    _transientRestarts = 0;
    // 实时观看起点（04-A §23 `open`：各阶段 `costMs` 从这一刻算）。
    _liveOpenedAt = DateTime.now();
    _trackLive(
      AnalyticsEventKey.open2,
      etype: AnalyticsEtype.page,
      params: <String, Object?>{
        'deviceType': 'camera',
        'mode': request.mode ?? webRtcModeP2p,
      },
    );
    _ensureNetworkListener();
    _cancelRestartTimer();
    return _startWithFallback(
      baseUrl: baseUrl,
      request: request,
      deviceId: deviceId,
      allowP2pFallback: allowP2pFallback,
    );
  }

  void _cancelRestartTimer() {
    _restartTimer?.cancel();
    _restartTimer = null;
  }

  /// 首次起流时挂上网络变化监听；桌面/测试环境拿不到通道会静默降级。
  /// App 切后台再回前台：Android 会把 WebRTC 的 socket/renderer 挂起，
  /// 回来时画面停在旧帧或直接黑屏（真机反馈）。退出后台超过 3s 就重建一次。
  void _handleAppResumed() {
    final hiddenAt = _hiddenAt;
    _hiddenAt = null;
    if (_disposed || hiddenAt == null) return;
    final baseUrl = _lastBaseUrl;
    final request = _lastRequest;
    if (baseUrl == null || request == null) return;
    if (kDebugMode) {
      appLog('camera live resumed from background, restarting session');
    }
    _transientRestarts = 0;
    _cancelRestartTimer();
    // 后台期间会话被平台收回/占着：先停一次旧会话再重建，避免 USER_BUSY。
    unawaited(_releaseAndRestart(baseUrl: baseUrl, request: request));
  }

  /// 回前台/断网恢复：先释放旧会话，稍等平台释放，再重新起流并重置重试预算。
  Future<void> _releaseAndRestart({
    required Uri baseUrl,
    required WebRtcStartRequest request,
  }) async {
    await _disposeResources();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (_disposed) return;
    await _startWithFallback(
      baseUrl: baseUrl,
      request: request,
      deviceId: _deviceId,
      allowP2pFallback: _lastAllowP2pFallback,
    );
  }

  void _ensureNetworkListener() {
    _networkSub ??= NetworkChangeMonitor.changes.listen(
      _handleNetworkChanged,
      onError: (Object _) {},
    );
  }

  /// 切网络（Wi‑Fi ↔ 蜂窝）：信令连接与 PeerConnection 都绑在旧网卡上，
  /// 设备侧会看到会话卡在 JOINED 等不到 offer、随后被 -9/-5 回收
  /// （真机 11-05 10:23 日志）。这里做**尾部去抖**后重建：系统切网往往连抛
  /// 多条回调，等最后一次变化后静默 [_networkSettleDelay] 再起流。
  void _handleNetworkChanged(String reason) {
    if (_disposed) return;
    final baseUrl = _lastBaseUrl;
    final request = _lastRequest;
    if (baseUrl == null || request == null) return;
    if (kDebugMode) {
      appLog('camera live network changed ($reason), restart after settle');
    }
    _transientRestarts = 0;
    _cancelRestartTimer();
    _networkRestartTimer?.cancel();
    _networkRestartTimer = Timer(_networkSettleDelay, () {
      _networkRestartTimer = null;
      if (_disposed) return;
      if (kDebugMode) {
        appLog('camera live network settled, restarting session');
      }
      unawaited(
        _startWithFallback(
          baseUrl: baseUrl,
          request: request,
          deviceId: _deviceId,
          allowP2pFallback: _lastAllowP2pFallback,
        ),
      );
    });
  }

  /// 可自动重试的起流失败：设备侧「忙/未就绪」+ 平台侧「同账号正在观看」。
  ///
  /// 真机日志（11-02）：从回看返回直播时，App 先发 StartWebRTC、后发回看的
  /// `playback/stop`，平台侧会话还没释放，StartWebRTC 直接返回 HTTP 500
  /// `WEBRTC_SESSION_USER_BUSY: 当前账号正在观看该设备，请先结束当前观看再开流`，
  /// 界面就停在「画面播放失败」。这类错误隔一两秒重发即可拿到会话，必须重试。
  bool _isTransientDeviceFailure({String? code, String? message}) {
    final text = '${code ?? ''} ${message ?? ''}'.toLowerCase();
    if (text.contains('code -3') || text.contains('code=-3')) return true;
    if (text.contains('code -4') || text.contains('code=-4')) return true;
    if (text.contains('not_ready') || text.contains('not ready')) return true;
    if (text.contains('no_resource') || text.contains('no resource')) {
      return true;
    }
    if (text.contains('session busy') || text.contains('occupied')) return true;
    // 平台上「同账号正在观看」= 回看会话尚未释放（WEBRTC_SESSION_USER_BUSY）。
    if (text.contains('user_busy') || text.contains('user busy')) return true;
    // 静默断流（p2p 路径 ICE 仍 connected 但不再收包）：原生看门狗报 MEDIA_STALL。
    if (text.contains('media_stall') || text.contains('media stall')) {
      return true;
    }
    // 信令 MQTT 连接失败（TLS/TCP/CONNACK 超时、对端提前关闭）：切网、broker
    // 抖动都会出现，属于可重试；但「账号缺失」与 broker 明确拒绝（rc=4/5）
    // 重试没有意义，必须直接报错。
    //
    // 仅 iOS 生效：Android 原生信令链路已按自己的口径稳定运行，这里不做任何
    // 行为改变（新增的 MQTT 错误文案只来自 iOS 原生）。
    if (defaultTargetPlatform == TargetPlatform.iOS && text.contains('mqtt')) {
      if (text.contains('credentials_missing')) return false;
      if (text.contains('rc=') && !text.contains('rc=0')) return false;
      return true;
    }
    // 设备整机断网/重启：平台等不到设备回包，返回 `device response timed out`；
    // 设备恢复后重发即可拿回会话，不能直接停在「画面播放失败」。
    if (text.contains('timed out') ||
        text.contains('timeout') ||
        text.contains('offline') ||
        text.contains('unreachable') ||
        text.contains('not online')) {
      return true;
    }
    if (text.contains('正在观看')) return true;
    return false;
  }

  /// 自动重开一路直播会话（内部复用最近一次起流参数）。
  ///
  /// 场景一：设备以 -3/-4 拒绝 StartWebRTC（回看/直播频繁切换、槽位占满）；
  /// 场景二：设备把我们的会话关掉（被新会话替换，原生会收到 `stopped`）。
  /// 两者都等价于用户手动点一次「刷新」，这里自动做，并把 UI 停在
  /// `reconnecting` 而不是直接报「画面播放失败」。
  void _scheduleRestart({bool sessionClosed = false}) {
    final baseUrl = _lastBaseUrl;
    final request = _lastRequest;
    if (_disposed ||
        _restartTimer != null ||
        baseUrl == null ||
        request == null) {
      return;
    }
    if (_transientRestarts >= _maxTransientRestarts) return;
    final delay = sessionClosed
        ? _stoppedRestartDelay
        : (_transientRestarts == 0
              ? _firstTransientRetryDelay
              : _secondTransientRetryDelay);
    _transientRestarts++;
    if (kDebugMode) {
      appLog(
        'camera live auto restart #$_transientRestarts '
        'after ${delay.inMilliseconds}ms device=$_deviceId',
      );
    }
    state = state.copyWith(
      playerState: WebRtcPlayerState.reconnecting,
      error: null,
    );
    _restartTimer = Timer(delay, () {
      _restartTimer = null;
      if (_disposed) return;
      unawaited(
        _startWithFallback(
          baseUrl: baseUrl,
          request: request,
          deviceId: _deviceId,
          allowP2pFallback: _lastAllowP2pFallback,
        ),
      );
    });
  }

  /// 起流串行化：网络重建、失败自动重试、页面起流可能同时触发。两条起流并发
  /// 各建一个 PeerConnection、或在同一时刻一边新建一边销毁，libwebrtc 会在
  /// signaling 线程 abort（真机 11-05 16:00：39.365 与 39.548 两次 StartWebRTC
  /// 并发，39.644 SIGABRT，DropBox data_app_native_crash）。
  ///
  /// 排队执行，并且只有「最后一次请求」会真正起流：排队期间又来了新请求时，
  /// 旧请求直接跳过，避免白白拆掉刚建好的会话。
  Future<void> _startWithFallback({
    required Uri baseUrl,
    required WebRtcStartRequest request,
    required String deviceId,
    required bool allowP2pFallback,
  }) {
    final seq = ++_startSeq;
    final Future<void> run = _startQueue.then((_) {
      if (_disposed || seq != _startSeq) {
        return Future<void>.value();
      }
      return _doStartWithFallback(
        baseUrl: baseUrl,
        request: request,
        deviceId: deviceId,
        allowP2pFallback: allowP2pFallback,
      );
    });
    _startQueue = run.catchError((Object _) {});
    return run;
  }

  Future<void> _doStartWithFallback({
    required Uri baseUrl,
    required WebRtcStartRequest request,
    required String deviceId,
    required bool allowP2pFallback,
  }) async {
    _deviceId = deviceId;
    _snapshotCapturedOnce = false;
    // 记录本次起流参数：自动重试（设备 -3/-4、会话被替换）要用。
    _lastBaseUrl = baseUrl;
    _lastRequest = request;
    _lastAllowP2pFallback = allowP2pFallback;
    await _disposeResources();
    if (_disposed) return;
    // 信令 MQTT 账号：用启动时（实时会话）下发的用户级凭据；拿不到时传 null，
    // 原生会打 error 日志并拒绝建流（不再有兜底账号）。
    final mqttConfig = resolveWebRtcMqttConfig(ref);
    final bridge = WebRtcLiveBridge();
    final playerIdFuture = bridge.createPlayer();
    _bridge = bridge;
    state = DeviceCameraLiveState(
      active: true,
      playerIdFuture: playerIdFuture,
      mode: request.mode,
    );
    _subscription = bridge.events.listen(
      _handleEvent,
      onError: (Object error) {
        if (_disposed) return;
        // 原生/信令异常原文只进 debug 日志：用户可见文案一律走本地化兜底。
        if (kDebugMode) appLog('camera live stream error: $error');
        state = state.copyWith(
          playerState: WebRtcPlayerState.failed,
          error: ref.read(cameraMessagesProvider).livePlaybackFailedHint,
        );
      },
    );
    try {
      final playerId = await playerIdFuture;
      if (_disposed) return;
      _playerId = playerId;
      state = state.copyWith(playerId: playerId);
      // 新播放器的原生 `muted` 默认 false：补应用当前静音意图，覆盖
      // 「静音后重连/中继回退 p2p」的场景。此时下发即可——原生建链与音频轨
      // `onAddTrack` 时都会重读该值，不会因为音轨还没到而丢失。
      if (_muted) await setMuted(true);
      await bridge.startPlayback(
        playerId: playerId,
        baseUrl: baseUrl,
        request: request,
        connectTimeoutMs: 10000,
        signalingTimeoutMs: 10000,
        enableLog: true,
        // 信令 MQTT 走启动时下发的用户级账号（不再用原生写死的测试账号）。
        mqttUsername: mqttConfig?.username,
        mqttPassword: mqttConfig?.password,
      );
    } catch (error) {
      if (_disposed) return;
      final kind = classifyWebRtcRelayError(message: error.toString());
      // relay 未部署/升级中：提示后自动回退 p2p 直连（老版本链路保持可用）。
      if (request.mode == webRtcModeRelay &&
          allowP2pFallback &&
          kind == WebRtcRelayErrorKind.upgrade) {
        state = state.copyWith(
          playerState: WebRtcPlayerState.failed,
          error: ref.read(cameraMessagesProvider).relayUpgradeFallbackHint,
          mode: webRtcModeP2p,
        );
        // relay 失败回退 p2p（04-A §23 `relay_fallback`）。
        _trackLive(
          AnalyticsEventKey.relayFallback,
          etype: AnalyticsEtype.step,
          params: <String, Object?>{'reason': 'upgrade'},
        );
        await _startWithFallback(
          baseUrl: baseUrl,
          request: _p2pFallbackRequest(request),
          deviceId: deviceId,
          allowP2pFallback: false,
        );
        return;
      }
      // 设备侧「会话忙/未就绪」(-3/-4)：自动重发一次 StartWebRTC，
      // 等价于用户手动点「刷新」，避免停在「画面播放失败」。
      if (_isTransientDeviceFailure(message: error.toString()) &&
          _transientRestarts < _maxTransientRestarts) {
        if (kDebugMode) {
          appLog('camera live start rejected by device, retrying: $error');
        }
        _scheduleRestart();
        return;
      }
      state = state.copyWith(
        playerState: WebRtcPlayerState.failed,
        error: _relayErrorMessage(
          state.mode,
          kind,
          allowP2pFallback: allowP2pFallback,
          fallback: error.toString(),
        ),
      );
    }
  }

  WebRtcStartRequest _p2pFallbackRequest(WebRtcStartRequest request) {
    return WebRtcStartRequest(
      companyId: request.companyId,
      productId: request.productId,
      license: request.license,
      userId: request.userId,
      camId: request.camId,
      streamId: request.streamId,
      audio: request.audio,
      timeoutMs: request.timeoutMs,
    );
  }

  String _relayErrorMessage(
    String? mode,
    WebRtcRelayErrorKind kind, {
    required bool allowP2pFallback,
    required String fallback,
  }) {
    // 原生错误原文只进 debug 日志，不参与用户可见文案（用户反馈：设备离线时
    // 画面里出现英文报错，只需要「设备离线」+ 毛小球）。
    if (kDebugMode) {
      appLog('camera live failure: mode=$mode kind=${kind.name} raw=$fallback');
    }
    final messages = ref.read(cameraMessagesProvider);
    if (mode != webRtcModeRelay) return messages.livePlaybackFailedHint;
    return switch (kind) {
      WebRtcRelayErrorKind.upgrade =>
        allowP2pFallback
            ? messages.relayUpgradeFallbackHint
            : messages.relayUpgradeRetryHint,
      WebRtcRelayErrorKind.full => messages.relayViewerFullHint,
      WebRtcRelayErrorKind.ended => messages.relayLiveEndedHint,
      // 未知原因同样只给本地化的通用失败文案，不再回传原生英文错误串。
      WebRtcRelayErrorKind.unknown => messages.livePlaybackFailedHint,
    };
  }

  Future<void> disposePlayer() async {
    // 离开直播页（04-A §23 `leave`）：先记停留时长与重试次数，再清状态。
    _trackLive(
      AnalyticsEventKey.leave3,
      etype: AnalyticsEtype.step,
      params: <String, Object?>{
        'durationMs': _liveCostMs,
        'mode': state.mode ?? webRtcModeP2p,
        'retriedCount': _transientRestarts,
      },
    );
    _liveOpenedAt = null;
    // 离开直播页：取消待执行的自动重开/待重建，并清掉起流参数，
    // 否则页面退出后定时器还会自己再建一路会话。
    _cancelRestartTimer();
    _networkRestartTimer?.cancel();
    _networkRestartTimer = null;
    _transientRestarts = 0;
    _lastBaseUrl = null;
    _lastRequest = null;
    // 离开直播页前抓一次最后真实帧，保证设备卡片背景尽量新鲜。
    await _captureSnapshot();
    await _disposeResources();
    if (!_disposed) state = const DeviceCameraLiveState();
  }

  /// 抓取播放器当前真实最后一帧并写入内存快照 provider。
  ///
  /// 播放尚未建连、无帧或抓帧失败时静默忽略，不影响播放与页面状态。
  Future<void> _captureSnapshot() async {
    final bridge = _bridge;
    final playerId = _playerId;
    if (bridge == null || playerId == null) return;
    if (_deviceId.isEmpty) return;
    // 确认当前处于播放中再抓，避免抓到建立阶段的空/黑帧。
    if (state.playerState != WebRtcPlayerState.playing &&
        state.playerState != WebRtcPlayerState.reconnecting) {
      return;
    }
    try {
      final bytes = await bridge.captureSnapshot(playerId);
      if (_disposed || bytes.isEmpty) return;
      ref.read(cameraSnapshotProvider(_deviceId).notifier).store(bytes);
    } catch (_) {
      // 抓帧失败不提示：设备卡片回退占位图即可。
    }
  }

  /// 静音 / 取消静音直播下行声音（**真静音**）。
  ///
  /// 原生 `setMuted` 会禁用远端音轨并让播放器输出静音；不要用
  /// `setSpeakerEnabled` 代替——那只切换扬声器/听筒路由，声音照样在放。
  ///
  /// 返回 `false` 只在桥接真的失败（例如播放器刚好被释放）时出现：此时撤回
  /// 静音意图，调用方**不要**翻转界面状态，保证图标与实际声音一致。
  /// 播放器尚未就绪（起流中/重连窗口）时先记下意图并返回 `true`，
  /// [start] 拿到 `playerId` 后会立刻补应用。
  Future<bool> setMuted(bool muted) async {
    final previous = _muted;
    _muted = muted;
    final bridge = _bridge;
    final playerId = state.playerId;
    if (bridge == null || playerId == null) return true;
    try {
      await bridge.setMuted(playerId: playerId, muted: muted);
      return true;
    } catch (error) {
      _muted = previous;
      if (kDebugMode) {
        appLog(
          'camera live mute failed: playerId=$playerId muted=$muted error=$error',
        );
      }
      return false;
    }
  }

  /// 切换直播声音**出口**（扬声器 / 听筒），不改变音量。
  ///
  /// ⚠️ 这不是静音：只把声音换个出口，用户照样听得见。详情页「声音」开关
  /// 必须走 [setMuted]，否则会出现「界面显示已静音、实际只是切到听筒外放」。
  /// 当前 UI 不再调用它，保留给后续独立的听筒/扬声器控件（原生默认走扬声器）。
  Future<void> setSpeakerEnabled(bool enabled) async {
    final bridge = _bridge;
    final playerId = state.playerId;
    if (bridge == null || playerId == null) return;
    await bridge.setSpeakerEnabled(playerId: playerId, enabled: enabled);
  }

  /// 发送语音对讲信令；成功返回 null，失败返回错误码（TALK_*）。
  /// 没有真实直播会话时返回 TALK_UNAVAILABLE，禁止调用方当作成功回退本地状态。
  Future<String?> setTalkEnabled(bool enabled) async {
    final bridge = _bridge;
    final playerId = state.playerId;
    if (bridge == null || playerId == null) {
      if (kDebugMode) {
        appLog('camera talk unavailable: no live session, playerId=$playerId');
      }
      return 'TALK_UNAVAILABLE';
    }
    if (state.talkBusy) return 'TALK_PENDING';
    state = state.copyWith(talkBusy: true);
    try {
      await bridge.setTalkEnabled(playerId: playerId, enabled: enabled);
      if (_disposed) return null;
      state = state.copyWith(talkActive: enabled, talkBusy: false);
      // 直播中对讲结果（04-A §23 `talk_result`）。
      _trackLive(
        AnalyticsEventKey.talkResult2,
        etype: AnalyticsEtype.result,
        params: <String, Object?>{'ok': true, 'phase': 'playback'},
      );
      return null;
    } on WebRtcBridgeException catch (error) {
      if (_disposed) return null;
      state = state.copyWith(talkBusy: false);
      if (kDebugMode) {
        appLog('camera talk rejected: code=${error.code} playerId=$playerId');
      }
      _trackLive(
        AnalyticsEventKey.talkResult2,
        etype: AnalyticsEtype.result,
        params: <String, Object?>{'ok': false, 'code': error.code},
      );
      return error.code;
    } catch (_) {
      if (_disposed) return null;
      state = state.copyWith(talkBusy: false);
      if (kDebugMode) {
        appLog('camera talk failed: unknown error playerId=$playerId');
      }
      _trackLive(
        AnalyticsEventKey.talkResult2,
        etype: AnalyticsEtype.result,
        params: <String, Object?>{
          'ok': false,
          'code': AnalyticsClientCodes.unknown,
        },
      );
      return 'TALK_FAILED';
    }
  }

  Future<void> _disposeResources() async {
    _cancelRestartTimer();
    final subscription = _subscription;
    _subscription = null;
    final bridge = _bridge;
    final playerId = _playerId;
    _playerId = null;
    _bridge = null;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
    if (bridge != null && playerId != null) {
      try {
        await bridge.dispose(playerId);
      } catch (_) {
        // 释放失败不影响页面状态，下次起流会重新创建。
      }
    }
  }

  void _handleEvent(WebRtcPlayerEvent event) {
    if (_disposed) return;
    // 原生只打 NSLog（不进 flutter run 的 stdout），这里把关键事件回显到
    // Dart 日志，排查「不出流」时能直接看到卡在哪个 stage。
    if (kDebugMode) {
      switch (event.type) {
        case WebRtcPlayerEventType.stateChanged:
          appLog('camera live state: ${event.state?.value}');
        case WebRtcPlayerEventType.sessionReady:
          // 只回显非敏感字段：session 里带 accessToken，不能整包打印。
          final rawSession = event.payload['session'];
          final session = rawSession is Map ? rawSession : const {};
          appLog(
            'camera live session ready: mode=${session['mode']} '
            'mqtt=${session['mqttUrl']} media=${session['media']}',
          );
        case WebRtcPlayerEventType.firstFrameRendered:
          appLog(
            'camera live first frame rendered, playerId=${event.playerId}',
          );
        case WebRtcPlayerEventType.diagnostic:
          appLog('camera live diag: ${event.message}');
        case WebRtcPlayerEventType.iceConnectionChanged:
        case WebRtcPlayerEventType.peerConnectionStateChanged:
          appLog('camera live ${event.type.value}: ${event.value}');
        default:
          break;
      }
    }
    if (event.type == WebRtcPlayerEventType.talkStateChanged) {
      state = state.copyWith(talkActive: event.value == 'enabled');
      return;
    }
    final nextState = event.state;
    final playerState = nextState ?? state.playerState;
    String? error = state.error;
    switch (event.type) {
      case WebRtcPlayerEventType.sessionReady:
        // 会话创建返回（04-A §23 `session_ready`）。
        final rawSession = event.payload['session'];
        final session = rawSession is Map
            ? rawSession
            : const <Object?, Object?>{};
        _trackLive(
          AnalyticsEventKey.sessionReady,
          etype: AnalyticsEtype.step,
          params: <String, Object?>{
            'costMs': _liveCostMs,
            'mode': session['mode'] as String? ?? state.mode ?? webRtcModeP2p,
          },
        );
        return;
      case WebRtcPlayerEventType.error:
        final code = event.code;
        // 对讲类错误只通过 setTalkEnabled 的异常返回给页面，不打断直播播放状态。
        if (code != null && code.startsWith('TALK_')) {
          return;
        }
        if (kDebugMode) {
          appLog(
            'camera live error event: code=$code '
            'stage=${event.payload['stage']} message=${event.message}',
          );
        }
        // 设备侧「会话忙/未就绪」(-3/-4)：自动重开一路，等价于用户点「刷新」。
        if (_isTransientDeviceFailure(code: code, message: event.message) &&
            _transientRestarts < _maxTransientRestarts) {
          if (kDebugMode) {
            appLog(
              'camera live error retry: code=$code message=${event.message}',
            );
          }
          _scheduleRestart();
          return;
        }
        final kind = classifyWebRtcRelayError(
          code: code,
          message: event.message,
        );
        error = _relayErrorMessage(
          state.mode,
          kind,
          allowP2pFallback: false,
          fallback:
              event.message ??
              event.code ??
              ref.read(cameraMessagesProvider).livePlaybackFailedHint,
        );
        // 建链/播放失败（04-A §23 `failed`；自动重开最多 12 次）。
        _trackLive(
          AnalyticsEventKey.failed,
          etype: AnalyticsEtype.result,
          params: <String, Object?>{
            'ok': false,
            'code': code ?? AnalyticsClientCodes.unknown,
            'stage': event.payload['stage'] as String? ?? 'stream',
            'retried': _transientRestarts > 0,
          },
        );
        state = state.copyWith(
          playerState: WebRtcPlayerState.failed,
          error: error,
        );
        return;
      case WebRtcPlayerEventType.firstFrameRendered:
        // 首帧渲染（04-A §23 核心指标：从 `open` 起算）。
        _trackLive(
          AnalyticsEventKey.firstFrame2,
          etype: AnalyticsEtype.step,
          params: <String, Object?>{
            'costMs': _liveCostMs,
            'mode': state.mode ?? webRtcModeP2p,
          },
        );
        state = state.copyWith(playerState: WebRtcPlayerState.playing);
        // 成功拉到流：抓一次真实最后一帧供设备卡片作背景。
        if (!_snapshotCapturedOnce) {
          _snapshotCapturedOnce = true;
          unawaited(_captureSnapshot());
        }
        return;
      case WebRtcPlayerEventType.stopped:
        // 设备把会话关掉（例如被新会话替换，设备侧 LIVE_END reason=-9）：
        // 页面还在看直播就自动重开一路，避免停在最后一帧/失败态。
        if (_bridge != null && state.active) {
          if (kDebugMode) {
            appLog('camera live session closed by device, auto restarting');
          }
          _scheduleRestart(sessionClosed: true);
          return;
        }
        state = state.copyWith(playerState: WebRtcPlayerState.stopped);
        return;
      case WebRtcPlayerEventType.reconnecting:
        state = state.copyWith(playerState: WebRtcPlayerState.reconnecting);
        return;
      case WebRtcPlayerEventType.peerConnectionStateChanged:
      case WebRtcPlayerEventType.iceConnectionChanged:
        if (event.value == 'FAILED') {
          // 已经出过流之后 ICE 掉线（设备侧/中继抖动、切后台回来）：连接不会自愈，
          // 必须重建一路会话。仅 iOS 生效——Android 原生链路口径保持原样。
          final wasStreaming =
              state.playerState == WebRtcPlayerState.playing ||
              state.playerState == WebRtcPlayerState.reconnecting;
          if (defaultTargetPlatform == TargetPlatform.iOS &&
              wasStreaming &&
              state.active &&
              _bridge != null &&
              _transientRestarts < _maxTransientRestarts) {
            if (kDebugMode) {
              appLog('camera live ice failed after streaming, auto restarting');
            }
            _scheduleRestart();
            return;
          }
          state = state.copyWith(playerState: WebRtcPlayerState.failed);
          return;
        }
        if (event.value == 'DISCONNECTED') {
          state = state.copyWith(playerState: WebRtcPlayerState.reconnecting);
          return;
        }
      default:
        break;
    }
    // 落到这里的是「无状态语义」的事件（`iceCandidate` 等）：播放状态与错误都
    // 没有变化时不再 `copyWith`——否则每个 candidate 都会通知一次，而
    // `devices_page` 对 liveState 是整对象 watch（§4 P2-3）。
    if (playerState != state.playerState) {
      _trackLiveStage(playerState);
    }
    if (playerState == state.playerState && error == state.error) return;
    state = state.copyWith(playerState: playerState, error: error);
  }

  /// 原生状态机里的阶段推进（04-A §23）。
  ///
  /// 原生没有独立的 `mqttReady` / `offerReady` 事件，只能按状态映射：
  /// `joining` = 会话已建、MQTT 就绪开始入会；`connectingWebRtc` = 已收到设备
  /// offer 开始协商；`playing` = 进入播放。
  void _trackLiveStage(WebRtcPlayerState next) {
    switch (next) {
      case WebRtcPlayerState.joining:
        _trackLive(
          AnalyticsEventKey.mqttReady,
          etype: AnalyticsEtype.step,
          params: <String, Object?>{'costMs': _liveCostMs},
        );
      case WebRtcPlayerState.connectingWebRtc:
        _trackLive(
          AnalyticsEventKey.offerReady,
          etype: AnalyticsEtype.step,
          params: <String, Object?>{'costMs': _liveCostMs},
        );
      case WebRtcPlayerState.playing:
        _trackLive(
          AnalyticsEventKey.playing,
          etype: AnalyticsEtype.step,
          params: <String, Object?>{'costMs': _liveCostMs},
        );
      case WebRtcPlayerState.idle:
      case WebRtcPlayerState.creatingSession:
      case WebRtcPlayerState.connectingMqtt:
      case WebRtcPlayerState.waitingPeer:
      case WebRtcPlayerState.creatingOffer:
      case WebRtcPlayerState.reconnecting:
      case WebRtcPlayerState.stopped:
      case WebRtcPlayerState.failed:
        break;
    }
  }
}

final deviceCameraLiveStateProvider = NotifierProvider.autoDispose
    .family<DeviceCameraLiveControllerNotifier, DeviceCameraLiveState, Object>(
      (_) => DeviceCameraLiveControllerNotifier(),
    );
