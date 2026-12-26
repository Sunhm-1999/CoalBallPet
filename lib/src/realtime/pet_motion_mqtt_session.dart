import 'dart:async';
import 'dart:io';

import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

import '../config/app_log.dart';
import 'pet_motion_realtime_models.dart';

/// 前台常驻 MQTT 会话的抽象，便于测试注入替身。
abstract interface class PetMotionMqttSession {
  /// 使用服务端下发的配置建立连接并订阅当前用户 topic。
  Future<void> connect({
    required PetMotionMqttConfig config,
    required String clientId,
    void Function()? onConnected,
    void Function()? onDisconnected,
    void Function(Object error)? onError,
    void Function(String topic, String payload)? onMessage,
  });

  /// 主动断开连接；重复调用是幂等的。
  Future<void> disconnect();
}

/// 基于 mqtt_client 的 MQTT 3.1.1 TCP/TLS 会话。
///
/// 自动重连由客户端库负责；断线后库会自动恢复订阅。当前只支持后端下发的
/// `mqtt/mqtts` broker，WebSocket 通道后续有需要再扩展。
final class LivePetMotionMqttSession implements PetMotionMqttSession {
  MqttServerClient? _client;
  StreamSubscription<List<MqttReceivedMessage<MqttMessage>>>? _messageStream;

  @override
  Future<void> connect({
    required PetMotionMqttConfig config,
    required String clientId,
    void Function()? onConnected,
    void Function()? onDisconnected,
    void Function(Object error)? onError,
    void Function(String topic, String payload)? onMessage,
  }) async {
    await disconnect();
    final uri = config.mqttUrl;
    final port = uri.hasPort
        ? uri.port
        : uri.scheme == 'mqtts'
        ? 8883
        : 1883;
    final client = MqttServerClient.withPort(uri.host, clientId, port);
    _client = client;
    client.secure = uri.scheme == 'mqtts';
    client.setProtocolV311();
    client.keepAlivePeriod = config.keepAliveSeconds;
    client.connectTimeoutPeriod = 5000;
    client.autoReconnect = true;
    client.resubscribeOnAutoReconnect = true;
    client.onAutoReconnected = () => onConnected?.call();
    client.onAutoReconnect = () {
      // 库在自动重连前调用；这里不做状态跳转，仍显示已连接等待恢复。
    };
    client.onFailedConnectionAttempt = (int _) {};
    // 订阅结果必须留痕：`client.subscribe()` 只表示 SUBSCRIBE 报文发出去了，
    // SUBACK 授权结果由这两个回调单独给出。只有 `connected` 一行时，
    // 「broker 没授权订阅（topic/ACL 问题）」与「服务端没往这个 topic 发」在
    // 日志上是同一个样子，实时事件收不到时无法区分——这是排查该问题的关键分叉。
    client.onSubscribed = (String topic) {
      if (appLogEnabled) {
        appLog('pet_motion_mqtt subscribed topic=$topic');
      }
    };
    client.onSubscribeFail = (String topic) {
      if (appLogEnabled) {
        appLog('pet_motion_mqtt subscribe DENIED topic=$topic');
      }
    };
    // broker 主动断链（被顶号/被服务端关闭）同样要留痕，否则 App 侧只剩一条
    // `connected`，看不出中间断过、也看不出库内 autoReconnect 是否把它接回来。
    client.onDisconnected = () {
      if (appLogEnabled) {
        appLog('pet_motion_mqtt disconnected by broker');
      }
    };
    client.logging(on: false);

    try {
      final status = await client.connect(config.username, config.password);
      if (status?.state != MqttConnectionState.connected) {
        await disconnect();
        throw StateError(
          'MQTT connect failed: ${status?.state} ${status?.returnCode}',
        );
      }
    } on SocketException catch (error) {
      await disconnect();
      onError?.call(error);
      rethrow;
    } on NoConnectionException catch (error) {
      await disconnect();
      onError?.call(error);
      rethrow;
    }

    _messageStream = client.updates?.listen((messages) {
      for (final message in messages) {
        final payload = message.payload;
        if (payload is! MqttPublishMessage) continue;
        final body = MqttPublishPayload.bytesToStringAsString(
          payload.payload.message,
        );
        if (body.isEmpty) continue;
        onMessage?.call(message.topic, body);
      }
    });

    final subscription = client.subscribe(config.topic, MqttQos.atLeastOnce);
    if (subscription == null) {
      await disconnect();
      throw StateError('MQTT subscribe failed for ${config.topic}');
    }
    onConnected?.call();
  }

  @override
  Future<void> disconnect() async {
    await _messageStream?.cancel();
    _messageStream = null;
    final client = _client;
    _client = null;
    if (client != null) {
      client.disconnect();
    }
  }
}
