import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_network_image.dart';

import '../theme/pet_typography.dart';

/// 宠物定位悬浮大头针统一组件。
///
/// 所有页面/地图上展示宠物位置的大头针都必须使用本组件，避免各界面样式
/// 不一致。统一样式：白色针体 + 白色细描边（1px）+ 宠物头像圆形；
/// 仅允许通过 [size] 调整尺寸，头像为空时回退默认宠物图。
class PetLocationPin extends StatelessWidget {
  const PetLocationPin({super.key, this.size = 32, this.avatarUrl});

  final double size;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    final url = avatarUrl;
    return Transform.rotate(
      angle: -math.pi / 4,
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          color: PetColors.surface,
          border: Border.all(color: PetColors.surface, width: 1),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(size / 2),
            topRight: Radius.circular(size / 2),
            bottomRight: Radius.circular(size / 2),
            bottomLeft: const Radius.circular(8),
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x405B3D32),
              offset: Offset(0, 8),
              blurRadius: 17,
            ),
          ],
        ),
        child: Transform.rotate(
          angle: math.pi / 4,
          child: ClipOval(
            child: PetNetworkImage(
              url: url ?? '',
              fallback: Image.asset(
                PetAssets.petSamoyed,
                fit: BoxFit.cover,
                alignment: const Alignment(0.35, -0.35),
                cacheWidth: 120,
              ),
              fit: BoxFit.cover,
              decodeWidth: 120,
            ),
          ),
        ),
      ),
    );
  }
}

/// 大头针位图画布高度与逻辑尺寸的比例（针体下方预留描边/阴影空间）。
const double petPinCanvasHeightRatio = 120 / 70;

/// 大头针白色针体（旋转 -45° 的圆角方形）以画布中心为原点时的外框。
///
/// [size] 传入针体尺寸：位图渲染传按 pixelRatio 放大后的像素，
/// 光晕遮挡擦除（MapPulseHalo）传逻辑像素，两者同量纲即对齐，避免光晕
/// 遮挡轮廓与大头针位图几何漂移。
RRect petPinBodyRRect({required double size}) => RRect.fromRectAndCorners(
  Rect.fromCenter(center: Offset.zero, width: size, height: size),
  topLeft: Radius.circular(size / 2),
  topRight: Radius.circular(size / 2),
  bottomRight: Radius.circular(size / 2),
  bottomLeft: Radius.circular(size * 8 / 70),
);

/// 原生高德 marker 使用的大头针位图：样式与 [PetLocationPin] 保持一致
/// （白色针体 + 白色细描边 + 柔光外圈 + 宠物头像），返回 PNG 字节。
Future<Uint8List?> renderPetLocationPinIcon({
  required double pixelRatio,
  Uint8List? avatarBytes,
  double logicalSize = 32,
  Color? accentColor,
  bool showHaloRing = true,
}) async {
  final pinSize = logicalSize * pixelRatio;
  final canvasSize = logicalSize * petPinCanvasHeightRatio * pixelRatio;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final center = Offset(canvasSize / 2, canvasSize / 2);
  final unit = logicalSize / 70;

  // 柔光外圈（静态近似原动画光圈）；实时/报警强调色大头针不绘制，
  // 由 MapPulseHalo 覆盖层负责脉冲。
  if (showHaloRing) {
    canvas.drawCircle(
      center,
      pinSize * 0.55,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 * unit * pixelRatio
        ..color = const Color(0x2EFA775A),
    );
  }

  // 大头针主体：圆角方形旋转 -45°，白色填充 + 白色细描边 + 柔和阴影。
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(-math.pi / 4);
  final pinRect = petPinBodyRRect(size: pinSize);
  canvas.drawRRect(
    pinRect,
    Paint()
      ..color = const Color(0x405B3D32)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 * unit * pixelRatio),
  );
  canvas.drawRRect(pinRect, Paint()..color = const Color(0xFFFFFFFF));
  canvas.drawRRect(
    pinRect,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * unit * pixelRatio
      ..color = const Color(0xFFFFFFFF),
  );
  canvas.restore();

  // 头像圆形区域（正方形中心裁剪，避免拉伸变形）。
  final avatarRadius = pinSize / 2 - 7 * unit * pixelRatio;
  canvas.save();
  canvas.clipPath(
    Path()..addOval(Rect.fromCircle(center: center, radius: avatarRadius)),
  );
  final avatar = await _decodeAvatarImage(avatarBytes);
  if (avatar == null) {
    canvas.drawCircle(
      center,
      avatarRadius,
      Paint()..color = const Color(0xFFF1AC98),
    );
  } else {
    final sourceWidth = avatar.width.toDouble();
    final sourceHeight = avatar.height.toDouble();
    final side = math.min(sourceWidth, sourceHeight);
    canvas.drawImageRect(
      avatar,
      Rect.fromLTWH(
        (sourceWidth - side) / 2,
        (sourceHeight - side) / 2,
        side,
        side,
      ),
      Rect.fromCircle(center: center, radius: avatarRadius),
      Paint()..filterQuality = FilterQuality.medium,
    );
  }
  canvas.restore();

  // 头像外主题色细描边（实时定位蓝/声光报警红强调）。
  if (accentColor != null) {
    canvas.drawCircle(
      center,
      avatarRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * unit * pixelRatio
        ..color = accentColor,
    );
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(canvasSize.round(), canvasSize.round());
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  avatar?.dispose();
  return byteData?.buffer.asUint8List();
}

