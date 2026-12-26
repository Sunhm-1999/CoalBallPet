import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../camera/album_photo_picker.dart';
import '../../camera/pet_camera.dart';
import '../../camera/qr_scanner.dart';
import 'app_providers.dart';

/// Camera driver overrides used by widget tests and preview routes.
final qrScannerDriverFactoryProvider = Provider<QrScannerDriverFactory?>(
  (ref) => null,
);

final petCameraDriverFactoryProvider = Provider<PetCameraDriverFactory?>(
  (ref) => null,
);

/// 宠物照片识别相册选择器；测试可覆盖为 fake。
///
/// 选择器与受限授权引导的语言跟随 App 语言（`appConfigProvider.language`）。
final petPhotoPickerProvider = Provider<PetPhotoPicker>(
  (ref) => AlbumPetPhotoPicker(language: ref.watch(appConfigProvider).language),
);
