import 'package:flutter/material.dart';

import 'pet_tokens.dart';
import 'pet_typography.dart';

/// 「我的」页用户入口与个人中心的视觉 token。
///
/// 颜色全部取煤球宠物现有语义色；这里只收本族新增的几何、字号与间距，
/// 避免在页面与组件中散落字面量。
abstract final class ProfileCenterStyle {
  // ---------------------------------------------------------------- 画布
  static const pageBackground = PetColors.canvas;
  static const pageTopInset = PetSpacing.s2;
  static const notificationTopInset = PetSpacing.s1;

  // ---------------------------------------------------------------- 头像
  static const avatarSize = 88.0;

  /// 头像容器在圆外留一圈白边，和截图里的圆形头像区保持一致。
  static const avatarFramePadding = 3.0;
  static const avatarFrameInsets = EdgeInsets.all(avatarFramePadding);
  static const avatarFrameColor = PetColors.surface;
  static const avatarFallbackFill = PetColors.peach;
  static const avatarFallbackAsset = PetAssets.petTypeDogPortrait;
  static const avatarBadgeSize = 26.0;
  static const avatarBadgeInset = 0.0;
  static const avatarBadgeBorderWidth = 2.0;
  static const avatarBadgeFill = PetColors.text;
  static const avatarBadgeInk = PetColors.onCoral;
  static const avatarBadgeIconSize = 14.0;
  static const avatarLoadingSize = 28.0;
  static const avatarLoadingStrokeWidth = 2.0;
  static const avatarLoadingScrim = Color(0x59111827);
  static const avatarBottomGap = 24.0;

  // ---------------------------------------------------------------- 分组卡
  static const groupGap = 16.0;

  /// 主页页头与首卡、各张大卡片之间的统一竖直间距。
  static const cardStackGap = 14.0;
  static const groupRadius = PetRadius.card;
  static const groupFill = PetColors.surface;
  static const rowMinHeight = 56.0;
  static const rowPadding = EdgeInsets.symmetric(horizontal: PetSpacing.s4);
  static const titleStyle = TextStyle(
    color: PetColors.text,
    fontSize: PetTextSize.cardTitle,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.regular,
  );
  static const valueStyle = TextStyle(
    color: PetColors.textTertiary,
    fontSize: PetTextSize.body,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.regular,
  );
  static const valueGap = PetSpacing.s2;
  static const dividerThickness = 0.5;
  static const dividerPadding = EdgeInsets.symmetric(horizontal: PetSpacing.s4);
  static const dividerColor = PetColors.surfaceBorder;

  // ---------------------------------------------------------------- 说明与底部按钮
  static const hintGap = PetSpacing.s2;
  static const hintPadding = EdgeInsets.symmetric(horizontal: PetSpacing.s4);
  static const hintStyle = TextStyle(
    color: PetColors.textTertiary,
    fontSize: PetTextSize.caption,
    height: PetTextHeight.body,
  );
  static const sectionGap = PetSpacing.s6;
  static const logoutGap = PetSpacing.s7;
  static const logoutHeight = 52.0;
  static const logoutRadius = PetRadius.card;
  static const logoutFill = PetColors.surface;
  static const logoutTextStyle = TextStyle(
    color: PetColors.danger,
    fontSize: PetTextSize.bodyLarge,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.bold,
  );

  // ---------------------------------------------------------------- 选择弹层 / 输入
  static const sheetRadius = PetRadius.cardPhoto;
  static const sheetPadding = EdgeInsets.fromLTRB(
    PetSpacing.s5,
    PetSpacing.s3,
    PetSpacing.s5,
    PetSpacing.s5,
  );
  static const sheetTitleGap = PetSpacing.s4;
  static const sheetTitleStyle = TextStyle(
    color: PetColors.text,
    fontSize: PetTextSize.section,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.bold,
  );
  static const optionMinHeight = 52.0;
  static const optionRadius = PetRadius.sm;
  static const optionSelectedFill = PetColors.infoSoft;
  static const optionSelectedInk = PetColors.coralDeep;
  static const optionInk = PetColors.text;
  static const optionCheckSize = 20.0;
  static const dialogRadius = PetRadius.cardPhoto;
  static const dialogInsetPadding = EdgeInsets.symmetric(
    horizontal: PetSpacing.s5,
  );
  static const dialogPadding = EdgeInsets.fromLTRB(
    PetSpacing.s6,
    PetSpacing.s5,
    PetSpacing.s6,
    PetSpacing.s4,
  );
  static const dialogTitleStyle = TextStyle(
    color: PetColors.text,
    fontSize: PetTextSize.section,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.bold,
  );
  static const dialogGap = PetSpacing.s4;
  static const inputRadius = PetRadius.sm;
  static const inputPadding = EdgeInsets.symmetric(
    horizontal: PetSpacing.s3,
    vertical: PetSpacing.s3,
  );
  static const inputFill = PetColors.surfaceMuted;
  static const inputTextStyle = TextStyle(
    color: PetColors.text,
    fontSize: PetTextSize.body,
    height: PetTextHeight.body,
  );
  static const inputHintStyle = TextStyle(
    color: PetColors.textTertiary,
    fontSize: PetTextSize.body,
    height: PetTextHeight.body,
  );
  static const dialogActionGap = PetSpacing.s2;
  static const dialogActionStyle = TextStyle(
    fontSize: PetTextSize.body,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.bold,
  );

