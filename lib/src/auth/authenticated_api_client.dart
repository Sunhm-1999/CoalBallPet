import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'auth_api.dart';
import 'auth_models.dart';
import 'session_store.dart';

typedef SessionExpirationListener = void Function();

final class SessionExpirationNotifier {
  final Set<SessionExpirationListener> _listeners =
      <SessionExpirationListener>{};

  void addListener(SessionExpirationListener listener) {
    _listeners.add(listener);
  }

  void removeListener(SessionExpirationListener listener) {
    _listeners.remove(listener);
  }

  void notify() {
    if (_listeners.isEmpty) return;
    for (final listener in List<SessionExpirationListener>.of(_listeners)) {
      listener();
    }
  }
}

/// Adds the current access token to protected Gateway requests and coordinates
/// a single refresh operation for concurrent callers.
final class AuthenticatedApiClient {
  AuthenticatedApiClient({
    required ApiClient client,
    required AuthApi authApi,
    required SessionStore sessionStore,
    SessionExpirationNotifier? sessionExpirationNotifier,
    DateTime Function()? now,
  }) : this._(
         client,
         authApi,
         sessionStore,
         sessionExpirationNotifier,
         now ?? DateTime.now,
       );

  AuthenticatedApiClient._(
    this._client,
    this._authApi,
    this._sessionStore,
    this._sessionExpirationNotifier,
    this._now,
  );

  final ApiClient _client;
  final AuthApi _authApi;
  final SessionStore _sessionStore;
  final SessionExpirationNotifier? _sessionExpirationNotifier;
  final DateTime Function() _now;

  Future<AuthSession>? _refreshInFlight;

  Future<Map<String, Object?>> getJson(
    String path, {
    Map<String, String> query = const <String, String>{},
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
    Duration? timeout,
  }) {
    return _execute(
      (session) => _client.getJson(
        path,
        query: query,
        headers: _authenticatedHeaders(session, headers),
        cancellation: cancellation,
        timeout: timeout,
      ),
      cancellation,
    );
  }

  Future<Map<String, Object?>> postJson(
    String path,
    Map<String, Object?> body, {
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
    Duration? timeout,
  }) {
    return _execute(
      (session) => _client.postJson(
        path,
        body,
        headers: _authenticatedHeaders(session, headers),
        cancellation: cancellation,
        timeout: timeout,
      ),
      cancellation,
    );
  }

  /// 结束会话类请求（退出登录 / 注销账号）专用。
  ///
  /// 这类请求的 401 只表示「服务端这个会话已经不在了」，调用方本来就按「已经退出」
  /// 处理（见 `RemoteAuthRepository._isAlreadySignedOut`）：会话早已失效时再点退出，
  /// 若照常走刷新 + 上报，就会在退出完成的瞬间弹出「登录已过期」并残留到登录页。
  /// 因此这里不做 401 恢复、也不上报会话失效，只把失败原样交给调用方。
  Future<Map<String, Object?>> postJsonEndingSession(
    String path,
    Map<String, Object?> body, {
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
    Duration? timeout,
  }) {
    return _execute(
      (session) => _client.postJson(
        path,
        body,
        headers: _authenticatedHeaders(session, headers),
        cancellation: cancellation,
        timeout: timeout,
      ),
      cancellation,
      recoverUnauthenticated: false,
    );
  }

  Future<Map<String, Object?>> postMultipart(
    String path, {
    required Map<String, String> fields,
    required List<MultipartFilePart> files,
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
    Duration? timeout,
  }) {
    return _execute(
      (session) => _client.postMultipart(
        path,
        fields: fields,
        files: files,
        headers: _authenticatedHeaders(session, headers),
        cancellation: cancellation,
        timeout: timeout,
      ),
      cancellation,
    );
  }

  /// 发送带鉴权的 SSE 流式 POST：首个事件前的 401 会刷新 token 后重试一次，
  /// 流已开始后的错误原样透传（长流不重放）。
  Future<Stream<Map<String, Object?>>> postEventStream(
    String path,
    Map<String, Object?> body, {
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
    Duration? timeout,
  }) async {
    var session = await _requireSession(cancellation);
    if (!_now().toUtc().isBefore(session.accessExpiresAt)) {
      session = await _refreshSession(session, cancellation);
    }
    _throwIfCancelled(cancellation);
    try {
      return await _client.postEventStream(
        path,
        body,
        headers: _authenticatedHeaders(session, headers),
        cancellation: cancellation,
        timeout: timeout,
      );
    } on ApiException catch (error) {
      if (!_isUnauthenticated(error)) rethrow;
      final refreshed = await _sessionAfterUnauthenticated(
        session,
        cancellation,
      );
      _throwIfCancelled(cancellation);
      return _client.postEventStream(
        path,
        body,
        headers: _authenticatedHeaders(refreshed, headers),
        cancellation: cancellation,
        timeout: timeout,
      );
    }
  }

