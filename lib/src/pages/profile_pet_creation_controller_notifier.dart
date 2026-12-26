import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/pet_sex.dart';

enum ProfilePetCreationStage { camera, captured, recognizing, profile }

final class ProfilePetCreationState {
  const ProfilePetCreationState({
    this.stage = ProfilePetCreationStage.camera,
    this.capturedPhoto,
    this.sex,
    this.sexHasError = false,
  });

  static const Object _unset = Object();

  final ProfilePetCreationStage stage;
  final Uint8List? capturedPhoto;
  final PetSex? sex;
  final bool sexHasError;

  ProfilePetCreationState copyWith({
    ProfilePetCreationStage? stage,
    Object? capturedPhoto = _unset,
    Object? sex = _unset,
    bool? sexHasError,
  }) {
    return ProfilePetCreationState(
      stage: stage ?? this.stage,
      capturedPhoto: identical(capturedPhoto, _unset)
          ? this.capturedPhoto
          : capturedPhoto as Uint8List?,
      sex: identical(sex, _unset) ? this.sex : sex as PetSex?,
      sexHasError: sexHasError ?? this.sexHasError,
    );
  }
}

final class ProfilePetCreationControllerNotifier
    extends Notifier<ProfilePetCreationState> {
  bool _disposed = false;
  int _recognitionGeneration = 0;

  @override
  ProfilePetCreationState build() {
    ref.onDispose(() {
      _disposed = true;
      _recognitionGeneration += 1;
    });
    return const ProfilePetCreationState();
  }

  void capturePhoto(Uint8List photo) {
    state = state.copyWith(
      capturedPhoto: photo,
      stage: ProfilePetCreationStage.captured,
    );
  }

  void retakePhoto() {
    state = state.copyWith(
      capturedPhoto: null,
      stage: ProfilePetCreationStage.camera,
    );
  }

  Future<void> recognize({required bool reduceMotion}) async {
    final generation = ++_recognitionGeneration;
    state = state.copyWith(stage: ProfilePetCreationStage.recognizing);
    if (!reduceMotion) {
      await Future<void>.delayed(const Duration(milliseconds: 720));
    }
    if (_disposed || generation != _recognitionGeneration) return;
    state = state.copyWith(stage: ProfilePetCreationStage.profile);
  }

  void backToCaptured() {
    _recognitionGeneration += 1;
    state = state.copyWith(stage: ProfilePetCreationStage.captured);
  }

  void setSex(PetSex value) {
    state = state.copyWith(sex: value, sexHasError: false);
  }

  void setSexError() {
    state = state.copyWith(sexHasError: true);
  }

  void close() {
    _recognitionGeneration += 1;
  }
}

final profilePetCreationStateProvider =
    NotifierProvider.autoDispose<
      ProfilePetCreationControllerNotifier,
      ProfilePetCreationState
    >(ProfilePetCreationControllerNotifier.new);
