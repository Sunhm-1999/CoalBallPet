import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

import '../config/app_config.dart';
import '../config/app_log.dart';
import '../widgets/pet_asset_picker.dart';

/// 护理记录页「相册选一张照片」的唯一实现：只取一张，压成 JPEG 预览字节。
///
/// 相册入口仍走全 App 唯一的 [pickPetAlbumAssets]（权限、文案、主题色都在那里），
/// 不另起一套选图逻辑。
///
/// **当前不落盘**：护理记录的服务端契约（`care_service_records`）没有图片字段，
/// 所以照片只在记录页里预览；等后端补上字段后再接上传 / 保存。这里不写文件、
/// 不写 SharedPreferences，也不产生任何上传请求。
Future<Uint8List?> pickCareRecordPhoto(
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
      // 记录照片只用静态图，关掉 Live Photo，避免选到「一条视频 + 一张封面」。
      enableLivePhoto: false,
      language: language,
    ),
  );
  if (assets == null || assets.isEmpty) return null;
  final asset = assets.first;
  if (asset.type != AssetType.image) return null;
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