  Future<Map<String, Object?>> _execute(
    Future<Map<String, Object?>> Function(AuthSession session) request,
    RequestCancellation? cancellation, {
    bool recoverUnauthenticated = true,
  }) async {
    try {
      var session = await _requireSession(cancellation);
      if (!_now().toUtc().isBefore(session.accessExpiresAt)) {
        session = await _refreshSession(session, cancellation);
      }

      try {
        _throwIfCancelled(cancellation);
        return await request(session);
      } on ApiException catch (error) {
        if (!_isUnauthenticated(error) || !recoverUnauthenticated) rethrow;
      }

      final refreshed = await _sessionAfterUnauthenticated(
        session,
        cancellation,
      );
      try {
        _throwIfCancelled(cancellation);
        return await request(refreshed);
      } on ApiException catch (error) {
        // 只有被拒会话仍是当前会话时才算「会话失效」：主动退出登录后，丢在路上的
        // 请求收到 401 属于退出收尾，不能再弹「登录已过期」。
        if (_isUnauthenticated(error)) {
          if (await _clearIfCurrent(refreshed)) {
            _notifySessionExpired();
          } else {
            // 会话已经不在 store 里（退出登录 / 重置密码 / 已换会话）：这次 401
            // 属于收尾，按「已取消」上报，页面不会把它当「登录已失效」弹出来。
            throw const ApiException(ApiCancelledFailure());
          }
        }
        rethrow;
      }
    } on ApiException catch (error) {
      // 退出登录 / 注销账号期间（`markSessionEnding` 之后）原会话的鉴权失败：
      // 见 [_asEndedSessionCancellation]。
      throw _asEndedSessionCancellation(
        error,
        recoverUnauthenticated: recoverUnauthenticated,
      );
    }
  }

  /// 把「退出登录 / 注销账号进行中」的鉴权失败降级成取消语义。
  ///
  /// 用户点了退出登录之后，原会话的 401、刷新失败都不该再被页面当成「登录已
  /// 失效」：页面会就地把 `unauthenticated` 文案弹成全局 toast，而这条 toast 用的是
  /// 根 Overlay，于是挂在退出之后的登录/注册主页上（用户 2026-09-23 二次反馈）。
  /// 统一改抛 [ApiCancelledFailure]，各页面既有的 `cancelled` 分支会静默丢弃，
  /// 退出流程只保留「已退出登录」一条提示。
  ///
  /// 只在 [markSessionEnding] 标记生效期间降级：真正过期的会话（会话仍是当前
  /// 会话）保持 `unauthenticated` 语义不变，仍由全局失效弹窗 + 回登录页兜底。
  ///
  /// 结束会话类请求（`postJsonEndingSession`，[recoverUnauthenticated] 为 false）
  /// 不在此列：退出接口自己的 401 要原样交给上层按「已经退出」处理。
  ApiException _asEndedSessionCancellation(
    ApiException error, {
    required bool recoverUnauthenticated,
  }) {
    if (!_sessionEnding || !recoverUnauthenticated) return error;
    if (!_isUnauthenticated(error) && !_isInvalidRefresh(error)) return error;
    return const ApiException(ApiCancelledFailure());
  }

  Map<String, String> _authenticatedHeaders(
    AuthSession session,
    Map<String, String> headers,
  ) => <String, String>{
    ...headers,
    'Authorization': '${session.tokenType} ${session.accessToken}',
  };

  Future<AuthSession> _requireSession(RequestCancellation? cancellation) async {
    _throwIfCancelled(cancellation);
    final session = await _sessionStore.read();
    _throwIfCancelled(cancellation);
    if (session == null) {
      // 退出登录 / 注销账号之后本地已经没有会话：此后新发的请求同样是退出收尾，
      // 按「取消」上报，不能再用 unauthenticated 让页面弹「登录已失效」。
      if (_sessionEnding) {
        throw const ApiException(ApiCancelledFailure());
      }
      throw const ApiException(
        ApiServerFailure(statusCode: 401, code: 'AUTH_UNAUTHENTICATED'),
      );
    }
    return session;
  }

  Future<AuthSession> _sessionAfterUnauthenticated(
    AuthSession rejectedSession,
    RequestCancellation? cancellation,
  ) async {
    _throwIfCancelled(cancellation);
    final current = await _sessionStore.read();
    _throwIfCancelled(cancellation);
    if (current != null && current.accessToken != rejectedSession.accessToken) {
      return current;
    }
    return _refreshSession(current ?? rejectedSession, cancellation);
  }

