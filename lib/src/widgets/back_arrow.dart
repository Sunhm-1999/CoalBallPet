import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';

/// 全 App「左上角返回控件」的**图标框**边长（20dp）。
///
/// 2026-10-13 用户口径「左上角的返回需要整个 app 保持统一的大小，不要有的大有的小」：
/// 这一族此前散着 10×17 / 20 / 21 / 22 四种图标框（容器另有 42 方、40 圆、被 `AppBar`
/// 紧约束拉长的 48×56）。现在**图标框只有 20 这一个数**——改到某一处时用这个常量，
/// 别再写 21/22；容器口径见 [backArrowButtonExtent]。
///
/// [BackArrowIcon] 贴的是**整枚按钮**的位图，本常量只用来保留各调用点原有的
/// 「图标框」占位与 `SizedBox` 尺寸。
const double backArrowIconBoxSize = 20;

/// 返回按钮的**可见边长**（dp）：可见按钮边长 = **38**。
///
/// 2026-10-13 统一尺寸口径时是 42（44 触控 / 42 可见 / 20 图标框）；2026-10-28 用户
/// 口径（逐字）：「所有的返回按钮应该也是这个大小」——与「能不能吃 / 新手指南」页里
/// 那批图片按钮（36dp）对齐：42 → 36 → **38**（同日再调「返回按钮稍微大一点」，
/// 比 36 那档内容图标略大一点，作为导航控件更压得住）。**触控区仍是 44dp**，
/// 只缩可见面片。
///
/// [BackArrowIcon] 按这个边长整枚贴图，调用点给的 20dp 图标框只作占位——位图自带
/// 圆角方块底板，所以调用点外层若还留着白底 / 玻璃面片，必须删掉（只保留点击热区
/// 与版位）。
const double backArrowButtonExtent = 38;

/// 全 App 唯一的「返回」按钮。
///
/// ## 它是一整枚按钮的位图，不是一个图标字形
///
/// 收敛过程（AGENTS §56/§58）：同一枚返回字形此前散在 8 份私有 Painter 加若干
/// `LucideIcons.chevronLeft*` / `LucideIcons.arrowLeft*`；2026-10-10 收敛成一份自绘字形；
/// 2026-10-16 换成「3D 亮面白方块 + 橙色立体箭头」的整按钮位图素材；2026-12 改成
/// 「珊瑚渐变底板 + 白色粗箭头」；2026-10-26 又回到「奶白圆面 + 深墨细 `‹`」的自绘；
/// 2026-10-27 改为 [PetAssets.backButton] 的奶白圆钮位图；2026-10-29 上午改走
/// 「白卡 3D 实体键 + 矢量箭头」。
///
/// **2026-10-29 用户口径（逐字，附素材）：「页面左上角所有的返回按钮换为这个，大小
/// 适配统一一下」**——回到整枚位图：奶白圆角方块 + 深灰粗 `‹`（顶部高光、底部暖影）。
/// 素材见 [PetAssets.backButton]（`assets/pet_app/back-button.png`，1024 源图按 alpha
/// 包围盒裁切 → 补 2% 留白 → 192×192）。
///
/// 于是它**自带底板**：各调用点外层的白底 / 发丝描边 / 玻璃圆片都不再参与可见观感，
/// 只保留触控占位。
///
/// 画布仍是「调用点给的图标框」：用 [OverflowBox] 突破 20dp 约束画到 [extent]，
/// 点击热区、语义标签与版位全部保持原样。
class BackArrowIcon extends StatelessWidget {
  const BackArrowIcon({
    this.extent = backArrowButtonExtent,
    this.icon,
    this.size,
    this.color,
    super.key,
  });

  /// 可见按钮的边长（dp）。默认全 App 统一的 38；小屋族顶栏的 40dp 占位传 40。
  final double extent;

  /// 箭头字形；不传时仍是全 App 统一的那枚 `chevronLeft`。
  final IconData? icon;

  /// 箭头字形边长；不传时保持默认的 20dp 图标框。
  final double? size;

  /// 箭头颜色；不传时沿用页面正文墨色。
  final Color? color;

  @override
  Widget build(BuildContext context) {
    // 清白主题：回到平台常规箭头，不再使用带底板的 3D 位图。
    return Center(
      child: Icon(
        icon ?? LucideIcons.chevronLeft,
        size: size ?? backArrowIconBoxSize,
        color: color ?? PetColors.text,
      ),
    );
  }
}