/// 「我的定位」主题色（毛球橙）：图标圆点与脉冲光环共用。
const myLocationOrange = Color(0xFFF2950F);

/// 声光报警大头针强调色：头像外圈细描边与脉冲光环共用。
const petAlarmAccentColor = Color(0xFF4397F7);

/// 实时定位大头针强调色：头像外圈细描边与脉冲光环共用。
const petLiveAccentColor = Color(0xFF60A2EE);

/// 大头针针体顶部到 marker 锚点（位图底边中心）的向上距离（逻辑像素）。
///
/// 位图画布高度 = logicalSize * 120/70，针体（旋转 -45° 的圆角方形）中心
/// 距画布底边半个画布高度、针体顶部再向上半个对角线；信息气泡与光晕按该
/// 距离让开针体，避免盖住大头针。
double petPinHeightAboveAnchor({double logicalSize = 32}) =>
    logicalSize * petPinCanvasHeightRatio / 2 + logicalSize / math.sqrt2;

/// 大头针视觉针尖到 marker 锚点（位图底边中心）的向上距离（逻辑像素）。
///
/// 位图画布高 = logicalSize × 120/70，针体中心在画布中心；旋转 -45° 后
/// 针尖距画布底边还差 (60/70 − 1/√2) × logicalSize 的透明余量。脉冲光晕
/// 以针尖为几何圆心时，需把圆心从锚点再上移该距离，针尖才真正落在圆心。
double petPinTipAboveAnchor({double logicalSize = 32}) =>
    logicalSize * petPinCanvasHeightRatio / 2 - logicalSize / math.sqrt2;

/// 「我的定位」marker 位图：橙色圆点 + 白色细描边 + 白色用户剪影，
/// 与主流地图 App 的定位点样式一致；圆点中心即经纬度坐标点，
/// 作为原生 marker 时使用 anchor(0.5, 0.5)。
Future<Uint8List?> renderMyLocationIcon({
  required double pixelRatio,
  double logicalSize = 28,
}) async {
  const padding = 8.0;
  final canvasLogical = logicalSize + padding * 2;
  final canvasSize = (canvasLogical * pixelRatio).round();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final center = Offset(canvasSize / 2, canvasSize / 2);
  final unit = logicalSize / 28;
  final dotRadius = logicalSize / 2 * pixelRatio;

  // 橙色圆点 + 白色细描边。
  canvas.drawCircle(center, dotRadius, Paint()..color = myLocationOrange);
  canvas.drawCircle(
    center,
    dotRadius,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5 * unit * pixelRatio
      ..color = Colors.white,
  );

  // 白色字形「我」。
  //
  // 用户口径 2026-10-13：「我的意思是改地图上显示的我的定位的图标」——原来这里画的是
  // 白色人形剪影（头上一枚圆 + 肩部一段圆角胶囊），在 28dp 的橙色圆点里看就是个葫芦。
  // 现在换成一个字；四个共用本函数的地图（项圈定位 / 项圈轨迹 / 首页运动健康 /
  // 演示面板）一并生效。
  final glyph = TextPainter(
    text: TextSpan(
      text: '我',
      style: TextStyle(
        color: PetColors.onCoral,
        fontSize: PetTextSize.cardTitle * unit * pixelRatio,
        fontWeight: PetTextWeight.heavy,
        // 与「起点 / 终点」圆点里的「起」字同口径：显式给 sans 字体族，
        // 否则位图会落到环境默认字体（出图环境里是无字形的方块）。
        fontFamily: PetFonts.sans,
        height: PetTextHeight.fixed,
      ),
    ),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.noScaling,
  )..layout();
  glyph.paint(canvas, center - Offset(glyph.width / 2, glyph.height / 2));

  final image = await recorder.endRecording().toImage(canvasSize, canvasSize);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return byteData?.buffer.asUint8List();
}

