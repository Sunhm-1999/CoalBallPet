import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_flat_button.dart';
import 'pet_solid_action_face.dart';

/// App 强调色（珊瑚）的**扁平主行动面**。
///
/// 用户口径 2026-12：全 App 按钮统一成**扁平风**，取
/// `deliverables/首页任务中心-改版方案/plan-b.html` 与
/// `deliverables/推送机制全场景（case演示）.html` 的按钮语言——一条品牌珊瑚渐变
/// （左上 `#FF854A` → 右下 `#F54044`）+ 白字 + **一层**珊瑚柔影，不再有：
/// 发丝亮边、顶缘受光带、贴底抬亮、两端弧面内暗、三层落影。
///
/// 材质实现只有 [PetFlatButtonFace] 一份（AGENTS §56/§58），本组件只是它的历史名称
/// 与兼容壳：全 App 二十多处调用点（登录提交、任务卡行动芯片、卡片入口胶囊、
/// 顶栏「+」、弹层主按钮……）都从这里取面片，改一处即可整体换风格。
///
/// 职责边界不变：本组件**只画材质**，不负责几何与交互——外框尺寸、圆角、按压反馈、
/// 内容都由调用方给。
class PetAccentCapsuleFace extends StatelessWidget {
  const PetAccentCapsuleFace({
    required this.height,
    // 2026-10-28：与顶栏「+」同一档（14 圆角方形）。
    this.radius = PetRadius.glassControl,
    this.contentPadding,
    this.rimWidth = defaultRimWidth,
    this.glossFactor = defaultGlossFactor,
    this.endShadeFactor = defaultEndShadeFactor,
    this.shadow,
    this.backdrop,
    this.child,
    this.faceKey,
    this.shadowed = true,
    this.depth = 0,
    super.key,
  });

  /// 兼容常量：扁平化之后面片不再有发丝亮边，但调用点仍在按它换算横向留白
  /// （`13 - defaultRimWidth` 一类写法），保留原值以免几何跳动。
  static const double defaultRimWidth = 1.5;

  /// 历史参数（玻璃材质时期）：顶缘受光带占面片高度的比例。扁平材质不使用。
  static const double defaultGlossFactor = 0.42;

  /// 历史参数（玻璃材质时期）：左右两端内暗的宽度比例。扁平材质不使用。
  static const double defaultEndShadeFactor = 0.3;

  /// 可见高度（dp）。
  final double height;

  /// 外框圆角半径。
  final double radius;

  /// 面片内的内容内边距。
  final EdgeInsetsGeometry? contentPadding;

  /// 历史参数（玻璃材质时期）：发丝亮边宽度。扁平材质不使用。
  final double rimWidth;

  /// 历史参数（玻璃材质时期）：顶缘受光带比例。扁平材质不使用。
  final double glossFactor;

  /// 历史参数（玻璃材质时期）：两端内暗比例。扁平材质不使用。
  final double endShadeFactor;

  /// 历史参数（玻璃材质时期）：自定义落影。扁平材质统一走
  /// [PetFlatButtons.primaryShadow]，此参数仅为兼容调用点保留。
  final List<BoxShadow>? shadow;

  /// 历史参数（玻璃材质时期）：发丝边下面垫的不透明底色。扁平材质不再透背景，
  /// 此参数仅为兼容调用点保留。
  final Color? backdrop;

  final Widget? child;

  /// 面片的 key（供几何回归测量）。
  final Key? faceKey;

  /// 是否带珊瑚柔影；默认 true。分段控件的选中胶囊传 false（见
  /// `PetFlatButtonFace.shadowed`）。
  final bool shadowed;

  /// **3D 底座厚度**（dp）。`0`（默认）= 原来的扁平胶囊，行为一个像素都不变。
  ///
  /// 2026-10-28 用户口径「将 app 内所有的这种红色按钮都改为这种 3d 的」——全 App 的
  /// 红色主行动按钮分两条路：一条走 [PetPrimaryActionButton]（已在那一层统一改掉），
  /// 另一条是各处直连本组件的独立按钮。后者加 `depth: 4` 即变成实体按键（转调
  /// [PetSolidActionFace]），**总高仍是 [height]**（主面 = height − depth），
  /// 所以布局不会因为多了底座而溢出。
  final double depth;

  @override
  Widget build(BuildContext context) {
    if (depth > 0) {
      return PetSolidActionFace(
        height: height,
        radius: radius,
        depth: depth,
        // 落影开关跟着原胶囊的 `shadowed` 走：分段控件的选中胶囊传 false
        // （用户口径 2026-10-22 / 2026-10-28「删除…右下角的红色阴影」）。
        shadowed: shadowed,
        child: contentPadding == null
            ? child
            : Padding(padding: contentPadding!, child: child),
      );
    }
    return PetFlatButtonFace(
      height: height,
      tone: PetFlatButtonTone.primary,
      radius: radius,
      contentPadding: contentPadding,
      faceKey: faceKey,
      shadowed: shadowed,
      child: child,
    );
  }
}
