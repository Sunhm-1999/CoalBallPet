import '../first_use/first_use_repository.dart' show SecureUuidV7Generator;
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'pet_share_api.dart';
import 'pet_share_models.dart';

enum PetShareFailureKind {
  cancelled,
  unauthenticated,
  permissionDenied,
  notFound,
  rateLimited,
  timeout,
  connection,
  serviceUnavailable,
  contract,
  unsupportedPlatform,
  unknown,
}

final class PetShareFailure {
  const PetShareFailure({
    required this.kind,
    this.serverCode,
    this.cause,
    this.stackTrace,
  });

  final PetShareFailureKind kind;
  final String? serverCode;
  final Object? cause;
  final StackTrace? stackTrace;
}

sealed class PetShareOverviewResult {
  const PetShareOverviewResult();
}

final class PetShareOverviewSucceeded extends PetShareOverviewResult {
  const PetShareOverviewSucceeded(this.overview);

  final PetShareOverview overview;
}

final class PetShareOverviewFailed extends PetShareOverviewResult {
  const PetShareOverviewFailed(this.failure);

  final PetShareFailure failure;
}

sealed class PetShareInvitationResult {
  const PetShareInvitationResult();
}

final class PetShareInvitationSucceeded extends PetShareInvitationResult {
  const PetShareInvitationSucceeded(this.invitation);

  final PetShareInvitation invitation;
}

final class PetShareInvitationFailed extends PetShareInvitationResult {
  const PetShareInvitationFailed(this.failure);

  final PetShareFailure failure;
}

sealed class PetShareActionResult {
  const PetShareActionResult();
}

final class PetShareActionSucceeded extends PetShareActionResult {
  const PetShareActionSucceeded();
}

final class PetShareActionFailed extends PetShareActionResult {
  const PetShareActionFailed(this.failure);

  final PetShareFailure failure;
}

typedef PetShareIdempotencyKeyFactory = String Function();

abstract interface class PetShareRepository {
  Future<PetShareOverviewResult> getOverview({
    required String petId,
    RequestCancellation? cancellation,
  });

  Future<PetShareInvitationResult> refreshInvitation({
    required String petId,
    RequestCancellation? cancellation,
  });

  Future<PetShareActionResult> removeCaregiver({
    required String petId,
    required String memberUserUid,
    RequestCancellation? cancellation,
  });

  /// 退出当前账号对 [petId] 的分享（照护）关系。
  ///
  /// 只撤销本人那条关系，宠物档案与所有者数据不受影响；重复提交服务端返回
  /// `USER_PET_CAREGIVER_NOT_FOUND`（映射为 [PetShareFailureKind.notFound]），
  /// 不做静默成功。
  Future<PetShareActionResult> leaveSharedPet({
    required String petId,
    RequestCancellation? cancellation,
  });
}

final class RemotePetShareRepository implements PetShareRepository {
  RemotePetShareRepository(
    this._api, {
    PetShareIdempotencyKeyFactory? idempotencyKeyFactory,
  }) : _idempotencyKeyFactory =
           idempotencyKeyFactory ?? SecureUuidV7Generator().generate;

  final PetShareApi _api;
  final PetShareIdempotencyKeyFactory _idempotencyKeyFactory;

  @override
  Future<PetShareOverviewResult> getOverview({
    required String petId,
    RequestCancellation? cancellation,
  }) {
    return _performOverview(
      () => _api.getOverview(petId: petId, cancellation: cancellation),
    );
  }

  @override
  Future<PetShareInvitationResult> refreshInvitation({
    required String petId,
    RequestCancellation? cancellation,
  }) {
    return _performInvitation(
      () => _api.refreshInvitation(
        petId: petId,
        idempotencyKey: _idempotencyKeyFactory(),
        cancellation: cancellation,
      ),
    );
  }

  @override
  Future<PetShareActionResult> removeCaregiver({
    required String petId,
    required String memberUserUid,
    RequestCancellation? cancellation,
  }) {
    return _performAction(
      () => _api.removeCaregiver(
        petId: petId,
        memberUserUid: memberUserUid,
        cancellation: cancellation,
      ),
    );
  }

  @override
  Future<PetShareActionResult> leaveSharedPet({
    required String petId,
    RequestCancellation? cancellation,
  }) {
    return _performAction(
      () => _api.leaveSharedPet(petId: petId, cancellation: cancellation),
    );
  }

