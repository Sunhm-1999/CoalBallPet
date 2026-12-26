import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../analytics/analytics_event.dart';
import '../../analytics/analytics_registry.dart';
import 'analytics_providers.dart';

/// 冷启动计时：进程启动时刻 + 单调计时器。
///
/// 由 `main()` 第一行创建后在 `ProviderScope.overrides` 里注入（见 `main.dart`），
/// 服务端「版本对比 · 冷启动 P90」用的 `home_first_frame.coldStartMs` 就取
/// [elapsedMs]（进程启动 → 首页首帧）。
///
/// 为什么同时留墙钟起点：`coldStartMs` 用 [watch] 的单调毫秒，用户改系统时间不会
/// 算出负数或超大值；[processStartedAt] 只作调试对照，不参与指标计算。
final class ColdStartTiming {
  ColdStartTiming({required this.processStartedAt})
    : watch = Stopwatch()..start();

  /// 进程启动时刻（`main()` 第一行，早于 MediaKit / 配置解析）。
  final DateTime processStartedAt;

  /// 「进程启动 → 现在」的单调计时（构造即启动，与 [processStartedAt] 同一刻）。
  final Stopwatch watch;

  /// 冷启动耗时（毫秒，单调时钟）。
  int get elapsedMs => watch.elapsedMilliseconds;
}

/// 冷启动计时提供者。
///
/// 生产路径由 `main.dart` override 成真实起点；未走 `main()` 的场景（预览 /
/// 单页调试）退化成「首次读取时刻」，此时 `coldStartMs` 会偏小，但不会抛错。
final coldStartTimingProvider = Provider<ColdStartTiming>(
  (ref) => ColdStartTiming(processStartedAt: DateTime.now()),
);

/// 启动分派到「首页」时待上报的首帧线索：`SplashGate` 在推主界面前写入，
/// 主界面（`MainTabPage`）首帧渲染完成后消费。
///
/// 为什么不直接在 `SplashGate` 里算首帧：push 之后的第一帧是否已经包含主界面，
/// 取决于 push 落在帧内还是帧间；交给主界面自己的首个 `addPostFrameCallback`
/// 最准。同时它也把「登录后再进首页」这类非启动路径排除掉——那时没有 pending，
/// 不会重复上报（用户从后台回前台是 `auth_session.app_foreground`，不是启动）。
@immutable
final class StartupHomeFirstFrame {
  const StartupHomeFirstFrame({required this.toPage, required this.preloaded});

  /// 首帧页面 pageId。
  final String toPage;

  /// pets 预取是否命中（Splash 的 800ms 预算内拿到宠物列表）。
  final bool preloaded;
}

/// `onboard_startup.home_first_frame` 的进程级一次性上报器。
final startupHomeFirstFrameProvider =
    NotifierProvider<StartupHomeFirstFrameNotifier, StartupHomeFirstFrame?>(
      StartupHomeFirstFrameNotifier.new,
    );

final class StartupHomeFirstFrameNotifier
    extends Notifier<StartupHomeFirstFrame?> {
  /// 本次进程是否已经上报过（每个进程只发一条 `home_first_frame`）。
  bool _reported = false;

  @override
  StartupHomeFirstFrame? build() => null;

  /// 启动分派结论是「首页」：登记待上报的首帧（`SplashGate` 推主界面前调用）。
  ///
  /// 已上报过时忽略：同一进程里再次回到 `/splash` 不该多出一条启动首帧。
  void markPending({required String toPage, required bool preloaded}) {
    if (_reported) return;
    state = StartupHomeFirstFrame(toPage: toPage, preloaded: preloaded);
  }

  /// 首页首帧真正渲染完成（主界面首个 post-frame）：有 pending 才上报。
  void reportIfPending() {
    if (_reported) return;
    final StartupHomeFirstFrame? pending = state;
    if (pending == null) return;
    _reported = true;
    state = null;
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.homeFirstFrame,
          etype: AnalyticsEtype.step,
          pageId: pending.toPage,
          flowId: AnalyticsFlowId.onboardStartup,
          params: <String, Object?>{
            'coldStartMs': ref.read(coldStartTimingProvider).elapsedMs,
            // 本进程第一次进首页 = 冷启动；warm 的回前台由 `app_foreground` 承担，
            // 与 `app_launch` 的默认口径保持一致。
            'launchMode': 'cold',
            'toPage': pending.toPage,
            'preloaded': pending.preloaded,
          },
        );
  }
}
