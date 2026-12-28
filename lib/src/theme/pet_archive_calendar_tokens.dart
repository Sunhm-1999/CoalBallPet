import 'package:flutter/material.dart';

import 'pet_tokens.dart';
import 'pet_typography.dart';

/// 「宠物档案 / 照护日历」的专属几何与排版 token。
///
/// 颜色、字号、间距与圆角优先复用 `pet_tokens.dart` 的基础 token；这里只登记本功能
/// 的块级几何，避免在页面里散落数字。月历在 320dp 宽时用 4dp 页边距，7 × 44dp
/// 的日期格刚好容下且每格触控区不小于 44dp。
abstract final class PetArchiveCalendarStyle {
  static const double contentMaxWidth = 600;
  static const double pageGutter = PetSizes.pageGutter;
  static const double blockGap = PetSpacing.s4;
  static const double sectionGap = PetSpacing.s5;
  static const double smallGap = PetSpacing.s2;
  static const double tinyGap = 2;
  static const double tightGap = PetSpacing.s1;
  static const double cardRadius = PetRadius.card;
  static const double fieldRadius = PetRadius.sm;
  static const double chipRadius = PetRadius.round;
  static const double borderWidth = 1;
  static const double touchTarget = PetSizes.touchTarget;
  static const double iconSmall = 18;
  static const double icon = 22;
  static const double iconLarge = 28;
  static const double avatar = 88;
  static const double rowAvatar = 44;
  static const double tileAvatar = 40;
  static const double entryCardHeight = 104;
  static const double entryTileMinHeight = 64;
  static const double sectionHeaderHeight = 44;
  static const double moduleCardMinHeight = 88;
  static const double fieldHeight = 48;
  static const double photoPreviewHeight = 180;
  static const double photoMinHeight = 96;
  static const double chartHeight = 164;
  static const double chartDot = 5;
  static const double chartLineWidth = 2.4;
  static const double statusDot = 4;
  static const double legendDot = 7;
  static const double markGap = 2;
  static const double markRadius = 1.5;
  static const double markBorderWidth = 1.4;
  static const double selectedCellBorderWidth = 2;
  static const double statusChipMaxWidth = 88;
  static const double identityLabelWidth = 62;
  static const double identityDetailLabelWidth = 94;
  static const double detailValueLabelWidth = 96;
  static const double chipMinHeight = touchTarget;
  static const double chipPaddingH = PetSpacing.s3;
  static const double chipPaddingV = PetSpacing.s2;
  static const double chipGap = PetSpacing.s2;
  static const double smallOptionMinHeight = 44;
  static const double progressHeight = 4;
  static const double dividerThickness = 1;
  static const double disabledOpacity = 0.45;

  static const EdgeInsets pagePadding = EdgeInsets.symmetric(
    horizontal: pageGutter,
  );
  static const EdgeInsets cardPadding = EdgeInsets.all(PetSpacing.s4);
  static const EdgeInsets compactCardPadding = EdgeInsets.all(PetSpacing.s3);
  static const EdgeInsets tilePadding = EdgeInsets.symmetric(
    horizontal: PetSpacing.s3,
    vertical: PetSpacing.s3,
  );
  static const EdgeInsets identityCardPadding = EdgeInsets.all(PetSpacing.s4);
  static const EdgeInsets fieldPadding = EdgeInsets.symmetric(
    horizontal: PetSpacing.s3,
  );
  static const EdgeInsets fieldTextPadding = EdgeInsets.symmetric(
    horizontal: PetSpacing.s3,
    vertical: PetSpacing.s3,
  );
  static const double pickerFieldMinHeight = 48;
  static const double scheduleRowMinHeight = 56;
  static const double scheduleRowIconBox = 32;
  static const EdgeInsets sheetPadding = EdgeInsets.fromLTRB(
    PetSpacing.s5,
    PetSpacing.s4,
    PetSpacing.s5,
    PetSpacing.s5,
  );
  static const EdgeInsets sheetActionPadding = EdgeInsets.fromLTRB(
    PetSpacing.s5,
    PetSpacing.s4,
    PetSpacing.s5,
    PetSpacing.s4,
  );
  static const EdgeInsets pageBottomPadding = EdgeInsets.only(
    bottom: PetSpacing.s8,
  );
  static const EdgeInsets inlineGap = EdgeInsets.only(bottom: PetSpacing.s2);
  static const EdgeInsets statusChipPadding = EdgeInsets.symmetric(
    horizontal: PetSpacing.s2,
    vertical: PetSpacing.s1,
  );
  static const EdgeInsets fieldContentPadding = EdgeInsets.symmetric(
    horizontal: PetSpacing.s3,
  );
  static const EdgeInsets topBannerPadding = EdgeInsets.symmetric(
    horizontal: PetSpacing.s3,
    vertical: PetSpacing.s3,
  );
  static const EdgeInsets subtlePadding = EdgeInsets.symmetric(
    horizontal: PetSpacing.s3,
    vertical: PetSpacing.s2,
  );

