/// 原生 WebRTC 桥的通道与最小数据模型。
///
/// 这里只保留通道名、入参和事件的结构化表示，不承载任何播放逻辑。
/// 播放状态机由原生侧维护，Dart 侧仅展示原生发来的事件。
library;

const String webRtcLiveMethodChannelName = 'webrtc_live_player/method';
const String webRtcLiveEventChannelName = 'webrtc_live_player/events';
const String webRtcLiveViewType = 'webrtc_live_player/view';

/// StartWebRTC 请求 `Mode` 取值：走平台媒体汇聚（分享观看，对端为 device-sfu）。
const String webRtcModeRelay = 'relay';

/// StartWebRTC 请求 `Mode` 取值：设备 → App 一对一 P2P 直连（默认链路）。
const String webRtcModeP2p = 'p2p';

/// relay 模式下可识别的失败类别（后端错误码契约落地前按文案关键字归类）。
enum WebRtcRelayErrorKind {
  /// 平台媒体汇聚未部署/升级中（Start 失败，可回退 p2p）。
  upgrade,

  /// 发布会话观众数已达上限。
  full,

  /// 发布会话已回收 / 直播已结束（join/offer 失败或超时）。
  ended,

  unknown,
}

/// 按原生错误码/文案归类 relay 失败；非 relay 场景调用方自行忽略。
WebRtcRelayErrorKind classifyWebRtcRelayError({String? code, String? message}) {
  final haystack = '${code ?? ''} ${message ?? ''}'.toLowerCase();
  if (_matchesAny(haystack, _relayUpgradeKeywords)) {
    return WebRtcRelayErrorKind.upgrade;
  }
  if (_matchesAny(haystack, _relayFullKeywords)) {
    return WebRtcRelayErrorKind.full;
  }
  if (_matchesAny(haystack, _relayEndedKeywords)) {
    return WebRtcRelayErrorKind.ended;
  }
  return WebRtcRelayErrorKind.unknown;
}

bool _matchesAny(String haystack, List<String> keywords) {
  for (final keyword in keywords) {
    if (haystack.contains(keyword)) return true;
  }
  return false;
}

const List<String> _relayUpgradeKeywords = <String>[
  'upgrade',
  'upgrading',
  'not deployed',
  'not_supported',
  'service_unavailable',
  '升级',
  '未部署',
];

const List<String> _relayFullKeywords = <String>[
  'viewer limit',
  'audience limit',
  'session full',
  'resource exhausted',
  'resources exhausted',
  '人数已满',
  '已达上限',
];

const List<String> _relayEndedKeywords = <String>[
  'ended',
  'recycled',
  'expired',
  'session not found',
  'not found',
  'timed out',
  'timeout',
  'stream closed',
  '已结束',
  '已回收',
  '不存在',
  '超时',
];

/// 原生上报的播放状态（值与原生日志/事件一致）。
enum WebRtcPlayerState {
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

  const WebRtcPlayerState(this.value);

  final String value;

  static WebRtcPlayerState fromValue(String? value) {
    return WebRtcPlayerState.values.firstWhere(
      (state) => state.value == value,
      orElse: () => WebRtcPlayerState.failed,
    );
  }
}

/// 原生事件类型。
enum WebRtcPlayerEventType {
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
  talkStateChanged('talkStateChanged'),

  /// 原生调试诊断（ICE 状态、协商出的编解码等），仅用于日志排查。
  diagnostic('diagnostic');

  const WebRtcPlayerEventType(this.value);

  final String value;

  static WebRtcPlayerEventType fromValue(String? value) {
    return WebRtcPlayerEventType.values.firstWhere(
      (type) => type.value == value,
      orElse: () => WebRtcPlayerEventType.error,
    );
  }
}

/// 启动播放的原生入参，字段名与原生 `parsePlaybackRequest` 一致。
final class WebRtcStartRequest {
  const WebRtcStartRequest({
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

/// 原生 `sessionReady` 事件携带的会话参数（与 StartWebRTC 响应 Body 对应）。
///
/// relay 模式下 [mode] 为 `"relay"`，[publishSessionId] 是该观看对应发布
/// 会话（同一路直播的所有观众相同，可用于展示共看信息）；每次观看都拥有
/// **属于自己的** [sessionId]/[accessToken]，不得与其它观众共享。
final class WebRtcSessionInfo {
  const WebRtcSessionInfo({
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

  factory WebRtcSessionInfo.fromEventPayload(Map<String, Object?> payload) {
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
    return WebRtcSessionInfo(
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

/// 原生通过事件通道上报的播放事件。
final class WebRtcPlayerEvent {
  const WebRtcPlayerEvent({
    required this.type,
    this.playerId,
    this.state,
    this.message,
    this.code,
    this.width,
    this.height,
    this.value,
    this.payload = const <String, Object?>{},
  });

  final WebRtcPlayerEventType type;
  final int? playerId;
  final WebRtcPlayerState? state;
  final String? message;
  final String? code;
  final int? width;
  final int? height;
  final String? value;
  final Map<String, Object?> payload;

  factory WebRtcPlayerEvent.fromJson(Map<Object?, Object?> json) {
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
    return WebRtcPlayerEvent(
      type: WebRtcPlayerEventType.fromValue(payload['event'] as String?),
      playerId: playerIdValue is int ? playerIdValue : null,
      state: stateValue is String
          ? WebRtcPlayerState.fromValue(stateValue)
          : null,
      message: payload['message'] as String?,
      code: payload['code'] as String?,
      width: widthValue is int ? widthValue : null,
      height: heightValue is int ? heightValue : null,
      // 原生事件里 value 可能是字符串（状态名）也可能是数字（旋转角），统一转字符串。
      value: valueValue is String ? valueValue : valueValue?.toString(),
      payload: payload,
    );
  }
}

/// 桥调用失败时抛出的异常。
final class WebRtcBridgeException implements Exception {
  const WebRtcBridgeException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'WebRtcBridgeException($code, $message)';
}
