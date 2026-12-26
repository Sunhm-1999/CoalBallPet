import 'dart:convert';

import 'package:flutter/foundation.dart' show compute, visibleForTesting;

import 'api_transport_types.dart';

/// 大响应体 JSON 解析的 offload 阈值（**UTF-8 字节**口径，§7.4 校准）。
///
/// 低于该值时仍在主 isolate 解析：isolate 启动与两端对象拷贝是固定开销
/// （约 1~3ms），对 KB 级响应得不偿失；达到阈值后 `jsonDecode` 的耗时随体积
/// 线性增长（数百 KB 起已可感知），改由 [compute] 在后台 isolate 解析，
/// 只把解析结果回主 isolate，避免阻塞 UI 帧。
///
/// 口径由 `String.length`（UTF-16 码元）改为 UTF-8 字节：中文响应 1 字符 = 3
/// 字节，旧口径会把 ~600KB 的中文响应误判为「小响应」。判定见
/// [shouldOffloadJsonDecode]。
///
/// 默认 256KB 为保守取值：**待实测各接口响应体大小分布后再校准**；可用
/// [ApiClient.jsonDecodeOffloadThresholdBytes] 注入覆盖（用例即以此锁定两条路径）。
const int kJsonDecodeOffloadThresholdBytes = 256 * 1024;

sealed class ApiFailure {
  const ApiFailure();
}

final class ApiCancelledFailure extends ApiFailure {
  const ApiCancelledFailure();
}

final class ApiTimeoutFailure extends ApiFailure {
  const ApiTimeoutFailure();
}

final class ApiConnectionFailure extends ApiFailure {
  const ApiConnectionFailure();
}

final class ApiUnsupportedFailure extends ApiFailure {
  const ApiUnsupportedFailure();
}

final class ApiServerFailure extends ApiFailure {
  const ApiServerFailure({required this.statusCode, required this.code});

  final int statusCode;
  final String? code;
}

final class ApiContractFailure extends ApiFailure {
  const ApiContractFailure(this.reason);

  final String reason;
}

final class ApiException implements Exception {
  const ApiException(this.failure);

  final ApiFailure failure;
}

final class ApiClient {
  ApiClient(
    this._baseUrl,
    this._transport,
    this._requestTimeout, {
    this.jsonDecodeOffloadThresholdBytes = kJsonDecodeOffloadThresholdBytes,
    this.onReachability,
  });

  final Uri _baseUrl;
  final ApiTransport _transport;
  final Duration _requestTimeout;

  /// 响应体达到该长度时改用后台 isolate 解析，见 [kJsonDecodeOffloadThresholdBytes]。
  final int jsonDecodeOffloadThresholdBytes;

  /// 网络可达性上报：每次请求结束把「这一次是否证明网络可达」交给上层。
  ///
  /// 判据收敛在这一层（见 `network_reachability_controller_notifier.dart`）：
  /// * `false` = 连接层就失败了（手机没网 / DNS 失败 / 建连被拒）；
  /// * `true` = 拿到了 HTTP 响应（含 4xx / 5xx 业务失败——那些都证明网络是通的）。
  ///
  /// 超时（[TransportFailureKind.timeout]）**不上报**：网络慢、服务端慢都会超时，
  /// 它既不证明「没网」也不证明「通」，按原状态处理最保守。
  final void Function(bool reachable)? onReachability;

  Future<Map<String, Object?>> getJson(
    String path, {
    Map<String, String> query = const <String, String>{},
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
    Duration? timeout,
  }) {
    final resolved = _baseUrl.resolve(path);
    final uri = query.isEmpty
        ? resolved
        : resolved.replace(queryParameters: query);
    return _perform(
      () => _transport.getJson(
        uri: uri,
        timeout: timeout ?? _requestTimeout,
        headers: headers,
        cancellation: cancellation,
      ),
    );
  }

