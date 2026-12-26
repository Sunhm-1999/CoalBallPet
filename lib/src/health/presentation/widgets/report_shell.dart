/// 报告页的通用外壳：卡片、数字、标签、进度条。
///
/// 报告里所有块共用同一套留白与圆角（`docs/report-ia.md` §1），避免每张卡
/// 各写一份 BoxDecoration；点击行统一用 [ReportTapRow] 保证命中区 ≥48。
///
/// 层级：**全报告只有一张带阴影的主卡**（结论卡传 `shadow: true`），
/// 其余次卡一律 1px `homeHairline` 描边（DESIGN §4）。
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';

/// 带标题的卡片。
class ReportCard extends StatelessWidget {
  const ReportCard({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
    this.shadow = false,
  });

  final String title;
  final List<Widget> children;
  final String? trailing;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    return ReportSurface(
      shadow: shadow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: HealthReportColors.homeInk,
                  ),
                ),
              ),
              if (trailing != null) ...<Widget>[
                const SizedBox(width: HealthReportSpacing.sm),
                // 不能和标题平分宽度：周期标题较长时会被挤成两行。
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 112),
                  child: Text(
                    trailing!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 11,
                      color: HealthReportColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: HealthReportSpacing.md),
          ...children,
        ],
      ),
    );
  }
}

/// 无标题卡（封面、建议这类自带排版的块）。
class ReportSurface extends StatelessWidget {
  const ReportSurface({
    super.key,
    required this.child,
    this.padding,
    this.shadow = false,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;

  /// 主卡阴影；次卡只用描边。
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: HealthReportSpacing.sm),
      padding: padding ?? const EdgeInsets.all(HealthReportSpacing.lg),
      decoration: BoxDecoration(
        color: HealthReportColors.homeCard,
        borderRadius: BorderRadius.circular(HealthReportSpacing.radiusLg),
        border: shadow
            ? null
            : Border.all(color: HealthReportColors.homeHairline),
        boxShadow: shadow ? HealthReportColors.homeCardShadowSoft : null,
      ),
      child: child,
    );
  }
}

/// 一个数字 + 一行小标签。
class ReportStat extends StatelessWidget {
  const ReportStat({
    super.key,
    required this.value,
    required this.label,
    this.valueColor,
  });

  final String value;
  final String label;

  /// 达标率这类要分档的数值；null 用默认墨色。
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      // 三列统计之间留 6px，200% 字号时标签不会连成一行。
      child: Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: valueColor ?? HealthReportColors.homeInk,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10,
                height: 1.3,
                // 10px 正文不用 homeMuted（3.80:1），用 textSecondary。
                color: HealthReportColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 小圆角标签（可信度、时间桶单位等）。
class ReportTag extends StatelessWidget {
  const ReportTag({
    super.key,
    required this.label,
    this.background = HealthReportColors.surfaceMuted,
    this.foreground = HealthReportColors.textSecondary,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(HealthReportSpacing.radiusFull),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: foreground,
        ),
      ),
    );
  }
}

/// 细进度条。
class ReportBar extends StatelessWidget {
  const ReportBar({
    super.key,
    required this.value,
    this.color = HealthReportColors.success,
    this.height = 5,
    this.background = HealthReportColors.successSurface,
  });

  final double value;
  final Color color;
  final double height;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(HealthReportSpacing.radiusFull),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1).toDouble(),
        minHeight: height,
        backgroundColor: background,
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }
}

/// 可点击的行：整行命中 ≥48，右侧可选箭头。
///
/// 不能点的行不要传 [onTap]（同时 `showChevron: false`），不要留假箭头。
class ReportTapRow extends StatelessWidget {
  const ReportTapRow({
    super.key,
    required this.child,
    this.onTap,
    this.showChevron = true,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool showChevron;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final bool tappable = onTap != null;
    return Semantics(
      button: tappable,
      label: semanticLabel,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(HealthReportSpacing.radiusSm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: HealthReportSpacing.controlHeight,
          ),
          child: Row(
            children: <Widget>[
              Expanded(child: child),
              if (tappable && showChevron)
                const Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Icon(
                    LucideIcons.chevronRight,
                    size: 17,
                    color: HealthReportColors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 分割线（块内多条列表之间）。
class ReportDivider extends StatelessWidget {
  const ReportDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: HealthReportSpacing.xs),
      child: Divider(
        height: 1,
        thickness: 1,
        color: HealthReportColors.homeHairline,
      ),
    );
  }
}

/// 报告主按钮：48 高、`homeInk` 胶囊、白字，全报告共用一套。
///
/// 原来报告中心和详情页各写一份，字号 13 / 12.5 两套，改一处漏一处。
class ReportPrimaryButton extends StatelessWidget {
  const ReportPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: HealthReportColors.homeInk,
        borderRadius: BorderRadius.circular(HealthReportSpacing.radiusFull),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(HealthReportSpacing.radiusFull),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(
              horizontal: HealthReportSpacing.md,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: HealthReportColors.textOnBrand,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 报告页统一的错误态：说清发生了什么 + 一个能点的重试。
class ReportErrorState extends StatelessWidget {
  const ReportErrorState({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(HealthReportSpacing.pagePadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              LucideIcons.circleAlert,
              size: 28,
              color: HealthReportColors.textSecondary,
            ),
            const SizedBox(height: HealthReportSpacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.6,
                color: HealthReportColors.reportBody,
              ),
            ),
            const SizedBox(height: HealthReportSpacing.md),
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                minimumSize: const Size(88, 44),
                foregroundColor: HealthReportColors.homeInk,
              ),
              child: Text(l10n.reportRetry),
            ),
          ],
        ),
      ),
    );
  }
}

/// 达标率配色：≥90% 绿、60–89% 琥珀、<60% 红。
///
/// 只给数字和达标条用，不给整行文字上色。
Color reportRateColor(double ratio) {
  if (ratio >= 0.9) return HealthReportColors.success;
  if (ratio < 0.6) return HealthReportColors.danger;
  return HealthReportColors.warningDeep;
}

/// 达标条的轨道底色，和 [reportRateColor] 同一档。
Color reportRateSurface(double ratio) {
  if (ratio >= 0.9) return HealthReportColors.successSurface;
  if (ratio < 0.6) return HealthReportColors.dangerSurface;
  return HealthReportColors.warningSurface;
}

/// 环比方向色：上升绿、下降红、持平灰。
Color reportDeltaColor(double? rate) {
  if (rate == null || rate.abs() < 0.005) {
    return HealthReportColors.textSecondary;
  }
  return rate > 0 ? HealthReportColors.success : HealthReportColors.danger;
}
