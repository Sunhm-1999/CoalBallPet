import 'dart:convert';

import '../network/api_client.dart';
import '../network/api_transport_types.dart';

enum ArkChatRole { system, user, assistant }

/// Ark Chat API 文本消息。
final class ArkChatMessage {
  const ArkChatMessage({required this.role, required this.content});

  final ArkChatRole role;
  final String content;

  Map<String, Object?> toJson() => <String, Object?>{
    'role': role.name,
    'content': content,
  };
}

/// 火山方舟对话接口客户端。
///
/// 生产环境的 API Key 由服务端代理持有；Flutter 仅向本地/服务端代理发送
/// 可撤销的代理令牌，不接收也不保存 `ARK_API_KEY`。
final class ArkChatApi {
  const ArkChatApi(
    this._client, {
    required this.model,
    this.localAccessToken = '',
    this.timeout = const Duration(seconds: 90),
  });

  static const completionsPath = '/api/v3/chat/completions';

  final ApiClient _client;
  final String model;
  final String localAccessToken;
  final Duration timeout;

  Stream<String> streamText({
    required List<ArkChatMessage> messages,
    RequestCancellation? cancellation,
  }) async* {
    final trimmedModel = model.trim();
    if (trimmedModel.isEmpty) {
      throw const FormatException('Ark chat model is required.');
    }
    if (messages.isEmpty) {
      throw const FormatException('Ark chat messages cannot be empty.');
    }

    final token = localAccessToken.trim();
    final lines = await _client.postServerSentEventLines(
      completionsPath,
      <String, Object?>{
        'model': trimmedModel,
        'messages': messages
            .map((message) => message.toJson())
            .toList(growable: false),
        'stream': true,
        'stream_options': const <String, Object?>{'include_usage': true},
      },
      headers: <String, String>{
        if (token.isNotEmpty) 'X-Ark-Chat-Local-Token': token,
      },
      cancellation: cancellation,
      timeout: timeout,
    );

    var receivedText = false;
    await for (final rawLine in lines) {
      if (cancellation?.isCancelled ?? false) return;
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      if (line == '[DONE]') return;

      final decoded = jsonDecode(line);
      if (decoded is! Map) {
        throw const FormatException('Ark chat event must be a JSON object.');
      }
      final event = decoded.cast<String, Object?>();
      _throwIfErrorEvent(event);

      final choices = event['choices'];
      if (choices is! List) {
        throw const FormatException('Ark chat choices must be an array.');
      }
      if (choices.isEmpty) continue;
      final choice = choices.first;
      if (choice is! Map) {
        throw const FormatException('Ark chat choice must be an object.');
      }
      final delta = choice['delta'];
      if (delta == null) continue;
      if (delta is! Map) {
        throw const FormatException('Ark chat delta must be an object.');
      }
      final content = delta['content'];
      if (content == null) continue;
      if (content is! String) {
        throw const FormatException('Ark chat delta content must be a string.');
      }
      if (content.isEmpty) continue;
      receivedText = true;
      yield content;
    }

    if (!receivedText && !(cancellation?.isCancelled ?? false)) {
      throw const FormatException('Ark chat stream completed without text.');
    }
  }

  void _throwIfErrorEvent(Map<String, Object?> event) {
    final error = event['error'];
    if (error == null) return;
    if (error is! Map) {
      throw const FormatException('Ark chat error must be an object.');
    }
    final errorMap = error.cast<String, Object?>();
    final code = errorMap['code'];
    throw ApiException(
      ApiServerFailure(
        statusCode: 200,
        code: code is String && code.trim().isNotEmpty ? code : null,
      ),
    );
  }
}