Future<ui.Image?> _decodeAvatarImage(Uint8List? bytes) async {
  if (bytes == null || bytes.isEmpty) return null;
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return frame.image;
  } on Object {
    return null;
  }
}

/// 围栏顶点拖拽手柄的小圆点位图（白底 + 珊瑚色描边），
/// 作为原生可拖拽 marker 的图标。
///
/// 位图画布比可见圆点大一圈（圆点周围为透明留白），把原生 marker 的触摸
/// 热区从 18dp 放大到约 48dp，手指更容易命中；可见圆点仍画在画布底部中心，
/// 配合 anchor(0.5, 1.0) 时圆点相对经纬度的位置与放大前保持一致。
Future<Uint8List?> renderFenceVertexIcon({
  required double pixelRatio,
  double logicalSize = 18,
}) async {
  // 透明留白：左右各 15dp、上方 30dp，整张位图为 48 x 48dp 的标准触控尺寸。
  const hitPadding = 30.0;
  final canvasLogical = logicalSize + hitPadding;
  final size = canvasLogical * pixelRatio;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final dotCenter = Offset(size / 2, size - logicalSize / 2 * pixelRatio);
  final radius = logicalSize / 2 * pixelRatio - 1 * pixelRatio;
  canvas.drawCircle(
    dotCenter,
    radius,
    Paint()..color = const Color(0xFF4397F7),
  );
  canvas.drawCircle(
    dotCenter,
    radius - 2.5 * pixelRatio,
    Paint()..color = const Color(0xFFFFFFFF),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.round(), size.round());
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  return byteData?.buffer.asUint8List();
}

/// 围栏名字标签：与地图自带商户/路标文字一致的小号常规字重深色文字 +
/// 纯透明背景，文字中心对齐围栏中心点。
///
/// 画布在文字四周保留少量透明留白，保证 marker 触摸热区不至于过小；
/// 配合 anchor(0.5, 0.5) 让文字中心正好落在围栏中心。
Future<Uint8List?> renderFenceNameTextIcon({
  required String name,
  required double pixelRatio,
  double fontSize = PetTextSize.micro,
  Color textColor = const Color(0xFF000000),
}) async {
  const horizontalPadding = 8.0;
  const verticalPadding = 4.0;
  final textPainter = TextPainter(
    text: TextSpan(
      text: name,
      style: TextStyle(
        color: textColor,
        fontSize: fontSize,
        fontWeight: PetTextWeight.regular,
        fontFamily: PetFonts.sans,
        height: PetTextHeight.fixed,
      ),
    ),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.noScaling,
  )..layout();

  final canvasWidth = textPainter.width + horizontalPadding * 2;
  final canvasHeight = textPainter.height + verticalPadding * 2;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.scale(pixelRatio);
  textPainter.paint(
    canvas,
    Offset(
      (canvasWidth - textPainter.width) / 2,
      (canvasHeight - textPainter.height) / 2,
    ),
  );

  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (canvasWidth * pixelRatio).round(),
    (canvasHeight * pixelRatio).round(),
  );
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  return byteData?.buffer.asUint8List();
}

