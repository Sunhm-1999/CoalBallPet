import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 宠物卡「睡着鼻泡」：贴在睡姿素材鼻子上的那枚**透明圆气泡**。
///
/// 用户口径（2026-10-17）：「在这个睡着的猫鼻子处冒出一个圆的打鼾代表睡觉的那种
/// 气泡」+「这个气泡得是透明的」。所以这里**纯 Flutter 画**，不烧进 WebP：
/// * 只画一层很淡的白填充 + 半透明暖棕外圈 + 白色高光弧/高光点，鼻子与被毛透出来；
/// * 一个循环里「冒出来 → 鼓大 → 破掉 → 歇一下」，周期由调用方按**这一支睡觉循环
///   素材一圈的时长**传（默认 [PetSleepBubbleSpec.period]），看上去像跟着呼吸在鼓；
/// * 系统「减少动效」时停在鼓起的那一相位（不播、不消失）；
/// * 用 [CustomPaint] + `repaint: controller`，每帧只重画这一枚小圆，不重建卡片。
///
/// 挂点与尺寸由调用方按**睡姿素材的画布**换算：本组件只接收换算后的可见直径（dp），
/// 内部再按 [PetSleepBubbleSpec.shadowPadding] 给柔影留边。
class PetSleepNoseBubble extends StatefulWidget {
  const PetSleepNoseBubble({
    required this.diameter,
    this.period = PetSleepBubbleSpec.period,
    super.key,
  });

  /// 气泡**最大可见直径**（dp）。
  final double diameter;

  /// 一个「鼓起来 → 破掉」循环的时长。
  ///
  /// 默认 [PetSleepBubbleSpec.period]（3200ms，奶牛猫那一支 64 帧 × 50ms）；批量的
  /// 猫睡觉循环是 **96 帧 × 50ms = 4800ms**，调用方按**素材一圈的实测时长**传，
  /// 气泡才跟得上每只猫自己的呼吸节拍。
  final Duration period;

  /// 气泡盒边长（dp）：可见直径 + 两侧柔影留边。
  ///
  /// 调用方按它铺 `Positioned`（圆心在鼻尖），本组件内部用的是同一个数。
  static double boxSizeFor(double diameter) =>
      diameter + PetSleepBubbleSpec.shadowPadding * 2;

  @override
  State<PetSleepNoseBubble> createState() => _PetSleepNoseBubbleState();
}

class _PetSleepNoseBubbleState extends State<PetSleepNoseBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.period,
  );

  /// `null` = 还没读过 MediaQuery（首帧在 `didChangeDependencies` 里定）。
  bool? _reduceMotion;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion == _reduceMotion) return;
    _reduceMotion = reduceMotion;
    if (reduceMotion) {
      _controller.stop();
    } else {
      unawaited(_controller.repeat());
    }
  }

  @override
  void didUpdateWidget(PetSleepNoseBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.period == oldWidget.period) return;
    _controller.duration = widget.period;
    if (_reduceMotion ?? false) {
      _controller.stop();
    } else {
      unawaited(_controller.repeat());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final box = PetSleepNoseBubble.boxSizeFor(widget.diameter);
    return IgnorePointer(
      child: SizedBox.square(
        dimension: box,
        child: CustomPaint(
          painter: _PetSleepNoseBubblePainter(
            progress: _controller,
            reduceMotion: _reduceMotion ?? false,
          ),
        ),
      ),
    );
  }
}

