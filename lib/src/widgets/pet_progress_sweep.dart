import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 进度条上「只跟着**已填充段**走」的炫光光带（全工程唯一一份绘制，AGENTS §56–§59）。
///
/// 两个使用方：
/// * `widgets/pet_generating_stage_card.dart` 的 `GeneratingProgressBar`（专属形象生成
///   过程页 / 启动页那条确定型进度条）；
/// * `pages/devices_firmware_page.dart` 的 `_FirmwareProgressCapsule`（固件升级页那条
///   带百分比胶囊的进度条）。
///
/// 两条条的形状不同（条高、轨道底色、前端那枚百分比胶囊），但「光跟着已完成的量走」
/// 是同一种材质，所以光带宽度、峰值透明度、光色、周期全部只认 [PetProgressBarStyle]，
/// 不各写一份口径：
///
/// * 光带宽度取轨道长度的 [PetProgressBarStyle.sweepHighlightWidthFactor]，填充很短时
///   按填充宽度收窄，避免一条亮带把一小段填充整片盖白；填充为 0 时直接不画；
/// * 光只落在填充里（按填充的满圆角裁剪），轨道上不会出现"还没做到的地方先亮了"；
/// * [sweep] 由调用方的 ticker 推进（周期
///   [PetProgressBarStyle.sweepHighlightCycle]）：0 = 光带刚到左端外，
///   1 = 已走出右端外。
void paintProgressFillShimmer(
  Canvas canvas, {
  required Size size,
  required Rect fill,
  required double sweep,
}) {
  if (size.isEmpty || fill.width <= 1 || fill.height <= 0) return;
  final bandWidth = math.max(
    12.0,
    math.min(
      fill.width,
      size.width * PetProgressBarStyle.sweepHighlightWidthFactor,
    ),
  );
  final travel = fill.width + bandWidth;
  final left = fill.left - bandWidth / 2 + travel * sweep.clamp(0.0, 1.0);
  const strength = PetProgressBarStyle.fillShimmerStrength;
  final peak = PetProgressBarStyle.sweepHighlightOnFill.withValues(
    alpha: strength,
  );
  final clear = peak.withValues(alpha: 0);
  final band = Rect.fromLTWH(left, fill.top, bandWidth, fill.height);
  final paint = Paint()
    ..shader = LinearGradient(
      colors: <Color>[clear, peak, peak, clear],
      stops: const <double>[0, 0.34, 0.66, 1],
    ).createShader(band);
  canvas.save();
  // 用圆角矩形而不是填充矩形裁：填充是满圆角，矩形四角会漏出两小块光。
  canvas.clipRRect(
    RRect.fromRectAndRadius(fill, Radius.circular(fill.height / 2)),
  );
  canvas.drawRect(band, paint);
  canvas.restore();
}
