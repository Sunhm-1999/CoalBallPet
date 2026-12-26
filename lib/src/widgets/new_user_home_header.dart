import 'package:flutter/material.dart';

import '../first_use/first_use_messages.dart';
import '../theme/pet_tokens.dart';
import 'profile_formatters.dart';

String pointsText(int? points) =>
    points == null ? '0' : formatProfilePoints(points);

class NewUserAddButton extends StatelessWidget {
  const NewUserAddButton({
    required this.onTap,
    this.messages = const FirstUseMessageCatalog.chinese(),
    super.key,
  });

  final VoidCallback onTap;

  /// 无障碍标签用的文案目录；默认中文，保持既有调用点与测试的中文口径。
  final FirstUseMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: messages.createPetAction,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          // 扁平口径（用户 2026-12）：白底 + 一条发丝描边，半透明白玻璃与落影下线；
          // 形状（40 × 40 / 圆角 14）与图标一笔未动。
          decoration: BoxDecoration(
            color: PetFlatButtons.secondaryFace,
            border: Border.all(
              color: PetFlatButtons.secondaryBorder,
              width: PetFlatButtons.borderWidth,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: const SizedBox.square(
            dimension: 24,
            child: CustomPaint(painter: NewUserPlusPainter()),
          ),
        ),
      ),
    );
  }
}

class NewUserPlusPainter extends CustomPainter {
  const NewUserPlusPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = PetColors.coralDeep
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width / 2, 5),
      Offset(size.width / 2, size.height - 5),
      paint,
    );
    canvas.drawLine(
      Offset(5, size.height / 2),
      Offset(size.width - 5, size.height / 2),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
