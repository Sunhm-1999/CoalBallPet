/// 原生 WebRTC 录像点播（卡回看）的独立通道与数据模型。
///
/// 协议见《录像点播建连协议与三端任务》V1.3：
/// 建链走 `POST /coalballpet/device/media/webrtc/playback/start`（StartRecord，不带起播
/// 时间戳）；控制面走 MQTT `ControlWebRTCPlayback`（command）；状态面走
/// `WebRTCPlaybackState`（playing / paused / buffering / gap / ended / failed）。
/// 点播链路与实时直播完全独立：使用独立的 MethodChannel / EventChannel /
/// 平台视图（`webrtc_playback_player/*`），不共用直播的通道与播放器。
library;

/// StartRecord 请求 `Mode` 取值：走平台媒体汇聚（点播分享观看）。
const String webRtcPlaybackModeRelay = 'relay';

/// 点播桥的 MethodChannel 名。
const String webRtcPlaybackMethodChannelName = 'webrtc_playback_player/method';

/// 点播桥的 EventChannel 名。
const String webRtcPlaybackEventChannelName = 'webrtc_playback_player/events';

/// 点播视频平台视图类型。
const String webRtcPlaybackViewType = 'webrtc_playback_player/view';

/// 原生上报的点播连接阶段（与原生日志/事件值一致）。
enum WebRtcPlaybackPlayerState {
  idle('idle'),
  creatingSession('creatingSession'),
  connectingMqtt('connectingMqtt'),
  joining('joining'),
  waitingPeer('waitingPeer'),
  creatingOffer('creatingOffer'),
  connectingWebRtc('connectingWebRtc'),
  playing('playing'),
  reconnecting('reconnecting'),
  stopped('stopped'),
  failed('failed');

  const WebRtcPlaybackPlayerState(this.value);

  final String value;

  static WebRtcPlaybackPlayerState fromValue(String? value) {
    return WebRtcPlaybackPlayerState.values.firstWhere(
      (state) => state.value == value,
      orElse: () => WebRtcPlaybackPlayerState.failed,
    );
  }
}

/// 原生事件类型（点播专用）。
enum WebRtcPlaybackEventType {
  stateChanged('stateChanged'),
  sessionReady('sessionReady'),
  firstFrameRendered('firstFrameRendered'),
  error('error'),
  remoteVideoSizeChanged('remoteVideoSizeChanged'),
  iceCandidate('iceCandidate'),
  peerJoined('peerJoined'),
  iceConnectionChanged('iceConnectionChanged'),
  reconnecting('reconnecting'),
  stopped('stopped'),
  peerConnectionStateChanged('peerConnectionStateChanged'),
  signalingStateChanged('signalingStateChanged'),

  /// 设备回放状态（`WebRTCPlaybackState`）：
  /// `state` 为 playing/paused/buffering/gap/ended/failed，
  /// 附带 `positionUtcMs`（playing 的实际起播点）与 `reason`（failed 错误码）。
  playbackStateChanged('playbackStateChanged'),

  /// 原生调试诊断（offer/answer 编解码、ICE、入站帧统计等），仅用于日志排查。
  diagnostic('diagnostic');

  const WebRtcPlaybackEventType(this.value);

  final String value;

  static WebRtcPlaybackEventType fromValue(String? value) {
    return WebRtcPlaybackEventType.values.firstWhere(
      (type) => type.value == value,
      orElse: () => WebRtcPlaybackEventType.error,
    );
  }
}

/// 原生通过事件通道上报的点播事件。
final class WebRtcPlaybackEvent {
  const WebRtcPlaybackEvent({
    required this.type,
    this.playerId,
    this.state,
    this.message,
    this.code,
    this.width,
    this.height,
    this.value,
    this.positionUtcMs,
    this.reason,
    this.payload = const <String, Object?>{},
  });

  final WebRtcPlaybackEventType type;
  final int? playerId;
  final WebRtcPlaybackPlayerState? state;
  final String? message;
  final String? code;
  final int? width;
  final int? height;
  final String? value;

