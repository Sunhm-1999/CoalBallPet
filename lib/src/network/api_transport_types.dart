typedef CancellationListener = void Function();

final class RequestCancellation {
  bool _isCancelled = false;
  final Set<CancellationListener> _listeners = <CancellationListener>{};

  bool get isCancelled => _isCancelled;

  void addListener(CancellationListener listener) {
    if (_isCancelled) {
      listener();
      return;
    }
    _listeners.add(listener);
  }

  void removeListener(CancellationListener listener) {
    _listeners.remove(listener);
  }

  void cancel() {
    if (_isCancelled) return;
    _isCancelled = true;
    final listeners = List<CancellationListener>.of(_listeners);
    _listeners.clear();
    for (final listener in listeners) {
      listener();
    }
  }
}

final class HttpResponseData {
  const HttpResponseData({required this.statusCode, required this.body});

  final int statusCode;
  final String body;
}

/// SSE 事件流响应：2xx 时 [lines] 为逐条 `data:` 载荷（已去除 `data: ` 前缀，
/// 内容为 JSON 文本）；非 2xx 时 [lines] 为空、[errorBody] 保存完整响应体
/// 供上层解析统一错误码。
final class EventStreamResponse {
  const EventStreamResponse({
    required this.statusCode,
    this.errorBody = '',
    this.lines = const Stream<String>.empty(),
  });

  final int statusCode;
  final String errorBody;
  final Stream<String> lines;
}

/// 可选流式传输能力：实现 [ApiTransport] 的传输层可额外实现本接口提供
/// SSE 流式读取；未实现时上层按 unsupported 失败，不破坏既有传输层实现。
abstract interface class EventStreamTransport {
  /// 发送 POST 并读取 SSE 文本事件流。[timeout] 同时约束连接建立与每个事件
  /// 之间的等待（每个事件到达都会重置计时），避免流停滞后无限挂起；
  /// [cancellation] 取消后立即中断读取。
  Future<EventStreamResponse> postEventStream({
    required Uri uri,
    required String body,
    required Duration timeout,
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
  });
}

final class MultipartFilePart {
  const MultipartFilePart({
    required this.fieldName,
    required this.fileName,
    required this.bytes,
    required this.contentType,
  });

  final String fieldName;
  final String fileName;
  final List<int> bytes;
  final String contentType;
}

/// 传输层失败分类。
///
/// [responseTooLarge] 用于响应体超过 [maxApiResponseBytes] 的异常响应：
/// 两个 transport（io/web）语义一致，上层统一按契约失败处理。
enum TransportFailureKind {
  cancelled,
  timeout,
  connection,
  unsupported,
  responseTooLarge,
}

/// 调试日志脱敏标记：只给客户端传输层用，发请求前会被移除。
///
/// 请求 / 响应体里可能带用户文本（例如宠物翻译的人声转写），调试期的 API 日志
/// 不能把原文打出来；调用方传这个 header 后，传输层把请求体与响应体日志记成
/// `<redacted>`，并且不把这个内部 header 发给服务端。
const String kRedactBodyLogHeader = 'X-Furball-Redact-Body';

/// 客户端响应体安全上限（32MB）。
///
/// 正常接口响应均为 KB 级；超出上限说明服务端未分页/被异常响应放大，
/// 此时停止缓冲并按 [TransportFailureKind.responseTooLarge] 失败，
/// 避免无上限 buffer 造成 OOM。上限内行为与既有实现完全一致。
const maxApiResponseBytes = 32 * 1024 * 1024;

/// 校验已读取/待读取的响应体字节数是否在上限内。
///
/// 超出时抛 [TransportFailureKind.responseTooLarge]；两个 transport 共用同一
/// 判定，保证 io / web 失败语义一致。[maxBytes] 仅供测试注入更小上限。
void ensureResponseWithinLimit(
  int byteLength, [
  int maxBytes = maxApiResponseBytes,
]) {
  if (byteLength > maxBytes) {
    throw const TransportFailure(TransportFailureKind.responseTooLarge);
  }
}

final class TransportFailure implements Exception {
  const TransportFailure(this.kind, [this.cause, this.stackTrace]);

  final TransportFailureKind kind;
  final Object? cause;
  final StackTrace? stackTrace;
}

abstract interface class ApiTransport {
  Future<HttpResponseData> getJson({
    required Uri uri,
    required Duration timeout,
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
  });

  Future<HttpResponseData> postJson({
    required Uri uri,
    required String body,
    required Duration timeout,
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
  });

  /// 发送 multipart/form-data 请求；[files] 支持同一次请求携带多个文件字段
  /// （例如回忆视频上传时的成品 MP4 与封面 JPEG），按列表顺序写入请求体。
  Future<HttpResponseData> postMultipart({
    required Uri uri,
    required Map<String, String> fields,
    required List<MultipartFilePart> files,
    required Duration timeout,
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
  });

  void close();
}
