import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import 'pet_bottom_sheet_surface.dart';
import 'pet_pressable.dart';
import 'prototype_dialog_close_button.dart';

import '../theme/pet_typography.dart';

enum ProfilePetEntryChoiceKind { camera, qr }

class ProfilePetEntryChoiceSheet extends StatelessWidget {
  const ProfilePetEntryChoiceSheet({
    required this.safeBottom,
    required this.messages,
    required this.onClose,
    required this.onCreate,
    required this.onShare,
    super.key,
  });

  final double safeBottom;
  final ProfileMessageCatalog messages;
  final VoidCallback onClose;
  final VoidCallback onCreate;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return PetBottomSheetSurface(
      key: const ValueKey('profile-pet-entry-choice'),
      padding: EdgeInsets.fromLTRB(18, 16, 18, 24 + safeBottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 36,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  messages.addPetLabel,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    fontSize: PetTextSize.pageTitle,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: PrototypeDialogCloseButton(onPressed: onClose),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ProfilePetEntryChoiceRow(
            key: const ValueKey('profile-pet-create-choice'),
            title: messages.createPetTitle,
            copy: messages.createPetCopy,
            kind: ProfilePetEntryChoiceKind.camera,
            onTap: onCreate,
          ),
          const SizedBox(height: 9),
          ProfilePetEntryChoiceRow(
            key: const ValueKey('profile-pet-share-choice'),
            title: messages.joinSharedPetTitle,
            copy: messages.joinSharedPetCopy,
            kind: ProfilePetEntryChoiceKind.qr,
            onTap: onShare,
          ),
        ],
      ),
    );
  }
}

class ProfilePetEntryChoiceRow extends StatelessWidget {
  const ProfilePetEntryChoiceRow({
    required this.title,
    required this.copy,
    required this.kind,
    required this.onTap,
    super.key,
  });

  final String title;
  final String copy;
  final ProfilePetEntryChoiceKind kind;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final camera = kind == ProfilePetEntryChoiceKind.camera;
    return SizedBox(
      height: 68,
      child: PetPressable(
        onTap: onTap,
        semanticLabel: title,
        borderRadius: 18,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: PetColors.surface,
            border: Border.all(color: const Color(0xFFE5E7EB)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              // 2026-12-26 用户口径（「把这两个选项的图片图标，换成icon图标」）：
              // 两行改用单色矢量图标，44dp 图标位与文字起点保持不动；行尾箭头同时去掉。
              SizedBox.square(
                dimension: 44,
                child: Center(
                  child: MiuixIcon(
                    vector: camera
                        ? MiuixIcons.os4.addCircle
                        : MiuixIcons.os4.scan,
                    size: 28,
                    tint: PetColors.coralDeep,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        fontSize: PetTextSize.body,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      copy,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: PetColors.textWarmMuted,
                        fontSize: PetTextSize.caption,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 「添加宠物」弹层两行图标的**线框字形**（相机 / 扫码框）。
///
/// ⚠ 已不再有调用点：2026-12-26 起两行图标改用 [MiuixIcon] 的
/// `MiuixIcons.os4.addCircle` / `MiuixIcons.os4.scan`，见 [ProfilePetEntryChoiceRow]。
/// 类保留供回退到旧的自绘线框版时使用。
class ProfilePetEntryChoicePainter extends CustomPainter {
  const ProfilePetEntryChoicePainter(this.kind, this.color);

  final ProfilePetEntryChoiceKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (kind == ProfilePetEntryChoiceKind.camera) {
      final body = RRect.fromRectAndRadius(
        Rect.fromLTWH(1, size.height * .27, size.width - 2, size.height * .63),
        const Radius.circular(3),
      );
      canvas.drawRRect(body, paint);
      canvas.drawPath(
        Path()
          ..moveTo(size.width * .3, size.height * .27)
          ..lineTo(size.width * .4, size.height * .12)
          ..lineTo(size.width * .65, size.height * .12)
          ..lineTo(size.width * .73, size.height * .27),
        paint,
      );
      canvas.drawCircle(
        Offset(size.width * .52, size.height * .58),
        size.width * .17,
        paint,
      );
      return;
    }
    final short = size.width * .27;
    final long = size.width * .42;
    for (final anchor in [
      const Offset(1, 1),
      Offset(size.width - 1, 1),
      Offset(1, size.height - 1),
      Offset(size.width - 1, size.height - 1),
    ]) {
      final left = anchor.dx < size.width / 2;
      final top = anchor.dy < size.height / 2;
      canvas.drawLine(
        anchor,
        Offset(anchor.dx + (left ? long : -long), anchor.dy),
        paint,
      );
      canvas.drawLine(
        anchor,
        Offset(anchor.dx, anchor.dy + (top ? long : -long)),
        paint,
      );
    }
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2),
        width: short,
        height: short,
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant ProfilePetEntryChoicePainter oldDelegate) =>
      kind != oldDelegate.kind || color != oldDelegate.color;
}
