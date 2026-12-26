import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

class MaoqiuButlerOrb extends StatelessWidget {
  const MaoqiuButlerOrb({
    this.size = 104,
    this.animationKeyPrefix = 'maoqiu-orb',
    super.key,
  });

  /// **毛小球形象动画的基准节拍**（4s 一轮）——所有**常驻**毛球都走这一档。
  ///
  /// 一轮里只动两小段，其余时间静止（[ButlerPainter] 的关键帧表：眨眼 23%~29%、
  /// 项圈与铃铛摆动 42%~70%），所以 4s 读起来是"安静地活着"。
  ///
  /// 用户口径 2026-10-14：「所有毛小球的形象动画要与『帮助与反馈』那枚一致」——
  /// 当时据此删掉了"设备流程 1.95s 果冻"一档，此后空态 / 提示 / 注册引导等常驻毛球
  /// 共用这一个值。
  ///
  /// **唯一例外是下拉刷新指示器**（`prototype_pull_to_refresh.dart` 的 `_RefreshMascot`）：
  /// 它画的仍是同一枚 `ButlerPainter`（毛球形象只此一份，AGENTS §56），但节拍**单列 3s**
  /// ——用户口径 2026-10-16：「我只要加快这些下拉加载的」。它只在 1~2s 的下拉 / 刷新
  /// 窗口里露面，跟常驻档同速会"看不出在动"，所以快一档；它原先漏改、仍是 1150ms/轮，
  /// 用户当时反馈的「下拉加载的时候，那个毛小球的动画是加速的」就是指那一处。
  static const cycle = Duration(seconds: 4);

  final double size;
  final String animationKeyPrefix;

  @override
  Widget build(BuildContext context) {
    return _ButlerOrb(size: size, animationKeyPrefix: animationKeyPrefix);
  }
}

class _ButlerOrb extends StatefulWidget {
  const _ButlerOrb({this.size = 104, this.animationKeyPrefix = 'new-user-orb'});

  final double size;
  final String animationKeyPrefix;

  @override
  State<_ButlerOrb> createState() => _ButlerOrbState();
}

