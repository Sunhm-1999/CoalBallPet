import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_accent_capsule.dart';

import '../theme/pet_typography.dart';

class DeviceWifiField extends StatefulWidget {
  const DeviceWifiField({
    required this.label,
    this.hint = '',
    required this.controller,
    required this.keyName,
    this.obscureText = false,
    this.trailingLabel,
    this.onTrailing,
    super.key,
  });

  final String label;

  /// 框内提示（用户口径 2026-10-10：名称 / 密码两个框里都要有提示文案）。
  /// 可选：留空即不显示提示。
  final String hint;
  final TextEditingController controller;
  final String keyName;
  final bool obscureText;
  final String? trailingLabel;
  final VoidCallback? onTrailing;

  @override
  State<DeviceWifiField> createState() => _DeviceWifiFieldState();
}

class _DeviceWifiFieldState extends State<DeviceWifiField> {
  late bool _obscured;

  @override
  void initState() {
    super.initState();
    _obscured = widget.obscureText;
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(covariant DeviceWifiField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 79.5,
      child: Stack(
        children: [
          Positioned(
            left: 3,
            right: 0,
            top: 0,
            height: 18.85,
            child: Text(
              widget.label,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                color: PetColors.textWarmMuted,
                fontSize: PetTextSize.label,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 27.5,
            height: 52,
            child: Stack(
              children: [
                Positioned.fill(
                  child: TextField(
                    key: ValueKey('new-user-device-wifi-${widget.keyName}'),
                    controller: widget.controller,
                    obscureText: widget.obscureText && _obscured,
                    maxLines: 1,
                    textAlignVertical: TextAlignVertical.center,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.bodyLarge,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.regular,
                    ),
                    decoration: InputDecoration(
                      isDense: false,
                      constraints: const BoxConstraints.tightFor(height: 52),
                      filled: true,
                      fillColor: Colors.white,
                      // 两个框右侧统一留 96dp，与设备添加页的同一组件口径一致。
                      contentPadding: const EdgeInsets.fromLTRB(14, 0, 96, 0),
                      hintText: widget.hint,
                      hintStyle: const TextStyle(
                        color: PetColors.textTertiary,
                        fontSize: PetTextSize.bodyLarge,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.regular,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                      ),
                    ),
                  ),
                ),
                if (widget.trailingLabel != null)
                  Positioned(
                    right: 8,
                    top: 8,
                    bottom: 8,
                    child: GestureDetector(
                      key: const ValueKey('new-user-device-wifi-switch'),
                      behavior: HitTestBehavior.opaque,
                      onTap: widget.onTrailing,
                      // 与设备添加页那颗「切换网络」（`DeviceAddWifiField`）同一材质：
                      // 全 App 唯一的珊瑚玻璃胶囊（`PetAccentCapsuleFace`）。几何沿用
                      // 原值（框内上下各 8dp = 36dp 可见高、横向内衬 10dp、字号 11 /
                      // w800 / `TextScaler.noScaling`、key 与回调），唯二变化是圆角
                      // 由 11 统一到 `PetRadius.control`(16)、字色取 [PetColors.onCoral]。
                      // 落影同取贴身那一档：36dp 的小片子套主按钮的 `actionPill`
                      // 会糊出框外。
                      child: PetAccentCapsuleFace(
                        height: 36,
                        radius: PetRadius.control,
                        shadow: PetShadows.taskTabCoralThumb,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                        ),
                        child: Text(
                          widget.trailingLabel!,
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                            color: PetColors.onCoral,
                            fontSize: PetTextSize.micro,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ),
                    ),
                  )
                else ...[
                  if (widget.controller.text.isNotEmpty)
                    Positioned(
                      right: 44,
                      top: 4,
                      child: GestureDetector(
                        key: const ValueKey(
                          'new-user-device-wifi-password-clear',
                        ),
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          widget.controller.clear();
                          FocusScope.of(context).requestFocus();
                        },
                        child: const SizedBox(
                          width: 44,
                          height: 44,
                          child: Center(
                            child: SizedBox(
                              width: 14,
                              height: 14,
                              child: CustomPaint(painter: DeviceClearPainter()),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    right: 0,
                    top: 4,
                    child: GestureDetector(
                      key: const ValueKey(
                        'new-user-device-wifi-password-toggle',
                      ),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _obscured = !_obscured),
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CustomPaint(
                              painter: DeviceEyePainter(obscured: _obscured),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class DeviceClearPainter extends CustomPainter {
  const DeviceClearPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF6B7280)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      const Offset(1.5, 1.5),
      Offset(size.width - 1.5, size.height - 1.5),
      paint,
    );
    canvas.drawLine(
      Offset(size.width - 1.5, 1.5),
      Offset(1.5, size.height - 1.5),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class DeviceEyePainter extends CustomPainter {
  const DeviceEyePainter({required this.obscured});

  final bool obscured;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF6B7280)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(1.5, size.height / 2)
      ..cubicTo(5, 4, 15, 4, size.width - 1.5, size.height / 2)
      ..cubicTo(15, size.height - 4, 5, size.height - 4, 1.5, size.height / 2);
    canvas.drawPath(path, paint);
    canvas.drawCircle(size.center(Offset.zero), 2.5, paint);
    if (obscured) {
      canvas.drawLine(
        const Offset(3, 3),
        Offset(size.width - 3, size.height - 3),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant DeviceEyePainter oldDelegate) =>
      oldDelegate.obscured != obscured;
}
