import 'dart:typed_data';

import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'pet_translator_isolate_models.dart';
import 'pet_translator_models.dart';
import 'pet_translator_translate_models.dart';

/// 宠物翻译接口（DTO 层）。
///
/// 宠物链路：
/// * `POST {petTranslateBase}/v1/isolate`：去杂音 / 去人声，返回 base64 WAV；
/// * `POST {petTranslateBase}/v1/translate`：把（净化后的）音频翻译成 App 结果；
///
/// 公开接口，**不挂登录态、不加 Authorization 头**；不自动重试。
/// 超时：翻译 8 秒、净化 30 秒。
///
/// 路径故意写成**不带前导斜杠**的相对路径：`ApiClient` 用 `base.resolve(path)`，
/// 基地址末尾保留 `/pet/`，`v1/...` 才会落在 `/pet/v1/...`，不会重复 `/pet`。
final class PetTranslatorApi {
  const PetTranslatorApi(this._client);

  /// 翻译接口相对基地址的路径。
  static const String translatePath = 'v1/translate';

  /// 净化接口相对基地址的路径。
  static const String isolatePath = 'v1/isolate';

  /// 翻译接口超时（用户口径：App 超时 8 秒）。
  static const Duration requestTimeout = Duration(seconds: 8);

  /// 净化接口超时：最多 120 秒音频的 VAD + 谱减在本机服务上是秒级，
  /// 但弱网 / 冷启动要留出余量，这里给 30 秒。
  static const Duration isolateTimeout = Duration(seconds: 30);

  /// multipart 字段名（后端契约固定）。
  static const String audioField = 'audio';
  static const String speciesField = 'species';

  /// 录音文件 Content-Type：m4a 容器下的 AAC LC 按 `audio/mp4` 发送。
  static const String audioContentType = 'audio/mp4';

  final ApiClient _client;

  /// 上传一段录音，解析出去杂音 / 去人声后的 WAV。
  ///
  /// [fileName] 必须使用录音文件的真实名称（含 `.m4a`）；[bytes] 是文件原文，
  /// 不做转码 / 重采样。失败一律以 [ApiException] 抛给 Repository 决定是否回落。
  Future<IsolatedPetAudio> isolate({
    required Uint8List bytes,
    required String fileName,
    required PetTranslatorSpecies species,
    RequestCancellation? cancellation,
  }) async {
    final json = await _client.postMultipart(
      isolatePath,
      fields: <String, String>{speciesField: species.key},
      files: <MultipartFilePart>[
        MultipartFilePart(
          fieldName: audioField,
          fileName: fileName,
          bytes: bytes,
          contentType: audioContentType,
        ),
      ],
      cancellation: cancellation,
      timeout: isolateTimeout,
    );
    return IsolatedPetAudio.fromJson(json);
  }

  /// 上传一段（净化后的）音频并解析翻译结果。
  ///
  /// [contentType] 在净化成功时是 `audio/wav`，回落原录音时是 `audio/mp4`。
  Future<TranslateResult> translate({
    required Uint8List bytes,
    required String fileName,
    required PetTranslatorSpecies species,
    String contentType = audioContentType,
    RequestCancellation? cancellation,
  }) async {
    final json = await _client.postMultipart(
      translatePath,
      fields: <String, String>{speciesField: species.key},
      files: <MultipartFilePart>[
        MultipartFilePart(
          fieldName: audioField,
          fileName: fileName,
          bytes: bytes,
          contentType: contentType,
        ),
      ],
      cancellation: cancellation,
      timeout: requestTimeout,
    );
    return TranslateResult.fromJson(json);
  }
}
