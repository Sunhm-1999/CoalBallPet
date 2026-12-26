import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'auth_models.dart';
import 'session_store.dart';

enum SessionRestoreState {
  noSession,
  authenticated,
  authenticatedWithoutPets,
  unauthenticated,
}

abstract interface class SessionRestorer {
  Future<SessionRestoreState> restore({RequestCancellation? cancellation});
}

abstract interface class SessionProfileSnapshot {
  UserProfile? get restoredProfile;
}

final class NoSessionRestorer implements SessionRestorer {
  const NoSessionRestorer();

  @override
  Future<SessionRestoreState> restore({
    RequestCancellation? cancellation,
  }) async => SessionRestoreState.noSession;
}

typedef SessionValidator =
    Future<void> Function({RequestCancellation? cancellation});
typedef SessionProfileValidator =
    Future<UserProfile> Function({RequestCancellation? cancellation});
typedef _SessionRestoreValidator =
    Future<UserProfile?> Function({RequestCancellation? cancellation});

final class SecureSessionRestorer
    implements SessionRestorer, SessionProfileSnapshot {
  SecureSessionRestorer({
    required SessionStore sessionStore,
    required SessionValidator validateSession,
    DateTime Function()? now,
  }) : this._(sessionStore, ({cancellation}) async {
         await validateSession(cancellation: cancellation);
         return null;
       }, now ?? DateTime.now);

  SecureSessionRestorer.withProfile({
    required SessionStore sessionStore,
    required SessionProfileValidator validateSession,
    DateTime Function()? now,
  }) : this._(
         sessionStore,
         ({cancellation}) async => validateSession(cancellation: cancellation),
         now ?? DateTime.now,
       );

  SecureSessionRestorer._(this._sessionStore, this._validateSession, this._now);

  final SessionStore _sessionStore;
  final _SessionRestoreValidator _validateSession;
  final DateTime Function() _now;
  UserProfile? _restoredProfile;

  @override
  UserProfile? get restoredProfile => _restoredProfile;

  @override
  Future<SessionRestoreState> restore({
    RequestCancellation? cancellation,
  }) async {
    _restoredProfile = null;
    try {
      if (cancellation?.isCancelled ?? false) {
        return SessionRestoreState.noSession;
      }
      final session = await _sessionStore.read();
      if (session == null) return SessionRestoreState.noSession;
      if (!_now().toUtc().isBefore(session.refreshExpiresAt)) {
        await _clearIfCurrent(session);
        return SessionRestoreState.unauthenticated;
      }

      try {
        final profile = await _validateSession(cancellation: cancellation);
        if (cancellation?.isCancelled ?? false) {
          return SessionRestoreState.noSession;
        }
        _restoredProfile = profile;
        return profile?.petCount == 0
            ? SessionRestoreState.authenticatedWithoutPets
            : SessionRestoreState.authenticated;
      } on ApiException catch (error) {
        if (error.failure is ApiCancelledFailure) {
          return SessionRestoreState.noSession;
        }
        if (_isInvalidSession(error)) {
          await _clearIfCurrent(session);
          return SessionRestoreState.unauthenticated;
        }

        // A temporary backend or network failure must not sign the user out.
        return SessionRestoreState.authenticated;
      }
    } on SessionStoreException {
      return SessionRestoreState.unauthenticated;
    }
  }

  Future<void> _clearIfCurrent(AuthSession session) async {
    final current = await _sessionStore.read();
    if (current?.refreshToken == session.refreshToken) {
      await _sessionStore.clear();
    }
  }

  bool _isInvalidSession(ApiException error) {
    return switch (error.failure) {
      ApiServerFailure(:final statusCode, :final code) =>
        code == 'AUTH_REFRESH_TOKEN_INVALID' ||
            (statusCode == 401 &&
                (code == 'AUTH_UNAUTHENTICATED' ||
                    code == 'COMMON_UNAUTHENTICATED')),
      _ => false,
    };
  }
}
