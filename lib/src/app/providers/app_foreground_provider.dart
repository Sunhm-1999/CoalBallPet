import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 管理 App 是否处于「前台可见」状态（由 `lib/src/app.dart` 的
/// `WidgetsBindingObserver` 生命周期驱动）。
///
/// 用途（§4 P1-1 统一前台门）：MQTT 前台会话、3s 轮询类 Timer、10s GPS
/// 定位等常驻任务在退后台时按此门暂停，回前台自动恢复；只改变任务是否执行，
/// 不改业务轮询周期与用户可见刷新间隔语义。
final class AppForegroundNotifier extends Notifier<bool> {
  @override
  bool build() => true;

  /// 幂等写入前台/后台状态；值不变时不触发通知。
  void setForeground(bool foreground) {
    if (state == foreground) return;
    state = foreground;
  }
}

/// 前台门：`true` = App 前台可见；`false` = paused/hidden/detached。
final appForegroundProvider = NotifierProvider<AppForegroundNotifier, bool>(
  AppForegroundNotifier.new,
);
