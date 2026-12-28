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
  static const valueMaxWidth = 240.0;
  static const valueGap = PetSpacing.s2;
  static const chevronSize = 18.0;
  static const chevronGap = PetSpacing.s1;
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
  static const iconSize = 26.0;
  static const iconColor = PetColors.text;
  static const unreadDotSize = 12.0;
  static const unreadDotTop = 7.0;
  static const unreadDotRight = 7.0;
  static const contentTopOffset = 56.0;
}

/// 「我的」页宠物滚动条上方的用户头像 + 昵称入口。
abstract final class ProfileUserHeaderStyle {
  static const height = 64.0;
  static const avatarSize = 56.0;
  static const avatarGap = PetSpacing.s4;
  static const nameStyle = TextStyle(
    color: PetColors.text,
    fontSize: PetTextSize.page,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.bold,
  );
  static const chevronSize = PetTextSize.number;
  static const chevronGap = PetSpacing.s2;
  static const pressRadius = PetRadius.card;
}
