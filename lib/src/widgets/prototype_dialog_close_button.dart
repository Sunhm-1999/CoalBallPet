import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'common_messages.dart';

/// 全 App 弹窗 / 弹层唯一的关闭键。
///
/// 几何口径：**40dp 布局槽位 / 点击热区 + 视觉 0.85 缩放（34dp 槽位、15.3dp 叉）**。
/// 位置口径固定为**标题行最右、右缘贴弹层内容留白、与标题垂直居中**（用户口径
/// 2026-10-29：「所有的弹窗关闭按钮，大小统一，位置统一」）。新增弹窗不要再自备
/// `LucideIcons.x` / `CustomPaint`。
///
/// 2026-10-30 用户口径：「统一这种底部弹窗，右上角使用这种叉号按钮的尺寸，统一成
/// 切换宠物这个大小」——切换宠物弹窗先按 0.85 试过一档，确认后收回到这里：**所有**
/// 使用点的视觉统一缩到 40dp × 0.85 = 34dp；布局占位、点击热区与位置仍是原来的
/// 40dp 那一档，所以各弹窗标题行的排版不会跟着动。
class PrototypeDialogCloseButton extends StatefulWidget {
  const PrototypeDialogCloseButton({
    required this.onPressed,
    this.semanticLabel,
    this.messages = const CommonMessageCatalog.chinese(),
    super.key,
  });

  final VoidCallback onPressed;

  /// 读屏文案；为空时用 [messages] 的通用「关闭」。
  final String? semanticLabel;

  /// 通用文案来源；默认中文（既有调用方输出逐字不变）。
  final CommonMessageCatalog messages;

  @override
  State<PrototypeDialogCloseButton> createState() =>
      _PrototypeDialogCloseButtonState();
}

class _PrototypeDialogCloseButtonState
    extends State<PrototypeDialogCloseButton> {
  /// 视觉缩放：40dp 统一档的 0.85（视觉 34dp、叉 15.3dp）。
  ///
  /// 用户口径 2026-10-30：「统一成切换宠物这个大小」。只缩视觉，不缩布局槽位与
  /// 点击热区——外层仍是 [PetSizes.controlSmall] 的 40dp 占位。
  static const double _visualScale = 0.85;

  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel ?? widget.messages.closeSemantic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: widget.onPressed,
        child: SizedBox.square(
          // 40dp 布局槽位 / 点击热区保持不变；视觉缩到 34dp。
          dimension: PetSizes.controlSmall,
          child: Center(
            child: Transform.scale(
              scale: _visualScale,
              child: Transform.scale(
                scale: _pressed ? .96 : 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    // 扁平口径（用户 2026-12）：平时是透明面（只有那枚自绘叉），按下
                    // 时的反馈面走 soft 档的暖中性实底，不描边、不落影。
                    color: _pressed
                        ? PetFlatButtons.softFace
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const SizedBox.square(
                    dimension: PetSizes.controlSmall,
                    child: Center(
                      child: SizedBox.square(
                        dimension: PetSizes.dialogCloseGlyph,
                        child: CustomPaint(painter: _PrototypeClosePainter()),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PrototypeClosePainter extends CustomPainter {
  const _PrototypeClosePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF6C5B53)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(Offset.zero, Offset(size.width, size.height), paint)
      ..drawLine(Offset(size.width, 0), Offset(0, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
