import 'api_transport_types.dart';

ApiTransport createApiTransport({required Duration connectionTimeout}) {
  return const _UnsupportedApiTransport();
}

final class _UnsupportedApiTransport implements ApiTransport {
  const _UnsupportedApiTransport();

  @override
  Future<HttpResponseData> getJson({
    required Uri uri,
    required Duration timeout,
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
  }) {
    throw const TransportFailure(TransportFailureKind.unsupported);
  }

  @override
  Future<HttpResponseData> postJson({
    required Uri uri,
    required String body,
    required Duration timeout,
    Map<String, String> headers = const <String, String>{},
    RequestCancellation? cancellation,
  }) {
    throw const TransportFailure(TransportFailureKind.unsupported);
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
    throw const TransportFailure(TransportFailureKind.unsupported);
  }

  @override
  void close() {}
}
