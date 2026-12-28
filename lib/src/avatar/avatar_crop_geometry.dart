import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'avatar_editor_models.dart';

/// 编辑中的构图变换。
///
/// [offset] 始终相对取景方框边长归一化：`Offset(0.1, 0)` 表示照片相对取景中心
/// 向右移动 10% 取景框边长。这样屏幕尺寸变化时构图不会跳动，导出时也不需要
/// 依赖任何界面像素。
@immutable
final class AvatarCropTransform {
  const AvatarCropTransform({
    this.quarterTurns = 0,
    this.zoom = 1,
    this.offset = Offset.zero,
  });

  /// 顺时针 90° 的次数，范围 0–3。
  final int quarterTurns;

  /// 相对“刚好铺满取景框”的放大倍数。
  final double zoom;

  /// 相对取景框边长的平移量。
  final Offset offset;

  bool get isInitial => quarterTurns == 0 && zoom == 1 && offset == Offset.zero;

  AvatarCropTransform copyWith({
    int? quarterTurns,
    double? zoom,
    Offset? offset,
  }) {
    return AvatarCropTransform(
      quarterTurns: quarterTurns ?? this.quarterTurns,
      zoom: zoom ?? this.zoom,
      offset: offset ?? this.offset,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AvatarCropTransform &&
        other.quarterTurns == quarterTurns &&
        other.zoom == zoom &&
        other.offset == offset;
  }

  @override
  int get hashCode => Object.hash(quarterTurns, zoom, offset);
}

/// 头像构图的纯几何计算。
///
/// 界面绘制、手势缩放和导出裁剪都使用这里的同一套公式；视图坐标以取景方框
/// 边长为 1，取景中心为原点。
abstract final class AvatarCropGeometry {
  static double unitCoverScale(int imageWidth, int imageHeight) {
    if (imageWidth <= 0 || imageHeight <= 0) {
      throw ArgumentError('Avatar image size must be positive.');
    }
    return math.max(1 / imageWidth, 1 / imageHeight);
  }

  static AvatarCropTransform clamp({
    required AvatarCropTransform transform,
    required int imageWidth,
    required int imageHeight,
  }) {
    final turns = transform.quarterTurns % 4;
    final rotatedWidth = turns.isOdd ? imageHeight : imageWidth;
    final rotatedHeight = turns.isOdd ? imageWidth : imageHeight;
    final zoom = transform.zoom
        .clamp(AvatarEditorLimits.minZoom, AvatarEditorLimits.maxZoom)
        .toDouble();
    final scale = unitCoverScale(imageWidth, imageHeight) * zoom;
    final maxX = math.max(0.0, rotatedWidth * scale / 2 - 0.5);
    final maxY = math.max(0.0, rotatedHeight * scale / 2 - 0.5);
    return transform.copyWith(
      quarterTurns: turns,
      zoom: zoom,
      offset: Offset(
        transform.offset.dx.clamp(-maxX, maxX).toDouble(),
        transform.offset.dy.clamp(-maxY, maxY).toDouble(),
      ),
    );
  }

  /// 顺时针旋转 90°，保持取景中心原来指向的照片位置不变。
  static AvatarCropTransform rotateClockwise({
    required AvatarCropTransform transform,
    required int imageWidth,
    required int imageHeight,
  }) {
    final current = clamp(
      transform: transform,
      imageWidth: imageWidth,
      imageHeight: imageHeight,
    );
    return clamp(
      transform: current.copyWith(
        quarterTurns: (current.quarterTurns + 1) % 4,
        offset: Offset(-current.offset.dy, current.offset.dx),
      ),
      imageWidth: imageWidth,
      imageHeight: imageHeight,
    );
  }

  /// 以双指焦点为中心缩放并同步平移。
  ///
  /// [focalVector] 是焦点相对取景中心、除以取景框边长后的坐标。
  static AvatarCropTransform scaleAtFocal({
    required AvatarCropTransform start,
    required Offset focalVector,
    required double scale,
    required int imageWidth,
    required int imageHeight,
  }) {
    final current = clamp(
      transform: start,
      imageWidth: imageWidth,
      imageHeight: imageHeight,
    );
    if (!scale.isFinite || scale <= 0) return current;

    final base = unitCoverScale(imageWidth, imageHeight);
    final startScale = base * current.zoom;
    final imagePoint = (focalVector - current.offset) / startScale;
    final zoom = (current.zoom * scale)
        .clamp(AvatarEditorLimits.minZoom, AvatarEditorLimits.maxZoom)
        .toDouble();
    final nextOffset = focalVector - imagePoint * (base * zoom);
    return clamp(
      transform: current.copyWith(zoom: zoom, offset: nextOffset),
      imageWidth: imageWidth,
      imageHeight: imageHeight,
    );
  }

  /// 当前构图在“顺时针旋转后的照片”坐标系中对应的正方形裁切区域。
  static Rect cropRectInRotatedImage({
    required AvatarCropTransform transform,
    required int imageWidth,
    required int imageHeight,
  }) {
    final current = clamp(
      transform: transform,
      imageWidth: imageWidth,
      imageHeight: imageHeight,
    );
    final rotatedWidth = current.quarterTurns.isOdd ? imageHeight : imageWidth;
    final rotatedHeight = current.quarterTurns.isOdd ? imageWidth : imageHeight;
    final scale = unitCoverScale(imageWidth, imageHeight) * current.zoom;
    final side = 1 / scale;
    return Rect.fromLTWH(
      rotatedWidth / 2 - side / 2 - current.offset.dx / scale,
      rotatedHeight / 2 - side / 2 - current.offset.dy / scale,
      side,
      side,
    );
  }
}
