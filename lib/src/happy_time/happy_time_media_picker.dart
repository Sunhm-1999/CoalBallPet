import 'package:flutter/material.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

import '../config/app_config.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_asset_picker.dart';
import 'happy_time_capture_file.dart';
import 'happy_time_memory_models.dart';
import 'happy_time_messages.dart';

/// 从手机相册挑一组可发布的照片或一段视频。
Future<List<HappyTimeMemoryMediaSource>?> pickHappyTimeAlbumMedia(
  BuildContext context, {
  required AppLanguage language,
  required HappyTimeMessageCatalog messages,
}) async {
  final assets = await pickPetAlbumAssets(
    context,
    requestType: RequestType.common,
    language: language,
    pickerConfig: petAssetPickerConfig(
      maxAssets: 9,
      requestType: RequestType.common,
      enableLivePhoto: false,
      language: language,
    ),
  );
  if (assets == null || assets.isEmpty) return null;

  final hasVideo = assets.any((asset) => asset.type == AssetType.video);
  if (hasVideo && assets.length > 1) {
    if (context.mounted) {
      showFurballToast(
        context,
        message: messages.mixedMediaSelectionToast,
        variant: FurballToastVariant.error,
      );
    }
    return null;
  }

  final result = <HappyTimeMemoryMediaSource>[];
  for (var index = 0; index < assets.length; index++) {
    final asset = assets[index];
    try {
      final file = await asset.file;
      if (file == null) continue;
      final isVideo = asset.type == AssetType.video;
      var thumbnailPath = '';
      if (isVideo) {
        final thumbnail = await asset.thumbnailDataWithSize(
          const ThumbnailSize.square(720),
          format: ThumbnailFormat.jpeg,
          quality: 82,
        );
        if (thumbnail != null) {
          thumbnailPath =
              await saveHappyTimeTemporaryImage(
                thumbnail,
                prefix: 'video_cover_$index',
              ) ??
              '';
        }
      }
      result.add(
        HappyTimeMemoryMediaSource(
          sourceId: 'album-${asset.id}',
          kind: isVideo
              ? HappyTimeMemoryMediaKind.video
              : HappyTimeMemoryMediaKind.photo,
          capturedAt: asset.createDateTime,
          localPath: file.path,
          thumbnailLocalPath: thumbnailPath.isEmpty ? null : thumbnailPath,
          durationMs: isVideo ? asset.duration * 1000 : 0,
        ),
      );
    } on Object {
      continue;
    }
  }

  if (result.isEmpty) {
    if (context.mounted) {
      showFurballToast(
        context,
        message: messages.albumSelectionFailedToast,
        variant: FurballToastVariant.error,
      );
    }
    return null;
  }
  return result;
}
