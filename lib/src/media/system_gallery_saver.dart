import 'dart:io';
import 'dart:typed_data';

import 'package:photo_manager/photo_manager.dart';

/// 把图片写进**手机系统相册**。
///
/// 只写入手机系统相册 / 图片选择器，不经由 App 内媒体库。
abstract interface class SystemGallerySaver {
  /// 写入一张 PNG；失败抛 [SystemGallerySaveFailure]。
  Future<void> savePng(Uint8List bytes, {required String filename});

  /// 写入一段视频（本地文件）；失败抛 [SystemGallerySaveFailure]。
  ///
  /// 2026-11-24 新增：iOS 上快乐时光的「下载视频」用它落系统相册
  /// （iOS 的分享面板链路走不通，改用「下载」）。
  Future<void> saveVideo(File file, {String? title});
}

/// 保存失败（权限、平台不支持、相册写入异常）。UI 层只给一句提示，不区分细节。
final class SystemGallerySaveFailure implements Exception {
  const SystemGallerySaveFailure(this.reason);

  final String reason;

  @override
  String toString() => 'SystemGallerySaveFailure($reason)';
}

/// 走 `photo_manager` 的实现，平台口径：
///
/// - **Android 10+**：MediaStore 插入自己的图片，不需要任何权限；
/// - **Android 9 及以下**：需要 `WRITE_EXTERNAL_STORAGE`，而本工程 Manifest 把
///   它显式移除了（见 `AndroidManifest.xml` 的说明），这些机型上会失败并抛
///   [SystemGallerySaveFailure]；
/// - **iOS**：`PHAssetCreationRequest` 走「仅添加」授权（只申请 addOnly，不为了
///   存一张二维码去申请整库读取），对应 Info.plist 的
///   `NSPhotoLibraryAddUsageDescription`——缺这条文案会直接崩。
final class PhotoManagerSystemGallerySaver implements SystemGallerySaver {
  const PhotoManagerSystemGallerySaver();

  @override
  Future<void> savePng(Uint8List bytes, {required String filename}) async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      throw const SystemGallerySaveFailure('unsupported-platform');
    }
    if (Platform.isIOS) {
      final permission = await PhotoManager.requestPermissionExtend(
        requestOption: const PermissionRequestOption(
          iosAccessLevel: IosAccessLevel.addOnly,
        ),
      );
      if (!permission.hasAccess) {
        throw const SystemGallerySaveFailure('permission-denied');
      }
    }
    try {
      await PhotoManager.editor.saveImage(bytes, filename: filename);
    } on Object catch (error) {
      throw SystemGallerySaveFailure('$error');
    }
  }

  @override
  Future<void> saveVideo(File file, {String? title}) async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      throw const SystemGallerySaveFailure('unsupported-platform');
    }
    if (!file.existsSync() || file.lengthSync() == 0) {
      throw const SystemGallerySaveFailure('missing-file');
    }
    if (Platform.isIOS) {
      // 与 savePng 同一口径：只申请「仅添加」，不申请整库读取。
      final permission = await PhotoManager.requestPermissionExtend(
        requestOption: const PermissionRequestOption(
          iosAccessLevel: IosAccessLevel.addOnly,
        ),
      );
      if (!permission.hasAccess) {
        throw const SystemGallerySaveFailure('permission-denied');
      }
    }
    try {
      await PhotoManager.editor.saveVideo(file, title: title);
    } on Object catch (error) {
      throw SystemGallerySaveFailure('$error');
    }
  }
}
