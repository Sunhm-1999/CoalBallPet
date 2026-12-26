import 'package:flutter/services.dart';

class NativeAmapPreloader {
  NativeAmapPreloader._();

  static const MethodChannel _channel = MethodChannel('native_amap_preloader');
  static bool _warmStarted = false;

  static Future<void> warmUp() async {
    if (_warmStarted) return;
    _warmStarted = true;
    try {
      await _channel.invokeMethod<void>('warmUp');
    } on Object {
      // 测试环境或尚未完成原生重建时忽略。
    }
  }
}
