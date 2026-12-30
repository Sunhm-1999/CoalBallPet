import 'package:flutter/widgets.dart';

import 'pet_tokens.dart';

/// 「继续完善」头像内容区与领取身份证结果页的专属几何、色彩 token。
///
/// 两个界面共用同一枚胶囊按钮（[buttonHeight] / [buttonBorderWidth] 等），
/// 头像舞台各自只在这里定义一次。
abstract final class PetProfileCompletionVisuals {
  static const double contentMaxWidth = 420;

  // ——— 头像舞台 ———
  static const double avatarSize = 196;
  static const double avatarContentInset = 14;
  static const double avatarBorderWidth = 4;
  static const int avatarDecodeWidth = 512;
  // 品种头像素材是头在上、身体在下的方形图；兜底展示时按头部居中，
  // 略缩一点给圆框留出耳朵边距，再下移让头部落在圆框中央偏下位置，
  // 保留少量胸口、裁掉下半身。
  static const double avatarHeadScale = 0.92;
  static const double avatarHeadAnchor = 0.35;
  static const Color avatarBorder = PetColors.surface;
  static const LinearGradient avatarHaloGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFFFFE6BD), Color(0xFFFFF5E3)],
  );
  static const List<BoxShadow> avatarHaloShadow = <BoxShadow>[
    BoxShadow(
      color: PetColors.controlSoftShadow,
      offset: Offset(0, 10),
      blurRadius: 24,
    ),
  ];

  // ——— 胶囊按钮 ———
  static const double sourceButtonMaxWidth = 220;
  static const double buttonHeight = PetSizes.controlLarge;
  static const double buttonBorderWidth = 1.2;
  static const double buttonIconSize = PetIconSize.small;
  static const double buttonLoadingSize = 20;
  static const double buttonLoadingStroke = 2.2;
  static const double buttonDisabledOpacity = 0.5;

  /// 主行动胶囊与全 App 主按钮同一枚品牌蓝（[PetColors.coral]）+ 白字。
  static const Color primaryButtonSurface = PetColors.coral;
  static const Color primaryButtonInk = PetColors.onCoral;
  static const Color outlinedButtonSurface = PetColors.surface;
  static const Color outlinedButtonBorder = PetColors.surfaceBorder;
  static const Color outlinedButtonInk = PetColors.text;

  // ——— 领取身份证结果页 ———
  static const double successHeroSize = 168;
  static const double successActionMaxWidth = 300;
}

/// 「继续完善」页内滚轮的几何与色彩 token（生日年月日滚轮与体重滚轮共用）。
abstract final class PetBirthDatePickerVisuals {
  static const int yearColumnFlex = 6;
  static const int monthColumnFlex = 5;
  static const int dayColumnFlex = 5;
  static const int maximumAgeYears = 30;

  static const double itemExtent = 48;
  static const double wheelHeight = itemExtent * 5;
  static const double diameterRatio = 1.8;
  static const double perspective = 0.003;

  static const Color highlightFill = PetColors.surfaceMuted;
  static const Color selectedInk = PetColors.text;
  static const Color inactiveInk = PetColors.textTertiary;
  static const double disabledOpacity = 0.5;
}
