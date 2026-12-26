import 'package:flutter/services.dart';

/// App 外部深链来源：读取 App 启动时携带的链接，并接收运行期新到达的链接。
///
/// 链接由 Android 原生（MainActivity intent）与 iOS AppDelegate / SceneDelegate
/// 转发过来；测试与预览环境使用 [NoOpAppLinkSource]。
abstract interface class AppLinkSource {
  Future<String?> readInitialLink();

  void listen(void Function(String link) onLink);
}

final class NoOpAppLinkSource implements AppLinkSource {
  const NoOpAppLinkSource();

  @override
  Future<String?> readInitialLink() async => null;

  @override
  void listen(void Function(String link) onLink) {}
}

final class MethodChannelAppLinkSource implements AppLinkSource {
  MethodChannelAppLinkSource({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('furball_home/invite_link');

  final MethodChannel _channel;

  @override
  Future<String?> readInitialLink() async {
    try {
      final value = await _channel.invokeMethod<String>('getInitialLink');
      return (value == null || value.isEmpty) ? null : value;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  void listen(void Function(String link) onLink) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onLink' && call.arguments is String) {
        onLink(call.arguments! as String);
      }
      return null;
    });
  }
}
