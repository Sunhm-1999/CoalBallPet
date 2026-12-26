// 帧耗时探针（**只在 debug / profile 包里跑**，release 无任何开销）。
//
// 为什么要有它：仓库此前零帧耗时度量（`addTimingsCallback` / `FrameTiming` 在
// `lib/` 下 0 处），所以「首页静止掉 1/3 帧」「滚动 20fps」这类结论只能靠录屏
// 折算（见 `docs/毛球小屋-首页卡顿优化方案-2026-11-21.md` 附录 A）。有了这支
// 探针，「哪一端（UI 线程 / Raster 线程）超预算、超多少」可以直接从日志读到，
// 后续每一轮优化都有实测数字可对。
//
// 判读口径（16.7ms = 60Hz 一帧的预算）：
// * `build` 超 ⇒ UI 线程：列表项重建、`setState` 频率、布局；
// * `raster` 超 ⇒ Raster 线程：离屏模糊（σ22 / mask blur / BackdropFilter）、
//   大图层重绘、平台视图合成。
//
// ## 为什么不是 Provider / 全局单例
//
// 它不承载任何界面状态、不被任何 widget 读取，只是把 `SchedulerBinding` 已经
// 算好的帧数据转成日志行（AGENTS §50 约束的是「共享状态」）。安装幂等标记
// [_FrameTimingLogger._installed] 是安装动作自身的开关，不是业务状态。
//
// ## 为什么 release 里什么都不做
//
// release 下 `kDebugMode` / `kProfileMode` 都是编译期常量，`install()` 首行的
// 判断会被折叠成直接 return；`addTimingsCallback` 也就不会被调用，引擎不必为
// 每帧收集时间戳。

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// 一帧的预算（60Hz）。超过它的帧计入 slow。
const Duration _frameBudget = Duration(microseconds: 16667);

/// 日志里的耗时统一按毫秒一位小数打印。
String _ms(Duration value) =>
    (value.inMicroseconds / Duration.microsecondsPerMillisecond)
        .toStringAsFixed(1);

/// 帧耗时探针（见文件头）。唯一入口是 [install]，在 `main()` 里装配一次。
abstract final class FrameTimingLogger {
  /// 每个窗口最多收集多少帧（约 2 秒 @60Hz）；也是统计 p95 的样本上限。
  static const int _windowFrames = 120;

  /// 两次摘要之间的最短间隔（窗口满也等这么久，避免高刷屏刷屏）。
  static const Duration _reportInterval = Duration(seconds: 2);

  static bool _installed = false;

  /// 本次窗口里已收集的帧数。
  static int _framesInWindow = 0;

  /// 本窗口里 UI / Raster 各自超预算的帧数，以及「任一端超预算」的帧数。
  static int _slowUi = 0;
  static int _slowRaster = 0;
  static int _slowFrames = 0;

  /// 本窗口逐帧耗时（微秒），用于算平均与 p95。
  static final List<int> _buildMicros = <int>[];
  static final List<int> _rasterMicros = <int>[];

  static DateTime _windowStartedAt = DateTime.now();

  /// 装配探针；重复调用是空操作。
  ///
  /// 只在 debug / profile 生效：release 下第一行就返回（编译期常量折叠）。
  static void install() {
    if (!kDebugMode && !kProfileMode) return;
    if (_installed) return;
    _installed = true;
    _windowStartedAt = DateTime.now();
    SchedulerBinding.instance.addTimingsCallback(_handleTimings);
  }

  static void _handleTimings(List<FrameTiming> timings) {
    for (final timing in timings) {
      final build = timing.buildDuration;
      final raster = timing.rasterDuration;
      _framesInWindow += 1;
      _buildMicros.add(build.inMicroseconds);
      _rasterMicros.add(raster.inMicroseconds);
      if (build > _frameBudget) _slowUi += 1;
      if (raster > _frameBudget) _slowRaster += 1;
      if (build > _frameBudget || raster > _frameBudget) _slowFrames += 1;
    }
    final elapsed = DateTime.now().difference(_windowStartedAt);
    if (_framesInWindow < _windowFrames && elapsed < _reportInterval) return;
    if (_framesInWindow == 0) return;
    // 一帧都没超预算就不打日志：这条探针在「已经顺了」的包上应当完全安静，
    // 只在真的掉帧时才说话（否则每个 debug 会话都会被它刷屏）。
    if (_slowFrames == 0) {
      _resetWindow();
      return;
    }
    _report();
    _resetWindow();
  }

  static void _report() {
    final build = List<int>.of(_buildMicros);
    final raster = List<int>.of(_rasterMicros);
    build.sort();
    raster.sort();
    final slow = _slowFrames;
    debugPrint(
      '[perf/frame] frames=$_framesInWindow '
      'slow=${(slow * 100 / _framesInWindow).toStringAsFixed(0)}% '
      '(ui=$_slowUi raster=$_slowRaster) '
      'avgBuild=${_ms(_averageMicros(build))}ms '
      'p95Build=${_ms(_percentileMicros(build, 0.95))}ms '
      'maxBuild=${_ms(Duration(microseconds: build.last))}ms '
      'avgRaster=${_ms(_averageMicros(raster))}ms '
      'p95Raster=${_ms(_percentileMicros(raster, 0.95))}ms '
      'maxRaster=${_ms(Duration(microseconds: raster.last))}ms',
    );
  }

  static Duration _averageMicros(List<int> sortedMicros) {
    if (sortedMicros.isEmpty) return Duration.zero;
    var sum = 0;
    for (final micros in sortedMicros) {
      sum += micros;
    }
    return Duration(microseconds: sum ~/ sortedMicros.length);
  }

  /// [sortedMicros] 必须是升序（调用前已 `sort()`）。
  static Duration _percentileMicros(List<int> sortedMicros, double percentile) {
    if (sortedMicros.isEmpty) return Duration.zero;
    final index = ((sortedMicros.length - 1) * percentile).round();
    return Duration(microseconds: sortedMicros[index]);
  }

  static void _resetWindow() {
    _framesInWindow = 0;
    _slowUi = 0;
    _slowRaster = 0;
    _slowFrames = 0;
    _buildMicros.clear();
    _rasterMicros.clear();
    _windowStartedAt = DateTime.now();
  }
}