  Future<Map<String, Object?>> postJson(
    String path,
    Map<String, Object?> body, {
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
    Duration? timeout,
  }) {
    return _perform(
      () => _transport.postJson(
        uri: _baseUrl.resolve(path),
        body: jsonEncode(body),
        timeout: timeout ?? _requestTimeout,
        headers: headers,
        cancellation: cancellation,
      ),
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
    return _perform(
      () => _transport.postMultipart(
        uri: _baseUrl.resolve(path),
        fields: fields,
        files: files,
        timeout: timeout ?? _requestTimeout,
        headers: headers,
        cancellation: cancellation,
      ),
    );
  }

  /// 发送 POST 并读取 SSE 事件流（`data:` 载荷逐行解析为 JSON 对象）。
  /// 响应头阶段（含非 2xx 错误映射）以 Future 结果表达；随后的事件行解析
  /// 失败会作为流错误抛出 [ApiException]（契约错误）。
  Future<Stream<Map<String, Object?>>> postEventStream(
    String path,
    Map<String, Object?> body, {
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
    Duration? timeout,
  }) async {
    final response = await _postEventStreamResponse(
      path,
      body,
      headers: headers,
      cancellation: cancellation,
      timeout: timeout,
    );
    return response.lines.map(_decodeEventLine);
  }

  /// 发送 POST 并读取原始 SSE `data:` 载荷。
  ///
  /// 该入口用于兼容 OpenAI 风格的 `[DONE]` 终止标记等非 JSON 数据；
  /// 普通 JSON 事件仍应使用 [postEventStream]。
  Future<Stream<String>> postServerSentEventLines(
    String path,
    Map<String, Object?> body, {
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
    Duration? timeout,
  }) async {
    final response = await _postEventStreamResponse(
      path,
      body,
      headers: headers,
      cancellation: cancellation,
      timeout: timeout,
    );
    return response.lines;
  }

  Future<EventStreamResponse> _postEventStreamResponse(
    String path,
    Map<String, Object?> body, {
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
    Duration? timeout,
  }) async {
    final transport = _transport;
    if (transport case final EventStreamTransport eventStreamTransport) {
      final EventStreamResponse response;
      try {
        response = await eventStreamTransport.postEventStream(
          uri: _baseUrl.resolve(path),
          body: jsonEncode(body),
          timeout: timeout ?? _requestTimeout,
          headers: headers,
          cancellation: cancellation,
        );
      } on TransportFailure catch (error) {
        // SSE 走同一份可达性口径：只有连接层失败才证明手机不在网上。
        _reportTransportFailure(error.kind);
        throw ApiException(switch (error.kind) {
          TransportFailureKind.cancelled => const ApiCancelledFailure(),
          TransportFailureKind.timeout => const ApiTimeoutFailure(),
          TransportFailureKind.connection => const ApiConnectionFailure(),
          TransportFailureKind.unsupported => const ApiUnsupportedFailure(),
          TransportFailureKind.responseTooLarge => const ApiContractFailure(
            '响应体超过客户端安全上限',
          ),
        });
      }
      // 响应头已经回来了：与普通请求一致，先按「网络可达」上报，再按状态码分类。
      onReachability?.call(true);
      if (response.statusCode != 200) {
        final errorBody = await _tryDecodeBody(response.errorBody);
        final codeValue = errorBody?['code'];
        throw ApiException(
          ApiServerFailure(
            statusCode: response.statusCode,
            code: codeValue is String ? codeValue : null,
          ),
        );
      }
      return response;
    }
    throw const ApiException(ApiUnsupportedFailure());
  }

  Map<String, Object?> _decodeEventLine(String line) {
    try {
      return _decodeJsonObject((source: line, allowEmpty: false));
    } on FormatException catch (error) {
      throw ApiException(ApiContractFailure(error.message));
    }
  }

  Future<Map<String, Object?>> _perform(
    Future<HttpResponseData> Function() request,
  ) async {
    try {
      final response = await request();
      // 服务端答了话（哪怕是 4xx/5xx）就证明网络是通的：上报「可达」后按状态码分类。
      onReachability?.call(true);
      if (response.statusCode == 200) {
        return await _decodeBody(response.body, allowEmpty: false);
      }
      final errorBody = await _tryDecodeBody(response.body);
      final codeValue = errorBody?['code'];
      throw ApiException(
        ApiServerFailure(
          statusCode: response.statusCode,
          code: codeValue is String ? codeValue : null,
        ),
      );
    } on TransportFailure catch (error) {
      _reportTransportFailure(error.kind);
      throw ApiException(switch (error.kind) {
        TransportFailureKind.cancelled => const ApiCancelledFailure(),
        TransportFailureKind.timeout => const ApiTimeoutFailure(),
        TransportFailureKind.connection => const ApiConnectionFailure(),
        TransportFailureKind.unsupported => const ApiUnsupportedFailure(),
        TransportFailureKind.responseTooLarge => const ApiContractFailure(
          '响应体超过客户端安全上限',
        ),
      });
    } on ApiException {
      rethrow;
    } on FormatException catch (error) {
      // 解析失败发生在**已经拿到响应之后**，网络可达性那一次上报已经在上面完成，
      // 这里只按契约错误上报，不改可达性结论。
      throw ApiException(ApiContractFailure(error.message));
    }
  }

  /// 按传输层失败分类上报网络可达性：只有「连接层失败」证明手机不在网上；
  /// 其余分类（取消、超时、平台不支持、响应体超限、解析失败）都不改变现有结论。
  void _reportTransportFailure(TransportFailureKind kind) {
    if (kind == TransportFailureKind.connection) {
      onReachability?.call(false);
    }
  }

  /// 解析响应体：体积小于阈值时同 isolate 直接解析，达到阈值时交给后台
  /// isolate（[compute]，Web 上退化为同 isolate 同步执行）。
  ///
  /// 两条路径的**返回值、异常类型与异常消息完全一致**——只改变「在哪个
  /// isolate 解析」，不改变解析结果与失败分类（见 §10 功能等价红线）。
  Future<Map<String, Object?>> _decodeBody(
    String source, {
    required bool allowEmpty,
  }) async {
    final request = (source: source, allowEmpty: allowEmpty);
    if (!_exceedsOffloadThreshold(source)) {
      return _decodeJsonObject(request);
    }
    final outcome = await compute(
      _decodeJsonObjectOffloaded,
      request,
      debugLabel: 'furball.api.jsonDecode',
    );
    final message = outcome.errorMessage;
    if (message != null) {
      // 回到调用方 isolate 再抛，保证异常类型/消息与同步路径逐字一致。
      throw FormatException(message);
    }
    return outcome.value!;
  }

  /// 响应体是否达到 offload 阈值。
  ///
  /// §7.4：阈值口径是**字节**，而 `String.length` 是 UTF-16 码元数——20 万
  /// 中文字符 ≈600KB UTF-8 却只有 20 万码元，此前会被判为「小响应」在主 isolate
  /// 解析。判定实现见顶层 [shouldOffloadJsonDecode]（可被用例直接锁定口径）。
  bool _exceedsOffloadThreshold(String source) {
    return shouldOffloadJsonDecode(
      source,
      thresholdBytes: jsonDecodeOffloadThresholdBytes,
    );
  }

  Future<Map<String, Object?>?> _tryDecodeBody(String source) async {
    try {
      return await _decodeBody(source, allowEmpty: true);
    } on FormatException {
      return null;
    }
  }
}

/// 响应体是否达到 JSON 解析 offload 阈值（**字节**口径，§7.4）。
///
/// 先按 `length * 3`（BMP 非 ASCII 的最大字节/码元比）做零成本剪枝：不满足时
/// 必然小于阈值，直接返回 false；仅当**可能**达到阈值时才逐码元统计 UTF-8
/// 长度（不分配新字符串）。纯 ASCII 响应走剪枝后与原先的 `length` 口径完全
/// 一致；`thresholdBytes <= 0` 保留「一律 offload」的既有语义（用例依赖）。
@visibleForTesting
bool shouldOffloadJsonDecode(String source, {required int thresholdBytes}) {
  if (thresholdBytes <= 0) return true;
  if (source.length * 3 < thresholdBytes) return false;
  return _utf8ByteLength(source) >= thresholdBytes;
}

/// 解析 JSON 对象（顶层函数：需可在后台 isolate 中直接调用）。
///
/// 空体、非对象、非字符串键三种失败都以 [FormatException] 表达，
/// 消息与改造前逐字一致（上层据此映射为 `ApiContractFailure.reason`）。
Map<String, Object?> _decodeJsonObject(
  ({String source, bool allowEmpty}) request,
) {
  final source = request.source;
  if (source.trim().isEmpty) {
    if (request.allowEmpty) return <String, Object?>{};
    throw const FormatException('Response body is empty.');
  }
  final decoded = jsonDecode(source);
  if (decoded is! Map) {
    throw const FormatException('Response body must be a JSON object.');
  }
  final result = <String, Object?>{};
  for (final entry in decoded.entries) {
    final key = entry.key;
    if (key is! String) {
      throw const FormatException('Response object keys must be strings.');
    }
    result[key] = entry.value;
  }
  return result;
}

/// 逐码元统计 UTF-8 字节长度（顶层函数，不分配新字符串）。
///
/// 仅用于 offload 阈值判断：UTF-16 码元数 ≠ 字节数（中文 1 码元 = 3 字节）。
/// 代理对按 4 字节计并跳过低位码元；孤立代理项按 4 字节计（真实编码时会被替换
/// 为 3 字节的 U+FFFD，差值不足以影响阈值判定）。
int _utf8ByteLength(String value) {
  var bytes = 0;
  for (var index = 0; index < value.length; index++) {
    final unit = value.codeUnitAt(index);
    if (unit < 0x80) {
      bytes += 1;
    } else if (unit < 0x800) {
      bytes += 2;
    } else if (unit >= 0xD800 && unit <= 0xDBFF) {
      if (index + 1 < value.length) index++;
      bytes += 4;
    } else {
      bytes += 3;
    }
  }
  return bytes;
}

/// offload 入口：解析结果/错误打包成**可跨 isolate 传递**的记录再回传。
///
/// 刻意不在 isolate 内直接抛异常：异常对象（含 `source` 等字段）一旦不可发送，
/// 回传会被降级为 `RemoteError`，从而改变上层失败分类；改为回传错误消息后
/// 由调用方重建 [FormatException]，语义与同步路径等价。
({Map<String, Object?>? value, String? errorMessage})
_decodeJsonObjectOffloaded(({String source, bool allowEmpty}) request) {
  try {
    return (value: _decodeJsonObject(request), errorMessage: null);
  } on FormatException catch (error) {
    return (value: null, errorMessage: error.message);
  }
}
