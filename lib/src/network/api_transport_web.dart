import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'api_transport_types.dart';

ApiTransport createApiTransport({required Duration connectionTimeout}) {
  return WebApiTransport(http.Client());
}

final class WebApiTransport implements ApiTransport, EventStreamTransport {
  WebApiTransport(this._client);

  final http.Client _client;

  @override
  Future<EventStreamResponse> postEventStream({
    required Uri uri,
    required String body,
    required Duration timeout,
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      throw const TransportFailure(TransportFailureKind.cancelled);
    }
    final request = http.Request('POST', uri)
      ..headers.addAll(<String, String>{
        'accept': 'text/event-stream',
        'content-type': 'application/json',
        ...headers,
      })
      ..body = body;
    final http.StreamedResponse response;
    try {
      response = await _client.send(request).timeout(timeout);
    } on TimeoutException catch (error, stackTrace) {
      throw TransportFailure(TransportFailureKind.timeout, error, stackTrace);
    } on http.ClientException catch (error, stackTrace) {
      throw TransportFailure(
        TransportFailureKind.connection,
        error,
        stackTrace,
      );
    } on TransportFailure {
      rethrow;
    }
    if (cancellation?.isCancelled ?? false) {
      throw const TransportFailure(TransportFailureKind.cancelled);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      // 非 2xx：读取完整错误体交给上层解析统一错误码。
      final errorBytes = await response.stream.toBytes().timeout(timeout);
      ensureResponseWithinLimit(errorBytes.length);
      return EventStreamResponse(
        statusCode: response.statusCode,
        errorBody: utf8.decode(errorBytes),
      );
    }
    // 逐行读取 SSE：只保留 `data:` 载荷；每个事件之间重置超时。
    final lines = _mapStreamFailures(
      response.stream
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
  }

  /// 把流式读取中的传输层异常统一转换为 [TransportFailure]。
  Stream<String> _mapStreamFailures(Stream<String> source) async* {
    try {
      await for (final line in source) {
        yield line;
      }
    } on TimeoutException catch (error, stackTrace) {
      throw TransportFailure(TransportFailureKind.timeout, error, stackTrace);
    } on http.ClientException catch (error, stackTrace) {
      throw TransportFailure(
        TransportFailureKind.connection,
        error,
        stackTrace,
      );
    }
  }

  /// 取消信号触发时中断尚未结束的流读取。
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
    return _send(
      () => _client.get(uri, headers: _jsonHeaders(headers)),
      uri,
      timeout,
      cancellation,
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
    return _send(
      () => _client.post(uri, headers: _jsonHeaders(headers), body: body),
      uri,
      timeout,
      cancellation,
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
  }) async {
    if (cancellation?.isCancelled ?? false) {
      throw const TransportFailure(TransportFailureKind.cancelled);
    }
    final request = http.MultipartRequest('POST', uri)
      ..headers.addAll(
        Map<String, String>.of(headers)..remove(kRedactBodyLogHeader),
      )
      ..fields.addAll(fields);
    for (final file in files) {
      request.files.add(
        http.MultipartFile.fromBytes(
          file.fieldName,
          file.bytes,
          filename: file.fileName,
          contentType: MediaType.parse(file.contentType),
        ),
      );
    }
    try {
      final streamed = await _client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(
        streamed,
      ).timeout(timeout);
      ensureResponseWithinLimit(response.bodyBytes.length);
      if (cancellation?.isCancelled ?? false) {
        throw const TransportFailure(TransportFailureKind.cancelled);
      }
      return HttpResponseData(
        statusCode: response.statusCode,
        body: response.body,
      );
    } on TimeoutException catch (error, stackTrace) {
      throw TransportFailure(TransportFailureKind.timeout, error, stackTrace);
    } on http.ClientException catch (error, stackTrace) {
      throw TransportFailure(
        TransportFailureKind.connection,
        error,
        stackTrace,
      );
    } on TransportFailure {
      rethrow;
    }
  }

  Future<HttpResponseData> _send(
    Future<http.Response> Function() request,
    Uri uri,
    Duration timeout,
    RequestCancellation? cancellation,
  ) async {
    if (cancellation?.isCancelled ?? false) {
      throw const TransportFailure(TransportFailureKind.cancelled);
    }
    try {
      final response = await request().timeout(timeout);
      ensureResponseWithinLimit(response.bodyBytes.length);
      if (cancellation?.isCancelled ?? false) {
        throw const TransportFailure(TransportFailureKind.cancelled);
      }
      return HttpResponseData(
        statusCode: response.statusCode,
        body: response.body,
      );
    } on TimeoutException catch (error, stackTrace) {
      throw TransportFailure(TransportFailureKind.timeout, error, stackTrace);
    } on http.ClientException catch (error, stackTrace) {
      throw TransportFailure(
        TransportFailureKind.connection,
        error,
        stackTrace,
      );
    } on TransportFailure {
      rethrow;
    }
  }

  @override
  void close() {
    _client.close();
  }
}

Map<String, String> _jsonHeaders(Map<String, String> headers) {
  final cleaned = Map<String, String>.of(headers)..remove(kRedactBodyLogHeader);
  return <String, String>{
    'accept': 'application/json',
    'content-type': 'application/json',
    ...cleaned,
  };
}
