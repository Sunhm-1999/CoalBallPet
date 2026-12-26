// 出粮语音接口（DTO 层）。
//
// 只做 HTTP path 与 JSON -> 领域模型解析；业务语义（单语音/同步状态/错误文案）
// 在 repository 与页面层。显式约定：
//   - `previewUrl` 是 COS 2 小时签名地址，同一音频每次签发都不同；
//   - `configVersion`/`createdAt`/`previewUrlExpiresAt` 是 int64 十进制字符串；
//   - `voice`/`limits` 可能整块缺省，按「没有」处理，不能让整页失败。

import 'dart:typed_data';

import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';
import 'feed_voice_models.dart';

final class FeedVoiceApi {
  const FeedVoiceApi(this._client);

  static const deviceItemsPathPrefix = '/furball_home/devices/items';

  final AuthenticatedApiClient _client;

  Future<FeedVoiceStatus> getStatus({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      _path(license),
      cancellation: cancellation,
    );
    return _parseStatus(response, license);
  }

  /// 上传原始音频；服务端负责 ffmpeg 转码/规范化。
  Future<FeedVoiceStatus> upload({
    required String license,
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    required String idempotencyKey,
    required String source,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postMultipart(
      _path(license),
      fields: <String, String>{
        'mimeType': mimeType,
        'idempotencyKey': idempotencyKey,
        'source': source,
      },
      files: <MultipartFilePart>[
        MultipartFilePart(
          fieldName: 'file',
          fileName: fileName,
          bytes: bytes,
          contentType: mimeType,
        ),
      ],
      cancellation: cancellation,
      timeout: const Duration(seconds: 90),
    );
    return _parseStatus(response, license);
  }

  Future<FeedVoiceStatus> clear({
    required String license,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '${_path(license)}/clear',
      <String, Object?>{'idempotencyKey': idempotencyKey},
      cancellation: cancellation,
    );
    return _parseStatus(response, license);
  }

  Future<FeedVoiceStatus> sync({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '${_path(license)}/sync',
      const <String, Object?>{},
      cancellation: cancellation,
    );
    return _parseStatus(response, license);
  }

  String _path(String license) {
    final trimmed = license.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(license, 'license', 'Must not be empty.');
    }
    return '$deviceItemsPathPrefix/${Uri.encodeComponent(trimmed)}/feed_voice';
  }

  FeedVoiceStatus _parseStatus(Map<String, Object?> source, String license) {
    final reader = JsonReader(source, lenientNumbers: true);
    final rawVoice = reader.optionalObject('voice');
    final rawSync = reader.optionalObject('sync');
    final rawLimits = reader.optionalObject('limits');
    return FeedVoiceStatus(
      license: reader.optionalString('license') ?? license.trim(),
      supported: reader.optionalBool('supported') ?? false,
      supportReason: feedVoiceSupportReasonFromApi(
        reader.optionalString('supportReason'),
      ),
      canEdit: reader.optionalBool('canEdit') ?? false,
      enabled: reader.optionalBool('enabled') ?? false,
      voice: rawVoice == null ? null : _parseVoice(rawVoice),
      sync: rawSync == null
          ? const FeedVoiceSyncState(
              status: FeedVoiceSyncStatus.unsupported,
              configVersion: 0,
              lastSyncedAt: null,
              lastError: '',
            )
          : _parseSync(rawSync),
      limits: rawLimits == null
          ? const FeedVoiceLimits(
              minDurationMs: 1000,
              maxDurationMs: 60000,
              maxSizeBytes: 2097152,
              formats: <String>['WAV'],
              maxInputBytes: 20971520,
              inputFormats: <String>[
                'm4a',
                'aac',
                'mp3',
                'wav',
                'flac',
                'ogg',
                'amr',
              ],
              transcodeEnabled: true,
            )
          : _parseLimits(rawLimits),
    );
  }

  FeedVoiceInfo _parseVoice(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    return FeedVoiceInfo(
      voiceId: reader.optionalString('voiceId') ?? '',
      format: reader.optionalString('format') ?? '',
      durationMs: reader.optionalInt('durationMs') ?? 0,
      sizeBytes: reader.optionalInt('sizeBytes') ?? 0,
      previewUrl: reader.optionalString('previewUrl') ?? '',
      previewUrlExpiresAt: _optionalMillis(
        reader.optionalInt64('previewUrlExpiresAt'),
      ),
      createdAt: _optionalMillis(reader.optionalInt64('createdAt')),
    );
  }

  FeedVoiceSyncState _parseSync(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    return FeedVoiceSyncState(
      status: feedVoiceSyncStatusFromApi(reader.optionalString('status')),
      configVersion: reader.optionalInt64('configVersion') ?? 0,
      lastSyncedAt: _optionalMillis(reader.optionalInt64('lastSyncedAt')),
      lastError: reader.optionalString('lastError') ?? '',
    );
  }

  FeedVoiceLimits _parseLimits(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    return FeedVoiceLimits(
      minDurationMs: reader.optionalInt('minDurationMs') ?? 1000,
      maxDurationMs: reader.optionalInt('maxDurationMs') ?? 60000,
      maxSizeBytes: reader.optionalInt('maxSizeBytes') ?? 2097152,
      formats: reader.stringList('formats'),
      maxInputBytes: reader.optionalInt('maxInputBytes') ?? 20971520,
      inputFormats: reader.stringList('inputFormats'),
      transcodeEnabled: reader.optionalBool('transcodeEnabled') ?? true,
    );
  }

  static DateTime? _optionalMillis(int? value) {
    if (value == null || value <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
  }
}
