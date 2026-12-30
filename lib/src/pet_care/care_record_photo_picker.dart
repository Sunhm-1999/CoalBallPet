import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

import '../config/app_config.dart';
import '../config/app_log.dart';
import '../widgets/pet_asset_picker.dart';

/// 照护事项表单「相册选照片」的唯一实现：可一次选多张，压成 JPEG 预览字节。
///
/// 相册入口仍走全 App 唯一的 [pickPetAlbumAssets]（权限、文案、主题色都在那里），
/// 不另起一套选图逻辑。
///
/// 本函数只返回预览字节，不写文件、不写 SharedPreferences，也不产生任何上传请求；
/// 需要落盘的照片由调用方（照护事项表单）交给 `CareArchivePhotoStore` 保存。
Future<List<Uint8List>> pickCareRecordPhotos(
  BuildContext context, {
  int maxAssets = 9,
  AppLanguage language = AppLanguage.chinese,
}) async {
  if (maxAssets <= 0) return const <Uint8List>[];
  final assets = await pickPetAlbumAssets(
    context,
    requestType: RequestType.image,
    language: language,
    pickerConfig: petAssetPickerConfig(
      maxAssets: maxAssets,
      requestType: RequestType.image,
      // 记录照片只用静态图，关掉 Live Photo，避免选到「一条视频 + 一张封面」。
      enableLivePhoto: false,
      language: language,
    ),
  );
  if (assets == null || assets.isEmpty) return const <Uint8List>[];
  final result = <Uint8List>[];
  for (final asset in assets) {
    if (asset.type != AssetType.image) continue;
    final bytes = await _readCareAssetBytes(asset);
    if (bytes != null && bytes.isNotEmpty) {
      result.add(bytes);
      if (result.length >= maxAssets) break;
    }
  }
  return result;
}

/// 单图版本：沿用旧表单的单张选择口径。
Future<Uint8List?> pickCareRecordPhoto(
  BuildContext context, {
  AppLanguage language = AppLanguage.chinese,
}) async {
  final photos = await pickCareRecordPhotos(
    context,
    maxAssets: 1,
    language: language,
  );
  return photos.isEmpty ? null : photos.first;
}

Future<Uint8List?> _readCareAssetBytes(AssetEntity asset) async {
  try {
    // 只做预览：长边 1440 足够铺满通栏卡片，也避免把几 MB 原图留在内存里。
    // 从高到低试几档质量，第一档落进 5 MiB 就收工（与原图尺寸无关）。
    for (final quality in const <int>[92, 85, 78, 70, 62]) {
      final bytes = await asset.thumbnailDataWithSize(
        const ThumbnailSize.square(1440),
        format: ThumbnailFormat.jpeg,
        quality: quality,
      );
      if (bytes == null || bytes.isEmpty) continue;
      if (bytes.length <= _maxBytes) return bytes;
    }
  } on Object catch (error) {
    appLog('Care record photo compress failed: $error');
  }
  return null;
}

/// 预览字节的体积上限（与服务端图片接口同一档，后续接入上传时不用再改）。
const int _maxBytes = 5 * 1024 * 1024;
