import 'package:flutter/material.dart';

import 'pet_tokens.dart';

/// 主页与健康页顶栏的宠物身份区（头像 + 名字 / 性别 / 下拉 / 年龄）。
///
/// 两页共用 `PetHeaderSwitcher`：头像放大后仍保持 320~600dp 可用，窄屏自动收成
/// [compactAvatarSize]，文案列拿到剩余宽度并允许省略号，不挤压右侧操作按钮。
abstract final class PetHeaderIdentityStyle {
  /// 顶栏内容行高（不含状态栏）；系统字号放大时由组件按文案高度继续撑高。
  static const double height = 112.0;

  /// 常规屏头像外框边长。
  static const double avatarSize = 88.0;

  /// 窄屏头像外框边长。
  static const double compactAvatarSize = 68.0;

  /// 可用宽度低于该值时切到紧凑头像，给名字 / 年龄留出阅读宽度。
  static const double compactWidthThreshold = 216.0;

  /// 设备页顶栏只有「+」一枚操作按钮，设备名通常比宠物名更长；可用宽度低于该值
  /// 时同样切到紧凑头像，保证 320dp 宽度下设备名不被截断。
  static const double deviceCompactWidthThreshold = 256.0;

  static const double avatarRadius = 28.0;
  static const double compactAvatarRadius = 22.0;
  static const double avatarInset = 5.0;
  static const double compactAvatarInset = 4.0;
  static const double avatarImageRadius = avatarRadius - avatarInset;
  static const double compactAvatarImageRadius =
      compactAvatarRadius - compactAvatarInset;

  /// 头像到身份文案列的间距。
  static const double avatarGap = 14.0;
  static const double compactAvatarGap = 10.0;

  /// 身份块与顶栏上下边至少保留的呼吸位（系统字号放大时行高随内容增长）。
  static const double verticalPadding = 12.0;

  /// 名字行内部：名字 → 性别徽章 → 下拉箭头。
  static const double nameSexGap = 6.0;
  static const double sexChevronGap = 4.0;

  /// 名字行到年龄行的间距。
  static const double nameAgeGap = 3.0;

  static const double sexIconSize = 22.0;
  static const double chevronSize = 18.0;

  /// 健康页右侧「今日」标题在窄屏 / 大字号下让位给宠物身份区。
  static const double healthTitleMinWidth = 320.0;
  static const double healthTitleMaxWidth = 96.0;
}

/// 顶栏头像的炫彩环：以 App 品牌蓝为起点，串起青蓝、鸢尾紫与性别粉。
///
/// 颜色全部取现有主题 token，不引入体系外色相；环体使用扫掠渐变让四边自然换色，
/// 外沿保留一圈白金受光线、内侧收一道深色接缝，光晕则沿用贴地柔影 + 品牌色环境光。
abstract final class PetAvatarAuroraStyle {
  static const double overflow = 0.6;
  static const double outerLineWidth = 1.0;
  static const double seamWidth = 0.8;

  /// 蓝 → 青 → 紫 → 玫 → 粉 → 蓝的闭环扫掠渐变，首尾同色避免接缝。
  static const SweepGradient ringGradient = SweepGradient(
    colors: <Color>[
      PetColors.coralActionStart,
      PetColors.iconFaceSky,
      PetColors.iconFaceViolet,
      PetColors.petSexFemaleFace,
      PetColors.petSexFemaleLight,
      PetColors.coralActionStart,
    ],
    stops: <double>[0, 0.18, 0.38, 0.56, 0.78, 1],
    transform: GradientRotation(-2.0943951024),
  );

  static const List<BoxShadow> glow = <BoxShadow>[
    BoxShadow(color: Color(0x1A0F172A), offset: Offset(0, 4), blurRadius: 10),
    BoxShadow(
      color: Color(0x364397F7),
      offset: Offset(0, 6),
      blurRadius: 16,
      spreadRadius: -3,
    ),
    BoxShadow(
      color: Color(0x2E7A63E2),
      offset: Offset(-2, 5),
      blurRadius: 16,
      spreadRadius: -4,
    ),
    BoxShadow(
      color: Color(0x24DC718C),
      offset: Offset(2, 4),
      blurRadius: 12,
      spreadRadius: -3,
    ),
  ];
}
