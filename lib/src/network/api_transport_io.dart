import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../config/app_log.dart';
import 'api_transport_types.dart';

const _maxLoggedBodyCharacters = 8 * 1024;
// 日志实现已做廉价化：请求/响应按次聚合为单段提交、紧凑单行输出、
// 不做 indent 重编码与 URL 递归扫描。开关与 release 短路统一由
// `config/app_log.dart` 的 [appLogEnabled] 提供（唯一实现，业务层共用）。

int _nextRequestId = 0;
const _androidApiLogChannel = MethodChannel('com.haimingsun.meiqiu/api_log');

ApiTransport createApiTransport({required Duration connectionTimeout}) {
  final client = HttpClient()..connectionTimeout = connectionTimeout;
  return IoApiTransport(client);
}

/// 日志是否真正会输出：release/profile 恒 false。
///
/// 所有日志调用点先用它短路，避免在 release 下仍为日志构建字符串
/// （`_formatUriForLog` 的 JSON 编码、`_sanitizeBody` 的整段 jsonDecode/重编码、
/// 响应头 map 拷贝等）——这些开销此前无条件发生，只在最后一步被丢弃。
bool get _apiLogActive => appLogEnabled;

final class IoApiTransport implements ApiTransport, EventStreamTransport {
  IoApiTransport(this._client, {this.maxResponseBytes = maxApiResponseBytes});

  final HttpClient _client;

  /// 单次响应体缓冲上限（测试可注入小值验证超限失败路径）。
  final int maxResponseBytes;

