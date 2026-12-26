import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/camera_providers.dart';
import '../camera/pet_camera.dart';

abstract interface class PetShareScannerBuilder {
  Widget build(ValueChanged<String> onInvitation);
}

/// Camera-backed scanner used by previews and widget tests. It never emits an
/// invitation because the asset preview has no real barcode input.
final class PetCameraPetShareScannerBuilder implements PetShareScannerBuilder {
  const PetCameraPetShareScannerBuilder();

  @override
  Widget build(ValueChanged<String> onInvitation) {
    return const _PetCameraPetShareScanner();
  }
}

class _PetCameraPetShareScanner extends ConsumerWidget {
  const _PetCameraPetShareScanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final driverFactory =
        ref.read(petCameraDriverFactoryProvider) ?? createDevicePetCameraDriver;
    return PetCameraViewport(
      controller: PetCameraViewportController(),
      driverFactory: driverFactory,
      capturedPhoto: null,
      // 权限/相机失败提示跟随 App 语言。
      language: ref.watch(appLanguageProvider),
    );
  }
}