class _ButlerOrbState extends State<_ButlerOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool? _animationsDisabled;

  @override
  void initState() {
    super.initState();
    // 常驻毛球只有这一档节奏（[MaoqiuButlerOrb.cycle]＝4s 一轮）：原来还分
    // 「设备流程 1.95s 果冻」一档，用户口径（2026-10-14）要求所有毛小球的形象动画与
    // 「帮助与反馈」那枚一致，故果冻分支与其参数一并下线。
    // （下拉刷新指示器那枚是唯一例外，节拍单列 3s，见 `_RefreshMascot`。）
    _controller = AnimationController(
      vsync: this,
      duration: MaoqiuButlerOrb.cycle,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (_animationsDisabled == disabled) return;
    _animationsDisabled = disabled;
    if (disabled) {
      _controller
        ..stop()
        ..value = 0;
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
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final disabled = _animationsDisabled ?? false;
            final phase = _controller.value;
            final half = phase <= 0.5 ? phase * 2 : (1 - phase) * 2;
            final bob = Curves.easeInOut.transform(half.clamp(0.0, 1.0));
            final translateY = disabled ? 0.0 : 2 - 7 * bob;
            final scale = disabled ? 1.0 : 1 + 0.025 * bob;
            return Transform.translate(
              key: ValueKey('${widget.animationKeyPrefix}-translation'),
              offset: Offset(0, translateY),
              child: Transform.scale(
                key: ValueKey('${widget.animationKeyPrefix}-scale'),
                scale: scale,
                child: CustomPaint(
                  key: ValueKey('${widget.animationKeyPrefix}-paint'),
                  painter: ButlerPainter(progress: disabled ? 0 : phase),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class ButlerPainter extends CustomPainter {
  const ButlerPainter({this.progress = 0});

  final double progress;

  static double _sample(double progress, List<(double, double)> frames) {
    for (var index = 0; index < frames.length - 1; index++) {
      final start = frames[index];
      final end = frames[index + 1];
      if (progress > end.$1) continue;
      final span = end.$1 - start.$1;
      if (span <= 0) return end.$2;
      final local = ((progress - start.$1) / span).clamp(0.0, 1.0);
      final eased = Curves.easeInOut.transform(local);
      return start.$2 + (end.$2 - start.$2) * eased;
    }
    return frames.last.$2;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 120, size.height / 120);

    final ears = Path()
      ..moveTo(33, 42)
      ..cubicTo(25, 38, 17, 43, 17, 51)
      ..cubicTo(17, 58, 23, 63, 31, 62)
      ..moveTo(87, 42)
      ..cubicTo(95, 38, 103, 43, 103, 51)
      ..cubicTo(103, 58, 97, 63, 89, 62);
    canvas.drawPath(ears, Paint()..color = const Color(0xFFF5F8FC));
    canvas.drawPath(
      ears,
      Paint()
        ..color = const Color(0xFFF5D8CA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );

    final body = Path()
      ..moveTo(60, 12)
      ..relativeCubicTo(7, 0, 11, 5, 10, 12)
      ..relativeCubicTo(9, -4, 16, 1, 16, 9)
      ..relativeCubicTo(9, -1, 15, 6, 13, 15)
      ..relativeCubicTo(8, 4, 9, 13, 3, 19)
      ..relativeCubicTo(5, 8, 1, 17, -7, 20)
      ..relativeCubicTo(0, 9, -8, 15, -17, 13)
      ..relativeCubicTo(-5, 8, -15, 9, -22, 4)
      ..relativeCubicTo(-7, 6, -18, 3, -21, -6)
      ..relativeCubicTo(-9, 1, -16, -6, -15, -15)
      ..relativeCubicTo(-8, -4, -10, -14, -3, -21)
      ..relativeCubicTo(-5, -8, -1, -18, 8, -20)
      ..relativeCubicTo(-1, -9, 7, -16, 16, -14)
      ..relativeCubicTo(3, -10, 13, -14, 21, -8)
      ..relativeCubicTo(4, -7, 10, -10, 18, -8)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFFF5F8FC));
    canvas.drawPath(
      body,
      Paint()
        ..color = const Color(0xFFF3D6C7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round,
    );

    final blink = _sample(progress, const [
      (0.0, 1.0),
      (0.23, 1.0),
      (0.25, 0.08),
      (0.27, 0.08),
      (0.29, 1.0),
      (1.0, 1.0),
    ]);
    canvas.save();
    canvas.translate(60, 55);
    canvas.scale(1, blink);
    canvas.translate(-60, -55);
    final dark = Paint()..color = const Color(0xFF443936);
    canvas.drawOval(const Rect.fromLTWH(38, 46, 14, 18), dark);
    canvas.drawOval(const Rect.fromLTWH(68, 46, 14, 18), dark);
    final white = Paint()..color = Colors.white;
    canvas.drawCircle(const Offset(43, 52), 2.3, white);
    canvas.drawCircle(const Offset(73, 52), 2.3, white);
    canvas.restore();
    canvas.drawPath(
      Path()
        ..moveTo(53, 68)
        ..quadraticBezierTo(60, 74, 67, 68),
      Paint()
        ..color = const Color(0xFFB0644D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      Path()
        ..moveTo(55, 64)
        ..quadraticBezierTo(60, 59, 65, 64)
        ..cubicTo(65, 69, 55, 69, 55, 64)
        ..close(),
      Paint()..color = const Color(0xFF4A3A37),
    );
    final cheek = Paint()..color = const Color(0xBFF7C8C1);
    canvas.drawCircle(const Offset(34, 68), 6, cheek);
    canvas.drawCircle(const Offset(86, 68), 6, cheek);
    final collarDegrees = _sample(progress, const [
      (0.0, 0.0),
      (0.42, 0.0),
      (0.48, -7.0),
      (0.54, 7.0),
      (0.60, -4.0),
      (0.64, 2.0),
      (0.68, 0.0),
      (1.0, 0.0),
    ]);
    canvas.save();
    canvas.translate(60, 89);
    canvas.rotate(collarDegrees * math.pi / 180);
    canvas.translate(-60, -89);
    canvas.drawPath(
      Path()
        ..moveTo(42, 89)
        ..quadraticBezierTo(60, 98, 78, 89),
      Paint()
        ..color = const Color(0xFF4397F7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    final bellX = _sample(progress, const [
      (0.0, 0.0),
      (0.42, 0.0),
      (0.48, -5.0),
      (0.54, 5.0),
      (0.60, -3.0),
      (0.65, 2.0),
      (0.70, 0.0),
      (1.0, 0.0),
    ]);
    final bellDegrees = _sample(progress, const [
      (0.0, 0.0),
      (0.42, 0.0),
      (0.48, -14.0),
      (0.54, 14.0),
      (0.60, -8.0),
      (0.65, 4.0),
      (0.70, 0.0),
      (1.0, 0.0),
    ]);
    canvas.save();
    canvas.translate(60 + bellX, 92);
    canvas.rotate(bellDegrees * math.pi / 180);
    canvas.drawCircle(Offset.zero, 4, Paint()..color = const Color(0xFFFFD878));
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ButlerPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
