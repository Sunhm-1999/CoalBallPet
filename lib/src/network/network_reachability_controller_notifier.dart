import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 全 App「后端可达性」状态。
///
/// 判据只有一份、且来自**接口层自己的观察**（`ApiClient` 每完成一次请求就上报
/// 「这次请求是否证明网络可达」）：
///
/// * 连接层失败（无网络 / DNS 失败 / 建连失败）→ [reportUnreachable]；
/// * 拿到过任何 HTTP 响应（含 4xx / 5xx 业务失败）或成功解析 → [reportReachable]。
///
/// 为什么不用系统网络状态插件：工程已有一处真实判据（请求本身），再加一个插件会
/// 引入第二份口径（系统说「有网络」但网关连不上，或反过来），还要新增依赖与权限
/// 配置；而用户要表达的正是「接口连不上」这件事——现有那句失败文案本来就是
/// 「网络连接失败，请检查网络后重试」。
final class NetworkReachabilityState {
  const NetworkReachabilityState({
    this.reachable = true,
    this.reconnectSerial = 0,
  });

  /// 最近一次结论是否「网络通」。初始为 true：没有拿到任何失败结论之前必须按正常
  /// 页面渲染，否则首帧会先闪一下整页断网接管。
  final bool reachable;

  /// 「不可达 → 可达」的翻转计数：每恢复一次网络加一。
  ///
  /// 页面据此在**联网恢复那一次**自动重拉自己的数据（用户口径 2026-11-02 第四轮：
  /// 重新联网后福利中心底下还挂着那张失败卡，要下拉刷新才恢复）。用**计数**而不是
  /// 布尔，是为了让「同一次恢复」只触发一次、且页面不必自己记上一次的可达性。
  final int reconnectSerial;

  NetworkReachabilityState copyWith({bool? reachable, int? reconnectSerial}) {
    return NetworkReachabilityState(
      reachable: reachable ?? this.reachable,
      reconnectSerial: reconnectSerial ?? this.reconnectSerial,
    );
  }
}

/// 可达性的读写入口。
///
/// 谁来恢复：断网期间整页由 `widgets/network_offline_gate.dart` 接管，页面自己不会
/// 再发请求，所以恢复靠接管层按固定节律打公开连通性接口（`POST /furball_home/public/ping`）
/// 或用户点卡上的「重试」；探通后 [reportReachable] 立即把页面还回去，并把
/// [NetworkReachabilityState.reconnectSerial] 加一。
final class NetworkReachabilityNotifier
    extends Notifier<NetworkReachabilityState> {
  @override
  NetworkReachabilityState build() => const NetworkReachabilityState();

  /// 上报「网络可达」：任何一个请求拿到了 HTTP 响应都算。
  ///
  /// 从「不可达」翻回来的这一次会把 [NetworkReachabilityState.reconnectSerial]
  /// 加一——页面订阅它即可在联网恢复后自动重拉。已经是可达时重复上报不改任何状态
  /// （避免每次成功请求都触发一轮页面刷新）。
  void reportReachable() {
    if (state.reachable) return;
    state = state.copyWith(
      reachable: true,
      reconnectSerial: state.reconnectSerial + 1,
    );
  }

  /// 上报「连不上」：请求在连接层就失败了（手机没网、DNS 解析失败、建连被拒）。
  void reportUnreachable() {
    if (!state.reachable) return;
    state = state.copyWith(reachable: false);
  }
}
