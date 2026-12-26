import 'dart:math';
import 'dart:typed_data';

import '../auth/session_store.dart';
import '../data/pet_sex.dart';
import '../home/pet_age_stage.dart';
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'first_use_api.dart';
import 'first_use_models.dart';

enum FirstUseFailureKind {
  validation,
  unauthenticated,
  permissionDenied,
  invitationNotFound,
  shareSelf,
  alreadyMember,
  petLimitReached,
  caregiverLimitReached,
  idempotencyConflict,
  photoRecognitionInProgress,
  photoNotRecognized,
  rateLimited,
  cancelled,
  timeout,
  connection,
  serviceUnavailable,
  contract,
  unsupportedPlatform,
  sessionStorage,
  unknown,
}

final class FirstUseFailure {
  const FirstUseFailure({
    required this.kind,
    this.serverCode,
    this.cause,
    this.stackTrace,
  });

  final FirstUseFailureKind kind;
  final String? serverCode;
  final Object? cause;
  final StackTrace? stackTrace;
}

sealed class FirstUseActionResult {
  const FirstUseActionResult();
}

final class FirstUseActionSucceeded extends FirstUseActionResult {
  const FirstUseActionSucceeded(this.pet);

  final FirstUsePet pet;
}

final class FirstUseActionFailed extends FirstUseActionResult {
  const FirstUseActionFailed(this.failure);

  final FirstUseFailure failure;
}

sealed class FirstUsePreviewResult {
  const FirstUsePreviewResult();
}

final class FirstUsePreviewSucceeded extends FirstUsePreviewResult {
  const FirstUsePreviewSucceeded(this.preview);

  final PetSharePreview preview;
}

final class FirstUsePreviewFailed extends FirstUsePreviewResult {
  const FirstUsePreviewFailed(this.failure);

  final FirstUseFailure failure;
}

sealed class FirstUseRecognitionResult {
  const FirstUseRecognitionResult();
}

final class FirstUseRecognitionSucceeded extends FirstUseRecognitionResult {
  const FirstUseRecognitionSucceeded(this.recognition);

  final PetPhotoRecognition recognition;
}

final class FirstUseRecognitionFailed extends FirstUseRecognitionResult {
  const FirstUseRecognitionFailed(this.failure);

  final FirstUseFailure failure;
}

sealed class FirstUsePetPhotoUploadResult {
  const FirstUsePetPhotoUploadResult();
}

final class FirstUsePetPhotoUploadSucceeded
    extends FirstUsePetPhotoUploadResult {
  const FirstUsePetPhotoUploadSucceeded(this.objectKey);

  final String objectKey;
}

final class FirstUsePetPhotoUploadFailed extends FirstUsePetPhotoUploadResult {
  const FirstUsePetPhotoUploadFailed(this.failure);

  final FirstUseFailure failure;
}

abstract interface class FirstUseRepository {
  Future<FirstUseActionResult> createPet({
    required String name,
    required PetSpecies species,
    required PetBirthMonth birthMonth,
    PetSex? sex,
    String? breed,
    String? avatarObjectKey,
    double? weightKg,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  });

  Future<FirstUseRecognitionResult> recognizePetPhoto({
    required Uint8List photoData,
    RequestCancellation? cancellation,
  });

  /// 只上传一张宠物头像（不触发品种识别）。
  ///
  /// 档案页的头像位要在用户没走拍照识别时也能补照片；这张照片只作为创建时的
  /// `avatarObjectKey`，不能覆盖用户已经填好的类型 / 品种 / 毛色 / 年龄阶段。
  Future<FirstUsePetPhotoUploadResult> uploadPetPhoto({
    required Uint8List photoData,
    RequestCancellation? cancellation,
  });

  Future<FirstUseActionResult> acceptSharedPet({
    required String invitationCode,
    RequestCancellation? cancellation,
  });

  Future<FirstUsePreviewResult> previewSharedPet({
    required String invitationCode,
    RequestCancellation? cancellation,
  });
}

