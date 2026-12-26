import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

import '../config/app_config.dart';
import '../config/app_log.dart';
import '../first_use/first_use_repository.dart' show SecureUuidV7Generator;
import '../widgets/pet_asset_picker.dart';

/// 评价图片的一张「本地待上传」素材（2026-11-09 评价图片上传）。
///
/// 相册原图先进 [bytes] 这一层压缩，再交给 `MerchantApi.uploadReviewImage`；
/// `idempotencyKey` 在**选图时生成一次**，上传失败重试复用同一个键，服务端据此
/// 复用同一份图片而不是产生第二份。
final class MerchantReviewImageDraft {
  const MerchantReviewImageDraft({
    required this.bytes,
    required this.mimeType,
    required this.fileName,
    required this.idempotencyKey,
  });

  final Uint8List bytes;
  final String mimeType;
  final String fileName;
  final String idempotencyKey;
}

/// 评价图片的相册选图能力。
///
/// 页面只依赖本抽象；真实实现走全 App 唯一的相册入口 [pickPetAlbumAssets]
/// （AGENTS §56–§58：不另起一套相册权限 / 选材逻辑）。
abstract interface class MerchantReviewImagePicker {
  /// 拉起相册选图（最多 [maxCount] 张），返回压缩后的待上传素材。
  ///
  /// 用户取消、权限没补齐、或某张图读取 / 压缩失败时，只返回能用的那些；
  /// 全部失败 / 取消时返回空列表。
  Future<List<MerchantReviewImageDraft>> pick(
    BuildContext context, {
    required int maxCount,
  });
}

/// 真实实现：`wechat_assets_picker` 多选 + 统一转 JPEG（≤1440px、≤5 MiB）。
final class AlbumMerchantReviewImagePicker
    implements MerchantReviewImagePicker {
  const AlbumMerchantReviewImagePicker({this.language = AppLanguage.chinese});

  /// 相册与权限引导的语言；由 `merchantReviewImagePickerProvider` 按 App 语言注入。
  final AppLanguage language;

  /// 与服务端 /review_images 的体积上限一致。
  static const int maxBytes = 5 * 1024 * 1024;

  /// 长边上限：评价图在列表里最多显示到通栏宽度，1440 足够清晰又不至于两三 MB。
  static const int maxDimension = 1440;

  /// 从高到低试几档质量，第一档就能压到 [maxBytes] 以内时不再降质。
  static const List<int> _jpegQualities = <int>[92, 85, 78, 70, 62];

  @override
  Future<List<MerchantReviewImageDraft>> pick(
    BuildContext context, {
    required int maxCount,
  }) async {
    if (maxCount <= 0) return const <MerchantReviewImageDraft>[];
    final assets = await pickPetAlbumAssets(
      context,
      requestType: RequestType.image,
      language: language,
      pickerConfig: petAssetPickerConfig(
        maxAssets: maxCount,
        requestType: RequestType.image,
        // 评价只用静态图，关掉 Live Photo，避免选到「一条视频 + 一张封面」。
        enableLivePhoto: false,
        language: language,
      ),
    );
    if (assets == null || assets.isEmpty) {
      return const <MerchantReviewImageDraft>[];
    }
    final drafts = <MerchantReviewImageDraft>[];
    for (final asset in assets) {
      if (asset.type != AssetType.image) continue;
      final bytes = await _compress(asset);
      if (bytes == null) continue;
      final idempotencyKey = SecureUuidV7Generator().generate();
      drafts.add(
        MerchantReviewImageDraft(
          bytes: bytes,
          mimeType: 'image/jpeg',
          fileName: 'review-$idempotencyKey.jpg',
          idempotencyKey: idempotencyKey,
        ),
      );
    }
    return drafts;
  }

  /// 相册素材 → JPEG 字节：从 1440 长边、q92 往下试，直到落进 5 MiB。
  ///
  /// `thumbnailDataWithSize` 会统一转码（iOS HEIC / Android 各格式都走它），
  /// 与服务端「只收 JPEG / PNG / WebP」的口径一致。
  Future<Uint8List?> _compress(AssetEntity asset) async {
    try {
      for (final quality in _jpegQualities) {
        final bytes = await asset.thumbnailDataWithSize(
          const ThumbnailSize.square(maxDimension),
          format: ThumbnailFormat.jpeg,
          quality: quality,
        );
        if (bytes == null || bytes.isEmpty) continue;
        if (bytes.length <= maxBytes) return bytes;
      }
    } on Object catch (error) {
      appLog('Merchant review image compress failed: $error');
    }
    return null;
  }
}
