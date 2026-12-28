import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_miuix/miuix.dart';

import 'pet_page_transitions.dart';
import 'pet_tokens.dart';
import 'pet_miuix_theme.dart';
import 'pet_typography.dart';

/// 「清白」主题：白卡、浅灰画布、中性墨色和品牌蓝单强调色，减少卡通感与装饰层级。
abstract final class PetTheme {
  static ThemeData get light {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: PetColors.coral,
          brightness: Brightness.light,
          surface: PetColors.surface,
        ).copyWith(
          primary: PetColors.coral,
          onPrimary: PetColors.onCoral,
          primaryContainer: PetColors.coralSoft,
          onPrimaryContainer: PetColors.coralDeep,
          secondary: PetColors.info,
          onSecondary: Colors.white,
          secondaryContainer: PetColors.infoSoft,
          onSecondaryContainer: PetColors.coralDeep,
          tertiary: PetColors.success,
          onTertiary: Colors.white,
          surface: PetColors.surface,
          onSurface: PetColors.text,
          onSurfaceVariant: PetColors.textSecondary,
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: PetColors.canvas,
          surfaceContainer: PetColors.canvas,
          surfaceContainerHigh: PetColors.surfaceMuted,
          surfaceContainerHighest: PetColors.surfaceMuted,
          error: PetColors.danger,
          onError: Colors.white,
          errorContainer: PetColors.dangerSoft,
          onErrorContainer: PetColors.danger,
          outline: PetColors.surfaceBorder,
          outlineVariant: PetColors.surfaceBorder,
        );

    const fontFallback = <String>[
      'Noto Sans SC',
      'Microsoft YaHei',
      'PingFang SC',
      'Hiragino Sans GB',
      'Arial',
      'sans-serif',
    ];

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      // 清白主题：中性浅灰画布 + 纯白卡面，页面统一从这一层页底开始。
      // 显式指定过背景的 Scaffold（相机、相册查看器等）不受影响。
      scaffoldBackgroundColor: PetColors.canvas,
      canvasColor: PetColors.canvas,
      cardColor: PetColors.surface,
      dividerColor: PetColors.surfaceBorder,
      fontFamilyFallback: fontFallback,
      // 全 App 统一排版口径：字号 / 字重 / 行高 / 颜色只认 `PetTypography` 里的角色表
      // （2026-11-19 盘点后收敛，见 `deliverables/文案与字号统一/`）。
      // 这一层兜住两类调用：① 完全不写 `style` 的 `Text`（继承 `bodyMedium`）；
      // ② 依赖 `Theme.of(context).textTheme` 的 Material 组件（`AppBar` 标题取
      // `titleLarge`、对话框 / 按钮取 `labelLarge` 等）。
      textTheme: const TextTheme(
        displayLarge: PetTypography.display,
        displayMedium: PetTypography.page,
        headlineLarge: PetTypography.pageTitle,
        headlineMedium: PetTypography.section,
        titleLarge: PetTypography.pageTitle,
        titleMedium: PetTypography.cardTitle,
        bodyLarge: PetTypography.bodyLarge,
        bodyMedium: PetTypography.body,
        bodySmall: PetTypography.caption,
        labelLarge: PetTypography.label,
        labelMedium: PetTypography.label,
        labelSmall: PetTypography.micro,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: PetColors.text,
        elevation: 0,
        // 原生 `AppBar` 的标题也走统一页标题口径（20 / 800 / 1.2），
        // 与 6 个自绘页头同档；页面显式传 `title:` 的自定义样式仍然优先。
        titleTextStyle: PetTypography.pageTitle,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),
      // 2026-12-25：全局弹层口径对齐 HyperOS / Miuix。
      // 页面里仍走 showDialog / showModalBottomSheet 的旧调用点无需逐个改签名，
      // 也能拿到 32 / 28dp 的 squircle 圆角、平铺面板与零阴影。
      dialogTheme: const DialogThemeData(
        shape: MiuixSquircleBorder(
          cornerRadius: MiuixDialogDefaults.cornerRadius,
        ),
        backgroundColor: PetColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(MiuixBottomSheetDefaults.cornerRadius),
          ),
        ),
        backgroundColor: PetColors.surface,
        modalBackgroundColor: PetColors.surface,
        elevation: 0,
        modalElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: InputBorder.none,
        isDense: true,
        contentPadding: EdgeInsets.zero,
      ),
      // —— 扁平按钮口径（用户 2026-12）——
      //
      // 全 App 按钮统一成扁平风：主行动纯品牌蓝 + 白字，次行动白底 + 一条发丝描边，
      // 全部 `elevation: 0`、无高光/内暗。
      //
      // 这一层只兜住直接使用 Material 按钮（`FilledButton` / `OutlinedButton` /
      // `TextButton` / `IconButton`）的调用点；工程里自绘的共享按钮走
      // `widgets/pet_flat_button.dart`，两处材质同源（[PetFlatButtons]）。
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: PetColors.coral,
          foregroundColor: PetColors.onCoral,
          disabledBackgroundColor: PetColors.controlSecondary,
          disabledForegroundColor: PetColors.textTertiary,
          elevation: 0,
          textStyle: const TextStyle(
            fontSize: PetTextSize.button,
            fontWeight: PetTextWeight.heavy,
            fontFamily: PetFonts.sans,
          ),
          shape: const PetMiuixSquircleBorder(cornerRadius: PetRadius.control),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: PetColors.text,
          backgroundColor: PetColors.surface,
          disabledForegroundColor: PetColors.textTertiary,
          side: const BorderSide(
            color: PetColors.surfaceBorder,
            width: PetFlatButtons.borderWidth,
          ),
          elevation: 0,
          textStyle: const TextStyle(
            fontSize: PetTextSize.button,
            fontWeight: PetTextWeight.heavy,
            fontFamily: PetFonts.sans,
          ),
          shape: const PetMiuixSquircleBorder(cornerRadius: PetRadius.control),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: PetColors.coralDeep,
          textStyle: const TextStyle(
            fontSize: PetTextSize.label,
            fontWeight: PetTextWeight.heavy,
            fontFamily: PetFonts.sans,
          ),
        ),
      ),
      // 只统一墨色与形状：**不给底色**——图标钮遍布顶栏 / 弹层，统一垫白底会在
      // 深色画面或透明栏上凭空多出一块白方块；需要白底的地方走
      // `PetGlassIconButton` / `PetFlatButtonFace`。
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: PetColors.textSecondary,
          shape: const PetMiuixSquircleBorder(cornerRadius: PetRadius.control),
        ),
      ),
      // 未显式指定尺寸的图标统一走 Android 标准的 24dp。
      iconTheme: const IconThemeData(size: PetIconSize.base),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      visualDensity: VisualDensity.standard,
      fontFamily: PetFonts.sans,
      // 所有平台统一使用左右推入/推出转场，保证页面进入与退出都有交互动画。
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PetPageTransitionsBuilder(),
          TargetPlatform.fuchsia: PetPageTransitionsBuilder(),
          TargetPlatform.iOS: PetPageTransitionsBuilder(),
          TargetPlatform.linux: PetPageTransitionsBuilder(),
          TargetPlatform.macOS: PetPageTransitionsBuilder(),
          TargetPlatform.windows: PetPageTransitionsBuilder(),
        },
      ),
    );
  }
}
