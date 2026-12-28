import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import 'pet_tokens.dart';
import 'pet_typography.dart';

/// 煤球宠物 × Miuix（HyperOS 风格）的全局主题桥。
///
/// 全 App 的新组件统一从 [MiuixTheme.of] 取色、取字阶；现有 `PetColors` /
/// `PetTypography` 的 token 不动，映射层把两套语义对齐，避免换肤时改到业务逻辑。
///
/// 颜色只覆盖品牌与中性层：品牌主色沿用现有 `PetColors.coral`，其余结构色
/// （画布 / 卡面 / 分隔线 / 文本层级）取 HyperOS 的层级关系。语义色（error 等）
/// 也沿现有 token，保持「成功 / 警告 / 危险」在旧页面与新组件里是同一个色。
MiuixColors petMiuixColors() {
  final base = lightColorScheme();
  return base.copy(
    primary: PetColors.coral,
    onPrimary: PetColors.onCoral,
    primaryVariant: PetColors.coral,
    onPrimaryVariant: PetColors.onCoral,
    primaryContainer: PetColors.coralDeep,
    onPrimaryContainer: PetColors.onCoral,
    error: PetColors.danger,
    onError: Colors.white,
    errorContainer: PetColors.dangerSoft,
    onErrorContainer: PetColors.danger,
    background: PetColors.canvas,
    onBackground: PetColors.text,
    onBackgroundVariant: PetColors.textTertiary,
    surface: PetColors.canvas,
    onSurface: PetColors.text,
    surfaceVariant: PetColors.surface,
    onSurfaceSecondary: PetColors.textSecondary,
    onSurfaceVariantSummary: PetColors.textSecondary,
    onSurfaceVariantActions: PetColors.textTertiary,
    disabledOnSurface: PetColors.textTertiary,
    surfaceContainer: PetColors.surface,
    onSurfaceContainer: PetColors.text,
    onSurfaceContainerVariant: PetColors.textSecondary,
    surfaceContainerHigh: PetColors.surfaceMuted,
    onSurfaceContainerHigh: PetColors.textSecondary,
    surfaceContainerHighest: PetColors.surfaceMuted,
    onSurfaceContainerHighest: PetColors.text,
    outline: PetColors.surfaceBorder,
    dividerLine: PetColors.surfaceBorder,
  );
}

/// 把煤球现有的文字角色表映射到 Miuix 的 14 个文字档位。
///
/// Miuix 组件的按钮 / 列表 / 标题会各自取对应档位；颜色由组件按 `colors`
/// 注入，这里只给字号 / 字重 / 行高，不把 `PetColors` 的静态颜色写进 TextStyle。
MiuixTextStyles petMiuixTextStyles() {
  final base = defaultTextStyles();
  return base.copy(
    main: const TextStyle(fontSize: PetTextSize.section, height: 1.35),
    paragraph: const TextStyle(fontSize: PetTextSize.bodyLarge, height: 1.4),
    body1: const TextStyle(fontSize: PetTextSize.bodyLarge, height: 1.5),
    body2: const TextStyle(fontSize: PetTextSize.body, height: 1.5),
    button: const TextStyle(
      fontSize: PetTextSize.button,
      height: 1.2,
      fontWeight: FontWeight.w600,
    ),
    footnote1: const TextStyle(fontSize: PetTextSize.label, height: 1.35),
    footnote2: const TextStyle(fontSize: PetTextSize.caption, height: 1.35),
    headline1: const TextStyle(
      fontSize: PetTextSize.section,
      height: 1.35,
      fontWeight: FontWeight.w600,
    ),
    headline2: const TextStyle(
      fontSize: PetTextSize.cardTitle,
      height: 1.35,
      fontWeight: FontWeight.w600,
    ),
    subtitle: const TextStyle(
      fontSize: PetTextSize.body,
      height: 1.35,
      fontWeight: FontWeight.w600,
    ),
    title1: const TextStyle(
      fontSize: PetTextSize.display,
      height: 1.2,
      fontWeight: FontWeight.w700,
    ),
    title2: const TextStyle(
      fontSize: PetTextSize.page,
      height: 1.2,
      fontWeight: FontWeight.w700,
    ),
    title3: const TextStyle(
      fontSize: PetTextSize.pageTitle,
      height: 1.2,
      fontWeight: FontWeight.w700,
    ),
    title4: const TextStyle(
      fontSize: PetTextSize.section,
      height: 1.25,
      fontWeight: FontWeight.w600,
    ),
  );
}

/// 全 App 唯一的 [MiuixThemeData]：浅色、现有品牌蓝、HyperOS 中性层。
MiuixThemeData petMiuixThemeData() => MiuixThemeData.light(
  colors: petMiuixColors(),
  textStyles: petMiuixTextStyles(),
);

/// HyperOS / Miuix squircle 的 [OutlinedBorder] 适配器。
///
/// `MiuixSquircleBorder` 只实现了 [ShapeBorder]，而 Flutter 的 `ButtonStyle.shape`
/// 要求 [OutlinedBorder]。这个薄封装让 Material 按钮主题（FilledButton / OutlinedButton
/// / IconButton 等）也能用同一套 squircle 轮廓，而不必逐页换成 MiuixButton。
class PetMiuixSquircleBorder extends OutlinedBorder {
  const PetMiuixSquircleBorder({
    super.side = BorderSide.none,
    this.cornerRadius = 16,
  });

  final double cornerRadius;

  @override
  OutlinedBorder copyWith({BorderSide? side}) => PetMiuixSquircleBorder(
    side: side ?? this.side,
    cornerRadius: cornerRadius,
  );

  @override
  ShapeBorder scale(double t) => PetMiuixSquircleBorder(
    side: side.scale(t),
    cornerRadius: cornerRadius * t,
  );

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      MiuixSquircleBorder(
        cornerRadius: cornerRadius,
      ).getOuterPath(rect, textDirection: textDirection);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    final inset = side.strokeInset;
    final inner = rect.deflate(inset > 0 ? inset : 0);
    return MiuixSquircleBorder(
      cornerRadius: math.max(0, cornerRadius - inset),
    ).getOuterPath(inner, textDirection: textDirection);
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side == BorderSide.none) return;
    canvas.drawPath(
      getOuterPath(rect, textDirection: textDirection),
      side.toPaint(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PetMiuixSquircleBorder &&
      other.side == side &&
      other.cornerRadius == cornerRadius;

  @override
  int get hashCode => Object.hash(side, cornerRadius);
}