  static const double monthMaxWidth = 440;
  static const double monthCellExtent = 44;
  static const double monthWeekHeaderExtent = 30;
  static const double monthNarrowBreakpoint = 360;
  static const double monthNarrowGutter = 4;
  static const double monthWideGutter = 12;
  static const double monthGridTopGap = PetSpacing.s2;
  static const double monthGridBottomGap = PetSpacing.s3;
  static const double monthNavSize = touchTarget;
  static const double monthTitleHeight = 44;
  static const int daysPerWeek = 7;
  static const double weekStripMinHeight = 60;
  static const double weekDateCircleSize = 30;
  static const double monthViewCellHeight = 52;
  static const double monthDateBadgeSize = 30;
  static const EdgeInsets monthCellPadding = EdgeInsets.symmetric(
    horizontal: tinyGap,
  );
  static const double monthViewHeaderHeight = 24;
  static const double calendarDateFontSize = PetTextSize.body;
  static const double calendarLunarFontSize = PetTextSize.micro;
  static const double calendarWeekdayFontSize = PetTextSize.caption;
  static const double calendarRestBadgeSize = 14;
  static const double calendarRestBadgeFontSize = PetTextSize.micro;
  static const double calendarRestBadgeTop = -1;
  static const double calendarRestBadgeRight = -6;
  static const Color calendarMetaAccent = Color(0xFFB45309);
  static const Color calendarRestDaySoft = Color(0xFFDCFCE7);
  static const Color calendarRestDayInk = PetColors.success;
  static const double calendarTodayBorderWidth = 1.5;
  static const double calendarEmptyIconSize = PetImageSize.illustration;
  static const double calendarPickerChevronSize = 16;
  static const double calendarPickerSheetHeight = 284;
  static const double calendarPickerActionHeight = 54;
  static const double calendarPickerWheelItemExtent = 48;
  static const double calendarPickerWheelDiameterRatio = 1.9;
  static const double calendarPickerWheelPerspective = 0.002;
  static const double calendarPickerTopGap = PetSpacing.s2;
  static const double calendarPickerHorizontalPadding = PetSpacing.s3;
  static const int calendarPickerYearFlex = 5;
  static const int calendarPickerMonthFlex = 3;
  static const int calendarPickerDayFlex = 3;
  static const double calendarHeaderHorizontalPadding = 14;
  static const EdgeInsets calendarHeaderPadding = EdgeInsets.symmetric(
    horizontal: calendarHeaderHorizontalPadding,
  );
  static const double calendarFabSize = 56;
  static const double calendarFabIconSize = PetIconSize.base;
  static const double petContextAvatarSize = 28;
  static const double petContextChipMaxWidth = 220;
  static const double calendarFabMargin = PetSpacing.s4;
  static const double calendarListBottomGap = 104;
  static const double quickSheetRadius = PetRadius.feature;
  static const double quickSheetMaxWidth = contentMaxWidth;
  static const double quickSheetMaxHeightFactor = 0.55;
  static const double quickSheetTabHeight = 44;
  static const double quickSheetTabWidth = 112;
  static const double quickSheetTabCornerRadius = PetRadius.feature;
  static const double quickSheetTabFilletRadius = 14;
  static const double quickSheetTabUnderlineWidth = 18;
  static const double quickSheetTabUnderlineHeight = 3;
  static const double quickSheetPillHeight = 30;
  static const double quickSheetPillTop = PetSpacing.s1;
  static const double quickSheetPillHorizontalPadding = PetSpacing.s3;
  static const double quickSheetInputTopGap = PetSpacing.s2;
  static const double quickSheetIconTouchSize = touchTarget;
  static const double quickSheetIconBadgeSize = 36;
  static const double quickSheetIconGlyphSize = 20;
  static const double quickSheetIconBarTopGap = PetSpacing.s2;
  static const double quickSheetIconGap = PetSpacing.s1;
  static const double quickSheetBadgeSize = 18;
  static const double quickTypeRowMinHeight = 52;
  static const double quickTypeRowIconSize = PetIconSize.hero;
  static const double quickTypeRowIconGlyph = PetIconSize.small;
  static const double quickTypeCheckSize = PetIconSize.small;
  static const double quickTypeSheetMaxHeightFactor = 0.72;
  static const double quickPetAvatarSize = 24;
  static const double quickPetChipMinHeight = touchTarget;
  static const double quickPetChipMaxWidth = 180;
  static const double quickPetListMaxHeightFactor = 0.35;
  static const Color quickSheetPillSurface = Color(0xD9111827);
  static const Color quickSheetTabUnderline = PetColors.coral;