  Future<AuthSession> _refreshSession(
    AuthSession session,
    RequestCancellation? cancellation,
  ) async {
    _throwIfCancelled(cancellation);
    final existing = _refreshInFlight;
    if (existing != null) {
      final refreshed = await existing;
      _throwIfCancelled(cancellation);
      return refreshed;
    }

    late final Future<AuthSession> operation;
    operation = _performRefresh(session).whenComplete(() {
      if (identical(_refreshInFlight, operation)) {
        _refreshInFlight = null;
      }
    });
    _refreshInFlight = operation;
    final refreshed = await operation;
    _throwIfCancelled(cancellation);
    return refreshed;
  }

  Future<AuthSession> _performRefresh(AuthSession session) async {
    if (!_now().toUtc().isBefore(session.refreshExpiresAt)) {
      if (await _clearIfCurrent(session)) _notifySessionExpired();
      throw const ApiException(
        ApiServerFailure(statusCode: 401, code: 'AUTH_REFRESH_TOKEN_INVALID'),
      );
    }
    try {
      final refreshed = (await _authApi.refresh(
        RefreshTokenRequestDto(session.refreshToken),
      )).toDomain();
      // 刷新返回时被刷新会话可能已经不是当前会话（期间用户主动退出登录、或已换账号
      // 重新登录）。此时必须丢弃结果：写回去等于「退出不彻底」——本地又存着一份
      // 有效会话；而且会让退出收尾的请求反过来触发「会话失效」。这里按「已取消」
      // 上报，页面不会把退出收尾当「登录已失效」弹提示。
      if (!await _isCurrent(session)) {
        throw const ApiException(ApiCancelledFailure());
      }
      await _sessionStore.write(refreshed);
      return refreshed;
    } on ApiException catch (error) {
      if (_isInvalidRefresh(error)) {
        if (await _clearIfCurrent(session)) {
          _notifySessionExpired();
        } else {
          // 会话已经不在 store 里（退出登录 / 重置密码 / 已换会话）：刷新失败只是
          // 收尾，按「已取消」上报，页面不会再弹「登录状态已失效，请重新登录」。
          throw const ApiException(ApiCancelledFailure());
        }
      }
      rethrow;
    }
  }

  /// [session] 是否仍是 store 中的当前会话。
  ///
  /// 用户主动退出登录（或已重新登录成另一个账号）后，store 里要么没有会话、要么
  /// 是另一份；此时在途请求的 401 与刷新返回都只是收尾，不能影响当前会话。
  Future<bool> _isCurrent(AuthSession session) async {
    final current = await _sessionStore.read();
    return current?.refreshToken == session.refreshToken;
  }

  /// 仅当 [session] 仍是当前会话时清空 store，并返回是否真的清空了。
  ///
  /// 返回 false 表示这次 401/刷新失败属于「会话已经不在」的收尾场景（退出登录、
  /// 已换账号），调用方不得据此上报会话失效。
  Future<bool> _clearIfCurrent(AuthSession session) async {
    if (!await _isCurrent(session)) return false;
    await _sessionStore.clear();
    return true;
  }

  bool _isUnauthenticated(ApiException error) {
    return switch (error.failure) {
      ApiServerFailure(:final statusCode, :final code) =>
        statusCode == 401 && code == 'AUTH_UNAUTHENTICATED',
      _ => false,
    };
  }

  bool _isInvalidRefresh(ApiException error) {
    return switch (error.failure) {
      ApiServerFailure(:final code) => code == 'AUTH_REFRESH_TOKEN_INVALID',
      _ => false,
    };
  }

  void _throwIfCancelled(RequestCancellation? cancellation) {
    if (cancellation?.isCancelled ?? false) {
      throw const ApiException(ApiCancelledFailure());
    }
  }

  /// 用户已主动发起「退出登录 / 注销账号」：从这一刻起任何 401 / 刷新失败都属于
  /// 退出收尾——不再上报「会话失效」，也不再把 `unauthenticated` 抛给页面
  /// （见 [_asEndedSessionCancellation]）。否则退出请求还在飞、本地会话尚未清除的
  /// 窗口期里，别处在途请求的 401 会在登录页弹出「登录状态已失效，请重新登录」
  /// （用户 2026-09-23）。
  bool _sessionEnding = false;

  /// 标记已进入「结束会话」阶段（退出登录 / 注销账号开始时调用）。
  void markSessionEnding() {
    _sessionEnding = true;
  }

  /// 标记新的会话已建立（登录 / 注册成功写入会话后调用）。
  ///
  /// [markSessionEnding] 必须在重新登录成功后解除：否则本进程从此永久处于
  /// 「退出收尾」，真正过期的会话会被当成取消静默丢弃，再也不会弹「登录已过期」、
  /// 也不会清空会话。刷新回来的会话**不能**解除（那是同一段会话的续期）。
  void markSessionStarted() {
    _sessionEnding = false;
  }

  void _notifySessionExpired() {
    if (_sessionEnding) return;
    _sessionExpirationNotifier?.notify();
  }
}
