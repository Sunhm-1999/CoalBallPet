import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/camera_providers.dart';
import '../pages/pet_photo_capture_page.dart';
import '../theme/pet_page_transitions.dart';
import '../widgets/furball_toast.dart';
import 'avatar_editor_models.dart';
import 'avatar_editor_page.dart';
import 'avatar_messages.dart';
import 'avatar_source_sheet.dart';

/// 全局头像设置流程：选照片/拍照 → 构图 → 返回裁好的图片。
///
/// 本流程不保存任何业务资料；调用方拿到返回值后再写入账号或上传宠物。
/// 不传 [source] 时先弹统一来源层；已有“相册 / 拍照”按钮的入口可传入具体来源。
Future<Uint8List?> showAvatarSettingFlow({
  required BuildContext context,
  required WidgetRef ref,
  required AvatarEditorShape shape,
  AvatarPhotoSource? source,
  String? cameraHint,
}) async {
  final messages = AvatarMessageCatalog(ref.read(appConfigProvider).language);
  final resolvedSource =
      source ??
      await showAvatarSourceSheet(context: context, messages: messages);
  if (resolvedSource == null || !context.mounted) return null;

  Uint8List? photo;
  try {
    switch (resolvedSource) {
      case AvatarPhotoSource.album:
        photo = await ref.read(petPhotoPickerProvider).pickPhoto(context);
      case AvatarPhotoSource.camera:
        photo = await Navigator.of(context, rootNavigator: true)
            .push<Uint8List>(
              petSlideRoute<Uint8List>(
                pageBuilder: (_) => PetPhotoCapturePage(
                  hint: cameraHint ?? messages.cameraHint,
                  language: messages.language,
                  keyPrefix: 'avatar-setting-camera',
                  confirmLabel: messages.useThisPhoto,
                  onConfirm: (captureContext, captured) async {
                    Navigator.of(captureContext).pop(captured);
                  },
                ),
              ),
            );
    }
  } on Object {
    if (context.mounted) {
      showFurballToast(
        context,
        message: messages.photoSelectionFailed,
        variant: FurballToastVariant.error,
      );
    }
    return null;
  }
  if (!context.mounted) return null;
  if (photo == null) return null;
  if (photo.isEmpty) {
    showFurballToast(
      context,
      message: messages.photoSelectionFailed,
      variant: FurballToastVariant.error,
    );
    return null;
  }

  return Navigator.of(context, rootNavigator: true).push<Uint8List>(
    petSlideRoute<Uint8List>(
      pageBuilder: (_) => AvatarEditorPage(
        imageBytes: photo!,
        shape: shape,
        messages: messages,
      ),
    ),
  );
}
