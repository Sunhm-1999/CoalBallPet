import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import 'first_use_models.dart';

final class FirstUseApi {
  const FirstUseApi(this._client);

  static const createPetPath = '/coalballpet/users/pets';
  static const createQuickPetPath = '/coalballpet/users/pets/quick';
  static const photoUploadPath = '/coalballpet/users/pets/photo_upload';

  static const previewPetSharePath =
      '/coalballpet/users/pet_share_invitations/preview';
  static const acceptPetSharePath =
      '/coalballpet/users/pet_share_invitations/accept';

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

  /// 极速建档：只保存首屏已经拿到的姓名、物种和月龄。
  ///
  /// 后端尚未实现时，这条请求会走失败分支，不会悄悄退回旧的完整建档请求；
  /// 真实后端补齐 [createQuickPetPath] 后即可直接使用。
  Future<HomePetDto> createQuickPet(
    CreateQuickPetRequestDto request, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      createQuickPetPath,
      request.toJson(),
      cancellation: cancellation,
    );
    final pet = HomePetDto.fromJson(requiredJsonObject(response, 'pet'));
    if (pet.relationship != PetRelationship.owner) {
      throw const FormatException(
        'Created quick pet must have the owner relationship.',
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
