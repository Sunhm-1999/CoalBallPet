import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../theme/health_dashboard_tokens.dart';
import '../../../theme/pet_tokens.dart';
import '../../../theme/pet_typography.dart';
import '../../domain/health_models.dart';

Color healthDomainAccent(HealthDomain domain) => switch (domain) {
  HealthDomain.exercise => HealthDashboardColors.move,
  HealthDomain.feeding => HealthDashboardColors.feeding,
  HealthDomain.sleep => HealthDashboardColors.sleep,
  HealthDomain.weight => HealthDashboardColors.weight,
  HealthDomain.temperature => HealthDashboardColors.temperature,
  HealthDomain.toilet => HealthDashboardColors.toilet,
  HealthDomain.camera => HealthDashboardColors.camera,
  HealthDomain.gait => HealthDashboardColors.gait,
};

IconData healthDomainIcon(HealthDomain domain) => switch (domain) {
  HealthDomain.exercise => LucideIcons.route,
  HealthDomain.feeding => LucideIcons.utensils,
  HealthDomain.sleep => LucideIcons.moonStar,
  HealthDomain.weight => LucideIcons.scale,
  HealthDomain.temperature => LucideIcons.thermometer,
  HealthDomain.toilet => LucideIcons.pawPrint,
  HealthDomain.camera => LucideIcons.camera,
  HealthDomain.gait => LucideIcons.footprints,
};

Color healthSoftTint(Color accent, {double alpha = 0.12}) =>
    accent.withValues(alpha: alpha);

/// 健康页主卡与弹层共用的圆形柔面按钮。
final class HealthSoftIconButton extends StatelessWidget {
  const HealthSoftIconButton({
    required this.icon,
    required this.semanticsLabel,
    required this.onPressed,
    this.iconColor = PetColors.textSecondary,
    super.key,
  });

  final IconData icon;
  final String semanticsLabel;
  final VoidCallback? onPressed;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: Tooltip(
        message: semanticsLabel,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: HealthDashboardColors.surface.withValues(alpha: 0.9),
            shape: BoxShape.circle,
            border: Border.all(
              color: HealthDashboardColors.border.withValues(alpha: 0.65),
            ),
            boxShadow: HealthDashboardColors.homeCardShadowSoft,
          ),
          child: Material(
            color: PetColors.surface.withValues(alpha: 0),
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              customBorder: const CircleBorder(),
              child: Icon(icon, size: 20, color: iconColor),
            ),
          ),
        ),
      ),
    );
  }
}

/// 大数字 + 小单位的固定角色组合。
///
/// 数字全部使用等宽数字（[FontFeature.tabularFigures]），切目标或换数据时
/// 字宽不抖；外层用 [FittedBox] 处理窄屏，绝不裁字。
final class HealthUnitValue extends StatelessWidget {
  const HealthUnitValue({
    required this.value,
    required this.unit,
    this.valueStyle = PetTypography.numberLarge,
    this.unitColor = PetColors.textSecondary,
    this.alignment = Alignment.centerLeft,
    super.key,
  });

  final String value;
  final String unit;
  final TextStyle valueStyle;
  final Color unitColor;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final numericStyle = valueStyle.copyWith(
      color: valueStyle.color ?? PetColors.text,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
    final unitStyle = PetTypography.caption.copyWith(
      color: unitColor,
      fontWeight: PetTextWeight.medium,
    );
    return Semantics(
      label: '$value $unit'.trim(),
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: alignment,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Text(value, style: numericStyle),
            if (unit.isNotEmpty) ...<Widget>[
              const SizedBox(width: 3),
              Text(unit, style: unitStyle),
            ],
          ],
        ),
      ),
    );
  }
}

/// 领域标题前的 22dp 柔色图标底。
final class HealthDomainBadge extends StatelessWidget {
  const HealthDomainBadge({
    required this.domain,
    this.size = 24,
    this.icon,
    this.accent,
    super.key,
  });

  final HealthDomain domain;
  final double size;
  final IconData? icon;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final resolvedAccent = accent ?? healthDomainAccent(domain);
    final resolvedIcon = icon ?? healthDomainIcon(domain);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: healthSoftTint(resolvedAccent),
        borderRadius: BorderRadius.circular(size * 0.34),
      ),
      alignment: Alignment.center,
      child: Icon(resolvedIcon, size: size * 0.58, color: resolvedAccent),
    );
  }
}

/// 页面分区标题。
final class HealthSectionTitle extends StatelessWidget {
  const HealthSectionTitle({required this.title, this.trailing, super.key});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(child: Text(title, style: PetTypography.section)),
        ?trailing,
      ],
    );
  }
}
