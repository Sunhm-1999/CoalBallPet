import '../auth/auth_api.dart';
import 'api_transport_types.dart';

/// 首启「网络权限」预热（iOS 中国区的蜂窝数据弹窗）。
///
/// 现象与成因：
/// - iOS 首次访问网络时由系统弹「允许"煤球宠物"使用数据？」，**该弹窗会阻断当次
///   请求**——用户点「允许」之后请求才会成功；
/// - App 首装时没有会话，启动链路（启动页 → 隐私协议 → 登录页）一个请求都不发，
///   于是系统弹窗落到了首次业务请求（发验证码 / 登录）上：那一次请求被弹窗掐断，
///   界面报一次网络错误，用户再点一次才正常。
///
/// 这里在「隐私政策同意之后、进入登录页之前」主动打一枪公开连通性接口
/// （`POST /furball_home/public/ping`）把系统弹窗提前到启动阶段：
/// - 失败一律静默（弹窗未决时失败是预期现象，不能打扰用户、也不能影响启动时序）；
/// - 短暂延迟后重试一次，尽量在用户点完「允许」之后拿到成功响应，
///   让随后的业务请求一次成功。
abstract interface class StartupNetworkWarmup {
  /// 预热一次（幂等无副作用：接口是公开连通性探测）。
  Future<void> warmUp({RequestCancellation? cancellation});
}

final class PingStartupNetworkWarmup implements StartupNetworkWarmup {
  const PingStartupNetworkWarmup(
    this._api, {
    this.attempts = 2,
    this.retryDelay = const Duration(milliseconds: 1200),
    this.timeout = const Duration(seconds: 8),
  });

  final AuthApi _api;

  /// 总尝试次数（含首次）。
  final int attempts;

  /// 两次尝试之间的等待：用户点系统弹窗通常要 1~2 秒，留出这个窗口。
  final Duration retryDelay;

  /// 单次探测超时：弹窗未决时请求会一直挂着，必须自己收口，不能拖住启动。
  final Duration timeout;

  @override
  Future<void> warmUp({RequestCancellation? cancellation}) async {
    for (var attempt = 0; attempt < attempts; attempt += 1) {
      if (cancellation?.isCancelled ?? false) return;
      try {
        await _api.ping(cancellation: cancellation, timeout: timeout);
        return;
      } on Object {
        // 权限弹窗未决 / 无网络 / 接口不可用：预热失败不是用户要处理的错误。
        if (cancellation?.isCancelled ?? false) return;
        if (attempt == attempts - 1) return;
        await Future<void>.delayed(retryDelay);
      }
    }
  }
}
