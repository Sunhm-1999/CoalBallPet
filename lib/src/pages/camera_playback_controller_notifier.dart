// 摄像头「卡回看」录像点播控制器。
//
// 打开卡回看页即建链（StartRecord，不带起播时间戳），连接建立后同一会话内
// 反复下发 ControlWebRTCPlayback（start/pause/resume/seek/stop）切换播放目标；
// 设备回放状态（WebRTCPlaybackState）异步上报到原生侧，原生事件经
// `WebRtcPlaybackBridge` 回流，本控制器只做状态收口与命令透传，不直接调 API。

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
import '../webrtc/webrtc_playback_bridge.dart';
import '../webrtc/webrtc_playback_models.dart';
import 'camera_record_controller_notifier.dart';

/// 页面可见的回放阶段（连接态 + 设备回放态合并）。
enum CameraPlaybackPhase {
  /// 未建链（初始态）。
  idle,

  /// 建链 / MQTT / 信令 / ICE 或重连中。
  connecting,

  /// WebRTC 已建立，等待用户选择起播时间。
  ready,

  playing,
  paused,

  /// 缓冲 / 空洞等待（gap 与 buffering 都按等待处理）。
  buffering,

  ended,
  failed,
  stopped,
}

final class CameraPlaybackState {
  const CameraPlaybackState({
    this.active = false,
    this.phase = CameraPlaybackPhase.idle,
    this.playerIdFuture,
    this.playerId,
    this.positionUtcMs = 0,
    this.error,
    this.failureCode,
  });

  /// 是否已发起建链（player 是否存活）。
  final bool active;

  final CameraPlaybackPhase phase;

  /// 原生播放器 id 异步结果；平台视图创建依赖它。
  final Future<int>? playerIdFuture;

  final int? playerId;

  /// 设备上报的实际起播点（Unix 毫秒，UTC；回退最近 I 帧后的位置）。
  final int positionUtcMs;

  /// 连接/控制失败展示文案；failed 时非空。
  final String? error;

  /// 设备失败错误码（1004/1005/1007），用于错误文案与测试断言。
  final WebRtcPlaybackFailureCode? failureCode;

  CameraPlaybackState copyWith({
    bool? active,
    CameraPlaybackPhase? phase,
    Object? playerIdFuture = _unset,
    Object? playerId = _unset,
    int? positionUtcMs,
    Object? error = _unset,
    Object? failureCode = _unset,
  }) {
    return CameraPlaybackState(
      active: active ?? this.active,
      phase: phase ?? this.phase,
      playerIdFuture: identical(playerIdFuture, _unset)
          ? this.playerIdFuture
          : playerIdFuture as Future<int>?,
      playerId: identical(playerId, _unset) ? this.playerId : playerId as int?,
      positionUtcMs: positionUtcMs ?? this.positionUtcMs,
      error: identical(error, _unset) ? this.error : error as String?,
      failureCode: identical(failureCode, _unset)
          ? this.failureCode
          : failureCode as WebRtcPlaybackFailureCode?,
    );
  }

  static const Object _unset = Object();
}