  /// 录像点播实际起播点（Unix 毫秒，UTC）；仅 playbackStateChanged 携带。
  final int? positionUtcMs;

  /// 录像点播失败错误码（1004/1005/1007）；仅 playbackStateChanged 携带。
  final String? reason;

  final Map<String, Object?> payload;

  factory WebRtcPlaybackEvent.fromJson(Map<Object?, Object?> json) {
    final payload = <String, Object?>{};
    for (final entry in json.entries) {
      final key = entry.key;
      if (key is String) payload[key] = entry.value;
    }
    final playerIdValue = payload['playerId'];
    final widthValue = payload['width'];
    final heightValue = payload['height'];
    final stateValue = payload['state'];
    final valueValue = payload['value'];
    final positionValue = payload['positionUtcMs'];
    final reasonValue = payload['reason'];
    return WebRtcPlaybackEvent(
      type: WebRtcPlaybackEventType.fromValue(payload['event'] as String?),
      playerId: playerIdValue is int ? playerIdValue : null,
      state: stateValue is String
          ? WebRtcPlaybackPlayerState.fromValue(stateValue)
          : null,
      message: payload['message'] as String?,
      code: payload['code'] as String?,
      width: widthValue is int ? widthValue : null,
      height: heightValue is int ? heightValue : null,
      value: valueValue is String ? valueValue : valueValue?.toString(),
      positionUtcMs: positionValue is int
          ? positionValue
          : positionValue is String
          ? int.tryParse(positionValue)
          : null,
      reason: reasonValue is String ? reasonValue : null,
      payload: payload,
    );
  }
}

/// 点播建链的原生入参（对应 StartRecord 请求体，不含起播时间戳）。
final class WebRtcPlaybackStartRequest {
  const WebRtcPlaybackStartRequest({
    required this.companyId,
    required this.productId,
    required this.license,
    required this.userId,
    this.camId = 0,
    this.streamId = 0,
    this.audio = true,
    this.timeoutMs = 10000,
    this.mode,
  });

  final String companyId;
  final String productId;
  final String license;
  final String userId;
  final int camId;
  final int streamId;

  /// 建链时决定是否协商音频轨；点播不支持对讲（Talk 固定 false）。
  final bool audio;

  final int timeoutMs;

  /// `"relay"` 走平台汇聚（分享观看）；`"p2p"` 或 `null` 为原直连链路。
  /// 老版本协议不传该字段，原生侧仅在非空时写入请求体。
  final String? mode;

  Map<String, Object?> toJson() => <String, Object?>{
    'companyId': companyId,
    'productId': productId,
    'license': license,
    'userId': userId,
    'camId': camId,
    'streamId': streamId,
    'audio': audio,
    'timeoutMs': timeoutMs,
    if (mode != null) 'mode': mode,
  };
}

/// 点播 `sessionReady` 事件携带的会话参数（与 StartRecord 响应 Body 对应）。
///
/// relay 模式下 [mode] 为 `"relay"`，[publishSessionId] 对应该观看的发布
/// 会话；每次观看都拥有**属于自己的** [sessionId]/[accessToken]。
final class WebRtcPlaybackSessionInfo {
  const WebRtcPlaybackSessionInfo({
    required this.userId,
    required this.sessionId,
    required this.accessToken,
    required this.mqttUrl,
    required this.publishTopic,
    required this.subscribeTopic,
    this.stunUrl,
    this.turnUrl,
    this.turnRealm,
    this.mode,
    this.publishSessionId,
    this.iceServers = const <Map<String, Object?>>[],
    this.media = const <String, Object?>{},
  });

  final String userId;
  final String sessionId;
  final String accessToken;
  final String mqttUrl;
  final String publishTopic;
  final String subscribeTopic;
  final String? stunUrl;
  final String? turnUrl;
  final String? turnRealm;

  /// `"relay"` / `"p2p"` / 老版本响应缺失时为 null。
  final String? mode;

