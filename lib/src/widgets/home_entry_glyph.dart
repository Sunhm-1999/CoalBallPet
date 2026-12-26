import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 首页功能入口的图形种类：任务中心 / 签到 / 问问。
enum HomeEntryKind { tasks, checkIn, ask }

extension HomeEntryKindColors on HomeEntryKind {
  /// 图形实色（压在浅色底座上）。
  Color get deep => switch (this) {
    HomeEntryKind.tasks => PetColors.homeEntryTasksDeep,
    HomeEntryKind.checkIn => PetColors.homeEntryCheckInDeep,
    HomeEntryKind.ask => PetColors.homeEntryAskDeep,
  };

  /// 图标底座浅色（图形默认压在这个平色上）。
  Color get soft => switch (this) {
    HomeEntryKind.tasks => PetColors.homeEntryTasksSoft,
    HomeEntryKind.checkIn => PetColors.homeEntryCheckInSoft,
    HomeEntryKind.ask => PetColors.homeEntryAskSoft,
  };
}

/// 宠物爪印轮廓（掌垫 + 四趾），以 (0, 0) 为中心、[size] 为整体宽度。
Path petPawPrintPath(double size) {
  final paw = Path()
    ..addOval(
      Rect.fromCenter(
        center: Offset(0, size * 0.20),
        width: size * 0.60,
        height: size * 0.52,
      ),
    );
  const toes = <(double, double, double, double)>[
    (-0.29, -0.22, 0.22, 0.27),
    (-0.10, -0.33, 0.23, 0.29),
    (0.10, -0.33, 0.23, 0.29),
    (0.29, -0.22, 0.22, 0.27),
  ];
  for (final (dx, dy, width, height) in toes) {
    paw.addOval(
      Rect.fromCenter(
        center: Offset(size * dx, size * dy),
        width: size * width,
        height: size * height,
      ),
    );
  }
  return paw;
}

/// 首页入口图标：圆角方块底座 + 同族实色矢量图形。
///
/// 任务中心（清单 + 对勾）、签到（台历 + 勾选）、问问（猫头气泡）三枚图形
/// 各自独立绘制，全部为矢量，不依赖位图资源；
/// 缩到 30dp 左右仍能读出语义（细节用负形/白色留白表达）。
///
/// [background] 为底座平色（默认 [HomeEntryKindColors.soft]，入口卡上传该入口的
/// 同族实色），[glow] 为底座同色系光晕（默认无），[glyphColor] 覆盖图形实色
/// （默认取该入口的 [HomeEntryKindColors.deep]；入口卡的实色底上传白色）。
class HomeEntryGlyph extends StatelessWidget {
  const HomeEntryGlyph({
    required this.kind,
    required this.size,
    this.background,
    this.glow,
    this.glyphColor,
    this.rim,
    super.key,
  });

  final HomeEntryKind kind;

  /// 图标可见尺寸（逻辑像素）。
  final double size;

  /// 底座平色；为 null 时用该入口的浅色底座 [HomeEntryKindColors.soft]。
  final Color? background;

  /// 底座光晕色；为 null 时不投影。
  final Color? glow;

  /// 图形实色；为 null 时用该入口的 [HomeEntryKindColors.deep]。
  final Color? glyphColor;

  /// 底座描边色；为 null 时不描边（入口卡的浅色面板上用它勾一圈极淡的发丝边）。
  final Color? rim;

  /// 设计稿基准尺寸：底座圆角与内部图形比例在这一档上定义。
  static const double designSize = 42;

  /// 底座圆角（设计稿基准尺寸下的取值）。
  static const double designRadius = 14;

