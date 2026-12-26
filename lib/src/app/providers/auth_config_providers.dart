import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/auth_models.dart';
import '../../auth/auth_repository.dart';
import 'app_providers.dart';

/// 当前部署的认证配置状态。
///
/// [loaded] 为 true 表示本次进程已经拿到服务端结论（含「旧服务端没有该接口」的
/// 兼容结论）；网络失败时为 false，下一次登录页出现会重试，不把用户永久锁在
/// 错误入口。
final class AuthConfigState {
  const AuthConfigState({
    this.identityType = AuthIdentityType.phone,
    this.loaded = false,
  });

  /// 登录页身份输入形态：手机号或邮箱。默认手机号，与改造前的国内部署一致。
  final AuthIdentityType identityType;

  /// 是否已经拿到服务端结论（成功，或确认旧服务端不支持）。
  final bool loaded;

  AuthConfigState copyWith({AuthIdentityType? identityType, bool? loaded}) {
    return AuthConfigState(
      identityType: identityType ?? this.identityType,
      loaded: loaded ?? this.loaded,
    );
  }
}

/// 读取并缓存 `GET /furball_home/public/auth_config`。
///
/// 缓存口径：
/// * 进程内只成功拉一次（[load] 幂等），启动阶段预取，登录页直接读缓存；
/// * 旧服务端 404 / 405 / 501 视为「没有 auth_config」，回落手机号并记为已加载，
///   后续不再每个页面重复请求；
/// * 网络失败不记为已加载，下次登录页出现时重试；
/// * [reload] 仅用于服务端回 `AUTH_IDENTITY_TYPE_INVALID` 时强制纠正配置。
///
/// 读取失败只影响「显示手机号还是邮箱」，不阻塞登录：默认手机号即改造前行为。
final class AuthConfigNotifier extends Notifier<AuthConfigState> {
  Future<void>? _inFlight;

  @override
  AuthConfigState build() => const AuthConfigState();

  /// 启动 / 登录页首次出现时调用；已加载直接复用，请求在途时等待同一请求。
  ///
  /// 等待在途请求很重要：启动预取和登录页兜底几乎同时调用，若后者只看到
  /// 「正在请求」就立即返回，一旦启动那次网络失败，登录页就再也没有机会
  /// 拿到邮箱部署配置了。
  Future<void> load() async {
    if (state.loaded) return;
    await _runFetch();
  }

  /// 强制重新对齐服务端配置（身份类型不匹配时使用）。
  Future<void> reload() => _runFetch();

  Future<void> _runFetch() {
    final pending = _inFlight;
    if (pending != null) return pending;
    final future = _fetch();
    _inFlight = future;
    return future.whenComplete(() {
      if (identical(_inFlight, future)) _inFlight = null;
    });
  }

  Future<void> _fetch() async {
    try {
      final repository = ref.read(authRepositoryProvider);
      if (repository == null) {
        // 预览 / 未注入仓库：保持手机号旧流程，不反复请求。
        state = state.copyWith(
          identityType: AuthIdentityType.phone,
          loaded: true,
        );
        return;
      }
      final result = await repository.fetchAuthConfig();
      if (!ref.mounted) return;
      switch (result) {
        case AuthConfigSucceeded(:final config):
          state = state.copyWith(
            identityType: config.identityType,
            loaded: true,
          );
        case AuthConfigFailed(:final failure):
          final notDeployed = switch (failure.statusCode) {
            404 || 405 || 501 => true,
            _ => false,
          };
          // 旧服务端确认没有 auth_config：回落手机号并停止重试；网络失败则保留
          // 当前已知身份（可能是已加载过的 email），下次再对齐，避免把邮箱部署
          // 因一次抖动翻回手机号。
          state = notDeployed
              ? state.copyWith(
                  identityType: AuthIdentityType.phone,
                  loaded: true,
                )
              : state.copyWith(loaded: false);
      }
    } on Object {
      // 网络 / 未预期异常：保持当前身份（默认手机号），下次加载重试。
    }
  }
}

final authConfigProvider =
    NotifierProvider<AuthConfigNotifier, AuthConfigState>(
      AuthConfigNotifier.new,
    );