  static const TextStyle quickSheetPillTextStyle = TextStyle(
    fontSize: PetTextSize.label,
    fontWeight: PetTextWeight.medium,
    color: PetColors.surface,
    height: PetTextHeight.single,
  );
  static const TextStyle quickSheetTabTextStyle = TextStyle(
    fontSize: PetTextSize.section,
    fontWeight: PetTextWeight.bold,
    color: PetColors.text,
    height: PetTextHeight.single,
  );
  static const TextStyle quickSheetBadgeTextStyle = TextStyle(
    fontSize: PetTextSize.micro,
    fontWeight: PetTextWeight.bold,
    color: PetColors.onCoral,
    height: PetTextHeight.single,
  );

  static const TextStyle identityIssueDateStyle = TextStyle(
    fontFamily: PetFonts.latin,
    fontSize: PetTextSize.body,
    fontWeight: PetTextWeight.heavy,
    color: PetColors.text,
    height: PetTextHeight.single,
    letterSpacing: 0.2,
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );

  static const TextStyle fieldValueStyle = TextStyle(
    fontSize: PetTextSize.body,
    fontWeight: PetTextWeight.medium,
    color: PetColors.text,
    height: PetTextHeight.body,
  );

  static const TextStyle secondaryValueStyle = TextStyle(
    fontSize: PetTextSize.body,
    fontWeight: PetTextWeight.regular,
    color: PetColors.textSecondary,
    height: PetTextHeight.body,
  );

  static const TextStyle errorStyle = TextStyle(
    fontSize: PetTextSize.caption,
    fontWeight: PetTextWeight.regular,
    color: PetColors.danger,
    height: PetTextHeight.body,
  );

  static const TextStyle sectionActionStyle = TextStyle(
    fontSize: PetTextSize.label,
    fontWeight: PetTextWeight.bold,
    color: PetColors.coralDeep,
    height: PetTextHeight.single,
  );

  static const TextStyle calendarDateStyle = TextStyle(
    fontSize: calendarDateFontSize,
    fontWeight: PetTextWeight.medium,
    color: PetColors.text,
    height: PetTextHeight.single,
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );

  static const TextStyle calendarLunarStyle = TextStyle(
    fontSize: calendarLunarFontSize,
    fontWeight: PetTextWeight.regular,
    color: PetColors.textTertiary,
    height: PetTextHeight.single,
  );

  static const TextStyle calendarWeekdayStyle = TextStyle(
    fontSize: calendarWeekdayFontSize,
    fontWeight: PetTextWeight.medium,
    color: PetColors.textTertiary,
    height: PetTextHeight.single,
  );

  static const TextStyle calendarRestBadgeStyle = TextStyle(
    fontSize: calendarRestBadgeFontSize,
    fontWeight: PetTextWeight.bold,
    color: calendarRestDayInk,
    height: PetTextHeight.single,
  );

  static List<BoxShadow> get cardShadow => PetShadows.xs;

  static BoxDecoration cardDecoration({
    Color color = PetColors.surface,
    Color border = PetColors.surfaceBorder,
    double radius = cardRadius,
    bool shadow = false,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: border, width: borderWidth),
      boxShadow: shadow ? cardShadow : null,
    );
  }

  static BoxDecoration fieldDecoration({
    Color color = PetColors.surface,
    Color border = PetColors.surfaceBorder,
    double radius = fieldRadius,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: border, width: borderWidth),
    );
  }
}

