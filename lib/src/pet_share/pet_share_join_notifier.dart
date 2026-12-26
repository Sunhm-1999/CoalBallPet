import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../first_use/first_use_models.dart';
import '../first_use/first_use_repository.dart';
import '../network/api_transport_types.dart';

enum PetShareJoinPhase {
  idle,
  previewing,
  confirming,
  accepting,
  succeeded,
  failed,
}

final class PetShareJoinState {
  const PetShareJoinState({
    this.phase = PetShareJoinPhase.idle,
    this.preview,
    this.failure,
    this.acceptedPet,
    this.invitationCode,
  });

  final PetShareJoinPhase phase;
  final PetSharePreview? preview;
  final FirstUseFailure? failure;
  final FirstUsePet? acceptedPet;
  final String? invitationCode;
}

final class PetShareJoinNotifier extends Notifier<PetShareJoinState> {
  RequestCancellation? _cancellation;
  int _generation = 0;
  bool _disposed = false;

  PetShareJoinPhase get phase => state.phase;
  PetSharePreview? get preview => state.preview;
  FirstUseFailure? get failure => state.failure;
  FirstUsePet? get acceptedPet => state.acceptedPet;
  String? get invitationCode => state.invitationCode;

  @override
  PetShareJoinState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
      _cancellation?.cancel();
      _cancellation = null;
    });
    return const PetShareJoinState();
  }

  Future<void> start(String invitationCode) async {
    if (state.phase == PetShareJoinPhase.previewing ||
        state.phase == PetShareJoinPhase.accepting ||
        state.phase == PetShareJoinPhase.succeeded) {
      return;
    }
    final repository = ref.read(firstUseRepositoryProvider);
    if (repository == null) return;
    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    final generation = ++_generation;
    state = const PetShareJoinState(
      phase: PetShareJoinPhase.previewing,
      invitationCode: null,
    );

    final result = await repository.previewSharedPet(
      invitationCode: invitationCode,
      cancellation: cancellation,
    );
    if (_disposed || generation != _generation) return;
    _cancellation = null;
    switch (result) {
      case FirstUsePreviewSucceeded(:final preview):
        state = PetShareJoinState(
          phase: PetShareJoinPhase.confirming,
          preview: preview,
          invitationCode: invitationCode,
        );
      case FirstUsePreviewFailed(:final failure):
        state = PetShareJoinState(
          phase: PetShareJoinPhase.failed,
          failure: failure,
          invitationCode: invitationCode,
        );
    }
  }

  Future<void> confirm() async {
    final repository = ref.read(firstUseRepositoryProvider);
    final invitationCode = state.invitationCode;
    if (repository == null ||
        invitationCode == null ||
        state.phase != PetShareJoinPhase.confirming) {
      return;
    }
    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    final generation = ++_generation;
    state = PetShareJoinState(
      phase: PetShareJoinPhase.accepting,
      preview: state.preview,
      invitationCode: invitationCode,
    );

    final result = await repository.acceptSharedPet(
      invitationCode: invitationCode,
      cancellation: cancellation,
    );
    if (_disposed || generation != _generation) return;
    _cancellation = null;
    switch (result) {
      case FirstUseActionSucceeded(:final pet):
        state = PetShareJoinState(
          phase: PetShareJoinPhase.succeeded,
          preview: state.preview,
          acceptedPet: pet,
          invitationCode: invitationCode,
        );
      case FirstUseActionFailed(:final failure):
        state = PetShareJoinState(
          phase: PetShareJoinPhase.failed,
          preview: state.preview,
          failure: failure,
          invitationCode: invitationCode,
        );
    }
  }

  void retry() {
    if (_disposed || state.failure == null) return;
    if (state.preview == null) {
      final code = state.invitationCode;
      if (code == null) return;
      state = const PetShareJoinState();
      unawaited(start(code));
      return;
    }
    state = PetShareJoinState(
      phase: PetShareJoinPhase.confirming,
      preview: state.preview,
      invitationCode: state.invitationCode,
    );
  }
}

final petShareJoinStateProvider =
    NotifierProvider.autoDispose<PetShareJoinNotifier, PetShareJoinState>(
      PetShareJoinNotifier.new,
    );