  @override
  Future<EventStreamResponse> postEventStream({
    required Uri uri,
    required String body,
    required Duration timeout,
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
  }) async {
    final requestId = ++_nextRequestId;
    final stopwatch = Stopwatch()..start();
    if (cancellation?.isCancelled ?? false) {
      throw const TransportFailure(TransportFailureKind.cancelled);
    }
    if (_apiLogActive) {
      _logApiBlock(requestId, [
        '--> POST target=${_formatUriForLog(uri)} (SSE)',
        'request body: ${_sanitizeBody(body)}',
      ]);
    }

    HttpClientRequest? request;
    try {
      request = await _client.postUrl(uri).timeout(timeout);
      request
        ..followRedirects = false
        ..headers.contentType = ContentType.json
        ..headers.set(HttpHeaders.acceptHeader, 'text/event-stream');
      for (final entry in headers.entries) {
        request.headers.set(entry.key, entry.value);
      }
      request.write(body);
      final response = await request.close().timeout(timeout);
      if (cancellation?.isCancelled ?? false) {
        await response.drain<void>();
        throw const TransportFailure(TransportFailureKind.cancelled);
      }
      stopwatch.stop();
      if (_apiLogActive) {
        _logApi(
          requestId,
          '<-- ${response.statusCode} POST target=${_formatUriForLog(uri)} '
          '(${stopwatch.elapsedMilliseconds} ms) (SSE)',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        // 非 2xx：读取完整错误体交给上层解析统一错误码。
        final errorBody = await _readBody(response).timeout(timeout);
        return EventStreamResponse(
          statusCode: response.statusCode,
          errorBody: errorBody,
        );
      }
      // 逐行读取 SSE：只保留 `data:` 载荷；每个事件之间重置超时，
      // 连接保持但无事件超过 timeout 时按超时失败，避免流停滞后无限挂起。
      final lines = _mapStreamFailures(
        response
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .map((line) => line.trim())
            .where((line) => line.startsWith('data:'))
            .map((line) => line.substring('data:'.length).trim())
            .timeout(timeout),
      );
      return EventStreamResponse(
        statusCode: response.statusCode,
        lines: _attachCancellation(lines, cancellation),
      );
    } on TransportFailure {
      rethrow;
    } on TimeoutException catch (error, stackTrace) {
      request?.abort(error);
      throw TransportFailure(TransportFailureKind.timeout, error, stackTrace);
    } on SocketException catch (error, stackTrace) {
      if (cancellation?.isCancelled ?? false) {
        throw TransportFailure(
          TransportFailureKind.cancelled,
          error,
          stackTrace,
        );
      }
      throw TransportFailure(
        TransportFailureKind.connection,
        error,
        stackTrace,
      );
    } on HandshakeException catch (error, stackTrace) {
      throw TransportFailure(
        TransportFailureKind.connection,
        error,
        stackTrace,
      );
    } on HttpException catch (error, stackTrace) {
      if (cancellation?.isCancelled ?? false) {
        throw TransportFailure(
          TransportFailureKind.cancelled,
          error,
          stackTrace,
        );
      }
      throw TransportFailure(
        TransportFailureKind.connection,
        error,
        stackTrace,
      );
    }
  }

  /// 把流式读取中的传输层异常统一转换为 [TransportFailure]。
  Stream<String> _mapStreamFailures(Stream<String> source) async* {
    try {
      await for (final line in source) {
        yield line;
      }
    } on TimeoutException catch (error, stackTrace) {
      throw TransportFailure(TransportFailureKind.timeout, error, stackTrace);
    } on SocketException catch (error, stackTrace) {
      throw TransportFailure(
        TransportFailureKind.connection,
        error,
        stackTrace,
      );
    } on HttpException catch (error, stackTrace) {
      throw TransportFailure(
        TransportFailureKind.connection,
        error,
        stackTrace,
      );
    }
  }

  /// 取消信号触发时中断尚未结束的流读取；消费方主动取消订阅同样会
  /// 关闭底层响应，两条路径都不会留下悬挂连接。
  Stream<String> _attachCancellation(
    Stream<String> source,
    RequestCancellation? cancellation,
  ) {
    if (cancellation == null) return source;
    StreamSubscription<String>? subscription;
    void cancelSubscription() {
      unawaited(subscription?.cancel());
    }

    cancellation.addListener(cancelSubscription);
    late final StreamController<String> controller;
    controller = StreamController<String>(
      onListen: () {
        subscription = source.listen(
          controller.add,
          onError: controller.addError,
          onDone: controller.close,
        );
      },
      onCancel: () {
        cancellation.removeListener(cancelSubscription);
        return subscription?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Future<HttpResponseData> getJson({
    required Uri uri,
    required Duration timeout,
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
  }) {
    return _sendJson(
      method: 'GET',
      uri: uri,
      openRequest: () => _client.getUrl(uri),
      timeout: timeout,
      headers: headers,
      cancellation: cancellation,
    );
  }

  @override
  Future<HttpResponseData> postJson({
    required Uri uri,
    required String body,
    required Duration timeout,
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
  }) {
    return _sendJson(
      method: 'POST',
      uri: uri,
      openRequest: () => _client.postUrl(uri),
      timeout: timeout,
      headers: headers,
      body: body,
      cancellation: cancellation,
    );
  }

  @override
  Future<HttpResponseData> postMultipart({
    required Uri uri,
    required Map<String, String> fields,
    required List<MultipartFilePart> files,
    required Duration timeout,
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
  }) {
    final boundary = _newMultipartBoundary();
    final body = _buildMultipartBody(boundary, fields, files);
    final totalBytes = files.fold<int>(
      0,
      (sum, part) => sum + part.bytes.length,
    );
    return _sendJson(
      method: 'POST',
      uri: uri,
      openRequest: () => _client.postUrl(uri),
      timeout: timeout,
      headers: headers,
      binaryBody: body,
      contentType: ContentType(
        'multipart',
        'form-data',
        parameters: <String, String>{'boundary': boundary},
      ),
      bodyLog:
          '<multipart ${files.map((part) => '${part.fieldName}=${part.bytes.length} bytes').join(', ')} '
          'total=$totalBytes bytes>',
      cancellation: cancellation,
    );
  }

  Future<HttpResponseData> _sendJson({
    required String method,
    required Uri uri,
    required Future<HttpClientRequest> Function() openRequest,
    required Duration timeout,
    required Map<String, String> headers,
    String? body,
    List<int>? binaryBody,
    ContentType? contentType,
    String? bodyLog,
    RequestCancellation? cancellation,
  }) async {
    final requestId = ++_nextRequestId;
    final stopwatch = Stopwatch()..start();
    final redactBodyLog = headers[kRedactBodyLogHeader] == '1';
    final requestHeaders = redactBodyLog
        ? (Map<String, String>.of(headers)..remove(kRedactBodyLogHeader))
        : headers;
    Object? requestFailure;
    HttpClientRequest? request;
    void abortRequest() {
      request?.abort(const TransportFailure(TransportFailureKind.cancelled));
    }

    if (_apiLogActive) {
      _logApiBlock(requestId, [
        '--> $method target=${_formatUriForLog(uri)}',
        if (requestHeaders.isNotEmpty)
          'request headers: ${_sanitizeHeaders(requestHeaders)}',
        if (body != null)
          'request body: ${redactBodyLog ? '<redacted>' : _sanitizeBody(body)}',
        if (bodyLog != null) 'request body: $bodyLog',
      ]);
    }

    cancellation?.addListener(abortRequest);
    try {
      if (cancellation?.isCancelled ?? false) {
        throw const TransportFailure(TransportFailureKind.cancelled);
      }
      request = await openRequest().timeout(timeout);
      if (cancellation?.isCancelled ?? false) {
        throw const TransportFailure(TransportFailureKind.cancelled);
      }
      request
        ..followRedirects = false
        ..headers.contentType = contentType ?? ContentType.json
        ..headers.set(HttpHeaders.acceptHeader, ContentType.json.mimeType);
      for (final entry in requestHeaders.entries) {
        request.headers.set(entry.key, entry.value);
      }
      if (binaryBody != null) {
        request.contentLength = binaryBody.length;
        request.add(binaryBody);
      }
      if (body != null) request.write(body);

      final response = await request.close().timeout(timeout);
      final responseBody = await _readBody(response).timeout(timeout);
      if (cancellation?.isCancelled ?? false) {
        throw const TransportFailure(TransportFailureKind.cancelled);
      }
      stopwatch.stop();
      if (_apiLogActive) {
        // 响应头 map 仅日志用：release 下不再逐请求拷贝。
        final responseHeaders = <String, String>{};
        response.headers.forEach((name, values) {
          responseHeaders[name] = values.join(', ');
        });
        _logApiBlock(requestId, [
          '<-- ${response.statusCode} $method target=${_formatUriForLog(uri)} '
              '(${stopwatch.elapsedMilliseconds} ms)',
          if (responseHeaders.isNotEmpty)
            'response headers: ${_sanitizeHeaders(responseHeaders)}',
          'response body: ${redactBodyLog ? '<redacted>' : _sanitizeBody(responseBody, redact: false)}',
        ]);
      }
      return HttpResponseData(
        statusCode: response.statusCode,
        body: responseBody,
      );
    } on TransportFailure catch (error) {
      requestFailure = error;
      rethrow;
    } on TimeoutException catch (error, stackTrace) {
      request?.abort(error);
      requestFailure = TransportFailure(
        TransportFailureKind.timeout,
        error,
        stackTrace,
      );
      throw requestFailure;
    } on SocketException catch (error, stackTrace) {
      if (cancellation?.isCancelled ?? false) {
        requestFailure = TransportFailure(
          TransportFailureKind.cancelled,
          error,
          stackTrace,
        );
        throw requestFailure;
      }
      requestFailure = TransportFailure(
        TransportFailureKind.connection,
        error,
        stackTrace,
      );
      throw requestFailure;
    } on HandshakeException catch (error, stackTrace) {
      requestFailure = TransportFailure(
        TransportFailureKind.connection,
        error,
        stackTrace,
      );
      throw requestFailure;
    } on HttpException catch (error, stackTrace) {
      if (cancellation?.isCancelled ?? false) {
        requestFailure = TransportFailure(
          TransportFailureKind.cancelled,
          error,
          stackTrace,
        );
        throw requestFailure;
      }
      requestFailure = TransportFailure(
        TransportFailureKind.connection,
        error,
        stackTrace,
      );
      throw requestFailure;
    } catch (error) {
      requestFailure = error;
      rethrow;
    } finally {
      if (requestFailure != null) {
        stopwatch.stop();
        if (_apiLogActive) {
          _logApi(
            requestId,
            '<-- ERROR $method target=${_formatUriForLog(uri)} '
            '(${stopwatch.elapsedMilliseconds} ms): '
            '${_describeFailure(requestFailure)}',
          );
        }
      }
      cancellation?.removeListener(abortRequest);
    }
  }

  Future<String> _readBody(HttpClientResponse response) async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response) {
      bytes.add(chunk);
      // 超出安全上限：抛出会跳出 await-for 并取消订阅，由 HttpClient 关闭该
      // 连接，不再继续缓冲异常放大的响应（上限内行为与既有实现一致）。
      ensureResponseWithinLimit(bytes.length, maxResponseBytes);
    }
    return utf8.decode(bytes.takeBytes());
  }

  static const _multipartBoundaryCharacters =
      '0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';

  String _newMultipartBoundary() {
    final random = Random.secure();
    final value = List<String>.generate(
      24,
      (_) =>
          _multipartBoundaryCharacters[random.nextInt(
            _multipartBoundaryCharacters.length,
          )],
    ).join();
    return '----furball_home_$value';
  }

  Uint8List _buildMultipartBody(
    String boundary,
    Map<String, String> fields,
    List<MultipartFilePart> files,
  ) {
    final builder = BytesBuilder(copy: false);
    void writeAscii(String value) {
      builder.add(utf8.encode(value));
    }

    for (final file in files) {
      writeAscii('--$boundary\r\n');
      writeAscii(
        'Content-Disposition: form-data; name="${file.fieldName}"; '
        'filename="${file.fileName}"\r\n',
      );
      writeAscii('Content-Type: ${file.contentType}\r\n\r\n');
      builder.add(file.bytes);
      writeAscii('\r\n');
    }
    for (final entry in fields.entries) {
      writeAscii('--$boundary\r\n');
      writeAscii('Content-Disposition: form-data; name="${entry.key}"\r\n\r\n');
      writeAscii('${entry.value}\r\n');
    }
    writeAscii('--$boundary--\r\n');
    return builder.takeBytes();
  }

  @override
  void close() {
    _client.close(force: true);
  }
}

void _logApi(int requestId, String message) {
  if (!appLogEnabled) return;
  _writeApiLog(requestId, message);
}

/// 聚合写一段请求日志：多行一次提交，Android 通道整段单次调用（原生端自会
/// 按行/3000 字符分块写 logcat），Flutter 侧 debugPrint 逐行输出。
void _logApiBlock(int requestId, List<String> lines) {
  if (!appLogEnabled) return;
  _writeApiLog(requestId, lines.join('\n'));
}

void _writeApiLog(int requestId, String message) {
  if (Platform.isAndroid) {
    unawaited(_writeAndroidApiLog(requestId, message));
  }
  for (final line in message.split('\n')) {
    appLog('FURBALL_API [$requestId] $line');
  }
}

Future<void> _writeAndroidApiLog(int requestId, String message) async {
  try {
    await _androidApiLogChannel.invokeMethod<void>('log', <String, Object?>{
      'requestId': requestId,
      'message': message,
    });
  } on MissingPluginException {
    // The Flutter console output above remains available as a fallback.
  } on PlatformException {
    // Logging must never affect an API request.
  }
}

String _describeFailure(Object? error) {
  if (error is TransportFailure) {
    final cause = error.cause;
    return cause == null ? error.kind.name : '${error.kind.name}: $cause';
  }
  return error.toString();
}

String _formatUriForLog(Uri uri) {
  return jsonEncode(<String, String>{
    'scheme': uri.scheme,
    'authority': uri.authority,
    'path': uri.path,
    if (uri.hasQuery) 'query': uri.query,
    if (uri.hasFragment) 'fragment': uri.fragment,
  });
}

String _sanitizeBody(String body, {bool redact = true}) {
  if (body.trim().isEmpty) return '<empty>';
  try {
    final decoded = jsonDecode(body);
    // 紧凑单行输出：不做 indent 重编码（省一次整段解析/重编码开销）。
    final loggedValue = redact ? _sanitizeJson(decoded) : decoded;
    final formatted = jsonEncode(loggedValue);
    return redact ? _truncateLog(formatted) : formatted;
  } on FormatException {
    return redact ? _truncateLog(body) : body;
  }
}

Object? _sanitizeJson(Object? value, {String? key}) {
  if (key != null && _isSensitiveKey(key)) return '<redacted>';
  if (value is Map) {
    return <String, Object?>{
      for (final entry in value.entries)
        entry.key.toString(): _sanitizeJson(
          entry.value,
          key: entry.key.toString(),
        ),
    };
  }
  if (value is List) {
    return value.map(_sanitizeJson).toList(growable: false);
  }
  return value;
}

String _sanitizeHeaders(Map<String, String> headers) {
  final sanitized = <String, String>{};
  for (final entry in headers.entries) {
    sanitized[entry.key] = _isSensitiveKey(entry.key)
        ? '<redacted>'
        : entry.value;
  }
  return jsonEncode(sanitized);
}

bool _isSensitiveKey(String key) {
  final normalized = key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  return normalized == 'cookie' ||
      normalized == 'setcookie' ||
      normalized == 'password' ||
      normalized == 'passwd' ||
      normalized == 'pwd' ||
      normalized.contains('secret') ||
      normalized.contains('apikey') ||
      normalized.contains('credential') ||
      normalized.contains('sessionid');
}

String _truncateLog(String value) {
  if (value.length <= _maxLoggedBodyCharacters) return value;
  final omitted = value.length - _maxLoggedBodyCharacters;
  return '${value.substring(0, _maxLoggedBodyCharacters)}'
      '\n... <$omitted characters omitted>';
}