  /// relay 模式下对应当前观看的发布会话；不要拿它加入别人的信令会话。
  final String? publishSessionId;

  final List<Map<String, Object?>> iceServers;

  /// 设备/服务端媒体能力（`Media` 对象原样透传）。
  final Map<String, Object?> media;

  factory WebRtcPlaybackSessionInfo.fromEventPayload(
    Map<String, Object?> payload,
  ) {
    final session = payload['session'];
    final sessionMap = session is Map<Object?, Object?>
        ? <String, Object?>{
            for (final entry in session.entries)
              if (entry.key is String) entry.key as String: entry.value,
          }
        : <String, Object?>{};
    final rawIce = sessionMap['iceServers'];
    final iceServers = rawIce is List
        ? rawIce
              .whereType<Map<Object?, Object?>>()
              .map(
                (entry) => <String, Object?>{
                  for (final item in entry.entries)
                    if (item.key is String) item.key as String: item.value,
                },
              )
              .toList(growable: false)
        : const <Map<String, Object?>>[];
    final rawMedia = sessionMap['media'];
    final media = rawMedia is Map<Object?, Object?>
        ? <String, Object?>{
            for (final entry in rawMedia.entries)
              if (entry.key is String) entry.key as String: entry.value,
          }
        : const <String, Object?>{};
    return WebRtcPlaybackSessionInfo(
      userId: _stringOrEmpty(sessionMap['userId']),
      sessionId: _stringOrEmpty(sessionMap['sessionId']),
      accessToken: _stringOrEmpty(sessionMap['accessToken']),
      mqttUrl: _stringOrEmpty(sessionMap['mqttUrl']),
      publishTopic: _stringOrEmpty(sessionMap['publishTopic']),
      subscribeTopic: _stringOrEmpty(sessionMap['subscribeTopic']),
      stunUrl: _nullableString(sessionMap['stunUrl']),
      turnUrl: _nullableString(sessionMap['turnUrl']),
      turnRealm: _nullableString(sessionMap['turnRealm']),
      mode: _nullableString(sessionMap['mode']),
      publishSessionId: _nullableString(sessionMap['publishSessionId']),
      iceServers: iceServers,
      media: media,
    );
  }

  static String _stringOrEmpty(Object? value) {
    final text = value?.toString();
    return (text == null || text.isEmpty) ? '' : text;
  }

  static String? _nullableString(Object? value) {
    final text = value?.toString();
    return (text == null || text.isEmpty) ? null : text;
  }
}

/// 回放控制动作（`ControlWebRTCPlayback` Body.Action）。
enum WebRtcPlaybackAction {
  start('start'),
  pause('pause'),
  resume('resume'),
  seek('seek'),
  stop('stop');

  const WebRtcPlaybackAction(this.value);

  final String value;
}

/// 设备回放状态（`WebRTCPlaybackState` Body.State）。
enum WebRtcPlaybackDeviceState {
  playing('playing'),
  paused('paused'),
  buffering('buffering'),
  gap('gap'),
  ended('ended'),
  failed('failed');

  const WebRtcPlaybackDeviceState(this.value);

  final String value;

  static WebRtcPlaybackDeviceState? fromValue(String? value) {
    for (final state in values) {
      if (state.value == value) return state;
    }
    return null;
  }
}

/// 回放失败错误码（`WebRTCPlaybackState` Body.Reason 的稳定值）。
enum WebRtcPlaybackFailureCode {
  noRecording('1004'),
  mediaMismatch('1005'),
  sourceOpenFailed('1007');

  const WebRtcPlaybackFailureCode(this.value);

  final String value;

  static WebRtcPlaybackFailureCode? fromValue(String? value) {
    for (final code in values) {
      if (code.value == value) return code;
    }
    return null;
  }
}

/// 点播桥调用失败时抛出的异常。
final class WebRtcPlaybackBridgeException implements Exception {
  const WebRtcPlaybackBridgeException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'WebRtcPlaybackBridgeException($code, $message)';
}
