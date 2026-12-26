import 'package:flutter/material.dart';

import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import 'back_arrow.dart';
import 'pet_glass_icon_button.dart';

/// 我的页与任务中心等二级页面通用的圆形返回按钮。
///
/// 触控区 44 × 44，可见按钮 38 × 38；**可见的那一枚整按钮由 [BackArrowIcon] 贴图**
/// （2026-10-29 用户口径：奶白圆角方块 + 深灰粗 `‹` 的整枚位图，见
/// `PetAssets.backButton`）。本类只负责三件本家族特有的事：给出 44dp 触控区、
/// 把几何交给 [PetGlassIconButton]（`plate: false`，不再垫一层白底），以及语义标签
/// 回落到目录口径。
///
/// **只有一套配色**：深墨箭头 + 半透明白圆面，深色相机页也一样用这一套
/// （用户口径 2026-10-14 定了「不要再有黑色透明那档、全 App 同一个返回键」，
/// 此后材质换过两轮，仍然**一套到底**——压在整页相机画面上时这枚浅色圆面最清楚）。
///
/// 无障碍标签按 [semanticLabel] 优先；未显式传入时取 [messages] 的「返回」
/// （默认中文目录，与既有行为逐字一致）。
class ProfileBackButton extends StatelessWidget {
  const ProfileBackButton({
    required this.onPressed,
    this.semanticLabel,
    this.messages = const ProfileMessageCatalog.chinese(),
    this.icon,
    this.iconSize,
    super.key,
  });

  final VoidCallback onPressed;
  final String? semanticLabel;
  final ProfileMessageCatalog messages;
  final IconData? icon;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    // 2026-10-30 用户口径（逐字）：「所有页面的左上角的图标的左边好像没有左对齐，
    // 专属形象页面就是，明显对比下下面的卡片有点偏右」——**白色按钮（面片）的左缘**
    // 要比页面内容左缘（`PetSizes.pageGutter`）偏右约 4dp：38dp 位图居中在 42dp 可见
    // 方块、42 又居中在 44dp 触控区，三层各让出约 1dp，加上位图自带的 2% 透明留白。
    // 这里把**整枚视觉**左移 [backButtonLeftOpticalShift]，让白方块的左缘与下方卡片的
    // 左缘对齐；触控区仍是 44dp（`Transform` 不参与布局，热区不变）。
    return Transform.translate(
      offset: const Offset(-backButtonLeftOpticalShift, 0),
      child: PetGlassIconButton(
        onPressed: onPressed,
        semanticLabel: semanticLabel ?? messages.backLabel,
        // 面片由 [BackArrowIcon] 整枚绘制，这一层不再铺白底。
        plate: false,
        contentSize: iconSize ?? PetGlassIconButton.iconSize,
        child: BackArrowIcon(icon: icon, size: iconSize),
      ),
    );
  }
}

/// 返回键的**视觉左移量**（dp）：让白色面片左缘与页面内容左缘（[PetSizes.pageGutter]）
/// 对齐。
///
/// 实测（专属形象页，1080px / 3x）：白色面片左缘 24dp，内容卡片左缘 20dp，差 4dp。
/// 来源：38dp 位图在 42dp 可见方块里居中（+2dp）、42 在 44dp 触控区里居中（+1dp）、
/// 位图自带 2% 透明留白（约 +0.8dp）。
const double backButtonLeftOpticalShift = 4;

/// [ProfileBackLeading] 需要占用 `AppBar.leadingWidth` 的宽度。
///
/// AppBar 会把 `leading` 收成这个宽度的**紧约束**：页面留白（20）+ 触控区（44）
/// 才够放下 42 × 42 的可见按钮，并让它左缘落在与二级页自绘顶栏相同的
/// [PetSizes.pageGutter] 上（宽度给不够会把按钮横向压变形）。
const double profileBackLeadingWidth =
    PetSizes.pageGutter + PetSizes.touchTarget;

/// `AppBar.leading` 槽位里的统一返回按钮。
///
/// 与二级页自绘顶栏（签到 / 剧本 / 任务中心 / 邀请）里用的是同一枚
/// [ProfileBackButton]，这里只负责把它对齐到页面留白；调用方必须同时把
/// `AppBar.leadingWidth` 设为 [profileBackLeadingWidth]。
class ProfileBackLeading extends StatelessWidget {
  const ProfileBackLeading({
    required this.onPressed,
    this.semanticLabel,
    this.messages = const ProfileMessageCatalog.chinese(),
    super.key,
  });

  final VoidCallback onPressed;
  final String? semanticLabel;
  final ProfileMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: PetSizes.pageGutter),
      child: ProfileBackButton(
        onPressed: onPressed,
        semanticLabel: semanticLabel,
        messages: messages,
      ),
    );
  }
}
