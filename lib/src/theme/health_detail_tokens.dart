import 'pet_tokens.dart';

/// 健康领域详情页（趋势图版）的布局 token。
///
/// 只承载趋势页专用的几何；颜色、字号、圆角、阴影和动效仍走全 App 的
/// `PetColors` / `PetTypography` / `PetRadius` / `PetShadow` / `PetMotion`。
abstract final class HealthDetailLayout {
  static const double cardPadding = PetSpacing.s4;
  static const double tabRowHeight = PetSizes.touchTarget;
  static const double tabItemWidth = PetSizes.touchTarget;
  static const double tabUnderlineWidth = 20.0;
  static const double tabUnderlineHeight = 3.0;
  static const double tabUnderlineGap = PetSpacing.s1;
  static const double periodTitleRowHeight = PetSizes.touchTarget;
  static const double periodHeaderGap = PetSpacing.s2;
  static const double periodHeaderBottomGap = PetSpacing.s3;
  static const double heroTopGap = PetSpacing.s1;
  static const double pageTopGap = PetSpacing.s2;
  static const double pageBottomGap = PetSpacing.s5;
  static const double arrowTouchSize = PetSizes.touchTarget;
  static const double arrowIconSize = PetIconSize.inline;
  static const double retryGap = PetSpacing.s3;
  static const double loadingSize = PetSizes.controlSmall;
  static const double heroLoadingSize = PetSpacing.s6;
  static const double loadingStrokeWidth = 2.4;
  static const double periodSwitchSlideFraction = 0.16;
}

/// 趋势柱状图的几何与透明度 token。
abstract final class HealthTrendChartTokens {
  static const double plotHeight = 176.0;
  static const double plotVerticalPadding = 8.0;
  static const double xAxisHeight = 32.0;

  /// 字号放大时，X 轴标签区每倍字号增加的额外高度。
  static const double xAxisTextGrowth = 24.0;
  static const double knobRowHeight = 16.0;
  static const double stateHeight = plotHeight + xAxisHeight + knobRowHeight;
  static const double yAxisWidth = 42.0;

  /// 字号放大时，右侧 Y 轴刻度区每倍字号增加的额外宽度。
  static const double yAxisWidthGrowth = 18.0;
  static const double yAxisLabelGap = PetSpacing.s1;
  static const double axisLabelLineGap = 2.0;
  static const int yAxisIntervals = 4;
  static const double gridLineWidth = 1.0;
  static const double axisLineWidth = 1.0;
  static const double barWidthRatio = 0.56;
  static const double barMaxWidth = 12.0;
  static const double barMinWidth = 2.5;
  static const double barTopRadius = 4.0;
  static const double minBarHeight = 1.5;
  static const double knobRadius = 6.0;
  static const double knobBorderWidth = 1.0;
  static const double unselectedBarOpacity = 0.42;
  static const double gridLineOpacity = 0.55;
  static const double axisLineOpacity = 0.65;
  static const double knobBorderOpacity = 0.9;
}
