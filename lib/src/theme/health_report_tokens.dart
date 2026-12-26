import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'pet_theme.dart';
import 'pet_tokens.dart';

/// 健康页 / 健康报告的设计 token。
///
/// 健康页与报告来自 v2 的 `feature/health-report-redesign`：组件层级与内容沿用
/// v2，配色、圆角与间距统一接到当前「清白」主题的 [PetColors] / [PetSpacing] /
/// [PetRadius]。新增的健康语义色（状态底、分隔线）只在这里出现一次。
abstract final class HealthReportColors {
  static const surface = PetColors.surface;
  static const homeCard = PetColors.surface;
  static const homeInk = PetColors.text;
  static const textPrimary = PetColors.text;
  static const textSecondary = PetColors.textSecondary;
  static const reportBody = PetColors.textSecondary;
  static const homeMuted = PetColors.textTertiary;
  static const textHint = PetColors.textTertiary;
  static const homeHairline = PetColors.surfaceBorder;
  static const neutralBorder = PetColors.surfaceBorder;
  static const border = PetColors.surfaceBorder;
  static const surfaceMuted = PetColors.surfaceMuted;

  /// 品牌浅底：报告入口图标的圆底、代际胶囊的底色。
  static const cream = PetColors.coralSoft;

  static const success = PetColors.success;
  static const successSurface = PetColors.successSoft;
  static const warning = PetColors.warning;
  static const warningDeep = PetColors.warning;

  /// 提醒浅底：当前主题没有单独的暖色底，取浅琥珀并在白卡上保持 ≥4.5:1 的文字对比。
  static const warningSurface = Color(0xFFFFF7E8);
  static const danger = PetColors.danger;
  static const dangerSurface = PetColors.dangerSoft;
  static const textOnBrand = PetColors.onCoral;

  // 指标族色：沿用当前 App 的渐变扁平图标色相族（绿=健康、天蓝=设备、紫=我的等）。
  static const welcomeAccent = PetColors.iconFaceGreen;
  static const welcomeAccentDeep = PetColors.success;
  static const homeAccentGreen = PetColors.iconFaceGreen;
  static const homeAccentOrange = PetColors.iconFaceCoral;
  static const homeAccentBlue = PetColors.iconFaceSky;
  static const homeAccentApricot = PetColors.iconFaceAmber;
  static const homeAccentSky = PetColors.iconFaceSky;
  static const homeAccentPurple = PetColors.iconFaceViolet;
  static const homeAccentPurpleDeep = PetColors.iconFaceViolet;
  static const homeAccentPink = PetColors.iconFaceCoral;

  /// 异常点 / 偏离提示：沿用危险语义色，不用品牌蓝。
  static const brandDeep = PetColors.danger;

  static const roomCanvas = PetColors.canvas;

  /// 健康报告主卡阴影：清白主题的轻量 [PetShadows.xs]。
  static List<BoxShadow> get homeCardShadowSoft => PetShadows.xs;

  /// 指标详情页的浅色页底。
  static const welcomeBackground = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[PetColors.canvas, PetColors.surface],
  );
}

abstract final class HealthReportSpacing {
  static const xs = PetSpacing.s1;
  static const sm = PetSpacing.s2;
  static const md = PetSpacing.s3;
  static const lg = PetSpacing.s4;
  static const xl = PetSpacing.s6;
  static const xxl = PetSpacing.s8;

  /// 页面左右留白：沿用当前 App 的 20dp。
  static const pagePadding = PetSizes.pageGutter;

  static const cardGap = 10.0;
  static const controlHeight = 54.0;

  static const radiusSm = PetRadius.sm;
  static const radiusMd = PetRadius.card;
  static const radiusLg = PetRadius.cardLarge;
  static const radiusXl = 24.0;
  static const radiusFull = PetRadius.round;
}

/// 健康页二级页沿用当前全局主题（v2 的 `AppTheme.welcome` 是它自己的青绿浅色主题，
/// 换肤后不再单独覆盖一层 Theme）。
abstract final class HealthReportTheme {
  static ThemeData get welcome => PetTheme.light;
}

/// 健康页二级页的状态栏样式：浅底 + 深色图标。
abstract final class HealthReportSystemUi {
  static final SystemUiOverlayStyle onLight = SystemUiOverlayStyle.dark
      .copyWith(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemStatusBarContrastEnforced: false,
        systemNavigationBarColor: PetColors.surface,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      );
}
