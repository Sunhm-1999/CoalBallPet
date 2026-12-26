import 'dart:async';

import 'package:flutter/services.dart';

import 'webrtc_live_models.dart';

/// 原生 WebRTC 播放器的极薄桥。
///
/// 只做参数透传：创建播放器、启动/停止、音控/对讲/切流和事件监听。
/// 所有播放逻辑（HTTP 取会话、MQTT 信令、WebRTC 连接、渲染）都在原生侧。
final class WebRtcLiveBridge {
  WebRtcLiveBridge({MethodChannel? methodChannel, EventChannel? eventChannel})
    : _methodChannel =
          methodChannel ?? const MethodChannel(webRtcLiveMethodChannelName),
      _eventChannel =
          eventChannel ?? const EventChannel(webRtcLiveEventChannelName);

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;
  Stream<WebRtcPlayerEvent>? _events;

  /// 原生事件流。
  Stream<WebRtcPlayerEvent> get events {
    return _events ??= _eventChannel.receiveBroadcastStream().map((raw) {
      if (raw is Map<Object?, Object?>) {
        return WebRtcPlayerEvent.fromJson(raw);
      }
      return WebRtcPlayerEvent(
        type: WebRtcPlayerEventType.error,
        message: 'Invalid native event payload: $raw',
      );
    });
  }

  /// 创建原生播放器并返回 playerId。
  Future<int> createPlayer() async {
    try {
      final playerId = await _methodChannel.invokeMethod<int>('createPlayer');
      if (playerId == null) {
        throw const WebRtcBridgeException(
          'INVALID_PLAYER_ID',
          'Native createPlayer returned null.',
        );
      }
      return playerId;
    } on PlatformException catch (error) {
      throw WebRtcBridgeException(
        error.code,
        error.message ?? 'Native createPlayer failed.',
      );
    }
  }

  /// 预取设备访问 token，供随后 startPlayback 直接命中原生缓存。
  ///
  /// 只做鉴权 HTTP，不建 WebRTC 会话，不占视频上行带宽。
  Future<void> prefetchDeviceAccessToken({
    required Uri baseUrl,
    required WebRtcStartRequest request,
  }) {
    return _invokeVoid('prefetchDeviceAccessToken', <String, Object?>{
      'baseUrl': baseUrl.toString(),
      'request': request.toJson(),
    });
  }

  /// 启动播放。设备访问 token 由原生侧自行换取。
  Future<void> startPlayback({
    required int playerId,
    required Uri baseUrl,
    required WebRtcStartRequest request,
    int connectTimeoutMs = 10000,
    int signalingTimeoutMs = 10000,
    bool enableLog = true,
    String? mqttClientId,
    // 信令 MQTT 账号：由上层传「启动时下发的用户级凭据」，原生不再有任何
    // 兜底账号；为空时原生报错并拒绝建流。
    String? mqttUsername,
    String? mqttPassword,
    List<Map<String, Object?>> iceServers = const <Map<String, Object?>>[],
  }) {
    return _invokeVoid('startPlayback', <String, Object?>{
      'playerId': playerId,
      'config': <String, Object?>{
        'baseUrl': baseUrl.toString(),
        'mqttClientId': ?mqttClientId,
        'mqttUsername': ?mqttUsername,
        'mqttPassword': ?mqttPassword,
        'iceServers': iceServers,
        'connectTimeoutMs': connectTimeoutMs,
        'signalingTimeoutMs': signalingTimeoutMs,
        'enableLog': enableLog,
      },
      'request': request.toJson(),
    });
  }

  Future<void> stop(int playerId) {
    return _invokeVoid('stop', <String, Object?>{'playerId': playerId});
  }

  /// 抓取播放器当前「最后一帧」的真实画面，返回 JPEG 编码字节。
  ///
  /// 无可用画面时抛出 [WebRtcBridgeException]（native 侧返回 NO_FRAME 等错误码）。
  Future<Uint8List> captureSnapshot(int playerId) async {
    try {
      final bytes = await _methodChannel.invokeMethod<List<int>>(
        'captureSnapshot',
        <String, Object?>{'playerId': playerId},
      );
      if (bytes == null || bytes.isEmpty) {
        throw const WebRtcBridgeException(
          'NO_FRAME',
          'Native captureSnapshot returned no frame data.',
        );
      }
      return Uint8List.fromList(bytes);
    } on PlatformException catch (error) {
      throw WebRtcBridgeException(
        error.code,
        error.message ?? 'Native captureSnapshot failed.',
      );
    }
  }

  Future<void> dispose(int playerId) {
    return _invokeVoid('dispose', <String, Object?>{'playerId': playerId});
  }

  Future<void> setMuted({required int playerId, required bool muted}) {
    return _invokeVoid('setMuted', <String, Object?>{
      'playerId': playerId,
      'muted': muted,
    });
  }

  Future<void> setSpeakerEnabled({
    required int playerId,
    required bool enabled,
  }) {
    return _invokeVoid('setSpeakerEnabled', <String, Object?>{
      'playerId': playerId,
      'enabled': enabled,
    });
  }

  Future<void> setTalkEnabled({required int playerId, required bool enabled}) {
    return _invokeVoid('setTalkEnabled', <String, Object?>{
      'playerId': playerId,
      'enabled': enabled,
    });
  }

  Future<void> switchStream({required int playerId, required int streamId}) {
    return _invokeVoid('switchStream', <String, Object?>{
      'playerId': playerId,
      'streamId': streamId,
    });
  }

  Future<void> _invokeVoid(
    String method,
    Map<String, Object?> arguments,
  ) async {
    try {
      await _methodChannel.invokeMethod<void>(method, arguments);
    } on PlatformException catch (error) {
      throw WebRtcBridgeException(
        error.code,
        error.message ?? 'Native WebRTC player call failed.',
      );
    }
  }
}
