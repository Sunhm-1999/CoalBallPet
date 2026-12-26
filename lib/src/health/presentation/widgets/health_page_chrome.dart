import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../theme/health_report_tokens.dart';
import '../../../theme/pet_tokens.dart';
import '../../../widgets/pet_app_background.dart';

/// 健康报告二级页的返回按钮：48×48 点击区、18 号墨色箭头（v2 同款几何）。
class HealthBackButton extends StatelessWidget {
  const HealthBackButton({
    super.key,
    this.onBack,
    this.color = HealthReportColors.homeInk,
  });

  final VoidCallback? onBack;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onBack ?? () => Navigator.of(context).maybePop(),
      tooltip: '返回',
      padding: EdgeInsets.zero,
      alignment: Alignment.centerLeft,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      icon: Icon(LucideIcons.chevronLeft, size: 18, color: color),
    );
  }
}

/// 二级页顶栏：左返回 + 居中标题（长标题省略）。
class HealthBackHeader extends StatelessWidget {
  const HealthBackHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.height = 56,
    this.horizontalPadding = HealthReportSpacing.pagePadding,
    this.color = HealthReportColors.homeInk,
    this.subtitleColor = HealthReportColors.homeMuted,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final double height;
  final double horizontalPadding;
  final Color color;
  final Color subtitleColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Align(
              alignment: Alignment.centerLeft,
              child: HealthBackButton(onBack: onBack, color: color),
            ),
            if (title.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 48),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: subtitleColor),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 健康页二级页统一底：沿用当前 App 的草坪插画模糊页底 + 深色系统栏图标。
class HealthPageBackground extends StatelessWidget {
  const HealthPageBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: HealthReportSystemUi.onLight,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const Positioned.fill(child: PetAppBackground()),
          child,
        ],
      ),
    );
  }
}

/// 带统一页底的二级页骨架。
class HealthPageScaffold extends StatelessWidget {
  const HealthPageScaffold({
    super.key,
    required this.child,
    this.bottomNavigationBar,
    this.resizeToAvoidBottomInset,
  });

  final Widget child;
  final Widget? bottomNavigationBar;
  final bool? resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PetColors.canvas,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: HealthPageBackground(child: child),
      bottomNavigationBar: bottomNavigationBar,
    );
  }
}
