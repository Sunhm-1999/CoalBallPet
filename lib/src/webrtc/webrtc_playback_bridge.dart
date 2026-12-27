import 'dart:async';

import 'package:flutter/services.dart';

import 'webrtc_playback_models.dart';

/// 录像点播（卡回看）原生的极薄桥。
///
/// 与实时直播完全独立：使用独立的 MethodChannel / EventChannel（
/// `webrtc_playback_player/*`），只透传点播建链、回放控制与事件，
/// 所有播放逻辑（StartRecord 建链、MQTT 信令、WebRTC、渲染）都在原生侧。
final class WebRtcPlaybackBridge {
  WebRtcPlaybackBridge({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  }) : _methodChannel =
           methodChannel ??
           const MethodChannel(webRtcPlaybackMethodChannelName),
       _eventChannel =
           eventChannel ?? const EventChannel(webRtcPlaybackEventChannelName);

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;
  Stream<WebRtcPlaybackEvent>? _events;

  /// 原生事件流。
  Stream<WebRtcPlaybackEvent> get events {
    return _events ??= _eventChannel.receiveBroadcastStream().map((raw) {
      if (raw is Map<Object?, Object?>) {
        return WebRtcPlaybackEvent.fromJson(raw);
      }
      return WebRtcPlaybackEvent(
        type: WebRtcPlaybackEventType.error,
        message: 'Invalid native event payload: $raw',
      );
    });
  }

  /// 创建原生点播播放器并返回 playerId。
  Future<int> createPlayer() async {
    try {
      final playerId = await _methodChannel.invokeMethod<int>('createPlayer');
      if (playerId == null) {
        throw const WebRtcPlaybackBridgeException(
          'INVALID_PLAYER_ID',
          'Native createPlayer returned null.',
        );
      }
      return playerId;
    } on PlatformException catch (error) {
      throw WebRtcPlaybackBridgeException(
        error.code,
        error.message ?? 'Native createPlayer failed.',
      );
    }
  }

  /// 启动录像点播（StartRecord）：原生侧调
  /// `POST /coalballpet/device/media/webrtc/playback/start` 建链，随后连接 MQTT over
  /// WebSocket、完成 join/offer/answer/ICE，等待回放命令。
  Future<void> startRecordPlayback({
    required int playerId,
    required Uri baseUrl,
    required WebRtcPlaybackStartRequest request,
    int connectTimeoutMs = 10000,
    int signalingTimeoutMs = 10000,
    bool enableLog = true,
    String? mqttClientId,
    // 信令 MQTT 账号：与直播同源，用启动时下发的用户级凭据；原生没有兜底
    // 账号，为空时直接报错并拒绝建流。
    String? mqttUsername,
    String? mqttPassword,
    List<Map<String, Object?>> iceServers = const <Map<String, Object?>>[],
  }) {
    return _invokeVoid('startRecordPlayback', <String, Object?>{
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

  /// 下发回放控制命令（`ControlWebRTCPlayback`，同一连接内可反复下发）。
  ///
  /// [action] 为 start 时使用 [startUtcMs]/[endUtcMs]；为 seek 时使用
  /// [positionUtcMs]；pause/resume/stop 不带额外参数。
  Future<void> sendPlaybackControl({
    required int playerId,
    required WebRtcPlaybackAction action,
    int startUtcMs = 0,
    int endUtcMs = 0,
    int positionUtcMs = 0,
  }) {
    return _invokeVoid('playbackControl', <String, Object?>{
      'playerId': playerId,
      'action': action.value,
      'startUtcMs': startUtcMs,
      'endUtcMs': endUtcMs,
      'positionUtcMs': positionUtcMs,
    });
  }

  Future<void> stop(int playerId) {
    return _invokeVoid('stop', <String, Object?>{'playerId': playerId});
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

  Future<void> _invokeVoid(
    String method,
    Map<String, Object?> arguments,
  ) async {
    try {
      await _methodChannel.invokeMethod<void>(method, arguments);
    } on PlatformException catch (error) {
      throw WebRtcPlaybackBridgeException(
        error.code,
        error.message ?? 'Native WebRTC playback call failed.',
      );
    }
  }
}
