import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

/// 全 App 底部弹窗的唯一面板外壳（用户口径 2026-10-29）。
///
/// 口径：「底部弹窗样式也统一，不需要弹窗顶部的那个横杠」——所有普通底部弹层
/// 统一为**纯白面 + 顶部 28dp 圆角 + 向上柔影 + 无抓手**；内容内距与高度仍由
/// 各弹层自己决定（差异只在内容，不在壳）。深色 / 促销类全屏浮层不套这一层。
class PetBottomSheetSurface extends StatelessWidget {
  const PetBottomSheetSurface({
    required this.child,
    this.padding = EdgeInsets.zero,
    this.constraints,
    this.clipBehavior = Clip.none,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final BoxConstraints? constraints;
  final Clip clipBehavior;

  /// 统一圆角：只圆上面两只角，取 MiuixBottomSheetDefaults 的 28。
  static const BorderRadius borderRadius = BorderRadius.vertical(
    top: Radius.circular(MiuixBottomSheetDefaults.cornerRadius),
  );

  /// 统一向上的柔影：把弹层与页面内容分开，顶部不描边。
  ///
  /// 模糊半径取 28（2026-10-29 远端「切换宠物弹层卡顿」的绘制口径：42dp 大面积模糊
  /// 在弹出 / 滑动 / 关闭的每一帧都要重绘，28 的视觉几乎无差、offset 仍 -18）。
  /// HyperOS 风格：底部弹层是平铺面板，不再向上投阴影。
  static const List<BoxShadow> shadows = <BoxShadow>[];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      clipBehavior: clipBehavior,
      constraints: constraints,
      padding: padding,
      decoration: BoxDecoration(
        color: MiuixTheme.of(context).colors.surfaceVariant,
        borderRadius: borderRadius,
        boxShadow: shadows,
      ),
      child: child,
    );
  }
}
