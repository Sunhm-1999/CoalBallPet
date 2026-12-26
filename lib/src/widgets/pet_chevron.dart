import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';

/// 行尾 / 列表项「›」箭头的**唯一一份实现**（几何绘制，尖端落在盒中心）。
///
/// 为什么不用字形：`›` 的落点由字体决定，本工程 `fontFamily: PetFonts.sans` 指向内置
/// `assets/fonts/NotoSansSC-Variable.ttf`；量该字体的 `head`/`hhea` 与 '›'(U+203A) 字形
/// bbox 后逐档复核（字号 19/20/22/24，`height` 为 null / 1.0 / 1.45 都算过），墨迹中心
/// **一致地比行框几何中心低 3.2~3.5dp** —— 看上去就是「箭头没上下居中、有点偏下」，
/// 且随机型字体不同还会漂。几何绘制的尖端固定在盒中心，各机型一致。
///
/// 横向口径与原字形一致：墨迹**右缘贴住盒右缘**（原字形把墨迹挤在行框左半，右缘本来
/// 就落在盒子右缘），因此替换后文案与箭头之间的间距、箭头到卡片右缘的留白都不变。
///
/// 复用面（均已迁移到这唯一实现）：`PetListRow`（我的宠物列表）/「宠物入口」选择行 /
/// 宠物详情表单的出生日期与品种行 / 宠物设置页出生日期行 / 建档页年龄行 / 日历弹层的
/// 上/下月 / 账户设置行 / 铲屎官中心卡 / 邀请入口卡 / 分享渠道行 / 建档选择行 /
/// 快乐时光列表行。原 `ProfilePetChevronPainter` 已随之删除。
class PetChevron extends StatelessWidget {
  const PetChevron({
    this.height = 16,
    this.strokeWidth = PetChevronPainter.defaultStrokeWidth,
    this.color = PetColors.coralDeep,
    this.direction = PetChevronDirection.right,
    super.key,
  });

  /// 箭头**可见墨迹**的纵向高度（含线宽）。默认 16 对应「原字号 20~22 的字形」那一档
  /// 体量（墨迹约 3.8×7.6dp，原字形是 3.46×7.9dp，宽高互换只是笔形差异）；更小的列表
  /// （如快乐时光）传 14。
  final double height;

  /// 笔宽。
  ///
  /// 默认 [PetChevronPainter.defaultStrokeWidth]（1.1）——与全局其它细箭头一致，且
  /// **不随 [height] 缩放**：只放大高度会让箭头变得又长又细。需要更大更醒目的一枚就
  /// 同时给这个值（如铲屎官中心入口卡 2026-10-20：height 24 + strokeWidth 1.8）。
  final double strokeWidth;

  final Color color;

  /// 指向：右为行尾「›」，左为翻月上一条「‹」。
  final PetChevronDirection direction;

  @override
  Widget build(BuildContext context) {
    // 2026-12-25：迁移到 Lucide 图标，盒宽比保持 7/16，避免行尾间距变化。
    return SizedBox(
      height: height,
      width: height * PetChevronPainter.boxWidthRatio,
      child: FittedBox(
        fit: BoxFit.contain,
        child: Transform.flip(
          flipX: direction == PetChevronDirection.left,
          child: Icon(LucideIcons.chevronRight, size: height, color: color),
        ),
      ),
    );
  }
}

enum PetChevronDirection { right, left }

/// 「›」的笔形：两笔等长、「尖端」几何中心落在画布中心，圆头圆角。
///
/// 常量按原字形的墨迹标定（`strokeWidth` 1.1 + 圆头后墨迹约 3.8×7.6dp，与字号 20~22 的
/// 字形墨迹 3.46×7.9dp 同体量），半跨距按 [height] 等比缩放。
class PetChevronPainter extends CustomPainter {
  const PetChevronPainter({
    required this.height,
    this.strokeWidth = defaultStrokeWidth,
    this.color = PetColors.coralDeep,
    this.direction = PetChevronDirection.right,
  });

  /// 与 [PetChevron.height] 同值：盒高（= 墨迹高）。
  final double height;

  /// 笔宽（默认档，不随 [height] 缩放）。
  final double strokeWidth;

  final Color color;
  final PetChevronDirection direction;

  /// 盒宽 / 盒高。取 7 / 16：墨迹横向跨度约 3.8dp、右缘再留约 0.5dp —— 横向与改造前
  /// 的落点一致（见 [PetChevron] 类注释）。
  static const double boxWidthRatio = 7 / 16;

  /// 16dp 基准档下的半跨距与默认线宽（线宽默认不随尺寸缩放，与全局其它细箭头一致）。
  static const double defaultStrokeWidth = 1.1;
  static const double _halfWidthAt16 = 1.35;
  static const double _halfHeightAt16 = 3.25;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = height / 16;
    final halfWidth = _halfWidthAt16 * scale;
    final halfHeight = _halfHeightAt16 * scale;
    final center = size.center(Offset.zero);
    final tipX = direction == PetChevronDirection.right
        ? center.dx + halfWidth
        : center.dx - halfWidth;
    final tailX = direction == PetChevronDirection.right
        ? center.dx - halfWidth
        : center.dx + halfWidth;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(tailX, center.dy - halfHeight)
        ..lineTo(tipX, center.dy)
        ..lineTo(tailX, center.dy + halfHeight),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant PetChevronPainter oldDelegate) =>
      height != oldDelegate.height ||
      strokeWidth != oldDelegate.strokeWidth ||
      color != oldDelegate.color ||
      direction != oldDelegate.direction;
}
