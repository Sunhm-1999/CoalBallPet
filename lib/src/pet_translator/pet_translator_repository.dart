import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../config/app_log.dart';
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'pet_translator_api.dart';
import 'pet_translator_isolate_models.dart';
import 'pet_translator_models.dart';
import 'pet_translator_translate_models.dart';

/// 翻译请求失败的归一化分类。
///
/// UI 只按这个枚举选文案，不把服务端机器码 / HTTP 原文抛给用户；[statusCode]
/// 与 [code] 保留在失败对象里，供日志和反馈排查。
enum PetTranslatorFailureKind {
  /// 本机录音文件读不到 / 为空（录音器写盘失败、文件被提前清理）。
  recordingUnavailable,

  /// 400 `invalid_audio`：音频无法识别。
  audioUnreadable,

  /// 413 `too_large`：录音文件过大。
  tooLarge,

  /// 422 `invalid_species`：species 不是 dog / cat（开发配置错误）。
  invalidSpecies,

  /// 503 `not_ready`：服务正在启动。
  notReady,

  /// 请求 8 秒内没有完成。
  timeout,

  /// 连接层失败（没网 / DNS / 建连失败）。
  network,

  /// 其它 4xx / 5xx / 平台不支持。
  server,

  /// 响应不是可解析的翻译对象。
  invalidResponse,

  /// 页面退出 / 用户返回导致的主动取消；不展示错误。
  cancelled,
}

/// 一次翻译失败的完整上下文。
final class PetTranslatorFailure {
  const PetTranslatorFailure({
    required this.kind,
    this.statusCode,
    this.code,
    this.cause,
    this.stackTrace,
  });

  final PetTranslatorFailureKind kind;
  final int? statusCode;
  final String? code;
  final Object? cause;
  final StackTrace? stackTrace;

  @override
  String toString() =>
      'PetTranslatorFailure(${kind.name}, status=$statusCode, code=$code)';
}

/// 翻译结果：成功或失败，页面只消费这一层。
sealed class PetTranslatorTranslationOutcome {
  const PetTranslatorTranslationOutcome();
}

final class PetTranslatorTranslationSucceeded
    extends PetTranslatorTranslationOutcome {
  const PetTranslatorTranslationSucceeded(this.result);

  final TranslateResult result;
}

final class PetTranslatorTranslationFailed
    extends PetTranslatorTranslationOutcome {
  const PetTranslatorTranslationFailed(this.failure);

  final PetTranslatorFailure failure;
}

/// 宠物翻译的数据源。
///
/// 两条入口共用 `POST /v1/translate`：
/// * 本机录音（宠物翻译页）：先 `POST /v1/isolate` 去杂音 / 去人声，再翻译；
/// * 项圈远程原声（「宠物在说话」长按翻译）：下载签名地址后只翻译一次，不再走
///   净化——这段声音本来就是设备侧的声音事件，链路保持一次请求、8 秒级返回。
///
/// 净化失败（接口未部署 / 503 / 超时 / 返回坏数据）不阻塞翻译，自动回落到
/// 原始录音；翻译本身仍然只发一次，不自动重试。
abstract interface class PetTranslatorRepository {
  /// 宠物叫声 → 翻译（isolate → translate）。
  Future<PetTranslatorTranslationOutcome> translate({
    required String audioPath,
    required PetTranslatorSpecies species,
    RequestCancellation? cancellation,
  });

  /// 远程音频（项圈声音的 COS 短期签名地址）→ 翻译。
  ///
  /// 只发一次 `POST /v1/translate`：不串 `/v1/isolate`，避免净化接口的 30 秒
  /// 超时把「长按翻译」拖成几十秒；下载失败 / 签名过期 / 文件过大统一归一成
  /// [PetTranslatorFailure]，由页面决定提示文案。
  Future<PetTranslatorTranslationOutcome> translateRemote({
    required String audioUrl,
    required PetTranslatorSpecies species,
    RequestCancellation? cancellation,
  });
}

