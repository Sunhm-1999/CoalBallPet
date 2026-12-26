import 'dart:async';

import 'package:flutter/services.dart';

/// 系统网络变化（Wi‑Fi ↔ 蜂窝、断网/恢复）通知。
///
/// 原生侧 [NetworkChangeMonitor] 在变化时会先清掉共享 MQTT 连接池，再通过这个
/// EventChannel 通知 Dart 层。切网络后旧的 TCP/PeerConnection 都绑在旧网络上：
/// 信令 publish 不报错却到不了对端，ICE 也收不到包，只靠重试救不回来，必须重建。
class NetworkChangeMonitor {
  NetworkChangeMonitor._();

  static const EventChannel _channel = EventChannel(
    'com.haimingsun.meiqiu/network_change',
  );

  static Stream<String>? _stream;

  /// 网络变化事件（reason: available/lost/wifi/cellular/...）。
  ///
  /// 平台不支持（如桌面/测试环境）时返回空流，避免调用方抛错。
  static Stream<String> get changes {
    return _stream ??= _channel
        .receiveBroadcastStream()
        .map<String>((dynamic event) {
          if (event is Map && event['reason'] is String) {
            return event['reason'] as String;
          }
          return 'unknown';
        })
        .handleError((Object _) {})
        .asBroadcastStream();
  }
}
