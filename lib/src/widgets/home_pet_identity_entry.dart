import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/pet_archive_calendar_providers.dart';
import '../pet_archive_calendar/care_archive_actions.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'pet_pressable.dart';

/// 宠物舞台右上角的「身份证」入口，点击进入当前宠物的档案页。
///
/// 可见标签贴住卡片顶边与右边，右侧圆角由宠物卡统一裁切；自身不再画描边，
/// 让顶边只保留宠物卡那一层边线。标签面用浅粉 → 浅蓝的双色渐变，再叠一层
/// 静态细颗粒与左上受光模拟磨砂质感，避免在逐帧播放的宠物卡上再挂开销更高的
/// `BackdropFilter`。
class HomePetIdentityEntry extends ConsumerWidget {
  const HomePetIdentityEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final labelStyle = PetTypography.cardTitle.copyWith(
      fontSize: HomePetIdentityEntryStyle.labelSize,
      fontWeight: PetTextWeight.heavy,
      height: PetTextHeight.single,
    );
    return PetPressable(
      onTap: () => openPetArchivePage(context),
      clip: false,
      semanticLabel: messages.identityEntrySemanticLabel,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: HomePetIdentityEntryStyle.touchTarget,
          minHeight: HomePetIdentityEntryStyle.touchTarget,
        ),
        child: Align(
          alignment: Alignment.topRight,
          widthFactor: 1,
          heightFactor: 1,
          child: ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(
                minHeight: HomePetIdentityEntryStyle.minVisualHeight,
              ),
              decoration: const BoxDecoration(
                gradient: HomePetIdentityEntryStyle.fill,
                borderRadius: HomePetIdentityEntryStyle.borderRadius,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  const Positioned.fill(
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: ClipRRect(
                          borderRadius: HomePetIdentityEntryStyle.borderRadius,
                          child: CustomPaint(
                            painter: _HomePetIdentityEntryFrostPainter(),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: HomePetIdentityEntryStyle.padding,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          messages.identityEntryLabel,
                          maxLines: 1,
                          softWrap: false,
                          style: labelStyle,
                        ),
                        const SizedBox(
                          width: HomePetIdentityEntryStyle.arrowGap,
                        ),
                        const Icon(
                          // Miuix / Lucide 的右向图标都是线形箭头；参考图是实心圆角三角，
                          // 取 Material 的圆角播放三角作为最接近的同形箭头。
                          Icons.play_arrow_rounded,
                          size: HomePetIdentityEntryStyle.arrowSize,
                          color: PetColors.text,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 身份证入口的静态磨砂纹理：左上受光 + 两层极轻的细颗粒。
///
/// 颗粒位置逐点由整数哈希生成，不取随机数；外面套着 [RepaintBoundary]，
/// 宠物动画逐帧重绘时这一小块纹理不需要每帧重新计算。
class _HomePetIdentityEntryFrostPainter extends CustomPainter {
  const _HomePetIdentityEntryFrostPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = HomePetIdentityEntryStyle.frostSheen.createShader(bounds),
    );

    const spacing = HomePetIdentityEntryStyle.frostGrainSpacing;
    final columns = (size.width / spacing).ceil();
    final rows = (size.height / spacing).ceil();
    final grainPaint = Paint();
    for (var row = 0; row <= rows; row++) {
      for (var column = 0; column <= columns; column++) {
        final hash = _grainHash(column, row);
        final phase = ((hash >> 16) & 0xFF) / 255;
        final shade = hash & 7 == 0;
        grainPaint.color = (shade ? PetColors.text : PetColors.surface)
            .withValues(
              alpha: shade ? 0.012 + phase * 0.02 : 0.025 + phase * 0.09,
            );
        final jitterX = (((hash >> 8) & 0xFF) / 255 - 0.5) * spacing * 0.55;
        final jitterY = ((hash & 0xFF) / 255 - 0.5) * spacing * 0.55;
        canvas.drawCircle(
          Offset(
            (column + 0.5) * spacing + jitterX,
            (row + 0.5) * spacing + jitterY,
          ),
          HomePetIdentityEntryStyle.frostGrainRadius,
          grainPaint,
        );
      }
    }
  }

  static int _grainHash(int column, int row) {
    var value = (column * 0x1f123bb5 + row * 0x5f356495) & 0x7fffffff;
    value = ((value ^ (value >> 15)) * 0x2c1b3c6d) & 0x7fffffff;
    value = ((value ^ (value >> 12)) * 0x297a2d39) & 0x7fffffff;
    return value ^ (value >> 15);
  }

  @override
  bool shouldRepaint(covariant _HomePetIdentityEntryFrostPainter oldDelegate) {
    return false;
  }
}