  @override
  Widget build(BuildContext context) {
    final baseColor = background ?? kind.soft;
    // 实色徽标（入口卡）已经足够立得住，不再叠白色玻璃高光——否则白色负形
    // 图形会被洗淡；浅色底座（默认用法）仍保留那层高光。
    final sheen = baseColor.computeLuminance() > 0.5;
    return SizedBox.square(
      dimension: size,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox.square(
          dimension: designSize,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: baseColor,
              borderRadius: BorderRadius.circular(designRadius),
              border: rim == null
                  ? null
                  : Border.all(color: rim!, width: _badgeRimWidth),
              boxShadow: glow == null
                  ? null
                  : PetShadows.entryBannerBadge(glow!),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(designRadius),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (sheen)
                    CustomPaint(
                      painter: _EntryBadgeSheenPainter(
                        tint: glyphColor ?? kind.deep,
                      ),
                    ),
                  CustomPaint(
                    painter: homeEntryGlyphPainter(kind, color: glyphColor),
                    child: const SizedBox.expand(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 底座发丝边宽度（设计稿基准下的 1dp，随徽标等比缩放）。
  static const double _badgeRimWidth = 1;
}

/// 徽标底座的玻璃质感：左上斜向白色高光、右下同族淡色、上沿一条亮边。
///
/// 画在底座平色之上、图形之下，因此不会改变图形本身的像素（图形的实色与
/// 白色负形细节仍然精确压在最高层）。
final class _EntryBadgeSheenPainter extends CustomPainter {
  const _EntryBadgeSheenPainter({required this.tint});

  /// 同族实色：只用来在右下角压一层极淡的同色，与卡面呼应。
  final Color tint;

  /// 右下角同族色的浓度：只做「有颜色倾向的白」，不做成彩色底座。
  static const double _tintAlpha = 0.12;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            PetColors.homeEntryBadgeGloss,
            PetColors.homeEntryBadgeGloss.withValues(alpha: 0),
            tint.withValues(alpha: _tintAlpha),
          ],
          stops: const [0, 0.52, 1],
        ).createShader(rect),
    );
    // 上沿亮边：只勾上半个圆角矩形，读作玻璃面板的边缘反光。
    const radius = Radius.circular(HomeEntryGlyph.designRadius - _rimInset);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(_rimInset), radius),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _rimWidth
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            PetColors.homeEntryBadgeRim,
            PetColors.homeEntryBadgeRim.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );
  }

  static const double _rimInset = 0.5;
  static const double _rimWidth = 1;

  @override
  bool shouldRepaint(covariant _EntryBadgeSheenPainter oldDelegate) {
    return oldDelegate.tint != tint;
  }
}

/// 返回入口图形绘制器（[HomeEntryKind] → 独立矢量图形）。
///
/// [color] 覆盖图形实色，为 null 时用该入口的 [HomeEntryKindColors.deep]。
CustomPainter homeEntryGlyphPainter(HomeEntryKind kind, {Color? color}) =>
    switch (kind) {
      HomeEntryKind.tasks => _TasksGlyphPainter(HomeEntryKind.tasks, color),
      HomeEntryKind.checkIn => _CheckInGlyphPainter(
        HomeEntryKind.checkIn,
        color,
      ),
      HomeEntryKind.ask => _AskGlyphPainter(HomeEntryKind.ask, color),
    };

abstract base class _EntryGlyphPainter extends CustomPainter {
  const _EntryGlyphPainter(this.kind, this.color);

  final HomeEntryKind kind;

  /// 图形实色；为 null 时退回同族 [HomeEntryKindColors.deep]。
  final Color? color;

  /// 图形统一用一支实色：底座是浅色平色（或白色徽标），只有饱和实色图形
  /// 才能在其上立住；白色只作为图形内部的负形细节。
  Paint _fill(Color color) => Paint()
    ..color = color
    ..style = PaintingStyle.fill;

  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24;
    canvas.translate(
      (size.width - 24 * scale) / 2,
      (size.height - 24 * scale) / 2,
    );
    canvas.scale(scale, scale);
    _paintGlyph(canvas, color ?? kind.deep);
  }

  void _paintGlyph(Canvas canvas, Color color);

  @override
  bool shouldRepaint(covariant _EntryGlyphPainter oldDelegate) {
    return oldDelegate.kind != kind || oldDelegate.color != color;
  }
}

