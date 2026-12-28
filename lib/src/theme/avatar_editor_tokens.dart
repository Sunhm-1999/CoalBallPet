import 'package:flutter/material.dart';

import 'pet_tokens.dart';

/// 全局头像编辑器的视觉与几何 token。
///
/// 编辑器始终是深色全屏画布，不跟随页面浅色表面切换；框内保持照片原色，
/// 框外只用一层压暗遮罩。颜色、间距、按钮尺寸都在这里收口，页面不写字面量。
abstract final class AvatarEditorTokens {
  static const transparent = Color(0x00000000);
  static const background = Color(0xFF0B0D11);
  static const stageBackground = Color(0xFF000000);
  static const toolbarBackground = Color(0xFF0F1115);
  static const toolbarHairline = Color(0x1FFFFFFF);
  static const titleInk = Color(0xFFFFFFFF);
  static const secondaryInk = Color(0xB8FFFFFF);
  static const disabledInk = Color(0x61FFFFFF);
  static const loadingInk = Color(0xFFFFFFFF);
  static const cropScrim = Color(0x99000000);
  static const cropBorder = Color(0xF2FFFFFF);

  static const topBarHeight = 56.0;
  static const topBarPadding = EdgeInsets.symmetric(horizontal: PetSpacing.s2);
  static const closeTouchSize = 48.0;
  static const toolbarMinHeight = 76.0;
  static const toolbarPadding = EdgeInsets.symmetric(
    horizontal: PetSpacing.s4,
    vertical: PetSpacing.s2,
  );
  static const toolbarItemMinWidth = 56.0;
  static const toolbarItemGap = PetSpacing.s1;
  static const iconSize = PetIconSize.base;
  static const doneWidth = 92.0;
  static const doneHeight = 44.0;
  static const donePadding = EdgeInsets.symmetric(horizontal: PetSpacing.s5);

  static const cropSideMargin = PetSpacing.s5;
  static const cropVerticalMargin = PetSpacing.s4;
  static const maxCropSide = 520.0;
  static const cropBorderWidth = 2.0;
  static const cropCornerRadiusRatio = 0.30;

  static const statusGap = PetSpacing.s4;
  static const statusHorizontalPadding = PetSpacing.s8;
  static const loadingSize = 28.0;
  static const loadingStrokeWidth = 2.0;
  static const errorIconSize = PetIconSize.hero;
  static const retryWidth = 132.0;
  static const retryHeight = 44.0;
}

/// 统一头像来源选择层的 token。
abstract final class AvatarSourceSheetTokens {
  static const radius = PetRadius.cardPhoto;
  static const background = PetColors.surface;
  static const barrier = PetColors.modalScrim;
  static const padding = EdgeInsets.fromLTRB(
    PetSpacing.s5,
    PetSpacing.s2,
    PetSpacing.s5,
    PetSpacing.s4,
  );
  static const handleSize = Size(40, 4);
  static const handleColor = PetColors.surfaceBorder;
  static const handleBottom = PetSpacing.s4;
  static const subtitleGap = PetSpacing.s1;
  static const optionsTop = PetSpacing.s5;
  static const optionGap = PetSpacing.s2;
  static const optionRadius = PetRadius.control;
  static const optionMinHeight = 60.0;
  static const optionPadding = EdgeInsets.symmetric(
    horizontal: PetSpacing.s4,
    vertical: PetSpacing.s3,
  );
  static const optionFill = PetColors.surfaceMuted;
  static const optionIconPlateSize = 40.0;
  static const optionIconPlateFill = PetColors.peach;
  static const optionIconSize = PetIconSize.small;
  static const optionIconInk = PetColors.coralDeep;
  static const optionIconGap = PetSpacing.s3;
  static const optionChevronSize = 16.0;
  static const cancelGap = PetSpacing.s2;
  static const cancelHeight = 48.0;
  static const cancelRadius = PetRadius.control;
  static const cancelInk = PetColors.textSecondary;
}

/// 宠物头像右下角/右上角编辑提示徽标。
abstract final class PetAvatarEditBadgeTokens {
  static const size = 26.0;
  static const iconSize = 14.0;
  static const fill = PetColors.text;
  static const border = PetColors.surface;
  static const borderWidth = 2.0;
  static const ink = PetColors.onCoral;
}
