import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

/// 分享二维码的编码数据（页面展示与「保存到相册」导出共用同一份参数）。
QrImage buildPetShareQrImage(String payload) => QrImage(
  QrCode.fromData(data: payload, errorCorrectLevel: QrErrorCorrectLevel.M),
);

/// 分享二维码的统一绘制。
///
/// 页面展示与导出成 PNG 走同一份实现，避免两边各画一套导致「看到的」和
/// 「存下来的」不是同一个码；[quietZone] 是四周静区（导出到相册时留白，
/// 保证第三方扫码工具能识别），[background] 非空时先铺底。
class PetShareQrPainter extends CustomPainter {
  const PetShareQrPainter({
    required this.image,
    this.quietZone = 0,
    this.background,
  });

  final QrImage image;
  final double quietZone;
  final Color? background;

  @override
  void paint(Canvas canvas, Size size) {
    final background = this.background;
    if (background != null) {
      canvas.drawRect(Offset.zero & size, Paint()..color = background);
    }
    final side = math.min(size.width, size.height) - quietZone * 2;
    if (side <= 0) return;
    final origin = Offset((size.width - side) / 2, (size.height - side) / 2);
    final cell = side / image.moduleCount;
    final paint = Paint()..color = const Color(0xFF554943);
    for (var row = 0; row < image.moduleCount; row++) {
      for (var column = 0; column < image.moduleCount; column++) {
        if (!image.isDark(row, column)) continue;
        canvas.drawRect(
          Rect.fromLTWH(
            origin.dx + column * cell,
            origin.dy + row * cell,
            cell,
            cell,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant PetShareQrPainter oldDelegate) {
    return !identical(oldDelegate.image, image) ||
        oldDelegate.quietZone != quietZone ||
        oldDelegate.background != background;
  }
}

/// 把分享二维码渲染成可直接写入相册的 PNG 字节。
///
/// 白底 + 静区（都不透明）：相册里透明底会显示成黑块，静区则保证识别率。
Future<Uint8List> renderPetShareQrPng(
  String payload, {
  double size = 720,
  double quietZone = 48,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  PetShareQrPainter(
    image: buildPetShareQrImage(payload),
    quietZone: quietZone,
    background: Colors.white,
  ).paint(canvas, Size(size, size));
  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(size.round(), size.round());
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) {
        throw StateError('二维码导出失败：PNG 编码为空');
      }
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}
