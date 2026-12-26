import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// 上报失败的类型：决定队列是「退避重试」还是「整批丢弃」。
enum AnalyticsTransportFailureKind {
  /// 网络层失败（离线/超时）：保留落盘，等网络恢复或下次启动。
  transient,

  /// 服务端 429/5xx：退避重试。
  server,

  /// 4xx 契约错误：重试无意义，整批丢弃并计数。
  permanent,
}

/// 上报失败异常；携带类型与可记录的稳定错误码。
final class AnalyticsTransportFailure implements Exception {
  const AnalyticsTransportFailure(this.kind, this.code, [this.message = '']);

  /// 失败类型。
  final AnalyticsTransportFailureKind kind;

  /// 稳定错误码（`CLIENT_OFFLINE` / `HTTP_500` …）。
  final String code;

  /// 附加说明（只进调试日志，不上报）。
  final String message;

  @override
  String toString() => 'AnalyticsTransportFailure($code)';
}

/// 埋点上报通道。
abstract interface class AnalyticsTransport {
  /// 发送一批已组装好的请求体；失败必须抛 [AnalyticsTransportFailure]。
  Future<void> send(Map<String, Object?> payload);
}

/// HTTP 上报：`POST /furball_home/public/analytics/events`。
///
/// 刻意不使用业务 [ApiClient]：埋点上报必须**匿名**（不带 access token），
/// 既避免把埋点请求混进业务鉴权链路，也避免 token 泄漏到统计系统。
final class HttpAnalyticsTransport implements AnalyticsTransport {
  /// 公开构造走工厂：字段是私有的（`_baseUrl`），直接写初始化列表会触发
  /// `prefer_initializing_formals`（它要求 `this._baseUrl` 形参，而对外参数名
  /// 必须是 `baseUrl`），用工厂 + 私有构造可以同时满足两者。
  factory HttpAnalyticsTransport({
    required Uri baseUrl,
    http.Client? client,
    Duration timeout = const Duration(seconds: 10),
  }) {
    return HttpAnalyticsTransport._(
      baseUrl,
      client ?? http.Client(),
      client == null,
      timeout,
    );
  }

  HttpAnalyticsTransport._(
    this._baseUrl,
    this._client,
    this._ownsClient,
    this.timeout,
  );

  /// 上报路径（与 Service Gateway 的映射一致）。
  static const String reportPath = '/furball_home/public/analytics/events';

  final Uri _baseUrl;
  final http.Client _client;
  final bool _ownsClient;

  /// 上报超时；比业务接口短，避免长时间占用连接。
  final Duration timeout;

  @override
  Future<void> send(Map<String, Object?> payload) async {
    final Uri uri = _baseUrl.resolve(reportPath);
    try {
      final http.Response response = await _client
          .post(
            uri,
            headers: const <String, String>{
              'Content-Type': 'application/json; charset=utf-8',
            },
            body: jsonEncode(payload),
          )
          .timeout(timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return;
      }
      // 非 2xx 一律把状态码和响应体打出来（仅 debug）：4xx 会被当「契约错误」整批丢弃，
      // 静默丢包时根本看不出是「环境不符」「网关 501」还是「字段非法」——排查成本极高。
      if (kDebugMode) {
        final String body = response.body;
        debugPrint(
          '[analytics] 上报失败 HTTP ${response.statusCode} '
          'uri=$uri body=${body.length > 200 ? '${body.substring(0, 200)}…' : body}',
        );
      }
      if (response.statusCode == 429 || response.statusCode >= 500) {
        throw AnalyticsTransportFailure(
          AnalyticsTransportFailureKind.server,
          'HTTP_${response.statusCode}',
        );
      }
      throw AnalyticsTransportFailure(
        AnalyticsTransportFailureKind.permanent,
        'HTTP_${response.statusCode}',
      );
    } on AnalyticsTransportFailure {
      rethrow;
    } on TimeoutException catch (error) {
      throw AnalyticsTransportFailure(
        AnalyticsTransportFailureKind.transient,
        'CLIENT_TIMEOUT',
        '$error',
      );
    } on SocketException catch (error) {
      throw AnalyticsTransportFailure(
        AnalyticsTransportFailureKind.transient,
        'CLIENT_OFFLINE',
        '$error',
      );
    } on http.ClientException catch (error) {
      throw AnalyticsTransportFailure(
        AnalyticsTransportFailureKind.transient,
        'CLIENT_OFFLINE',
        '$error',
      );
    } on Object catch (error) {
      throw AnalyticsTransportFailure(
        AnalyticsTransportFailureKind.transient,
        'CLIENT_UNKNOWN',
        '$error',
      );
    }
  }

  /// 释放自建 http client（注入的 client 由调用方管理）。
  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }
}

/// 未落盘/未联网的调试通道：`--dart-define=FURBALL_ANALYTICS_DRYRUN=true` 时使用。
final class DryRunAnalyticsTransport implements AnalyticsTransport {
  const DryRunAnalyticsTransport();

  @override
  Future<void> send(Map<String, Object?> payload) async {
    if (kDebugMode) {
      debugPrint('[analytics][dryrun] ${jsonEncode(payload)}');
    }
  }
}