/// 支持在**建档时写入年龄阶段**的仓储能力（生产 `RemoteFirstUseRepository` 实现）。
///
/// 年龄阶段仍单独用接口能力探测：不让旧替身因为多一个参数全部编译不过；
/// 不实现它的仓储自动退回不带 `ageStage` 的 [FirstUseRepository.createPet]。
abstract interface class PetAgeStageCreatePetRepository {
  Future<FirstUseActionResult> createPetWithAgeStage({
    required String name,
    required PetSpecies species,
    required PetBirthMonth birthMonth,
    PetSex? sex,
    String? breed,
    String? avatarObjectKey,
    double? weightKg,
    PetAgeStage? ageStage,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  });
}

/// 建档时统一走这个入口：仓储支持 [PetAgeStageCreatePetRepository] 就带 `ageStage`，
/// 否则退回原来的 [FirstUseRepository.createPet]（测试 / 预览替身、未实现平台）。
extension PetAgeStageCreatePet on FirstUseRepository {
  Future<FirstUseActionResult> createPetWithAgeStage({
    required String name,
    required PetSpecies species,
    required PetBirthMonth birthMonth,
    PetSex? sex,
    String? breed,
    String? avatarObjectKey,
    double? weightKg,
    PetAgeStage? ageStage,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) {
    final repository = this;
    if (repository is PetAgeStageCreatePetRepository) {
      // 必须显式转型再调：`repository` 的静态类型仍是 FirstUseRepository，而它没有
      // 这个成员，直接 `repository.createPetWithAgeStage(...)` 会再次解析到本扩展
      // 自己（扩展方法在静态类型查不到成员时才生效），等于无限递归 → 保存时爆栈。
      return (repository as PetAgeStageCreatePetRepository)
          .createPetWithAgeStage(
            name: name,
            species: species,
            birthMonth: birthMonth,
            sex: sex,
            breed: breed,
            avatarObjectKey: avatarObjectKey,
            weightKg: weightKg,
            ageStage: ageStage,
            idempotencyKey: idempotencyKey,
            cancellation: cancellation,
          );
    }
    return createPet(
      name: name,
      species: species,
      birthMonth: birthMonth,
      sex: sex,
      breed: breed,
      avatarObjectKey: avatarObjectKey,
      weightKg: weightKg,
      idempotencyKey: idempotencyKey,
      cancellation: cancellation,
    );
  }
}

typedef IdempotencyKeyFactory = String Function();

final class RemoteFirstUseRepository
    implements FirstUseRepository, PetAgeStageCreatePetRepository {
  RemoteFirstUseRepository(
    this._api, {
    IdempotencyKeyFactory? idempotencyKeyFactory,
    DateTime Function()? now,
  }) : _idempotencyKeyFactory =
           idempotencyKeyFactory ?? SecureUuidV7Generator().generate,
       _now = now ?? DateTime.now;

  final FirstUseApi _api;
  final IdempotencyKeyFactory _idempotencyKeyFactory;
  final DateTime Function() _now;

  @override
  Future<FirstUseActionResult> createPet({
    required String name,
    required PetSpecies species,
    required PetBirthMonth birthMonth,
    PetSex? sex,
    String? breed,
    String? avatarObjectKey,
    double? weightKg,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) => createPetWithAgeStage(
    name: name,
    species: species,
    birthMonth: birthMonth,
    sex: sex,
    breed: breed,
    avatarObjectKey: avatarObjectKey,
    weightKg: weightKg,
    idempotencyKey: idempotencyKey,
    cancellation: cancellation,
  );

  @override
  Future<FirstUseActionResult> createPetWithAgeStage({
    required String name,
    required PetSpecies species,
    required PetBirthMonth birthMonth,
    PetSex? sex,
    String? breed,
    String? avatarObjectKey,
    double? weightKg,
    PetAgeStage? ageStage,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) {
    final trimmedBreed = breed?.trim();
    final avatar = avatarObjectKey?.trim();
    return _perform(
      () => _api.createPet(
        CreateFirstPetRequestDto(
          name: name.trim(),
          species: species,
          birthMonth: birthMonth,
          ageYears: birthMonth.ageYearsAt(_now()),
          sex: sex,
          breed: trimmedBreed == null || trimmedBreed.isEmpty
              ? null
              : trimmedBreed,
          avatarObjectKey: avatar == null || avatar.isEmpty ? null : avatar,
          // 选填体重：null 保持"未填写"，有值时随建档一次写入服务端。
          weightKg: weightKg,
          // 2026-12-02：年龄阶段随建档下发（机器码）；服务端已回带该字段。
          ageStage: ageStage,
          // 同一份草稿的重试必须复用同一把幂等键：调用方（庆祝页）在草稿内容
          // 变化时换新键，这里只负责在没给键时兜底生成。
          idempotencyKey: idempotencyKey ?? _idempotencyKeyFactory(),
        ),
        cancellation: cancellation,
      ),
    );
  }

  @override
  Future<FirstUseRecognitionResult> recognizePetPhoto({
    required Uint8List photoData,
    RequestCancellation? cancellation,
  }) async {
    final mimeType = _petPhotoMimeType(photoData);
    if (mimeType == null) {
      return const FirstUseRecognitionFailed(
        FirstUseFailure(kind: FirstUseFailureKind.validation),
      );
    }
    if (photoData.length > 5 * 1024 * 1024) {
      return const FirstUseRecognitionFailed(
        FirstUseFailure(kind: FirstUseFailureKind.validation),
      );
    }
    return _performRecognition(() async {
      final uploaded = await _api.uploadPetPhoto(
        UploadPetPhotoRequestDto(
          photoData: photoData,
          mimeType: mimeType,
          idempotencyKey: _idempotencyKeyFactory(),
        ),
        cancellation: cancellation,
      );
      final recognized = await _api.recognizePetPhoto(
        RecognizePetPhotoRequestDto(
          imageUrl: uploaded.imageUrl,
          objectKey: uploaded.objectKey,
          idempotencyKey: _idempotencyKeyFactory(),
        ),
        cancellation: cancellation,
      );
      return recognized.toDomain();
    });
  }

  @override
  Future<FirstUsePetPhotoUploadResult> uploadPetPhoto({
    required Uint8List photoData,
    RequestCancellation? cancellation,
  }) async {
    final mimeType = _petPhotoMimeType(photoData);
    if (mimeType == null) {
      return const FirstUsePetPhotoUploadFailed(
        FirstUseFailure(kind: FirstUseFailureKind.validation),
      );
    }
    if (photoData.length > 5 * 1024 * 1024) {
      return const FirstUsePetPhotoUploadFailed(
        FirstUseFailure(kind: FirstUseFailureKind.validation),
      );
    }
    return _performPetPhotoUpload(() async {
      final uploaded = await _api.uploadPetPhoto(
        UploadPetPhotoRequestDto(
          photoData: photoData,
          mimeType: mimeType,
          idempotencyKey: _idempotencyKeyFactory(),
        ),
        cancellation: cancellation,
      );
      return uploaded.objectKey;
    });
  }

  @override
  Future<FirstUseActionResult> acceptSharedPet({
    required String invitationCode,
    RequestCancellation? cancellation,
  }) {
    return _perform(
      () => _api.acceptPetShare(
        AcceptPetShareRequestDto(
          invitationCode: invitationCode.trim(),
          idempotencyKey: _idempotencyKeyFactory(),
        ),
        cancellation: cancellation,
      ),
    );
  }

  @override
  Future<FirstUsePreviewResult> previewSharedPet({
    required String invitationCode,
    RequestCancellation? cancellation,
  }) {
    return _performPreview(
      () => _api.previewPetShare(
        invitationCode.trim(),
        cancellation: cancellation,
      ),
    );
  }

  Future<FirstUseActionResult> _perform(
    Future<HomePetDto> Function() request,
  ) async {
    try {
      return FirstUseActionSucceeded((await request()).toDomain());
    } on ApiException catch (error, stackTrace) {
      return FirstUseActionFailed(_mapApiFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return FirstUseActionFailed(
        FirstUseFailure(
          kind: FirstUseFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on SessionStoreException catch (error) {
      return FirstUseActionFailed(
        FirstUseFailure(
          kind: FirstUseFailureKind.sessionStorage,
          cause: error.cause,
          stackTrace: error.stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return FirstUseActionFailed(
        FirstUseFailure(
          kind: FirstUseFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  Future<FirstUsePreviewResult> _performPreview(
    Future<PetSharePreviewDto> Function() request,
  ) async {
    try {
      return FirstUsePreviewSucceeded((await request()).toDomain());
    } on ApiException catch (error, stackTrace) {
      return FirstUsePreviewFailed(_mapApiFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return FirstUsePreviewFailed(
        FirstUseFailure(
          kind: FirstUseFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on SessionStoreException catch (error) {
      return FirstUsePreviewFailed(
        FirstUseFailure(
          kind: FirstUseFailureKind.sessionStorage,
          cause: error.cause,
          stackTrace: error.stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return FirstUsePreviewFailed(
        FirstUseFailure(
          kind: FirstUseFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  Future<FirstUseRecognitionResult> _performRecognition(
    Future<PetPhotoRecognition> Function() request,
  ) async {
    try {
      return FirstUseRecognitionSucceeded(await request());
    } on ApiException catch (error, stackTrace) {
      return FirstUseRecognitionFailed(_mapApiFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return FirstUseRecognitionFailed(
        FirstUseFailure(
          kind: FirstUseFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on SessionStoreException catch (error) {
      return FirstUseRecognitionFailed(
        FirstUseFailure(
          kind: FirstUseFailureKind.sessionStorage,
          cause: error.cause,
          stackTrace: error.stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return FirstUseRecognitionFailed(
        FirstUseFailure(
          kind: FirstUseFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  Future<FirstUsePetPhotoUploadResult> _performPetPhotoUpload(
    Future<String> Function() request,
  ) async {
    try {
      return FirstUsePetPhotoUploadSucceeded(await request());
    } on ApiException catch (error, stackTrace) {
      return FirstUsePetPhotoUploadFailed(_mapApiFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return FirstUsePetPhotoUploadFailed(
        FirstUseFailure(
          kind: FirstUseFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on SessionStoreException catch (error) {
      return FirstUsePetPhotoUploadFailed(
        FirstUseFailure(
          kind: FirstUseFailureKind.sessionStorage,
          cause: error.cause,
          stackTrace: error.stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return FirstUsePetPhotoUploadFailed(
        FirstUseFailure(
          kind: FirstUseFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  FirstUseFailure _mapApiFailure(
    ApiException exception,
    StackTrace stackTrace,
  ) {
    return switch (exception.failure) {
      ApiCancelledFailure() => const FirstUseFailure(
        kind: FirstUseFailureKind.cancelled,
      ),
      ApiTimeoutFailure() => FirstUseFailure(
        kind: FirstUseFailureKind.timeout,
        cause: exception,
        stackTrace: stackTrace,
      ),
      ApiConnectionFailure() => FirstUseFailure(
        kind: FirstUseFailureKind.connection,
        cause: exception,
        stackTrace: stackTrace,
      ),
      ApiUnsupportedFailure() => FirstUseFailure(
        kind: FirstUseFailureKind.unsupportedPlatform,
        cause: exception,
        stackTrace: stackTrace,
      ),
      ApiContractFailure() => FirstUseFailure(
        kind: FirstUseFailureKind.contract,
        cause: exception,
        stackTrace: stackTrace,
      ),
      ApiServerFailure(:final statusCode, :final code) => FirstUseFailure(
        kind: _serverFailureKind(statusCode, code),
        serverCode: code,
        cause: exception,
        stackTrace: stackTrace,
      ),
    };
  }

  FirstUseFailureKind _serverFailureKind(int statusCode, String? code) {
    return switch (code) {
      'USER_REQUEST_FIELD_INVALID' ||
      'USER_PET_NAME_SENSITIVE' ||
      'REQUEST_INVALID' => FirstUseFailureKind.validation,
      'AUTH_UNAUTHENTICATED' ||
      'AUTH_REFRESH_TOKEN_INVALID' => FirstUseFailureKind.unauthenticated,
      'AUTH_PERMISSION_DENIED' ||
      'USER_PET_ACCESS_DENIED' => FirstUseFailureKind.permissionDenied,
      'USER_PET_SHARE_INVITATION_NOT_FOUND' =>
        FirstUseFailureKind.invitationNotFound,
      'USER_PET_SHARE_SELF' => FirstUseFailureKind.shareSelf,
      'USER_PET_SHARE_ALREADY_MEMBER' => FirstUseFailureKind.alreadyMember,
      'USER_PET_LIMIT_REACHED' => FirstUseFailureKind.petLimitReached,
      'USER_PET_SHARE_CAREGIVER_LIMIT_REACHED' =>
        FirstUseFailureKind.caregiverLimitReached,
      'USER_IDEMPOTENCY_CONFLICT' => FirstUseFailureKind.idempotencyConflict,
      'USER_PHOTO_RECOGNITION_IN_PROGRESS' =>
        FirstUseFailureKind.photoRecognitionInProgress,
      'USER_PET_NOT_RECOGNIZED' => FirstUseFailureKind.photoNotRecognized,
      'AUTH_RATE_LIMITED' || 'RATE_LIMITED' => FirstUseFailureKind.rateLimited,
      'REQUEST_CANCELED' => FirstUseFailureKind.cancelled,
      'UPSTREAM_TIMEOUT' => FirstUseFailureKind.timeout,
      'UPSTREAM_UNAVAILABLE' ||
      'AUTH_SERVICE_UNAVAILABLE' ||
      'USER_DEPENDENCY_FAILED' ||
      'AUTH_INTERNAL' ||
      'INTERNAL_ERROR' => FirstUseFailureKind.serviceUnavailable,
      _ when statusCode == 401 => FirstUseFailureKind.unauthenticated,
      _ when statusCode == 403 => FirstUseFailureKind.permissionDenied,
      _ when statusCode == 429 => FirstUseFailureKind.rateLimited,
      _ when statusCode >= 500 => FirstUseFailureKind.serviceUnavailable,
      _ => FirstUseFailureKind.unknown,
    };
  }
}

final class UnavailableFirstUseRepository implements FirstUseRepository {
  const UnavailableFirstUseRepository();

  @override
  Future<FirstUseActionResult> createPet({
    required String name,
    required PetSpecies species,
    required PetBirthMonth birthMonth,
    PetSex? sex,
    String? breed,
    String? avatarObjectKey,
    double? weightKg,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    return const FirstUseActionFailed(
      FirstUseFailure(kind: FirstUseFailureKind.unsupportedPlatform),
    );
  }

  @override
  Future<FirstUseRecognitionResult> recognizePetPhoto({
    required Uint8List photoData,
    RequestCancellation? cancellation,
  }) async {
    return const FirstUseRecognitionFailed(
      FirstUseFailure(kind: FirstUseFailureKind.unsupportedPlatform),
    );
  }

  @override
  Future<FirstUsePetPhotoUploadResult> uploadPetPhoto({
    required Uint8List photoData,
    RequestCancellation? cancellation,
  }) async {
    return const FirstUsePetPhotoUploadFailed(
      FirstUseFailure(kind: FirstUseFailureKind.unsupportedPlatform),
    );
  }

  @override
  Future<FirstUseActionResult> acceptSharedPet({
    required String invitationCode,
    RequestCancellation? cancellation,
  }) async {
    return const FirstUseActionFailed(
      FirstUseFailure(kind: FirstUseFailureKind.unsupportedPlatform),
    );
  }

  @override
  Future<FirstUsePreviewResult> previewSharedPet({
    required String invitationCode,
    RequestCancellation? cancellation,
  }) async {
    return const FirstUsePreviewFailed(
      FirstUseFailure(kind: FirstUseFailureKind.unsupportedPlatform),
    );
  }
}

/// Explicit local implementation for widget previews and visual regression
/// tests. It is never assembled by the production Riverpod graph.
final class PreviewFirstUseRepository implements FirstUseRepository {
  const PreviewFirstUseRepository();

  @override
  Future<FirstUseActionResult> createPet({
    required String name,
    required PetSpecies species,
    required PetBirthMonth birthMonth,
    PetSex? sex,
    String? breed,
    String? avatarObjectKey,
    double? weightKg,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const FirstUseActionFailed(
        FirstUseFailure(kind: FirstUseFailureKind.cancelled),
      );
    }
    return FirstUseActionSucceeded(
      FirstUsePet(
        petId: 'preview-pet',
        name: name,
        species: species,
        relationship: PetRelationship.owner,
        birthDate: birthMonth.firstDayUtc,
        ageYears: birthMonth.ageYearsAt(DateTime.now()),
        sex: sex ?? PetSex.unknown,
        breed: breed,
      ),
    );
  }

  @override
  Future<FirstUseRecognitionResult> recognizePetPhoto({
    required Uint8List photoData,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const FirstUseRecognitionFailed(
        FirstUseFailure(kind: FirstUseFailureKind.cancelled),
      );
    }
    return const FirstUseRecognitionSucceeded(
      PetPhotoRecognition(
        avatarObjectKey: 'preview-pet-avatar',
        imageUrl: 'https://preview.invalid/pets/preview-avatar.jpg',
        species: PetSpecies.dog,
        breed: '萨摩耶',
        confidence: 0.96,
      ),
    );
  }

  @override
  Future<FirstUsePetPhotoUploadResult> uploadPetPhoto({
    required Uint8List photoData,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const FirstUsePetPhotoUploadFailed(
        FirstUseFailure(kind: FirstUseFailureKind.cancelled),
      );
    }
    return const FirstUsePetPhotoUploadSucceeded('preview-pet-avatar');
  }

  @override
  Future<FirstUseActionResult> acceptSharedPet({
    required String invitationCode,
    RequestCancellation? cancellation,
  }) async {
    return const FirstUseActionSucceeded(
      FirstUsePet(
        petId: 'preview-shared-pet',
        name: '雪球',
        species: PetSpecies.dog,
        relationship: PetRelationship.caregiver,
        ageYears: 2,
        sex: PetSex.male,
        breed: '萨摩耶',
        sharedByDisplayName: '林知夏',
      ),
    );
  }

  @override
  Future<FirstUsePreviewResult> previewSharedPet({
    required String invitationCode,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const FirstUsePreviewFailed(
        FirstUseFailure(kind: FirstUseFailureKind.cancelled),
      );
    }
    final now = DateTime.now().toUtc();
    return FirstUsePreviewSucceeded(
      PetSharePreview(
        pet: const FirstUsePet(
          petId: 'preview-shared-pet',
          name: '雪球',
          species: PetSpecies.dog,
          relationship: PetRelationship.caregiver,
          ageYears: 2,
          sex: PetSex.male,
          breed: '萨摩耶',
          sharedByDisplayName: '林知夏',
        ),
        expiresAt: now.add(const Duration(seconds: 600)),
        serverTime: now,
      ),
    );
  }
}

final class SecureUuidV7Generator {
  SecureUuidV7Generator({Random? random, DateTime Function()? now})
    : _random = random ?? Random.secure(),
      _now = now ?? DateTime.now;

  final Random _random;
  final DateTime Function() _now;

  String generate() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    final timestamp = _now().millisecondsSinceEpoch;
    if (timestamp < 0 || timestamp > 0xffffffffffff) {
      throw StateError('UUID v7 timestamp is outside the 48-bit range.');
    }
    bytes[0] = (timestamp >> 40) & 0xff;
    bytes[1] = (timestamp >> 32) & 0xff;
    bytes[2] = (timestamp >> 24) & 0xff;
    bytes[3] = (timestamp >> 16) & 0xff;
    bytes[4] = (timestamp >> 8) & 0xff;
    bytes[5] = timestamp & 0xff;
    bytes[6] = (bytes[6] & 0x0f) | 0x70;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-'
        '${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }
}

String? _petPhotoMimeType(Uint8List bytes) {
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return 'image/png';
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return 'image/webp';
  }
  return null;
}