/// 透明鼻泡的画笔：几何、透明度与动效全部读 [PetSleepBubbleSpec]。
class _PetSleepNoseBubblePainter extends CustomPainter {
  _PetSleepNoseBubblePainter({
    required this.progress,
    required this.reduceMotion,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final bool reduceMotion;

  double get _t =>
      reduceMotion ? PetSleepBubbleSpec.stillProgress : progress.value;

  /// 当前相位的气泡缩放：冒出来（[minScale] → [inflateStartScale]）→ 鼓大
  /// （→ [maxScale]）→ 破掉（→ 0）→ 余下时间不画。
  double get _scale {
    final t = _t;
    if (t < PetSleepBubbleSpec.appearEnd) {
      final p = t / PetSleepBubbleSpec.appearEnd;
      return PetSleepBubbleSpec.minScale +
          (PetSleepBubbleSpec.inflateStartScale - PetSleepBubbleSpec.minScale) *
              Curves.easeOut.transform(p);
    }
    if (t < PetSleepBubbleSpec.inflateEnd) {
      final p =
          (t - PetSleepBubbleSpec.appearEnd) /
          (PetSleepBubbleSpec.inflateEnd - PetSleepBubbleSpec.appearEnd);
      return PetSleepBubbleSpec.inflateStartScale +
          (PetSleepBubbleSpec.maxScale - PetSleepBubbleSpec.inflateStartScale) *
              Curves.easeInOut.transform(p);
    }
    if (t < PetSleepBubbleSpec.popEnd) {
      final p =
          (t - PetSleepBubbleSpec.inflateEnd) /
          (PetSleepBubbleSpec.popEnd - PetSleepBubbleSpec.inflateEnd);
      return PetSleepBubbleSpec.maxScale * (1 - Curves.easeIn.transform(p));
    }
    return 0;
  }

  /// 当前相位的整体不透明度：出现时淡入、破掉时淡出。
  double get _opacity {
    final t = _t;
    if (t < PetSleepBubbleSpec.appearEnd) {
      return Curves.easeOut.transform(t / PetSleepBubbleSpec.appearEnd);
    }
    if (t < PetSleepBubbleSpec.inflateEnd) return 1;
    if (t < PetSleepBubbleSpec.popEnd) {
      final p =
          (t - PetSleepBubbleSpec.inflateEnd) /
          (PetSleepBubbleSpec.popEnd - PetSleepBubbleSpec.inflateEnd);
      return 1 - Curves.easeIn.transform(p);
    }
    return 0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = _scale;
    final opacity = _opacity;
    if (scale <= 0.01 || opacity <= 0.01) return;

    final maxRadius =
        math.min(size.width, size.height) / 2 -
        PetSleepBubbleSpec.shadowPadding;
    final radius = maxRadius * scale;
    if (radius <= 0.1) return;
    final center = size.center(Offset.zero);

    // 柔影：先画、压得很淡，只把气泡从猫脸上托起来。
    final shadow = Paint()
      ..color = PetSleepBubbleSpec.shadowColor.withValues(
        alpha: PetSleepBubbleSpec.shadowColor.a * opacity,
      )
      ..maskFilter = MaskFilter.blur(
        BlurStyle.normal,
        PetSleepBubbleSpec.shadowBlur * scale,
      );
    canvas.drawCircle(
      center + PetSleepBubbleSpec.shadowOffset * scale,
      radius,
      shadow,
    );

    // 透明填充 + 半透明外圈（看得见靠这两层，透明感靠很低的不透明度）。
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = PetSleepBubbleSpec.fillColor.withValues(
          alpha: PetSleepBubbleSpec.fillOpacity * opacity,
        ),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = PetSleepBubbleSpec.strokeWidth * scale
        ..color = PetSleepBubbleSpec.strokeColor.withValues(
          alpha: PetSleepBubbleSpec.strokeOpacity * opacity,
        ),
    );

    // 左上那道白色高光弧：肥皂泡的「亮边」。
    final glossRect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(
      glossRect,
      PetSleepBubbleSpec.glossStartDegrees * math.pi / 180,
      PetSleepBubbleSpec.glossSweepDegrees * math.pi / 180,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = PetSleepBubbleSpec.glossStrokeWidth * scale
        ..color = PetSleepBubbleSpec.highlightColor.withValues(
          alpha: PetSleepBubbleSpec.glossOpacity * opacity,
        ),
    );

    // 两枚高光点：左上主光 + 右下一点反光。
    final main =
        center +
        Offset(
          PetSleepBubbleSpec.highlightOffsetFactor.dx * radius,
          PetSleepBubbleSpec.highlightOffsetFactor.dy * radius,
        );
    canvas.drawCircle(
      main,
      radius * PetSleepBubbleSpec.highlightRadiusFactor,
      Paint()
        ..color = PetSleepBubbleSpec.highlightColor.withValues(
          alpha: PetSleepBubbleSpec.highlightOpacity * opacity,
        ),
    );
    final sparkle =
        center +
        Offset(
          PetSleepBubbleSpec.sparkleOffsetFactor.dx * radius,
          PetSleepBubbleSpec.sparkleOffsetFactor.dy * radius,
        );
    canvas.drawCircle(
      sparkle,
      radius * PetSleepBubbleSpec.sparkleRadiusFactor,
      Paint()
        ..color = PetSleepBubbleSpec.highlightColor.withValues(
          alpha: PetSleepBubbleSpec.sparkleOpacity * opacity,
        ),
    );
  }

  @override
  bool shouldRepaint(_PetSleepNoseBubblePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.reduceMotion != reduceMotion;
}
