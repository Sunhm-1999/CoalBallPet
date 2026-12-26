import 'dart:convert';

import 'package:flutter/services.dart';

import 'auth_models.dart';

abstract interface class SessionStore {
  Future<void> write(AuthSession session);

  Future<AuthSession?> read();

  Future<void> clear();
}

final class SessionStoreException implements Exception {
  const SessionStoreException(this.cause, this.stackTrace);

  final Object cause;
  final StackTrace stackTrace;
}

final class PlatformSessionStore implements SessionStore {
  PlatformSessionStore({required this.namespace});

  static const _channel = MethodChannel('furball_home/secure_session');

  final String namespace;

  /// 内存会话缓存（§7.2-2）：本实例是会话唯一读写入口（登录/刷新/登出/过期
  /// 清空都经同一 Provider 实例），读优先走内存、避免每请求一次原生
  /// AES/GCM+KeyStore 解密；write/clear 直通原生并同步失效/更新缓存。
  /// 缓存异常时保持原语义：原生读写失败仍抛 SessionStoreException。
  AuthSession? _cachedSession;

  @override
  Future<void> write(AuthSession session) async {
    try {
      await _channel.invokeMethod<void>('write', <String, Object?>{
        'namespace': namespace,
        'value': jsonEncode(session.toStorageJson()),
      });
      _cachedSession = session;
    } on Object catch (error, stackTrace) {
      throw SessionStoreException(error, stackTrace);
    }
  }

  @override
  Future<AuthSession?> read() async {
    final cached = _cachedSession;
    if (cached != null) return cached;
    try {
      final encoded = await _channel.invokeMethod<String>(
        'read',
        <String, Object?>{'namespace': namespace},
      );
      if (encoded == null) {
        _cachedSession = null;
        return null;
      }
      final decoded = jsonDecode(encoded);
      if (decoded is! Map) {
        throw const FormatException('Stored session must be a JSON object.');
      }
      final json = <String, Object?>{};
      for (final entry in decoded.entries) {
        final key = entry.key;
        if (key is! String) {
          throw const FormatException('Stored session keys must be strings.');
        }
        json[key] = entry.value;
      }
      final session = AuthSession.fromStorageJson(json);
      _cachedSession = session;
      return session;
    } on Object catch (error, stackTrace) {
      throw SessionStoreException(error, stackTrace);
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _channel.invokeMethod<void>('clear', <String, Object?>{
        'namespace': namespace,
      });
      _cachedSession = null;
    } on Object catch (error, stackTrace) {
      throw SessionStoreException(error, stackTrace);
    }
  }
}

final class MemorySessionStore implements SessionStore {
  AuthSession? _session;

  AuthSession? get current => _session;

  @override
  Future<void> write(AuthSession session) async {
    _session = session;
  }

  @override
  Future<AuthSession?> read() async => _session;

  @override
  Future<void> clear() async {
    _session = null;
  }
}
