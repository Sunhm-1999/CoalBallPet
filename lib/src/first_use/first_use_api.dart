import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import 'first_use_models.dart';

final class FirstUseApi {
  const FirstUseApi(this._client);

  static const createPetPath = '/furball_home/users/pets';
  static const photoUploadPath = '/furball_home/users/pets/photo_upload';
  static const photoRecognitionPath =
      '/furball_home/users/pets/photo_recognition';

  /// 照片识别的读超时：**不能**用默认的 5 秒（`AppConfig.requestTimeout`）。
  ///
  /// 识别是**同步**调用百炼视觉模型（`qwen-vl-plus`）：服务端 AI 超时 20 秒，
  /// 网关到 user_rpc 的 upstream 超时 25 秒。用 5 秒的默认值会出现两个后果：
  ///   1. 服务端还在识别、客户端先放弃 —— 真机实测连续 4 次都卡在 5.00s 超时；
  ///   2. 更糟的是**留下卡死的识别记录**：客户端断开会让服务端取消在途请求，
  ///      那次识别的状态可能停在 processing，同一个幂等键重试会被 409 拦住
  ///      （新版本服务端会按租约回收，但客户端也不该主动制造这种中断）。
  ///
  /// 为什么是 30 秒而不是 25：**要比网关的 25 秒更宽**，让超时先由服务端触发，
  /// 客户端拿到的是稳定的机器码而不是自己的「请求超时」—— 与
  /// `PetSpineAvatarApi.masterImageTimeout` 同一条口径。
  static const Duration photoRecognitionTimeout = Duration(seconds: 30);

  static const previewPetSharePath =
      '/furball_home/users/pet_share_invitations/preview';
  static const acceptPetSharePath =
      '/furball_home/users/pet_share_invitations/accept';

  final AuthenticatedApiClient _client;

  Future<HomePetDto> createPet(
    CreateFirstPetRequestDto request, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      createPetPath,
      request.toJson(),
      cancellation: cancellation,
    );
    final pet = HomePetDto.fromJson(requiredJsonObject(response, 'pet'));
    if (pet.relationship != PetRelationship.owner) {
      throw const FormatException(
        'Created pet must have the owner relationship.',
      );
    }
    return pet;
  }

  Future<HomePetDto> acceptPetShare(
    AcceptPetShareRequestDto request, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      acceptPetSharePath,
      request.toJson(),
      cancellation: cancellation,
    );
    final pet = HomePetDto.fromJson(requiredJsonObject(response, 'pet'));
    if (pet.relationship != PetRelationship.caregiver) {
      throw const FormatException(
        'Accepted shared pet must have the caregiver relationship.',
      );
    }
    return pet;
  }

  Future<PetSharePreviewDto> previewPetShare(
    String invitationCode, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      previewPetSharePath,
      <String, Object?>{'invitationCode': invitationCode},
      cancellation: cancellation,
    );
    final preview = PetSharePreviewDto.fromJson(response);
    if (preview.pet.relationship != PetRelationship.caregiver) {
      throw const FormatException(
        'Previewed shared pet must have the caregiver relationship.',
      );
    }
    return preview;
  }

  Future<PetPhotoRecognitionDto> recognizePetPhoto(
    RecognizePetPhotoRequestDto request, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      photoRecognitionPath,
      request.toJson(),
      cancellation: cancellation,
      timeout: photoRecognitionTimeout,
    );
    return PetPhotoRecognitionDto.fromJson(response);
  }

  Future<PetPhotoUploadDto> uploadPetPhoto(
    UploadPetPhotoRequestDto request, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postMultipart(
      photoUploadPath,
      fields: <String, String>{
        'mimeType': request.mimeType,
        'idempotencyKey': request.idempotencyKey,
      },
      files: <MultipartFilePart>[
        MultipartFilePart(
          fieldName: 'photo',
          fileName: _photoFileName(request.mimeType),
          bytes: request.photoData,
          contentType: request.mimeType,
        ),
      ],
      cancellation: cancellation,
    );
    return PetPhotoUploadDto.fromJson(response);
  }
}

String _photoFileName(String mimeType) => switch (mimeType) {
  'image/jpeg' => 'pet-photo.jpg',
  'image/png' => 'pet-photo.png',
  'image/webp' => 'pet-photo.webp',
  _ => 'pet-photo',
};
