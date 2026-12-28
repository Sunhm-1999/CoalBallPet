import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as image;

import 'avatar_editor_models.dart';

/// 进入编辑器前的照片：已摆正方向、缩到编辑上限，并统一成 JPEG。
typedef PreparedAvatarImage = ({Uint8List bytes, int width, int height});

/// 在后台 isolate 摆正、缩放并重新编码照片。
Future<PreparedAvatarImage> prepareAvatarImage(Uint8List bytes) async {
  if (bytes.isEmpty) {
    throw const FormatException('Avatar image is empty.');
  }
  return compute(
    _prepareAvatarImage,
    bytes,
    debugLabel: 'avatar-prepare-image',
  );
}

PreparedAvatarImage _prepareAvatarImage(Uint8List bytes) {
  final decoded = image.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('Unsupported avatar image.');
  }
  var oriented = image.bakeOrientation(decoded);
  final longestEdge = math.max(oriented.width, oriented.height);
  if (longestEdge > AvatarEditorLimits.maxInputEdge) {
    final ratio = AvatarEditorLimits.maxInputEdge / longestEdge;
    oriented = image.copyResize(
      oriented,
      width: math.max(1, (oriented.width * ratio).round()),
      height: math.max(1, (oriented.height * ratio).round()),
      interpolation: image.Interpolation.linear,
    );
  }
  final prepared = image.encodeJpg(
    oriented,
    quality: AvatarEditorLimits.prepareJpegQuality,
  );
  return (bytes: prepared, width: oriented.width, height: oriented.height);
}

/// 裁切编码任务；只传基础值和字节，便于安全送入后台 isolate。
@immutable
final class AvatarCropPayload {
  const AvatarCropPayload({
    required this.sourceBytes,
    required this.cropRect,
    required this.quarterTurns,
  });

  final Uint8List sourceBytes;
  final Rect cropRect;
  final int quarterTurns;
}

/// 按取景几何裁出正方形头像并输出 JPEG。
Future<Uint8List> cropAndEncodeAvatar(AvatarCropPayload payload) {
  return compute(
    _cropAndEncodeAvatar,
    payload,
    debugLabel: 'avatar-crop-image',
  );
}

Uint8List _cropAndEncodeAvatar(AvatarCropPayload payload) {
  final decoded = image.decodeImage(payload.sourceBytes);
  if (decoded == null) {
    throw const FormatException('Prepared avatar image is unreadable.');
  }
  final turns = payload.quarterTurns % 4;
  final rotated = turns == 0
      ? decoded
      : image.copyRotate(decoded, angle: turns * 90);

  final requested = payload.cropRect;
  final left = requested.left.round().clamp(0, rotated.width - 1).toInt();
  final top = requested.top.round().clamp(0, rotated.height - 1).toInt();
  final available = math.min(rotated.width - left, rotated.height - top);
  final side = requested.width.round().clamp(1, available).toInt();
  final cropped = image.copyCrop(
    rotated,
    x: left,
    y: top,
    width: side,
    height: side,
  );
  final outputEdge = math.min(side, AvatarEditorLimits.maxOutputEdge);
  final output = side == outputEdge
      ? cropped
      : image.copyResize(
          cropped,
          width: outputEdge,
          height: outputEdge,
          interpolation: image.Interpolation.linear,
        );
  return image.encodeJpg(output, quality: AvatarEditorLimits.outputJpegQuality);
}
