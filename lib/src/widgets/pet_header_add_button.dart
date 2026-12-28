import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import 'pet_accent_capsule.dart';
import 'pet_header_press_feedback.dart';

/// 顶栏 40dp 珊瑚「+」按钮（毛球小屋顶栏「添加 / 分享宠物」入口、
/// 设备页顶栏「添加设备」入口）。
///
/// 为什么单独一份（AGENTS §56/§58）：两处顶栏各写过一份同构的「40dp 见方 +
/// 圆角 14 + 珊瑚材质 + 加号笔形 + 按压反馈」控件——毛球小屋那枚是
/// `PetAccentCapsuleFace` + 白色笔画，设备页那枚是自绘玻璃面 + 珊瑚色小笔画，
/// 40dp 上读起来是两套东西（用户口径 2026-10-14：「设备页面右上角的添加设备
/// 按钮和毛球小屋顶部的创建宠物加号按钮有点不一样，应该要保持一致」）。
/// 现按 §56/§58 收敛为这一份实现，两处只差异语义标签与 key。
///
/// 几何 / 材质 / 笔形以**毛球小屋顶栏那枚**为基准：
/// - 外观 40×40、圆角 14，材质只有 [PetAccentCapsuleFace] 一份（2026-12 起它内部
///   就是扁平主行动面 [PetFlatButtonFace]：一条品牌珊瑚渐变 + 一层柔影，没有发丝
///   亮边、顶缘受光与两端内暗）；
/// - 历史兼容参数（`endShadeFactor: 0` 等）在扁平材质下已不参与绘制，保留只为
///   不动调用点与几何；
/// - 「+」压在珊瑚实色上，笔画取白 [PetColors.onCoral]，图标盒默认 20dp，
///   线宽 2、两笔各 18dp 长（笔形见 [PetHeaderPlusPainter]）；
/// - 面片**不吃横向内边距**（`contentPadding: EdgeInsets.zero`）：40dp 见方是钉死的
///   几何，而面片默认按高度取 `paddingFor(40)` = 左右各 16dp，会把 20dp 的图标盒压成
///   8dp 宽——「+」于是被横向压扁成一根细长竖笔（用户 2026-10-19 截图：「这个按钮
///   变形了」）。图标本来就按面片的 `alignment: center` 居中，这层留白不需要；
/// - 按压反馈走共享的 [PetHeaderPressFeedback]。
class PetHeaderAddButton extends StatelessWidget {
  const PetHeaderAddButton({
    required this.onTap,
    required this.semanticLabel,
    this.faceKey,
    this.imageAsset,
    this.depth = 0,
    this.iconSize = PetHeaderAddButton.defaultIconSize,
    super.key,
  });

  final VoidCallback onTap;
  final String semanticLabel;

  /// 珊瑚面片的 key：调用方各自的几何回归仍按原 key 取节点（不为收敛改 key 口径）。
  final Key? faceKey;

  /// 整枚按钮换成成品图片（自带面片与图形）；为 null 时保持「珊瑚胶囊 + 自绘加号」。
  ///
  /// 用户口径 2026-10-26：「毛球小屋顶部的添加和消息的图标换一下」——只有首页顶栏传图，
  /// 设备页等其它调用点不传，行为不变。
  final String? imageAsset;

  /// 面片的 **3D 底座厚度**（dp）；`0` = 原来的扁平胶囊。
  ///
  /// 2026-10-28 用户口径：「暂时替换掉毛球小屋顶部的添加按钮为现在使用的红色的那种
  /// 按钮，然后中间是一个加号」——首页调用点不传 [imageAsset]、改传 `depth: 3`，
  /// 走全 App 统一的 3D 珊瑚按钮 + 白色加号；其它调用点默认 0，行为一字不变。
  final double depth;

  /// 「+」图标盒边长；默认保持原有 20dp，只有需要更轻的顶栏入口才覆盖。
  final double iconSize;

  /// 可见边长。
  static const double size = 40;

  /// 外框圆角半径：**`PetRadius.glassControl`（14）** 的圆角方形。
  ///
  /// 2026-10-28 用户口径（逐字）：「按钮都方一些，跟那个添加按钮一样」——这枚就是基准，
  /// 全 App 按钮的圆角都对齐到它。材质与厚度：`depth: 4` 的 3D 珊瑚面 + 三段渐变。
  static const double radius = PetRadius.glassControl;

  /// 「+」图标盒边长。
  static const double defaultIconSize = 20;

  @override
  Widget build(BuildContext context) {
    final asset = imageAsset;
    return SizedBox.square(
      dimension: size,
      child: PetHeaderPressFeedback(
        semanticLabel: semanticLabel,
        onTap: onTap,
        child: asset != null
            ? Image.asset(
                asset,
                width: size,
                height: size,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                cacheWidth: (size * 3).round(),
                excludeFromSemantics: true,
              )
            : PetAccentCapsuleFace(
                key: faceKey,
                height: size,
                radius: radius,
                depth: depth,
                endShadeFactor: 0,
                // 钉死的方面片 + 定尺寸图标：横向留白只会挤扁「+」（见类注释）。
                contentPadding: EdgeInsets.zero,
                child: SizedBox.square(
                  dimension: iconSize,
                  child: Icon(
                    LucideIcons.plus,
                    size: iconSize,
                    color: PetColors.onCoral,
                  ),
                ),
              ),
      ),
    );
  }
}

/// 顶栏「+」笔形：20dp 画布内的两笔实心端短横，各 18dp 长、线宽 2。
///
/// 画布按**短边取正方形**再整体等比缩放：笔形是方的，横竖两笔的臂长与线宽必须同一
/// 比例。上一版按 `scale(width / 20, height / 20)` 各自缩放，一旦画布不是正方形
/// （2026-10-19 面片横向内边距把图标盒挤成 8×20），「+」就被拉成一根细长竖笔。
class PetHeaderPlusPainter extends CustomPainter {
  const PetHeaderPlusPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = PetColors.onCoral
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final side = math.min(size.width, size.height);
    if (side <= 0) {
      return;
    }
    canvas.save();
    // 长边方向居中：非方形画布里笔形仍落在正中间，不被某一侧贴边裁掉。
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(side / 20);
    canvas.drawLine(const Offset(10, 1), const Offset(10, 19), paint);
    canvas.drawLine(const Offset(1, 10), const Offset(19, 10), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