/// 任务中心：实心清单板 + 负形行隔与白色对勾。
///
/// 清单板（圆角矩形 + 顶部夹子）读作「任务列表」，板上用白色短横线表示条目、
/// 右下角一枚白色对勾表示「可完成」，26~34dp 下仍能一眼区分于日历图标。
final class _TasksGlyphPainter extends _EntryGlyphPainter {
  const _TasksGlyphPainter(super.kind, super.color);

  @override
  void _paintGlyph(Canvas canvas, Color color) {
    final board = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(3.4, 4.6, 20.6, 21.4),
          const Radius.circular(4.4),
        ),
      );
    final clip = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(9.0, 2.4, 15.0, 6.6),
          const Radius.circular(1.8),
        ),
      );
    canvas.drawPath(
      Path.combine(PathOperation.union, board, clip),
      _fill(color),
    );
    final white = _stroke(Colors.white, 1.7);
    canvas.drawLine(const Offset(6.8, 10.2), const Offset(17.2, 10.2), white);
    canvas.drawLine(const Offset(6.8, 13.6), const Offset(13.6, 13.6), white);
    // 勾选：白色粗笔画落在清单板右下角。
    canvas.drawPath(
      Path()
        ..moveTo(12.6, 17.6)
        ..lineTo(15.0, 20.0)
        ..lineTo(19.4, 15.0),
      _stroke(Colors.white, 2.3),
    );
  }
}

/// 签到：实心日历 + 负形装订环与勾选。
final class _CheckInGlyphPainter extends _EntryGlyphPainter {
  const _CheckInGlyphPainter(super.kind, super.color);

  @override
  void _paintGlyph(Canvas canvas, Color color) {
    final body = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(2.6, 4.8, 21.4, 21.4),
          const Radius.circular(4.6),
        ),
      );
    final rings = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(7.0, 2.4, 9.6, 7.0),
          const Radius.circular(1.3),
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(14.4, 2.4, 17.0, 7.0),
          const Radius.circular(1.3),
        ),
      );
    canvas.drawPath(
      Path.combine(PathOperation.union, body, rings),
      _fill(color),
    );
    canvas.drawLine(
      const Offset(4.6, 9.8),
      const Offset(19.4, 9.8),
      _stroke(Colors.white, 1.5),
    );
    canvas.drawPath(
      Path()
        ..moveTo(8.2, 14.6)
        ..lineTo(11.2, 17.6)
        ..lineTo(16.4, 11.8),
      _stroke(Colors.white, 2.6),
    );
  }
}

/// 问问：实心猫头气泡 + 负形双眼与尾巴。
final class _AskGlyphPainter extends _EntryGlyphPainter {
  const _AskGlyphPainter(super.kind, super.color);

  @override
  void _paintGlyph(Canvas canvas, Color color) {
    final head = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(3.0, 6.6, 21.0, 20.6),
          const Radius.circular(7.2),
        ),
      );
    final ears = Path()
      ..moveTo(6.4, 9.0)
      ..lineTo(5.4, 2.6)
      ..lineTo(11.8, 6.8)
      ..close()
      ..moveTo(17.6, 9.0)
      ..lineTo(18.6, 2.6)
      ..lineTo(12.2, 6.8)
      ..close();
    final tail = Path()
      ..moveTo(8.0, 18.4)
      ..lineTo(5.6, 22.8)
      ..lineTo(11.6, 19.6)
      ..close();
    canvas.drawPath(
      Path.combine(
        PathOperation.union,
        Path.combine(PathOperation.union, head, ears),
        tail,
      ),
      _fill(color),
    );
    final face = _fill(Colors.white);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(9.0, 12.4), width: 2.8, height: 3.4),
      face,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(15.0, 12.4),
        width: 2.8,
        height: 3.4,
      ),
      face,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(12.0, 16.6),
        width: 2.4,
        height: 1.8,
      ),
      face,
    );
  }
}