/// 生产实现：读本机录音 → 净化 → 翻译 → 解析 / 归一化失败。
///
/// **不负责删除录音文件**（2026-11-30 起）：成功翻译后页面要保留这段原声，在会话里
/// 回放并展示在译文上方；失败 / 取消 / 离开页面时由页面统一清理。净化结果只是
/// base64 解码后的内存字节，不额外落盘。
final class RemotePetTranslatorRepository implements PetTranslatorRepository {
  const RemotePetTranslatorRepository(this._api);

  /// 远程原声下载超时：签名地址是 COS 上的 10 秒级小文件，给弱网留足余量。
  static const Duration remoteAudioTimeout = Duration(seconds: 15);

  /// 与后端 `too_large` 上限一致：单文件 ≤ 10 MB。
  static const int remoteAudioMaxBytes = 10 * 1024 * 1024;

  final PetTranslatorApi _api;

  @override
  Future<PetTranslatorTranslationOutcome> translate({
    required String audioPath,
    required PetTranslatorSpecies species,
    RequestCancellation? cancellation,
  }) async {
    final file = File(audioPath);
    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } on FileSystemException catch (error, stackTrace) {
      _logFailure('recording_unavailable', localMd5: null);
      return PetTranslatorTranslationFailed(
        PetTranslatorFailure(
          kind: PetTranslatorFailureKind.recordingUnavailable,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
    if (bytes.isEmpty) {
      _logFailure('recording_empty', localMd5: null);
      return const PetTranslatorTranslationFailed(
        PetTranslatorFailure(
          kind: PetTranslatorFailureKind.recordingUnavailable,
        ),
      );
    }

    final fileName = _fileNameFrom(audioPath);
    return _translateBytes(
      bytes: bytes,
      fileName: fileName,
      species: species,
      originalContentType: PetTranslatorApi.audioContentType,
      purify: true,
      cancellation: cancellation,
    );
  }

  @override
  Future<PetTranslatorTranslationOutcome> translateRemote({
    required String audioUrl,
    required PetTranslatorSpecies species,
    RequestCancellation? cancellation,
  }) async {
    final uri = Uri.tryParse(audioUrl.trim());
    if (uri == null || uri.host.isEmpty || !uri.hasScheme) {
      _logFailure('remote_invalid_url', localMd5: null);
      return const PetTranslatorTranslationFailed(
        PetTranslatorFailure(kind: PetTranslatorFailureKind.audioUnreadable),
      );
    }

    final fileName = _remoteFileName(uri);
    // 用独立 client 是为了取消时能直接 close 掉在飞连接；地址是公开签名地址，
    // 不带任何鉴权头。
    final client = http.Client();
    void cancelDownload() => client.close();
    cancellation?.addListener(cancelDownload);
    http.Response response;
    try {
      response = await client.get(uri).timeout(remoteAudioTimeout);
    } on TimeoutException catch (error, stackTrace) {
      if (cancellation?.isCancelled ?? false) {
        return _cancelledFailure(error, stackTrace);
      }
      _logFailure('remote_timeout', localMd5: null);
      return PetTranslatorTranslationFailed(
        PetTranslatorFailure(
          kind: PetTranslatorFailureKind.timeout,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on http.ClientException catch (error, stackTrace) {
      if (cancellation?.isCancelled ?? false) {
        return _cancelledFailure(error, stackTrace);
      }
      _logFailure('remote_network', localMd5: null);
      return PetTranslatorTranslationFailed(
        PetTranslatorFailure(
          kind: PetTranslatorFailureKind.network,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } catch (error, stackTrace) {
      if (cancellation?.isCancelled ?? false) {
        return _cancelledFailure(error, stackTrace);
      }
      _logFailure('remote_network', localMd5: null);
      return PetTranslatorTranslationFailed(
        PetTranslatorFailure(
          kind: PetTranslatorFailureKind.network,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } finally {
      cancellation?.removeListener(cancelDownload);
      client.close();
    }

    if (cancellation?.isCancelled ?? false) {
      return _cancelledFailure(null, StackTrace.current);
    }
    if (response.statusCode != 200) {
      _logFailure(
        'remote_status',
        localMd5: null,
        statusCode: response.statusCode,
      );
      return PetTranslatorTranslationFailed(
        PetTranslatorFailure(
          kind: PetTranslatorFailureKind.server,
          statusCode: response.statusCode,
          code: 'audio_download_failed',
        ),
      );
    }
    final bytes = response.bodyBytes;
    if (bytes.isEmpty) {
      _logFailure('remote_empty', localMd5: null);
      return const PetTranslatorTranslationFailed(
        PetTranslatorFailure(kind: PetTranslatorFailureKind.audioUnreadable),
      );
    }
    if (bytes.length > remoteAudioMaxBytes) {
      _logFailure('remote_too_large', localMd5: null);
      return const PetTranslatorTranslationFailed(
        PetTranslatorFailure(kind: PetTranslatorFailureKind.tooLarge),
      );
    }

    return _translateBytes(
      bytes: bytes,
      fileName: fileName,
      species: species,
      originalContentType: _contentTypeForFileName(fileName),
      purify: false,
      cancellation: cancellation,
    );
  }

  /// 上传一次音频并解析结果；[purify] 为 true 时先走 `/v1/isolate`。
  ///
  /// 远程原声不净化：签名地址里已经是设备侧挑过的宠物声音，省掉一步也避免
  /// 净化接口超时把长按翻译拖长。
  Future<PetTranslatorTranslationOutcome> _translateBytes({
    required Uint8List bytes,
    required String fileName,
    required PetTranslatorSpecies species,
    required String originalContentType,
    required bool purify,
    required RequestCancellation? cancellation,
  }) async {
    final sourceMd5 = md5.convert(bytes).toString();

    try {
      final isolated = purify
          ? await _tryIsolate(
              bytes: bytes,
              fileName: fileName,
              species: species,
              cancellation: cancellation,
              sourceMd5: sourceMd5,
            )
          : null;
      if (cancellation?.isCancelled ?? false) {
        throw const ApiException(ApiCancelledFailure());
      }
      final uploadBytes = isolated?.bytes ?? bytes;
      final uploadFileName = isolated == null
          ? fileName
          : _isolatedFileName(fileName);
      final uploadContentType = isolated?.mimeType ?? originalContentType;
      final uploadMd5 = md5.convert(uploadBytes).toString();
      if (appLogEnabled) {
        appLog(
          '[pet_translate] upload species=${species.key} '
          'file=$uploadFileName bytes=${uploadBytes.length} '
          'audio_md5=$uploadMd5 source_md5=$sourceMd5 '
          'isolated=${isolated != null}',
        );
      }

      final result = await _api.translate(
        bytes: uploadBytes,
        fileName: uploadFileName,
        species: species,
        contentType: uploadContentType,
        cancellation: cancellation,
      );
      _logSuccess(result, uploadMd5, sourceMd5: sourceMd5, isolated: isolated);
      return PetTranslatorTranslationSucceeded(result);
    } on ApiException catch (error, stackTrace) {
      final failure = _failureFromApiException(error, stackTrace);
      _logFailure(
        failure.kind.name,
        localMd5: sourceMd5,
        statusCode: failure.statusCode,
        code: failure.code,
      );
      return PetTranslatorTranslationFailed(failure);
    } on FormatException catch (error, stackTrace) {
      _logFailure('invalid_response', localMd5: sourceMd5);
      return PetTranslatorTranslationFailed(
        PetTranslatorFailure(
          kind: PetTranslatorFailureKind.invalidResponse,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on ArgumentError catch (error, stackTrace) {
      _logFailure('invalid_request', localMd5: sourceMd5);
      return PetTranslatorTranslationFailed(
        PetTranslatorFailure(
          kind: PetTranslatorFailureKind.invalidResponse,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } catch (error, stackTrace) {
      _logFailure('unknown', localMd5: sourceMd5);
      return PetTranslatorTranslationFailed(
        PetTranslatorFailure(
          kind: PetTranslatorFailureKind.server,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  PetTranslatorTranslationFailed _cancelledFailure(
    Object? cause,
    StackTrace stackTrace,
  ) {
    _logFailure('cancelled', localMd5: null);
    return PetTranslatorTranslationFailed(
      PetTranslatorFailure(
        kind: PetTranslatorFailureKind.cancelled,
        cause: cause,
        stackTrace: stackTrace,
      ),
    );
  }

  /// 调用净化接口；失败不阻塞翻译，返回 `null` 让调用方回落原始录音。
  ///
  /// 只有用户主动取消会向上抛，其余（404 / 503 / 超时 / 返回坏数据 / 解码失败）
  /// 都只记日志并按原音频继续。
  Future<IsolatedPetAudio?> _tryIsolate({
    required Uint8List bytes,
    required String fileName,
    required PetTranslatorSpecies species,
    required RequestCancellation? cancellation,
    required String sourceMd5,
  }) async {
    try {
      final isolated = await _api.isolate(
        bytes: bytes,
        fileName: fileName,
        species: species,
        cancellation: cancellation,
      );
      if (!isolated.isUsable) {
        throw const FormatException('isolate audio is empty');
      }
      if (appLogEnabled) {
        appLog(
          '[pet_isolate] ok request_id=${isolated.requestId} '
          'source_md5=$sourceMd5 audio_md5=${isolated.audioMd5} '
          'bytes=${isolated.bytes.length} '
          'original_sec=${isolated.originalDurationSec.toStringAsFixed(2)} '
          'clean_sec=${isolated.durationSec.toStringAsFixed(2)} '
          'speech_sec=${isolated.speechSec.toStringAsFixed(2)} '
          'speech_ratio=${isolated.speechRatio.toStringAsFixed(2)} '
          'denoised=${isolated.denoised}',
        );
      }
      return isolated;
    } on ApiException catch (error) {
      if (error.failure is ApiCancelledFailure) rethrow;
      _logIsolateFailure(error.failure, sourceMd5: sourceMd5);
      return null;
    } on FormatException catch (error) {
      _logIsolateFailureText('invalid_response', sourceMd5, error);
      return null;
    } on ArgumentError catch (error) {
      _logIsolateFailureText('invalid_request', sourceMd5, error);
      return null;
    } catch (error) {
      _logIsolateFailureText('unknown', sourceMd5, error);
      return null;
    }
  }

  void _logIsolateFailure(ApiFailure failure, {required String sourceMd5}) {
    if (!appLogEnabled) return;
    final reason = switch (failure) {
      ApiCancelledFailure() => 'cancelled',
      ApiTimeoutFailure() => 'timeout',
      ApiConnectionFailure() => 'network',
      ApiUnsupportedFailure() => 'unsupported',
      ApiContractFailure() => 'invalid_response',
      ApiServerFailure() => 'server',
    };
    final statusCode = failure is ApiServerFailure ? failure.statusCode : null;
    final code = failure is ApiServerFailure ? failure.code : null;
    appLog(
      '[pet_isolate] fail reason=$reason status=${statusCode ?? '-'} '
      'code=${code ?? '-'} source_md5=$sourceMd5 fallback=original',
    );
  }

  void _logIsolateFailureText(String reason, String sourceMd5, Object error) {
    if (!appLogEnabled) return;
    appLog(
      '[pet_isolate] fail reason=$reason error=$error '
      'source_md5=$sourceMd5 fallback=original',
    );
  }

  PetTranslatorFailure _failureFromApiException(
    ApiException error,
    StackTrace stackTrace,
  ) {
    return switch (error.failure) {
      ApiCancelledFailure() => PetTranslatorFailure(
        kind: PetTranslatorFailureKind.cancelled,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiTimeoutFailure() => PetTranslatorFailure(
        kind: PetTranslatorFailureKind.timeout,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiConnectionFailure() => PetTranslatorFailure(
        kind: PetTranslatorFailureKind.network,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiUnsupportedFailure() => PetTranslatorFailure(
        kind: PetTranslatorFailureKind.server,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiContractFailure() => PetTranslatorFailure(
        kind: PetTranslatorFailureKind.invalidResponse,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiServerFailure(:final statusCode, :final code) => PetTranslatorFailure(
        kind: _kindForStatus(statusCode, code),
        statusCode: statusCode,
        code: code,
        cause: error,
        stackTrace: stackTrace,
      ),
    };
  }

  /// HTTP 状态码优先（用户口径按状态码给文案），机器码只作为兜底。
  PetTranslatorFailureKind _kindForStatus(int statusCode, String? code) {
    return switch (code) {
      'invalid_audio' => PetTranslatorFailureKind.audioUnreadable,
      'too_large' => PetTranslatorFailureKind.tooLarge,
      'invalid_species' => PetTranslatorFailureKind.invalidSpecies,
      'not_ready' => PetTranslatorFailureKind.notReady,
      _ when statusCode == 400 => PetTranslatorFailureKind.audioUnreadable,
      _ when statusCode == 413 => PetTranslatorFailureKind.tooLarge,
      _ when statusCode == 422 => PetTranslatorFailureKind.invalidSpecies,
      _ when statusCode == 503 => PetTranslatorFailureKind.notReady,
      _ => PetTranslatorFailureKind.server,
    };
  }

  void _logSuccess(
    TranslateResult result,
    String uploadMd5, {
    required String sourceMd5,
    required IsolatedPetAudio? isolated,
  }) {
    if (!appLogEnabled) return;
    final remoteMd5 = result.audioMd5;
    final md5State = remoteMd5 == null
        ? 'missing'
        : (remoteMd5.toLowerCase() == uploadMd5 ? 'match' : 'mismatch');
    appLog(
      '[pet_translate] ok request_id=${result.requestId} '
      'audio_md5=${remoteMd5 ?? '-'} md5_valid=${result.hasValidAudioMd5} '
      'local_md5=$uploadMd5 md5=$md5State source_md5=$sourceMd5 '
      'isolated=${isolated != null} '
      'isolated_sec=${isolated?.durationSec.toStringAsFixed(2) ?? '-'} '
      'speech_removed_sec=${isolated?.speechSec.toStringAsFixed(2) ?? '-'} '
      'species=${result.species ?? '-'} rejected=${result.rejected} '
      'reject_reason=${result.rejectReason ?? '-'} '
      'confidence=${result.confidenceScore ?? '-'}',
    );
  }

  void _logFailure(
    String reason, {
    required String? localMd5,
    int? statusCode,
    String? code,
  }) {
    if (!appLogEnabled) return;
    appLog(
      '[pet_translate] fail reason=$reason status=${statusCode ?? '-'} '
      'code=${code ?? '-'} audio_md5=${localMd5 ?? '-'}',
    );
  }
}

/// 净化后上传给翻译接口的文件名：保留原文件名词干，扩展名换成 `.wav`。
String _isolatedFileName(String fileName) {
  final dot = fileName.lastIndexOf('.');
  final stem = dot > 0 ? fileName.substring(0, dot) : fileName;
  return '${stem.trim().isEmpty ? 'pet-recording' : stem}-isolated.wav';
}

/// 远程音频的文件名：取 URL 路径最后一段，解码后原样作为 multipart 文件名。
String _remoteFileName(Uri uri) {
  final raw = uri.pathSegments.isEmpty ? '' : uri.pathSegments.last;
  String name;
  try {
    name = Uri.decodeComponent(raw).trim();
  } on ArgumentError {
    name = raw.trim();
  }
  final slash = name.lastIndexOf('/');
  if (slash >= 0) name = name.substring(slash + 1);
  return name.isEmpty ? 'collar-voice.m4a' : name;
}

/// 按扩展名给远程音频挑 Content-Type；未知扩展名按 App 录音的 audio/mp4 发。
String _contentTypeForFileName(String fileName) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.wav')) return 'audio/wav';
  if (lower.endsWith('.mp3')) return 'audio/mpeg';
  if (lower.endsWith('.amr')) return 'audio/amr';
  if (lower.endsWith('.ogg')) return 'audio/ogg';
  return PetTranslatorApi.audioContentType;
}

/// 取录音文件真实文件名；Android / iOS 路径都以 `/` 分隔，额外兼容 `\`。
String _fileNameFrom(String path) {
  final normalized = path.replaceAll('\\', '/');
  final name = normalized.split('/').last.trim();
  return name.isEmpty ? 'recording.m4a' : name;
}
