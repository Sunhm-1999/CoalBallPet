import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

import '../config/app_config.dart';
import '../widgets/pet_asset_picker.dart';

/// 拍照识别流程中的相册单选能力。
///
/// 页面只依赖本抽象；测试可注入 fake，真实实现负责把相册原图统一转成
/// 服务端支持的 JPEG，避免 iOS HEIC 等格式进入上传链路后被判为无效图片。
abstract interface class PetPhotoPicker {
  Future<Uint8List?> pickPhoto(BuildContext context);
}

/// 相册单选期间阻止重复拉起，并统一把读取失败转换为页面提示回调。
final class PetPhotoPickCoordinator {
  bool _active = false;

  Future<Uint8List?> pick({
    required PetPhotoPicker picker,
    required BuildContext context,
    required VoidCallback onFailure,
  }) async {
    if (_active) return null;
    _active = true;
    try {
      return await picker.pickPhoto(context);
    } on Object {
      onFailure();
      return null;
    } finally {
      _active = false;
    }
  }
}

final class PetPhotoPickerException implements Exception {
  const PetPhotoPickerException();
}

final class AlbumPetPhotoPicker implements PetPhotoPicker {
  const AlbumPetPhotoPicker({this.language = AppLanguage.chinese});

  /// 相册选择器与受限授权引导的语言；由 `camera_providers.dart` 按 App 语言注入。
  ///
  /// 默认中文：既有调用点与测试用的 `const AlbumPetPhotoPicker()` 语义不变。
  final AppLanguage language;

  static const int _maxPhotoBytes = 5 * 1024 * 1024;
  static const int _maxPhotoDimension = 1440;
  static const List<int> _jpegQualities = <int>[92, 85, 78, 70, 62];

  @override
  Future<Uint8List?> pickPhoto(BuildContext context) async {
    final asset = await pickSingleAlbumImage(context, language: language);
    if (asset == null) return null;

    if (asset.type != AssetType.image) {
      throw const PetPhotoPickerException();
    }
    for (final quality in _jpegQualities) {
      final bytes = await asset.thumbnailDataWithSize(
        const ThumbnailSize.square(_maxPhotoDimension),
        format: ThumbnailFormat.jpeg,
        quality: quality,
      );
      if (bytes == null || bytes.isEmpty) continue;
      if (bytes.length <= _maxPhotoBytes) return bytes;
    }
    throw const PetPhotoPickerException();
  }
}

/// 相册单选一张图片，返回它的**本地文件**（二维码图片分析用）。
///
/// 与 [AlbumPetPhotoPicker] 共用同一套选图口径（[pickSingleAlbumImage]：单选 /
/// 仅图片 / 关 Live Photo + 受限授权补救引导），区别只有返回值：二维码分析要的是
/// **磁盘路径**（`mobile_scanner` 的 `analyzeImage(path)` 只接受路径），所以这里
/// 不压缩、直接给原文件。相册选择器本身已经是全 App 唯一一份相册能力
/// （AGENTS §56/§57），不另起第二套选图实现。
///
/// 用户取消选择（含「仅选择部分照片」的补救引导）返回 `null`；选中了但拿不到
/// 文件时抛 [PetPhotoPickerException]，由调用方按「读取失败」提示。
Future<File?> pickAlbumPhotoFile(
  BuildContext context, {
  AppLanguage language = AppLanguage.chinese,
}) async {
  final asset = await pickSingleAlbumImage(context, language: language);
  if (asset == null) return null;
  final file = await asset.file;
  if (file == null) throw const PetPhotoPickerException();
  return file;
}

/// 拉起相册、**单选一张图片**（相册能力在全 App 的唯一入口）。
///
/// 这是「相册选图」两条消费路径（识别拍照要的 JPEG 字节、二维码分析要的文件）
/// 共用的第一步：同一份 `petAssetPickerConfig`、同一个相册入口
/// `pickPetAlbumAssets`（AGENTS §58：写入第二处使用方之前先收敛到一处）。打开
/// 就是完整相册，不做「部分授权」的判定与引导。返回 `null` 表示用户取消选择。
Future<AssetEntity?> pickSingleAlbumImage(
  BuildContext context, {
  AppLanguage language = AppLanguage.chinese,
}) async {
  final assets = await pickPetAlbumAssets(
    context,
    requestType: RequestType.image,
    language: language,
    pickerConfig: petAssetPickerConfig(
      maxAssets: 1,
      requestType: RequestType.image,
      enableLivePhoto: false,
      language: language,
    ),
  );
  if (assets == null || assets.isEmpty) return null;
  return assets.single;
}