final class CameraPlaybackControllerNotifier
    extends Notifier<CameraPlaybackState> {
  CameraPlaybackControllerNotifier(
    this.args, {
    this.reconnectGrace = const Duration(seconds: 6),
  });

  final CameraRecordArgs args;

  /// 断流后等待旧会话恢复的宽限期；超过后若仍有未确认的播放目标，自动重建
  /// 会话并重新起播（老 App 播放结束自动切下一条依赖该兜底：设备在事件录像
  /// 播完后直接断流，不会回 `ended` 状态，也不会重连旧会话）。
  final Duration reconnectGrace;

  /// 设备 playing 回包位置与最近请求目标的匹配容差（毫秒）：位置仍明显早于
  /// 目标时视为「上一个目标的旧位置」（seek 尚未生效），不视为目标已确认，
  /// 保留最近目标作为断流重建兜底。
  static const _targetConfirmToleranceMs = 3000;

  /// 稳态播放时设备心跳位置领先客户端时钟超过该值才向前重锚定；持平或
  /// 落后（心跳卡旧值/两值交替）时保持客户端 1x 时钟持续推进，游标不来回跳。
  static const _steadyReanchorAheadMs = 1000;

  WebRtcPlaybackBridge? _bridge;
  // ignore: cancel_subscriptions — 见 _disposeResources：先取本地副本再 cancel（防重入），lint 只认字段直接调用
  StreamSubscription<WebRtcPlaybackEvent>? _subscription;
  int? _playerId;
  bool _disposed = false;

  /// 建链代际：会话断流后立即重建时，旧建链的续体通过代际检查自动退出，
  /// 避免新旧 connect 竞态覆盖状态。
  int _connectGeneration = 0;

  /// 当前会话是否已断流/结束（DISCONNECTED、reconnecting、ended）。
  /// 为 true 且处于 connecting 时，新的播放目标不再等待旧会话重连，直接重建。
  bool _sessionDropped = false;

  Timer? _reconnectGraceTimer;

  /// 当前会话是否已下发过首次起播（Action=start）。首次出流用 start
  /// （携带起止时间）；同一会话内切换目标（滑动时间轴 / 切换事件）用
  /// Action=seek + PositionUtcMs。
  bool _startedPlayback = false;

  /// 设备是否已确认真正开始播放（收到 playing / 首帧）。仅发过 start 命令
  /// 不算：首个目标若落在“仍在录制、尚未生成录像”的事件上，设备不会起流，
  /// 此时换目标必须重发 start，而不是 seek（seek 在未起播的会话里被设备忽略）。
  bool _playbackConfirmed = false;
  int? _pendingStartUtcMs;
  int? _pendingEndUtcMs;

  /// 最近一次请求的播放目标（含已下发但未确认的 seek/start）。断流宽限期
  /// 超时后按该目标重建会话，避免设备播完事件录像直接断流导致永久卡住。
  int? _lastRequestedStartUtcMs;
  int? _lastRequestedEndUtcMs;

  /// 最近一次建链参数；出流失败后再次选择播放目标时用于自动重建会话。
  Uri? _connectBaseUrl;
  WebRtcPlaybackStartRequest? _connectRequest;

  /// 播放实时位置时钟：设备只在下发 start/seek 时上报一次「实际起播点」，播放中
  /// 不再逐秒上报，时间轴若无客户端推进会停在起播点。这里在 playing 期间用
  /// 计时器按真实经过时间推进 [CameraPlaybackState.positionUtcMs]，使游标
  /// 随播放自动右移（1s/s）。设备推流暂不支持倍速，播放恒为 1x。
  Timer? _positionTicker;
  DateTime? _anchorWall;
  int _anchorPositionUtcMs = 0;

  /// 连接/起播失败后的自动重试次数（成功后清零）；最多重试一次，避免设备
  /// 侧异常时无限重连。重试保留最近播放目标，偶发断流/网络抖动不打断播放。
  int _autoRetryCount = 0;

  /// 网络变化监听：切网络后旧 PeerConnection 绑在旧网卡上，回看必须重建。
  StreamSubscription<String>? _networkSub;
  DateTime? _lastNetworkRestartAt;
  AppLifecycleListener? _lifecycleListener;
  DateTime? _hiddenAt;
  // 与直播同口径的多次重连预算：TURN/ICE 在弱网下会连续失败（实测直播要
  // 第 3 次才连上），点播只重试一次会直接落到「回看失败」。
  static const _maxAutoRetries = 4;
  static const _firstAutoRetryDelay = Duration(milliseconds: 1200);
  static const _nextAutoRetryDelay = Duration(milliseconds: 3200);

  /// 第 1 次重试 1.2s，之后 3.2s（与直播侧自动重开节奏一致）。
  Duration get _autoRetryDelay =>
      _autoRetryCount <= 1 ? _firstAutoRetryDelay : _nextAutoRetryDelay;

  /// 本次回看的建链起点与 seek 次数（04-A §24 的 `costMs` / `seekCount`）。
  DateTime? _connectStartedAt;
  int _seekCount = 0;

  /// 回看域事件入口（04-A §24）。
  void _trackPlayback(
    String eventKey, {
    required AnalyticsEtype etype,
    Map<String, Object?> params = const <String, Object?>{},
  }) {
    ref
        .read(analyticsClientProvider)
        .track(
          eventKey,
          etype: etype,
          pageId: AnalyticsPageId.livePlayback,
          flowId: AnalyticsFlowId.livePlayback,
          params: params,
        );
  }

  @override
  CameraPlaybackState build() {
    _lifecycleListener = AppLifecycleListener(
      onHide: () => _hiddenAt = DateTime.now(),
      onPause: () => _hiddenAt = DateTime.now(),
      onResume: _handleAppResumed,
    );
    ref.onDispose(() {
      _disposed = true;
      unawaited(_networkSub?.cancel());
      _lifecycleListener?.dispose();
      unawaited(_disposeResources());
    });
    return const CameraPlaybackState();
  }

  /// 打开卡回看页即建链：创建原生播放器并启动 StartRecord 会话（幂等，
  /// 失败后再次调用会先清理旧会话再重建）。license 为空时按空态跳过。
  Future<void> connect({
    required Uri baseUrl,
    required WebRtcPlaybackStartRequest request,
  }) async {
    if (request.license.trim().isEmpty) return;
    _connectBaseUrl = baseUrl;
    _connectRequest = request;
    _ensureNetworkListener();
    if (state.active &&
        state.phase != CameraPlaybackPhase.failed &&
        state.phase != CameraPlaybackPhase.stopped &&
        !(state.phase == CameraPlaybackPhase.connecting && _sessionDropped)) {
      return;
    }
    final generation = ++_connectGeneration;
    await _disposeResources();
    if (_disposed || generation != _connectGeneration) return;
    // 信令 MQTT 账号：同直播，用启动时下发的用户级凭据；拿不到时原生报错并拒绝建流。
    final mqttConfig = resolveWebRtcMqttConfig(ref);
    _sessionDropped = false;
    _cancelReconnectGrace();
    _startedPlayback = false;
    _playbackConfirmed = false;
    final bridge = WebRtcPlaybackBridge();
    final playerIdFuture = bridge.createPlayer();
    _bridge = bridge;
    _connectStartedAt = DateTime.now();
    state = CameraPlaybackState(
      active: true,
      phase: CameraPlaybackPhase.connecting,
      playerIdFuture: playerIdFuture,
    );
    _subscription = bridge.events.listen(
      _handleEvent,
      onError: (Object error) {
        _scheduleConnectRetry(generation);
      },
    );
    try {
      final playerId = await playerIdFuture;
      if (_disposed || generation != _connectGeneration) return;
      _playerId = playerId;
      state = state.copyWith(playerId: playerId);
      await bridge.startRecordPlayback(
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
      // 建连结果（04-A §24 `connect_result`）。
      _trackPlayback(
        AnalyticsEventKey.connectResult,
        etype: AnalyticsEtype.result,
        params: <String, Object?>{
          'ok': true,
          'costMs': _connectStartedAt == null
              ? 0
              : DateTime.now().difference(_connectStartedAt!).inMilliseconds,
        },
      );
    } catch (error) {
      if (_disposed || generation != _connectGeneration) return;
      if (kDebugMode) {
        appLog('camera playback connect failed: $error');
      }
      _trackPlayback(
        AnalyticsEventKey.connectResult,
        etype: AnalyticsEtype.result,
        params: <String, Object?>{
          'ok': false,
          'code': AnalyticsClientCodes.unknown,
          'costMs': _connectStartedAt == null
              ? 0
              : DateTime.now().difference(_connectStartedAt!).inMilliseconds,
        },
      );
      _scheduleConnectRetry(generation);
    }
  }

  /// 连接阶段失败（StartRecord/信令/播放器态 failed）：保留最近播放目标，
  /// 自动重试一次再报错；成功后 [_confirmPlaybackStarted] 清零计数。
  /// 首次建链时挂上网络变化监听（桌面/测试环境拿不到通道会静默降级）。
  void _ensureNetworkListener() {
    _networkSub ??= NetworkChangeMonitor.changes.listen(
      _handleNetworkChanged,
      onError: (Object _) {},
    );
  }

  /// 切网络：信令连接与 PeerConnection 都绑在旧网卡上，回看必须重建，
  /// 否则会话停在连接中直到 ICE 失败（真机 11-05 10:23 的日志）。
  void _handleNetworkChanged(String reason) {
    if (_disposed) return;
    final baseUrl = _connectBaseUrl;
    final request = _connectRequest;
    if (baseUrl == null || request == null) return;
    final now = DateTime.now();
    final last = _lastNetworkRestartAt;
    if (last != null && now.difference(last) < const Duration(seconds: 3)) {
      return;
    }
    _lastNetworkRestartAt = now;
    if (kDebugMode) {
      appLog('FURBALL_PLAYBACK network changed ($reason), restarting session');
    }
    _autoRetryCount = 0;
    _sessionDropped = true;
    final resumeUtcMs = _resumeTargetUtcMs();
    _armResumeTarget(resumeUtcMs);
    if (!_disposed) {
      state = state.copyWith(phase: CameraPlaybackPhase.connecting);
    }
    unawaited(_releaseAndReconnect(baseUrl: baseUrl, request: request));
    _forceStartAfterRebuild(resumeUtcMs);
  }

  /// 回前台重建：切后台时 WebRTC 的 socket/renderer 会被系统挂起，回来画面
  /// 停在旧帧或直接起播失败（真机反馈）。与直播侧一致：无条件重建一次。
  void _handleAppResumed() {
    final hiddenAt = _hiddenAt;
    _hiddenAt = null;
    if (_disposed || hiddenAt == null) return;
    final baseUrl = _connectBaseUrl;
    final request = _connectRequest;
    if (baseUrl == null || request == null) return;
    if (kDebugMode) {
      appLog('FURBALL_PLAYBACK resumed from background, restarting session');
    }
    _autoRetryCount = 0;
    _sessionDropped = true;
    final resumeUtcMs = _resumeTargetUtcMs();
    _armResumeTarget(resumeUtcMs);
    if (!_disposed) {
      state = state.copyWith(phase: CameraPlaybackPhase.connecting);
    }
    unawaited(_releaseAndReconnect(baseUrl: baseUrl, request: request));
    _forceStartAfterRebuild(resumeUtcMs);
  }

  /// 重建前先补发一次 stop 释放旧会话：切网/切后台时旧会话的 stop 送不到
  /// 平台，直接 StartRecord 会撞 WEBRTC_SESSION_USER_BUSY（回看卡在连接中）。
  Future<void> _releaseAndReconnect({
    required Uri baseUrl,
    required WebRtcPlaybackStartRequest request,
  }) async {
    await _sendControl(WebRtcPlaybackAction.stop);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (_disposed) return;
    await connect(baseUrl: baseUrl, request: request);
  }

  /// 重建后的续播目标：待发目标 → 最近请求目标 → 当前播放位置。
  ///
  /// 正常播放中重建时 `_pendingStartUtcMs` / `_lastRequestedStartUtcMs` 都已在
  /// [_confirmPlaybackStarted] 里清空，必须用当前位置兜底，否则无目标可发。
  int _resumeTargetUtcMs() {
    final pending = _pendingStartUtcMs ?? _lastRequestedStartUtcMs;
    if (pending != null && pending > 0) return pending;
    return _livePositionUtcMs();
  }

  /// 把续播目标挂回待发队列：重建失败自动重试与 ready 后补发都要用它。
  ///
  /// 不挂回去时 [_scheduleConnectRetry] 会因「没有目标」直接判 failed，补发也被
  /// [_sendControl] 的 failed 门禁挡掉（真机 11-05 11:39 切网即卡在这里）。
  void _armResumeTarget(int resumeUtcMs) {
    if (resumeUtcMs <= 0) return;
    _pendingStartUtcMs = resumeUtcMs;
    _pendingEndUtcMs = _lastRequestedEndUtcMs ?? 0;
  }

  /// 重建后无条件补发起播：不依赖 ready 事件（实测重建后 phase 常停在
  /// connecting，补发永远不触发，设备一直等 ControlWebRTCPlayback start）。
  /// 目标由调用方在重建前取好传入（状态重置后取不到）；1s / 2.5s / 6s 各发一次，
  /// 重复 start 设备侧幂等；已恢复播放就不再补发。
  void _forceStartAfterRebuild(int resumeUtcMs) {
    if (resumeUtcMs <= 0) return;
    for (final delayMs in const [1000, 2500, 6000]) {
      Future<void>.delayed(Duration(milliseconds: delayMs), () {
        if (_disposed) return;
        final phase = state.phase;
        if (phase == CameraPlaybackPhase.playing ||
            phase == CameraPlaybackPhase.buffering) {
          return;
        }
        unawaited(
          _sendControl(
            _startedPlayback
                ? WebRtcPlaybackAction.seek
                : WebRtcPlaybackAction.start,
            startUtcMs: resumeUtcMs,
            endUtcMs: 0,
            positionUtcMs: _startedPlayback ? resumeUtcMs : 0,
          ),
        );
      });
    }
  }

  void _scheduleConnectRetry(int generation) {
    if (_disposed || generation != _connectGeneration) return;
    final hasTarget =
        _pendingStartUtcMs != null || _lastRequestedStartUtcMs != null;
    final baseUrl = _connectBaseUrl;
    final request = _connectRequest;
    if (_autoRetryCount >= _maxAutoRetries ||
        !hasTarget ||
        baseUrl == null ||
        request == null) {
      if (!_disposed && generation == _connectGeneration) {
        state = state.copyWith(
          phase: CameraPlaybackPhase.failed,
          error: ref.read(cameraMessagesProvider).playbackConnectFailedHint,
        );
      }
      return;
    }
    _autoRetryCount += 1;
    if (kDebugMode) {
      appLog('FURBALL_PLAYBACK connect failed, auto retry ');
    }
    if (!_disposed && generation == _connectGeneration) {
      state = state.copyWith(phase: CameraPlaybackPhase.connecting);
    }
    Future.delayed(_autoRetryDelay, () {
      if (_disposed || generation != _connectGeneration) return;
      unawaited(connect(baseUrl: baseUrl, request: request));
    });
  }

  /// 设备回放失败原因 -> 友好提示；未知原因保留原始值。
  String _playbackFailureMessage(String? reason) {
    final messages = ref.read(cameraMessagesProvider);
    switch (reason) {
      case 'record_unplayable':
        return messages.recordUnplayableHint;
      case 'network_slow':
        return messages.playbackNetworkSlowHint;
      default:
        return reason ?? messages.playbackFailedHint;
    }
  }

  /// 起播 / 切换目标（时间轴滑动 / 事件卡片共用）：StartUtcMs=目标时刻，
  /// EndUtcMs=0 播到录像结束；事件卡片传事件 RecordEndUtcMs 精确停止。
  /// 会话内首次下发 Action=start（首次出流）；同一会话内再次切换目标时
  /// 下发 Action=seek（PositionUtcMs=目标时刻，不携带 EndUtcMs）。
  /// 连接未就绪时暂存目标（最后选择胜出），WebRTC 建立后自动下发。
  /// 出流失败后再次选择目标：先重建会话，再按首次起播（Action=start）下发。
  Future<void> startPlayback({required int startUtcMs, int endUtcMs = 0}) {
    if (kDebugMode) {
      appLog(
        'FURBALL_PLAYBACK startPlayback startUtcMs=$startUtcMs '
        'endUtcMs=$endUtcMs phase=${state.phase.name} '
        'playerId=${state.playerId}',
      );
    }
    _pendingStartUtcMs = startUtcMs;
    _pendingEndUtcMs = endUtcMs;
    _lastRequestedStartUtcMs = startUtcMs;
    _lastRequestedEndUtcMs = endUtcMs;
    final phase = state.phase;
    // 用户主动重新选择播放目标：允许再次自动重试一次。
    if (phase == CameraPlaybackPhase.failed) _autoRetryCount = 0;
    final needsRebuild =
        phase == CameraPlaybackPhase.failed ||
        ((phase == CameraPlaybackPhase.connecting ||
                phase == CameraPlaybackPhase.ended) &&
            _sessionDropped);
    if (needsRebuild) {
      final baseUrl = _connectBaseUrl;
      final request = _connectRequest;
      if (baseUrl != null && request != null) {
        unawaited(connect(baseUrl: baseUrl, request: request));
      }
    }
    return _flushPendingStart();
  }

  Future<void> pause() => _sendControl(WebRtcPlaybackAction.pause);

  Future<void> resume() => _sendControl(WebRtcPlaybackAction.resume);

  /// 停止当前出流（保留会话）：时间轴拖到无录像区域时用于停掉正在播放的画面，
  /// 下次选择有效时间仍按会话内切换。
  Future<void> stopPlayback() => _sendControl(WebRtcPlaybackAction.stop);

  Future<void> seek(int positionUtcMs) =>
      _sendControl(WebRtcPlaybackAction.seek, positionUtcMs: positionUtcMs);

  /// 静音开关直接透传原生播放器（音轨由建链请求决定）。
  Future<void> setMuted(bool muted) async {
    final bridge = _bridge;
    final playerId = state.playerId;
    if (bridge == null || playerId == null) return;
    await bridge.setMuted(playerId: playerId, muted: muted);
  }

  /// 启动 / 重置实时位置时钟：锚定到 [positionUtcMs]，playing 期间按经过时间
  /// 每 200ms 推进一次 [CameraPlaybackState.positionUtcMs]。
  void _startPlaybackClock(int positionUtcMs) {
    _anchorPositionUtcMs = positionUtcMs;
    _anchorWall = DateTime.now();
    // 立即落一次位置：起播/seek 目标写入状态，避免播放确认（首帧/playing）
    // 到达前时钟被中断时 positionUtcMs 仍为 0，导致 _ensurePlaybackClockRunning
    // 无法补启，游标停在起播点。
    state = state.copyWith(positionUtcMs: positionUtcMs);
    _positionTicker?.cancel();
    _positionTicker = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (_disposed) return;
      if (state.phase != CameraPlaybackPhase.playing &&
          state.phase != CameraPlaybackPhase.buffering) {
        // 连接就绪但尚未收到播放确认（ready/connecting）：不推进也不停表，
        // 等播放确认后从锚点继续推进，避免首次起播时游标卡住；只有终止态
        // （暂停/结束/停止/失败/空闲）才停表。
        if (state.phase == CameraPlaybackPhase.paused ||
            state.phase == CameraPlaybackPhase.ended ||
            state.phase == CameraPlaybackPhase.stopped ||
            state.phase == CameraPlaybackPhase.failed ||
            state.phase == CameraPlaybackPhase.idle) {
          _stopPlaybackClock();
        }
        return;
      }
      state = state.copyWith(positionUtcMs: _livePositionUtcMs());
    });
  }

  /// 播放态（firstFrame / connectionState playing）无新位置时，若时钟未启动则
  /// 用当前已知位置补启一次（避免只靠 playbackStateChanged 驱动时的竞态）。
  /// 尚未收到任何位置时（positionUtcMs<=0）不启动，等待位置上报后再推进。
  void _ensurePlaybackClockRunning() {
    if (_positionTicker != null) return;
    // 优先用最近一次起播/seek 目标（尚无设备上报位置时也能从目标推进，
    // 修复首次进入页面后游标停在起播点的问题）；无目标时回退当前已知位置。
    final base = _anchorPositionUtcMs > 0
        ? _anchorPositionUtcMs
        : state.positionUtcMs;
    if (base <= 0) return;
    _startPlaybackClock(base);
  }

  void _stopPlaybackClock() {
    _positionTicker?.cancel();
    _positionTicker = null;
    _anchorWall = null;
  }

  int _livePositionUtcMs() {
    final anchorWall = _anchorWall;
    if (anchorWall == null) return state.positionUtcMs;
    final elapsedMs = DateTime.now().difference(anchorWall).inMilliseconds;
    return _anchorPositionUtcMs + elapsedMs;
  }

  /// 退出卡回看页时释放会话：原生侧先发 Action=stop，再调
  /// `POST /coalballpet/device/media/webrtc/playback/stop` 回收会话，最后释放播放器。
  Future<void> disposePlayer() async {
    // 退出回看（04-A §24 `leave`）：从建链起算的停留时长与 seek 次数。
    _trackPlayback(
      AnalyticsEventKey.leave2,
      etype: AnalyticsEtype.step,
      params: <String, Object?>{
        'durationMs': _connectStartedAt == null
            ? 0
            : DateTime.now().difference(_connectStartedAt!).inMilliseconds,
        'seekCount': _seekCount,
      },
    );
    _connectStartedAt = null;
    _seekCount = 0;
    await _disposeResources();
    _startedPlayback = false;
    _playbackConfirmed = false;
    _sessionDropped = false;
    _pendingStartUtcMs = null;
    _pendingEndUtcMs = null;
    _lastRequestedStartUtcMs = null;
    _lastRequestedEndUtcMs = null;
    if (!_disposed) state = const CameraPlaybackState();
  }

  /// 播放目标已被设备确认（首帧 / playing 状态）：关闭断流宽限期，
  /// 后续切换按会话内 seek 处理。
  void _confirmPlaybackStarted() {
    _playbackConfirmed = true;
    _autoRetryCount = 0;
    // 已确认的目标不需要宽限期兜底重建（避免正常播完后把刚播完的片段重播）。
    _lastRequestedStartUtcMs = null;
    _lastRequestedEndUtcMs = null;
    _sessionDropped = false;
    _cancelReconnectGrace();
  }

  /// 断流/结束后启动重连宽限期：期间若旧会话恢复（CONNECTED/firstFrame/
  /// playing）则取消；超时后仍有未确认目标则重建会话，避免旧会话永久卡在
  /// connecting（事件录像播完设备直接断流、不重连的场景）。
  void _startReconnectGrace() {
    if (_reconnectGraceTimer != null) return;
    _reconnectGraceTimer = Timer(reconnectGrace, () {
      _reconnectGraceTimer = null;
      if (_disposed || !_sessionDropped) return;
      final phase = state.phase;
      if (phase != CameraPlaybackPhase.connecting &&
          phase != CameraPlaybackPhase.ended) {
        return;
      }
      final baseUrl = _connectBaseUrl;
      final request = _connectRequest;
      final lastStartUtcMs = _lastRequestedStartUtcMs;
      if (baseUrl == null || request == null || lastStartUtcMs == null) {
        return;
      }
      if (kDebugMode) {
        appLog('FURBALL_PLAYBACK reconnect grace expired, rebuilding');
      }
      _pendingStartUtcMs = lastStartUtcMs;
      _pendingEndUtcMs = _lastRequestedEndUtcMs;
      unawaited(connect(baseUrl: baseUrl, request: request));
    });
  }

  void _cancelReconnectGrace() {
    _reconnectGraceTimer?.cancel();
    _reconnectGraceTimer = null;
  }

  /// 会话在尚未起播前断流（DISCONNECTED/reconnecting）：没有可恢复的旧画面，
  /// 直接重建会话，避免等宽限期让自动播放看起来「播不出来」；已起播过的会话
  /// 仍走宽限期，等待旧会话可能自行恢复。
  void _handleSessionDrop() {
    if (_startedPlayback) {
      _startReconnectGrace();
      return;
    }
    final hasPending =
        _pendingStartUtcMs != null || _lastRequestedStartUtcMs != null;
    final baseUrl = _connectBaseUrl;
    final request = _connectRequest;
    if (!hasPending || baseUrl == null || request == null) {
      _startReconnectGrace();
      return;
    }
    if (kDebugMode) {
      appLog('FURBALL_PLAYBACK pre-start session dropped, rebuilding');
    }
    unawaited(connect(baseUrl: baseUrl, request: request));
  }

  Future<void> _sendControl(
    WebRtcPlaybackAction action, {
    int startUtcMs = 0,
    int endUtcMs = 0,
    int positionUtcMs = 0,
  }) async {
    final bridge = _bridge;
    final playerId = state.playerId;
    if (bridge == null || playerId == null) return;
    if (state.phase == CameraPlaybackPhase.failed ||
        state.phase == CameraPlaybackPhase.idle ||
        state.phase == CameraPlaybackPhase.stopped) {
      if (kDebugMode) {
        appLog(
          'FURBALL_PLAYBACK sendControl skipped '
          'action=${action.value} phase=${state.phase.name}',
        );
      }
      return;
    }
    if (kDebugMode) {
      appLog(
        'FURBALL_PLAYBACK sendControl action=${action.value} '
        'startUtcMs=$startUtcMs endUtcMs=$endUtcMs '
        'positionUtcMs=$positionUtcMs playerId=$playerId',
      );
    }
    try {
      await bridge.sendPlaybackControl(
        playerId: playerId,
        action: action,
        startUtcMs: startUtcMs,
        endUtcMs: endUtcMs,
        positionUtcMs: positionUtcMs,
      );
    } on WebRtcPlaybackBridgeException catch (error) {
      // 协议不回 ack，成功信号以首帧 / playing 状态为准；控制失败只记录，
      // 不打断页面，最终以设备上报状态展示。
      if (kDebugMode) {
        appLog(
          'camera playback control ${action.value} failed: '
          '${error.code} ${error.message}',
        );
      }
    }
  }

  Future<void> _flushPendingStart() async {
    final startUtcMs = _pendingStartUtcMs;
    if (startUtcMs == null) {
      if (kDebugMode) {
        appLog('FURBALL_PLAYBACK flushPendingStart no pending target');
      }
      return;
    }
    final bridge = _bridge;
    final playerId = state.playerId;
    if (bridge == null || playerId == null) {
      if (kDebugMode) {
        appLog(
          'FURBALL_PLAYBACK flushPendingStart no bridge/player '
          'bridge=${bridge != null} playerId=$playerId',
        );
      }
      return;
    }
    final phase = state.phase;
    if (phase == CameraPlaybackPhase.failed ||
        phase == CameraPlaybackPhase.idle ||
        phase == CameraPlaybackPhase.stopped ||
        phase == CameraPlaybackPhase.connecting) {
      // 连接中：保留待发目标，WebRTC 建立（ready）后由事件冲刷。
      if (kDebugMode) {
        appLog(
          'FURBALL_PLAYBACK flushPendingStart waiting phase=${phase.name} '
          'startUtcMs=$startUtcMs',
        );
      }
      return;
    }
    if (kDebugMode) {
      appLog(
        'FURBALL_PLAYBACK flushPendingStart sending '
        'action=${_startedPlayback && _playbackConfirmed ? WebRtcPlaybackAction.seek.value : WebRtcPlaybackAction.start.value} '
        'startUtcMs=$startUtcMs '
        'phase=${phase.name}',
      );
    }
    _pendingStartUtcMs = null;
    final endUtcMs = _pendingEndUtcMs ?? 0;
    _pendingEndUtcMs = null;
    // 切换目标（起播/seek）立即把客户端时钟锚定到目标时刻并重启：避免
    // 旧位置时钟在设备确认前继续推进，游标短暂停留在旧位置、甚至让页面
    // 提前判定「已播到结束」而乱跳。设备确认后按实际起播点微调（±1 GOP）。
    _startPlaybackClock(startUtcMs);
    if (!_startedPlayback || !_playbackConfirmed) {
      // 设备还没确认起播（首次目标可能落在尚未生成录像的事件上）：重发
      // start，带上新目标；此时 seek 会被未起播的会话直接忽略。
      _startedPlayback = true;
      await _sendControl(
        WebRtcPlaybackAction.start,
        startUtcMs: startUtcMs,
        endUtcMs: endUtcMs,
      );
    } else {
      // 首次出流之后：切换播放目标（滑动时间轴 / 切换事件）用 seek。
      // 拖时间轴（04-A §24 `seek`）：起点取客户端当前锚定位置，终点是目标时刻。
      _seekCount += 1;
      _trackPlayback(
        AnalyticsEventKey.seek,
        etype: AnalyticsEtype.click,
        params: <String, Object?>{
          'fromSec': _anchorPositionUtcMs ~/ 1000,
          'toSec': startUtcMs ~/ 1000,
          'seekCount': _seekCount,
        },
      );
      await _sendControl(WebRtcPlaybackAction.seek, positionUtcMs: startUtcMs);
    }
  }

  Future<void> _disposeResources() async {
    _stopPlaybackClock();
    _cancelReconnectGrace();
    final subscription = _subscription;
    _subscription = null;
    final bridge = _bridge;
    final playerId = _playerId;
    _playerId = null;
    _bridge = null;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
    if (kDebugMode) {
      appLog(
        'FURBALL_PLAYBACK dispose bridge=${bridge != null} playerId=$playerId',
      );
    }
    if (bridge != null && playerId != null) {
      try {
        await bridge.dispose(playerId);
        if (kDebugMode) {
          appLog('FURBALL_PLAYBACK dispose done playerId=$playerId');
        }
      } catch (error) {
        if (kDebugMode) {
          appLog('FURBALL_PLAYBACK dispose failed playerId=$playerId: $error');
        }
      }
    }
  }

  void _handleEvent(WebRtcPlaybackEvent event) {
    if (_disposed) return;
    if (appLogEnabled) {
      appLog(
        'FURBALL_PLAYBACK event type=${event.type.value} '
        'value=${event.value} state=${event.state?.value} '
        'positionUtcMs=${event.positionUtcMs} '
        'phase=${state.phase.name}',
      );
    }
    switch (event.type) {
      case WebRtcPlaybackEventType.diagnostic:
        if (appLogEnabled) {
          appLog('FURBALL_PLAYBACK diag: ${event.message}');
        }
        return;
      case WebRtcPlaybackEventType.playbackStateChanged:
        _handlePlaybackState(event);
        return;
      case WebRtcPlaybackEventType.firstFrameRendered:
        _confirmPlaybackStarted();
        // 首帧（04-A §24 `first_frame`：从建链起算）。
        _trackPlayback(
          AnalyticsEventKey.firstFrame,
          etype: AnalyticsEtype.step,
          params: <String, Object?>{
            'costMs': _connectStartedAt == null
                ? 0
                : DateTime.now().difference(_connectStartedAt!).inMilliseconds,
          },
        );
        state = state.copyWith(phase: CameraPlaybackPhase.playing);
        _ensurePlaybackClockRunning();
        return;
      case WebRtcPlaybackEventType.stateChanged:
        _handleConnectionState(event.state);
        return;
      case WebRtcPlaybackEventType.reconnecting:
        if (state.phase != CameraPlaybackPhase.failed) {
          _sessionDropped = true;
          _handleSessionDrop();
          state = state.copyWith(phase: CameraPlaybackPhase.connecting);
          // 断流重连 = 重新加载：重连完成后首次起播仍走 Action=start。
          _startedPlayback = false;
        }
        return;
      case WebRtcPlaybackEventType.iceConnectionChanged:
      case WebRtcPlaybackEventType.peerConnectionStateChanged:
        final value = event.value;
        if (value == 'FAILED') {
          _sessionDropped = true;
          _cancelReconnectGrace();
          // 连接失败后再次选择目标 = 重新加载：重连完成后首次起播仍走
          // Action=start。
          _startedPlayback = false;
          // 已由设备状态/连接失败给出更具体提示时，不覆盖为通用文案。
          if (state.phase != CameraPlaybackPhase.failed) {
            state = state.copyWith(
              phase: CameraPlaybackPhase.failed,
              error: ref.read(cameraMessagesProvider).playbackConnectFailedHint,
            );
          }
          // 连接阶段 ICE 直接失败：自动重建一次（等价于用户重新选一次目标），
          // 避免偶发 ICE 失败就停在「回看无法播放」；原生会重新 StartRecord 并重新协商。
          if (_autoRetryCount < _maxAutoRetries) {
            _scheduleConnectRetry(_connectGeneration);
          }
        } else if (value == 'DISCONNECTED') {
          if (state.phase != CameraPlaybackPhase.failed) {
            _sessionDropped = true;
            _handleSessionDrop();
            state = state.copyWith(phase: CameraPlaybackPhase.connecting);
            // 出流中断重连 = 重新加载：重连完成后首次起播仍走 Action=start。
            _startedPlayback = false;
          }
        } else if (value == 'CONNECTED' || value == 'COMPLETED') {
          if (state.phase == CameraPlaybackPhase.connecting) {
            _sessionDropped = false;
            _cancelReconnectGrace();
            state = state.copyWith(phase: CameraPlaybackPhase.ready);
            if (kDebugMode) {
              appLog('FURBALL_PLAYBACK ice connected -> ready, flush pending');
            }
            unawaited(_flushPendingStart());
          }
        }
        return;
      case WebRtcPlaybackEventType.stopped:
        state = state.copyWith(
          active: false,
          phase: CameraPlaybackPhase.stopped,
        );
        return;
      case WebRtcPlaybackEventType.error:
        _sessionDropped = true;
        _cancelReconnectGrace();
        final code = event.code;
        // 点播不支持对讲，防御性忽略 TALK_* 错误。
        if (code != null && code.startsWith('TALK_')) return;
        // 出流失败后再次选择目标仍走 Action=start。
        _startedPlayback = false;
        // 信令 MQTT 账号缺失 / 原生 SDP 协商被拒：原生报的是技术性英文串，
        // 用户可见文案走本地化兜底。
        final useLocalizedHint =
            code == 'MQTT_CREDENTIALS_MISSING' || code == 'SDP_ANSWER_REJECTED';
        if (kDebugMode) {
          appLog('camera playback error: code=$code message=${event.message}');
        }
        state = state.copyWith(
          phase: CameraPlaybackPhase.failed,
          error: useLocalizedHint
              ? ref.read(cameraMessagesProvider).playbackConnectFailedHint
              : event.message ??
                    ref.read(cameraMessagesProvider).playbackFailedHint,
        );
        return;
      case WebRtcPlaybackEventType.sessionReady:
      case WebRtcPlaybackEventType.remoteVideoSizeChanged:
      case WebRtcPlaybackEventType.iceCandidate:
      case WebRtcPlaybackEventType.peerJoined:
      case WebRtcPlaybackEventType.signalingStateChanged:
        return;
    }
  }

  void _handleConnectionState(WebRtcPlaybackPlayerState? stateValue) {
    switch (stateValue) {
      case WebRtcPlaybackPlayerState.creatingSession:
      case WebRtcPlaybackPlayerState.connectingMqtt:
      case WebRtcPlaybackPlayerState.joining:
      case WebRtcPlaybackPlayerState.waitingPeer:
      case WebRtcPlaybackPlayerState.creatingOffer:
      case WebRtcPlaybackPlayerState.connectingWebRtc:
      case WebRtcPlaybackPlayerState.reconnecting:
        state = state.copyWith(phase: CameraPlaybackPhase.connecting);
        if (stateValue == WebRtcPlaybackPlayerState.reconnecting) {
          _sessionDropped = true;
          _handleSessionDrop();
          // 断流重连 = 重新加载：重连完成后首次起播仍走 Action=start。
          _startedPlayback = false;
        }
      case WebRtcPlaybackPlayerState.playing:
        _confirmPlaybackStarted();
        state = state.copyWith(phase: CameraPlaybackPhase.playing);
        _ensurePlaybackClockRunning();
      case WebRtcPlaybackPlayerState.stopped:
        _sessionDropped = true;
        _cancelReconnectGrace();
        state = state.copyWith(
          active: false,
          phase: CameraPlaybackPhase.stopped,
        );
      case WebRtcPlaybackPlayerState.failed:
        _sessionDropped = true;
        _cancelReconnectGrace();
        // 连接失败后再次选择目标仍走 Action=start。
        _startedPlayback = false;
        _scheduleConnectRetry(_connectGeneration);
      case WebRtcPlaybackPlayerState.idle:
      case null:
        return;
    }
  }

  void _handlePlaybackState(WebRtcPlaybackEvent event) {
    final rawState = event.payload['state'] as String?;
    final deviceState = WebRtcPlaybackDeviceState.fromValue(rawState);
    switch (deviceState) {
      case WebRtcPlaybackDeviceState.playing:
        final reportedPosition = event.positionUtcMs;
        final lastRequested = _lastRequestedStartUtcMs;
        // 只有设备位置到达/接近最近请求目标时才视为该目标已确认；若仍是
        // 上一个目标的旧位置（seek 尚未生效），保留最近目标作为断流重建
        // 兜底，避免 seek 落空后丢失重连目标。
        final targetConfirmed =
            reportedPosition == null ||
            lastRequested == null ||
            reportedPosition >= lastRequested - _targetConfirmToleranceMs;
        if (targetConfirmed) {
          _confirmPlaybackStarted();
        }
        final wasPlaying = state.phase == CameraPlaybackPhase.playing;
        state = state.copyWith(
          phase: CameraPlaybackPhase.playing,
          error: null,
          failureCode: null,
        );
        if (!wasPlaying) {
          // 首次进入 / 恢复播放：锚定到设备上报位置；缺失时回退到起播目标。
          final fallback = _anchorPositionUtcMs > 0
              ? _anchorPositionUtcMs
              : state.positionUtcMs;
          final anchor = reportedPosition ?? fallback;
          state = state.copyWith(positionUtcMs: anchor);
          _startPlaybackClock(anchor);
        } else if (reportedPosition != null && !targetConfirmed) {
          // seek 已下发、设备尚未确认新目标：忽略旧位置的播放心跳，客户端
          // 时钟保持在目标时刻继续推进，起播点由确认后的位置修正。
        } else if (reportedPosition != null && _positionTicker != null) {
          // 稳态播放：设备位置心跳只做向前纠偏，绝不回拽——位置持平或落后
          // （心跳卡在旧值、两值交替）时保持客户端 1x 时钟持续推进，游标
          // 不会原地来回跳。
          final current = _livePositionUtcMs();
          if (reportedPosition - current > _steadyReanchorAheadMs) {
            state = state.copyWith(positionUtcMs: reportedPosition);
            _startPlaybackClock(reportedPosition);
          }
        } else if (_positionTicker == null) {
          // 已在播放中、无新位置但时钟未跑：用当前已知位置补启。
          final base = _anchorPositionUtcMs > 0
              ? _anchorPositionUtcMs
              : state.positionUtcMs;
          if (base > 0) _startPlaybackClock(base);
        }
      // 已在播放中且位置未变（心跳）：保留客户端时钟持续推进，不重锚定。
      case WebRtcPlaybackDeviceState.paused:
        _stopPlaybackClock();
        state = state.copyWith(phase: CameraPlaybackPhase.paused, error: null);
      case WebRtcPlaybackDeviceState.buffering:
      case WebRtcPlaybackDeviceState.gap:
        // 缓冲/空洞不冻结位置：与播放一致地持续推进，避免游标停在起播点（对齐老 App）。
        state = state.copyWith(phase: CameraPlaybackPhase.buffering);
      case WebRtcPlaybackDeviceState.ended:
        _stopPlaybackClock();
        // 播完（04-A §24 `ended`）。
        _trackPlayback(
          AnalyticsEventKey.ended,
          etype: AnalyticsEtype.step,
          params: <String, Object?>{
            'durationMs': _connectStartedAt == null
                ? 0
                : DateTime.now().difference(_connectStartedAt!).inMilliseconds,
          },
        );
        // 片段播完：下一次起播（含自动切下一条）不再当作会话内 seek。
        _startedPlayback = false;
        _sessionDropped = true;
        _startReconnectGrace();
        state = state.copyWith(phase: CameraPlaybackPhase.ended);
      case WebRtcPlaybackDeviceState.failed:
        _sessionDropped = true;
        _cancelReconnectGrace();
        // 出流失败后再次选择目标 = 重新起播：仍走 Action=start。
        _startedPlayback = false;
        _stopPlaybackClock();
        final failureCode = WebRtcPlaybackFailureCode.fromValue(event.reason);
        // 网络慢属瞬时抖动：保留播放目标自动重连一次，再报错，避免偶发
        // 断流直接打断播放；录像不可播等确定性失败直接提示并释放会话。
        if (event.reason == 'network_slow' &&
            _autoRetryCount < _maxAutoRetries) {
          _autoRetryCount += 1;
          final target = _lastRequestedStartUtcMs ?? _pendingStartUtcMs;
          final baseUrl = _connectBaseUrl;
          final request = _connectRequest;
          if (target != null && baseUrl != null && request != null) {
            if (kDebugMode) {
              appLog('FURBALL_PLAYBACK network_slow, auto reconnect');
            }
            _pendingStartUtcMs = target;
            _pendingEndUtcMs = _lastRequestedEndUtcMs;
            state = state.copyWith(phase: CameraPlaybackPhase.connecting);
            Future.delayed(_autoRetryDelay, () {
              if (_disposed) return;
              unawaited(connect(baseUrl: baseUrl, request: request));
            });
            return;
          }
        }
        state = state.copyWith(
          phase: CameraPlaybackPhase.failed,
          error: _playbackFailureMessage(event.reason),
          failureCode: failureCode,
        );
        // 设备已判定失败并关闭会话：立即释放原生会话，避免死会话占用设备
        // 资源与信令；下次选择目标时干净重建。
        unawaited(_disposeResources());
        return;
      case null:
        // 未知状态不覆盖当前展示。
        return;
    }
  }
}

final cameraPlaybackStateProvider = NotifierProvider.autoDispose
    .family<
      CameraPlaybackControllerNotifier,
      CameraPlaybackState,
      CameraRecordArgs
    >(CameraPlaybackControllerNotifier.new);