/// 运动轨迹「起点/结束」文字角标位图：紧凑圆角标签 + 轻阴影 + 居中文字，
/// 作为锚定 GPS 坐标的原生 marker 图标使用。
///
/// 位图底部预留一段透明留白，配合 anchor(0.5, 1.0) 让胶囊悬浮在坐标点上方；
/// 高度 32dp、最小宽度 58dp，样式紧凑，避免在地图上显得过大。
/// 起点标签使用黄色背景 + 白色描边；结束标签默认白色背景 + 浅色描边。
Future<Uint8List?> renderRouteEndpointBadgeIcon({
  required String label,
  required double pixelRatio,
  double logicalHeight = 32,
  Color backgroundColor = const Color(0xFFFFFFFF),
  Color borderColor = const Color(0xFFF0E6E1),
  double borderWidth = 1,
}) async {
  final unit = logicalHeight / 32;
  final textPainter = TextPainter(
    text: TextSpan(
      text: label,
      style: TextStyle(
        color: PetColors.text,
        fontSize: PetTextSize.label * unit,
        fontWeight: PetTextWeight.bold,
        fontFamily: PetFonts.sans,
        height: PetTextHeight.fixed,
      ),
    ),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.noScaling,
  )..layout();

  const horizontalPadding = 13.0;
  final pillWidth = math.max(
    58.0 * unit,
    textPainter.width + horizontalPadding * 2 * unit,
  );
  // 锚点留白：让胶囊本体悬浮在坐标点上方。
  const bottomAnchorPadding = 4.0;
  final canvasWidth = pillWidth + 2 * unit;
  final canvasHeight = logicalHeight + bottomAnchorPadding;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.scale(pixelRatio);

  final pillRect = RRect.fromRectAndCorners(
    Rect.fromLTWH(0, 0, pillWidth, logicalHeight),
    topLeft: Radius.circular(16 * unit),
    topRight: Radius.circular(16 * unit),
    bottomLeft: Radius.circular(16 * unit),
    bottomRight: Radius.circular(16 * unit),
  );

  // 轻微弥散阴影，模拟卡片浮起效果。
  canvas.drawRRect(
    pillRect.shift(const Offset(0, 2)),
    Paint()
      ..color = const Color(0x14000000)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5 * unit),
  );
  canvas.drawRRect(pillRect, Paint()..color = backgroundColor);
  canvas.drawRRect(
    pillRect,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth * unit
      ..color = borderColor,
  );
  textPainter.paint(
    canvas,
    Offset(
      (pillWidth - textPainter.width) / 2,
      (logicalHeight - textPainter.height) / 2,
    ),
  );

  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (canvasWidth * pixelRatio).round(),
    (canvasHeight * pixelRatio).round(),
  );
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  return byteData?.buffer.asUint8List();
}

/// 运动轨迹「起点」图标：深黄色实心圆点 + 白色细描边 + 居中白色「起」字，
/// 与主流地图轨迹起点的紧凑圆点样式一致；圆点中心即坐标点，
/// 作为原生 marker 时使用 anchor(0.5, 0.5)。画布四周留白，保证白色描边
/// 完整绘制不被裁切，圆环保持平滑圆润。
///
/// [label] 是圆点内的文字（用户可见）；调用方按语言目录传入，默认中文
/// 与既有位图逐像素一致。
Future<Uint8List?> renderRouteStartDotIcon({
  required double pixelRatio,
  double logicalSize = 28,
  String label = '起',
}) async {
  final unit = logicalSize / 24;
  // 白色描边与「起」字的基准宽度；四周留白让整圈描边完整落在画布内。
  const padding = 3.0;
  final canvasLogical = logicalSize + padding * 2;
  final textPainter = TextPainter(
    text: TextSpan(
      text: label,
      style: TextStyle(
        color: PetColors.onCoral,
        fontSize: PetTextSize.label * unit,
        fontWeight: PetTextWeight.bold,
        fontFamily: PetFonts.sans,
        height: PetTextHeight.fixed,
      ),
    ),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.noScaling,
  )..layout();

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.scale(pixelRatio);
  final center = Offset(canvasLogical / 2, canvasLogical / 2);
  final dotRadius = logicalSize / 2;

  // 深黄色实心圆点 + 白色细描边。
  canvas.drawCircle(
    center,
    dotRadius,
    Paint()..color = const Color(0xFFF0B43C),
  );
  canvas.drawCircle(
    center,
    dotRadius,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5 * unit
      ..color = Colors.white,
  );
  // 居中白色「起」字。
  textPainter.paint(
    canvas,
    Offset(
      center.dx - textPainter.width / 2,
      center.dy - textPainter.height / 2,
    ),
  );

  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (canvasLogical * pixelRatio).round(),
    (canvasLogical * pixelRatio).round(),
  );
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return byteData?.buffer.asUint8List();
}