/// 「宠物档案 / 宠物身份证」这一组页面的专属视觉 token。
///
/// 暖杏色页底、淡粉蓝的证件纸纹与柔和的彩色圆标只服务这组页面；全 App 的
/// 清白蓝色主题仍由 `pet_tokens.dart` 统一控制，不在这里改动。
abstract final class PetArchiveVisuals {
  /// 宠物档案 / 身份证族共用的紧凑顶栏与页面留白。
  ///
  /// 参考宠胖胖的证件页：顶栏回到 44dp、标题 16/w600、裸 chevron 26dp；
  /// 与全局 `HomeDetailFrame` 的 76dp / 20dp 标题分开，避免改到其他二级页。
  static const double archiveHeaderHeight = 44;
  static const double archiveHeaderHorizontalPadding = 4;
  static const double archiveBackIconSize = PetIconSize.base;
  static const TextStyle archiveHeaderTitleStyle = TextStyle(
    fontSize: PetTextSize.section,
    height: PetTextHeight.single,
    fontWeight: PetTextWeight.bold,
    color: PetColors.text,
    letterSpacing: 0,
  );
  static const double archivePageGutter = PetSpacing.s4;

  static const LinearGradient backdropGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    stops: <double>[0, 0.46, 1],
    colors: <Color>[Color(0xFFFFF4E4), Color(0xFFFFFBF5), Color(0xFFECF6FF)],
  );

  static const RadialGradient backdropWarmGlow = RadialGradient(
    center: Alignment(-0.85, -0.95),
    radius: 1.35,
    stops: <double>[0, 0.72],
    colors: <Color>[Color(0xB3FFE2B5), Color(0x00FFE2B5)],
  );

  static const RadialGradient backdropCoolGlow = RadialGradient(
    center: Alignment(0.95, 0.85),
    radius: 1.25,
    stops: <double>[0, 0.72],
    colors: <Color>[Color(0x8CD5EAFF), Color(0x00D5EAFF)],
  );

  static const LinearGradient identityPaperGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    stops: <double>[0, 0.5, 1],
    colors: <Color>[Color(0xFFFCF4F3), Color(0xFFF4F5FA), Color(0xFFE6F6FE)],
  );

  static const LinearGradient identityAvatarGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFFFFE3D0), Color(0xFFFFF1DE)],
  );

  static const Color identityPatternRose = Color(0xFFD98CA0);
  static const Color identityPatternBlue = Color(0xFF6BAED5);
  static const double identityPatternOpacity = 0.085;
  static const double identityPatternLineWidth = 0.8;
  static const int identityPatternSamples = 112;
  static const double identityCardAspectRatio = 1.52;
  static const double identityCompactBreakpoint = 260;
  static const double identityAvatarCompact = 72;
  static const double identityAvatar = 88;
  static const double identityAvatarWide = 96;
  static const double identityAvatarWideBreakpoint = 380;
  static const double identityAvatarBorder = 2.5;
  static const double identityCardPadding = PetSpacing.s4;
  static const double identityCardTopPadding = PetSpacing.s3;
  static const double identityHeaderBodyGap = PetSpacing.s2;
  static const double identityFooterTopGap = PetSpacing.s3;
  static const double identityBrandBadge = 20;
  static const int identityBrandCacheWidth = 84;
  static const double identityFieldGap = PetSpacing.s2;
  static const double identityFieldColumnGap = PetSpacing.s5;
  static const double identityLabelValueGap = 2;
  static const double identityFieldTextScaleBreakpoint = 1.3;
  static const double identityFieldSingleColumnMaxWidth = 440;
  static const double healthGridTwoColumnMinWidth = 328;
  static const double healthGridTextScaleBreakpoint = 1.3;
  static const double healthCardGap = 10;
  static const double healthCardMinHeight = 88;
  static const double healthWeightMinHeight = 88;
  static const double healthIconSize = 18;
  static const double healthIconGlyph = 11;
  static const double healthAddTouchSize = PetSizes.touchTarget;
  static const double healthAddVisualSize = 24;
  static const double healthAddGlyphSize = 16;
  static const double healthAddInset = 0;
  static const double healthAddContentReserve = 40;
  static const double healthMetaGap = 2;
  static const double healthSectionGap = PetSpacing.s3;

  static const Color identityCardEdge = Color(0xFFFFFFFF);
  static const Color identityBrandInk = Color(0xFFA54564);
  static const Color identityFieldLabelInk = Color(0xFF4A8DC2);
  static const Color healthMetaInk = Color(0xFF6F7378);
  static const double identityFieldLabelFontSize = PetTextSize.micro;

  static TextStyle get identityFieldLabelStyle => PetTypography.micro.copyWith(
    fontSize: identityFieldLabelFontSize,
    color: identityFieldLabelInk,
    letterSpacing: 0.35,
  );

  static const TextStyle identityTitleStyle = TextStyle(
    fontSize: PetTextSize.section,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.bold,
    color: PetColors.text,
    letterSpacing: 0,
  );

  static const TextStyle identityNameValueStyle = TextStyle(
    fontSize: PetTextSize.section,
    height: PetTextHeight.single,
    fontWeight: PetTextWeight.bold,
    color: PetColors.text,
    letterSpacing: 0,
  );

  static const TextStyle identityFieldValueStyle = TextStyle(
    fontSize: PetTextSize.caption,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.regular,
    color: PetColors.text,
    letterSpacing: 0,
  );

  static const TextStyle identityBrandNameStyle = TextStyle(
    fontSize: PetTextSize.caption,
    height: PetTextHeight.single,
    fontWeight: PetTextWeight.heavy,
    color: identityBrandInk,
    letterSpacing: 0,
  );

  static const TextStyle healthSectionTitleStyle = TextStyle(
    fontSize: PetTextSize.section,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.bold,
    color: PetColors.text,
    letterSpacing: 0,
  );

  static const TextStyle healthCardTitleStyle = TextStyle(
    fontSize: PetTextSize.body,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.bold,
    color: PetColors.text,
    letterSpacing: 0,
  );

  static const TextStyle healthSummaryStyle = TextStyle(
    fontSize: PetTextSize.bodyLarge,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.regular,
    color: PetColors.text,
    letterSpacing: 0,
  );

  static const TextStyle healthMetaStyle = TextStyle(
    fontSize: PetTextSize.caption,
    height: PetTextHeight.single,
    fontWeight: PetTextWeight.regular,
    color: healthMetaInk,
    letterSpacing: 0,
  );

  static const TextStyle healthWeightValueStyle = TextStyle(
    fontSize: PetTextSize.number,
    height: PetTextHeight.fixed,
    fontWeight: PetTextWeight.heavy,
    color: PetColors.text,
    letterSpacing: 0,
  );
  static const Color weightSoft = PetColors.peach;
  static const Color weightInk = PetColors.coralDeep;
  static const Color vaccineSoft = Color(0xFFFBE7F0);
  static const Color vaccineInk = Color(0xFF9D2C5E);
  static const Color dewormingSoft = Color(0xFFEEE9FF);
  static const Color dewormingInk = Color(0xFF5840AF);
  static const Color medicalSoft = Color(0xFFDFF5EE);
  static const Color medicalInk = Color(0xFF0A6E5F);
  static const Color medicationSoft = Color(0xFFFFF0D6);
  static const Color medicationInk = Color(0xFF845600);
  static const Color dateSoft = Color(0xFFFFE4E6);
  static const Color dateInk = Color(0xFFBE123C);
  static const Color customTypeSoft = Color(0xFFE0E7FF);
  static const Color customTypeInk = Color(0xFF4338CA);

  static BoxDecoration identityCardDecoration() {
    return BoxDecoration(
      gradient: identityPaperGradient,
      borderRadius: BorderRadius.circular(PetRadius.card),
      border: Border.all(
        color: identityCardEdge,
        width: PetArchiveCalendarStyle.borderWidth,
      ),
      boxShadow: const <BoxShadow>[
        BoxShadow(
          color: Color(0x0F0F172A),
          offset: Offset(0, 1),
          blurRadius: 2,
        ),
        BoxShadow(
          color: Color(0x185F7C96),
          offset: Offset(0, 8),
          blurRadius: 20,
          spreadRadius: -4,
        ),
      ],
    );
  }

  static BoxDecoration identityAvatarDecoration() {
    return BoxDecoration(
      shape: BoxShape.circle,
      gradient: identityAvatarGradient,
      border: Border.all(color: PetColors.surface, width: identityAvatarBorder),
      boxShadow: const <BoxShadow>[
        BoxShadow(
          color: Color(0x145F7C96),
          offset: Offset(0, 2),
          blurRadius: 8,
          spreadRadius: -2,
        ),
      ],
    );
  }

  static BoxDecoration healthCardDecoration() {
    return BoxDecoration(
      color: PetColors.surface,
      borderRadius: BorderRadius.circular(PetRadius.card),
      boxShadow: PetShadows.xs,
    );
  }
}