  Future<PetShareOverviewResult> _performOverview(
    Future<PetShareOverviewDto> Function() request,
  ) async {
    try {
      return PetShareOverviewSucceeded((await request()).toDomain());
    } on ApiException catch (error, stackTrace) {
      return PetShareOverviewFailed(_mapFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return PetShareOverviewFailed(
        PetShareFailure(
          kind: PetShareFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return PetShareOverviewFailed(
        PetShareFailure(
          kind: PetShareFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  Future<PetShareInvitationResult> _performInvitation(
    Future<PetShareInvitationDto> Function() request,
  ) async {
    try {
      return PetShareInvitationSucceeded((await request()).toDomain());
    } on ApiException catch (error, stackTrace) {
      return PetShareInvitationFailed(_mapFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return PetShareInvitationFailed(
        PetShareFailure(
          kind: PetShareFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return PetShareInvitationFailed(
        PetShareFailure(
          kind: PetShareFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  Future<PetShareActionResult> _performAction(
    Future<void> Function() request,
  ) async {
    try {
      await request();
      return const PetShareActionSucceeded();
    } on ApiException catch (error, stackTrace) {
      return PetShareActionFailed(_mapFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return PetShareActionFailed(
        PetShareFailure(
          kind: PetShareFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return PetShareActionFailed(
        PetShareFailure(
          kind: PetShareFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  PetShareFailure _mapFailure(ApiException exception, StackTrace stackTrace) {
    return switch (exception.failure) {
      ApiCancelledFailure() => const PetShareFailure(
        kind: PetShareFailureKind.cancelled,
      ),
      ApiTimeoutFailure() => PetShareFailure(
        kind: PetShareFailureKind.timeout,
        cause: exception,
        stackTrace: stackTrace,
      ),
      ApiConnectionFailure() => PetShareFailure(
        kind: PetShareFailureKind.connection,
        cause: exception,
        stackTrace: stackTrace,
      ),
      ApiUnsupportedFailure() => PetShareFailure(
        kind: PetShareFailureKind.unsupportedPlatform,
        cause: exception,
        stackTrace: stackTrace,
      ),
      ApiContractFailure() => PetShareFailure(
        kind: PetShareFailureKind.contract,
        cause: exception,
        stackTrace: stackTrace,
      ),
      ApiServerFailure(:final statusCode, :final code) => PetShareFailure(
        kind: _serverFailureKind(statusCode, code),
        serverCode: code,
        cause: exception,
        stackTrace: stackTrace,
      ),
    };
  }

  PetShareFailureKind _serverFailureKind(int statusCode, String? code) {
    return switch (code) {
      'REQUEST_INVALID' => PetShareFailureKind.contract,
      'AUTH_UNAUTHENTICATED' ||
      'AUTH_REFRESH_TOKEN_INVALID' => PetShareFailureKind.unauthenticated,
      'AUTH_PERMISSION_DENIED' ||
      'USER_PET_ACCESS_DENIED' => PetShareFailureKind.permissionDenied,
      'USER_PET_NOT_FOUND' ||
      'USER_PET_CAREGIVER_NOT_FOUND' => PetShareFailureKind.notFound,
      'AUTH_RATE_LIMITED' || 'RATE_LIMITED' => PetShareFailureKind.rateLimited,
      'REQUEST_CANCELED' => PetShareFailureKind.cancelled,
      'UPSTREAM_TIMEOUT' => PetShareFailureKind.timeout,
      'UPSTREAM_UNAVAILABLE' ||
      'AUTH_SERVICE_UNAVAILABLE' ||
      'USER_DEPENDENCY_FAILED' ||
      'AUTH_INTERNAL' ||
      'INTERNAL_ERROR' => PetShareFailureKind.serviceUnavailable,
      _ when statusCode == 401 => PetShareFailureKind.unauthenticated,
      _ when statusCode == 403 => PetShareFailureKind.permissionDenied,
      _ when statusCode == 404 => PetShareFailureKind.notFound,
      _ when statusCode == 429 => PetShareFailureKind.rateLimited,
      _ when statusCode >= 500 => PetShareFailureKind.serviceUnavailable,
      _ => PetShareFailureKind.unknown,
    };
  }
}

/// Explicit deterministic implementation for previews and widget tests. It is
/// never assembled by the production Riverpod graph.
final class PreviewPetShareRepository implements PetShareRepository {
  const PreviewPetShareRepository();

  static const _invitationCode = 'abcDEF1234567890_-abcdefghijklmnopqrstuvwxy';

  @override
  Future<PetShareOverviewResult> getOverview({
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const PetShareOverviewFailed(
        PetShareFailure(kind: PetShareFailureKind.cancelled),
      );
    }
    return const PetShareOverviewSucceeded(
      PetShareOverview(
        petId: 'preview-pet',
        petName: '毛球',
        members: [
          PetShareMember(
            memberUserUid: 'preview-member-lin',
            displayName: '林知夏',
            joinedAt: null,
          ),
          PetShareMember(
            memberUserUid: 'preview-member-mom',
            displayName: '妈妈',
            joinedAt: null,
          ),
        ],
        total: 2,
        page: 1,
        pageSize: 20,
      ),
    );
  }

  @override
  Future<PetShareInvitationResult> refreshInvitation({
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const PetShareInvitationFailed(
        PetShareFailure(kind: PetShareFailureKind.cancelled),
      );
    }
    final now = DateTime.now().toUtc();
    return PetShareInvitationSucceeded(
      PetShareInvitation(
        petId: petId,
        qrPayload:
            'furball-home://pet-share?v=1&invitationCode=$_invitationCode',
        expiresAt: now.add(const Duration(seconds: 600)),
        serverTime: now,
      ),
    );
  }

  @override
  Future<PetShareActionResult> removeCaregiver({
    required String petId,
    required String memberUserUid,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const PetShareActionFailed(
        PetShareFailure(kind: PetShareFailureKind.cancelled),
      );
    }
    return const PetShareActionSucceeded();
  }

  @override
  Future<PetShareActionResult> leaveSharedPet({
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const PetShareActionFailed(
        PetShareFailure(kind: PetShareFailureKind.cancelled),
      );
    }
    return const PetShareActionSucceeded();
  }
}