  // ---------------------------------------------------------------- 消息通知
  static const notificationGroupGap = PetSpacing.s3;
  static const notificationCardPadding = EdgeInsets.all(PetSpacing.s4);
  static const notificationIconSize = 40.0;
  static const notificationIconRadius = PetRadius.sm;
  static const notificationIconFill = PetColors.infoSoft;
  static const notificationIconInk = PetColors.coralDeep;
  static const notificationGlyphSize = PetIconSize.small;
  static const notificationContentGap = PetSpacing.s3;
  static const notificationTitleStyle = TextStyle(
    color: PetColors.text,
    fontSize: PetTextSize.cardTitle,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.bold,
  );
  static const notificationBodyGap = PetSpacing.s1;
  static const notificationBodyStyle = TextStyle(
    color: PetColors.textSecondary,
    fontSize: PetTextSize.body,
    height: PetTextHeight.body,
  );
  static const notificationTagStyle = TextStyle(
    color: PetColors.textTertiary,
    fontSize: PetTextSize.caption,
    height: PetTextHeight.title,
  );
  static const notificationFooterGap = PetSpacing.s6;
  static const notificationFooterStyle = TextStyle(
    color: PetColors.textTertiary,
    fontSize: PetTextSize.caption,
    height: PetTextHeight.body,
  );
}

/// 「我的」页顶部固定操作区（当前仅保留右上角消息通知入口）。
abstract final class ProfileHeaderStyle {
  static const touchSize = 44.0;
  static const iconSize = PetIconSize.base;

  /// 2026-12-28 用户提供的 `消息.svg`：线性铃铛，按 `PetColors.text` 渲染为
  /// 256×256 透明 PNG，顶栏按 [iconSize] 显示。
  static const iconAsset = 'assets/pet_app/profile-header-message.png';
  static const unreadDotSize = 12.0;
  static const unreadDotTop = 7.0;
  static const unreadDotRight = 7.0;

  /// 22sp 标题在 76dp 页头内垂直居中时的字形视觉底边（从页头顶部起算）。
  static const titleVisualBottom = 48.0;

  /// 首卡顶部从标题视觉底边再留出与卡片相同的竖直间距，视觉节奏一致。
  static const contentTopOffset =
      titleVisualBottom + ProfileCenterStyle.cardStackGap;
  static const titleStyle = TextStyle(
    color: PetColors.text,
    fontSize: PetTextSize.page,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.bold,
  );
}

/// 「我的」页顶部的用户入口卡片（头像 + 昵称）。
abstract final class ProfileUserHeaderStyle {
  static const avatarSize = 56.0;
  static const avatarGap = PetSpacing.s4;
  static const padding = EdgeInsets.symmetric(
    horizontal: PetSpacing.s4,
    vertical: PetSpacing.s3,
  );
  static const nameStyle = TextStyle(
    color: PetColors.text,
    fontSize: PetTextSize.page,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.bold,
  );
  static const pressRadius = PetRadius.card;
}

/// 「我的」页「我的设备 / 我的宠物」两张半宽快捷卡与「检查更新」行。
abstract final class ProfileQuickEntryStyle {
  static const gap = PetSpacing.s3;
  static const height = 88.0;
  static const padding = EdgeInsets.symmetric(
    horizontal: PetSpacing.s4,
    vertical: PetSpacing.s3,
  );
  static const titleStyle = TextStyle(
    color: PetColors.text,
    fontSize: PetTextSize.section,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.bold,
  );
  static const countGap = PetSpacing.s1;
  static const countStyle = TextStyle(
    color: PetColors.textTertiary,
    fontSize: PetTextSize.label,
    height: PetTextHeight.title,
  );
  static const iconSize = 24.0;
  static const glyphSize = PetIconSize.inline;
  static const iconRadius = PetRadius.xs;
  static const updateSpinnerSize = 18.0;
  static const updateSpinnerStrokeWidth = 2.0;
  static const updateSpinnerColor = PetColors.coralDeep;
  static const updateCheckDuration = Duration(milliseconds: 1500);
}

/// 「我的」页菜单入口的标准图标：统一 20dp 图形、36dp 浅底图标位。
abstract final class ProfileMenuIconStyle {
  static const slotSize = 36.0;
  static const iconSize = PetIconSize.small;
  static const iconRadius = PetRadius.xs;
}

/// 「关于煤球」页的商标、版本与底部备案信息。
abstract final class ProfileAboutStyle {
  static const topGap = PetSpacing.s6;
  static const logoSize = 96.0;
  static const logoRadius = 18.0;
  static const logoGap = PetSpacing.s4;
  static const versionStyle = TextStyle(
    color: PetColors.textTertiary,
    fontSize: PetTextSize.body,
    height: PetTextHeight.title,
  );
  static const cardsGap = PetSpacing.s7;
  static const footerGap = PetSpacing.s5;
  static const footerLineGap = PetSpacing.s1;
  static const icpStyle = TextStyle(
    color: PetColors.textTertiary,
    fontSize: PetTextSize.caption,
    height: PetTextHeight.body,
  );
  static const copyrightStyle = TextStyle(
    color: PetColors.textTertiary,
    fontSize: PetTextSize.caption,
    height: PetTextHeight.body,
  );
}
