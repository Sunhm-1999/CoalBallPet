import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_chevron.dart';

import '../theme/pet_typography.dart';

class NewUserSetupStep extends StatefulWidget {
  const NewUserSetupStep({
    required this.index,
    required this.title,
    required this.subtitle,
    this.locked = false,
    this.complete = false,
    this.onTap,
    super.key,
  });

  final int index;
  final String title;
  final String subtitle;
  final bool locked;
  final bool complete;
  final VoidCallback? onTap;

  @override
  State<NewUserSetupStep> createState() => _NewUserSetupStepState();
}

class _NewUserSetupStepState extends State<NewUserSetupStep> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = !widget.locked && widget.onTap != null;
    final card = RepaintBoundary(
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 80),
        curve: Curves.easeOut,
        child: Container(
          width: double.infinity,
          height: 76,
          decoration: BoxDecoration(
            color: widget.complete
                ? const Color(0xFFF5FBF4)
                : widget.locked
                ? const Color(0xFFFBF8F5)
                : const Color(0xE0FFFFFF),
            border: Border.all(
              color: widget.complete
                  ? const Color(0xFFCCE2D1)
                  : const Color(0xFFE5E7EB),
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A0F172A),
                offset: Offset(0, 9),
                blurRadius: 20,
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: widget.complete
                        ? const Color(0xFFDFF0E2)
                        : widget.locked
                        ? const Color(0xFFEEE8E3)
                        : const Color(0xFFF2F8FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    widget.complete ? '✓' : '${widget.index}',
                    textScaler: PetType.fixedTextScaler,
                    style: TextStyle(
                      color: widget.complete
                          ? const Color(0xFF16A34A)
                          : widget.locked
                          ? const Color(0xFFA79B94)
                          : PetColors.text,
                      fontSize: PetTextSize.pageTitle,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.heavy,
                      letterSpacing: 0,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            maxLines: 1,
                            style: const TextStyle(
                              color: PetColors.text,
                              fontSize: PetTextSize.cardTitle,
                              height: PetTextHeight.body,
                              fontWeight: PetTextWeight.bold,
                              letterSpacing: 0,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.subtitle,
                            maxLines: 1,
                            style: const TextStyle(
                              color: PetColors.textWarmMuted,
                              fontSize: PetTextSize.micro,
                              height: PetTextHeight.body,
                              fontWeight: PetTextWeight.regular,
                              letterSpacing: 0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                if (widget.complete)
                  const SizedBox(
                    width: 19,
                    child: Text(
                      '✓',
                      textAlign: TextAlign.center,
                      textScaler: PetType.fixedTextScaler,
                      style: TextStyle(
                        color: Color(0xFF16A34A),
                        fontSize: PetTextSize.pageTitle,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.medium,
                      ),
                    ),
                  )
                else if (widget.locked)
                  const SizedBox(
                    width: 19,
                    height: 19,
                    child: CustomPaint(painter: NewUserLockPainter()),
                  )
                else
                  // 行尾箭头是共享的 [PetChevron]（原来是字号 19 的字形 `›`，墨迹中心
                  // 在行框里同样偏低 3dp 上下）。
                  const SizedBox(width: 7, child: PetChevron()),
              ],
            ),
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: '${widget.index} ${widget.title} ${widget.subtitle}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTap: enabled ? widget.onTap : null,
        child: widget.locked ? Opacity(opacity: 0.58, child: card) : card,
      ),
    );
  }
}

class NewUserLockPainter extends CustomPainter {
  const NewUserLockPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = const Color(0xFFA79B94)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(5, 10, 14, 11),
        const Radius.circular(3),
      ),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(8, 10)
        ..lineTo(8, 7)
        ..cubicTo(8, 4.8, 9.8, 3, 12, 3)
        ..cubicTo(14.2, 3, 16, 4.8, 16, 7)
        ..lineTo(16, 10),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
