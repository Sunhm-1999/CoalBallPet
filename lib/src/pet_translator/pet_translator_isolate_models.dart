import 'dart:convert';
import 'dart:typed_data';

/// 音频净化接口（`POST /pet/v1/isolate`）的响应模型。
///
/// 后端把去掉杂音 / 人声之后的 16 kHz 单声道 PCM WAV 直接以 base64 放在
/// `audio_base64` 里；本模型只负责解码与 null-safe 读取统计字段，不在 App
/// 里做音频处理。
final class IsolatedPetAudio {
  const IsolatedPetAudio({
    required this.bytes,
    required this.mimeType,
    required this.durationSec,
    required this.originalDurationSec,
    required this.speechSec,
    required this.speechRatio,
    required this.denoised,
    required this.audioMd5,
    required this.requestId,
    required this.notes,
  });

  /// 净化后的音频字节（WAV）。
  final Uint8List bytes;

  /// 后端下发的 MIME；当前固定 `audio/wav`。
  final String mimeType;

  /// 净化后的时长（秒）。
  final double durationSec;

  /// 净化前的时长（秒，已按服务端上限截断）。
  final double originalDurationSec;

  /// 被 Silero VAD 判定为人声并剔除的时长（秒）。
  final double speechSec;

  /// 人声时长占净化前时长的比例。
  final double speechRatio;

  /// 是否做了谱减降噪。
  final bool denoised;

  /// 净化后 WAV 的 MD5（服务端算）。
  final String audioMd5;

  final String requestId;
  final List<String> notes;

  bool get isUsable => bytes.isNotEmpty && durationSec > 0;

  factory IsolatedPetAudio.fromJson(Map<String, Object?> json) {
    final encoded = json['audio_base64'];
    if (encoded is! String || encoded.trim().isEmpty) {
      throw const FormatException('isolate response missing audio_base64');
    }
    final bytes = base64Decode(encoded);
    if (bytes.isEmpty) {
      throw const FormatException('isolate response audio_base64 is empty');
    }
    // 后端契约是 16-bit PCM WAV；不是 RIFF/WAVE 就不往翻译接口送，
    // 交给 Repository 回落原录音，避免把坏音频当成「音频无法识别」。
    if (bytes.length < 12 ||
        bytes[0] != 0x52 ||
        bytes[1] != 0x49 ||
        bytes[2] != 0x46 ||
        bytes[3] != 0x46 ||
        bytes[8] != 0x57 ||
        bytes[9] != 0x41 ||
        bytes[10] != 0x56 ||
        bytes[11] != 0x45) {
      throw const FormatException('isolate response is not a RIFF/WAVE file');
    }
    final mime = _string(json['mime_type']);
    return IsolatedPetAudio(
      bytes: bytes,
      mimeType: mime == null || mime.isEmpty ? 'audio/wav' : mime,
      durationSec: _double(json['duration_sec']),
      originalDurationSec: _double(json['original_duration_sec']),
      speechSec: _double(json['speech_sec']),
      speechRatio: _double(json['speech_ratio']),
      denoised: json['denoised'] == true,
      audioMd5: _string(json['audio_md5']) ?? '',
      requestId: _string(json['request_id']) ?? '',
      notes: _stringList(json['notes']),
    );
  }

  static String? _string(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  static double _double(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim()) ?? 0;
    return 0;
  }

  static List<String> _stringList(Object? value) {
    if (value is! List) return const <String>[];
    return value
        .whereType<String>()
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
  }
}
