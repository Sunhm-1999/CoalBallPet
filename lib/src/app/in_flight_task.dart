import 'dart:async';
// 「在飞合并」的唯一实现（§7.4）。
//
// 仓内此前有 6 份同样的样板：`late final Future<T> operation; operation = xxx()
// .whenComplete(() { if (identical(_slot, operation)) _slot = null; }); _slot =
// operation;`——重复请求合并语义相同，但每份都要重写一遍 `identical` 守卫，
// 改一处漏一处（AGENTS §56「只写一次」）。这里收敛为单槽 [InFlightTask] 与
// 按 key 分槽的 [InFlightTaskMap] 两种形态。
//
// 语义（与既有实现逐字一致）：
// - 同刻并发调用复用**同一个 Future**，因此只发一条 wire 请求；
// - 完成后自动释放槽位，后续调用重新发起；
// - [clear] 用于「本次请求已被语义作废」的场合（如 generation 推进后），
//   只清引用、不取消在飞请求；在飞请求完成时因 `identical` 不成立而不会
//   误清新槽位。

/// 单槽在飞合并。
final class InFlightTask<T> {
  Future<T>? _inFlight;

  /// 是否有在飞任务。
  bool get isRunning => _inFlight != null;

  /// 在飞窗口内复用同一条任务；否则执行 [task] 并占用槽位。
  Future<T> run(Future<T> Function() task) {
    final existing = _inFlight;
    if (existing != null) return existing;
    late final Future<T> operation;
    operation = task().whenComplete(() {
      if (identical(_inFlight, operation)) _inFlight = null;
    });
    _inFlight = operation;
    return operation;
  }

  /// 丢弃当前槽位引用（在飞请求仍会跑完，但其结果不再被后续调用复用）。
  void clear() {
    _inFlight = null;
  }
}

/// 按 [String] key 分槽的在飞合并（如按 URL / deviceId 去重）。
final class InFlightTaskMap<T> {
  final Map<String, Future<T>> _inFlight = <String, Future<T>>{};

  /// key 是否有在飞任务。
  bool isRunning(String key) => _inFlight.containsKey(key);

  /// 在飞窗口内复用同一条任务；否则执行 [task] 并占用该 key 的槽位。
  Future<T> run(String key, Future<T> Function() task) {
    final existing = _inFlight[key];
    if (existing != null) return existing;
    late final Future<T> operation;
    operation = task().whenComplete(() {
      if (identical(_inFlight[key], operation)) {
        unawaited(_inFlight.remove(key));
      }
    });
    _inFlight[key] = operation;
    return operation;
  }

  /// 丢弃所有槽位引用（在飞请求仍会跑完）。
  void clear() {
    _inFlight.clear();
  }
}
