// 「我的 · 账户入口卡 / 账号与安全」共用的一组设置卡组件。
//
// 统一语言：22dp 玻璃分组卡 + 64dp 行 + 36dp 柔色图标；
// 危险操作单独一张浅红卡。卡面走通用 `PetGlassCard`，颜色 / 尺寸全部取
// `PetProfileSettingsStyle`（AGENTS §51），行尾箭头复用 `PetChevron`。

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import 'pet_chevron.dart';
import 'pet_glass_card.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

/// 分区小标题（账号 / 登录与注销 / 账号信息）。
class ProfileSettingsSectionLabel extends StatelessWidget {
  const ProfileSettingsSectionLabel({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textScaler: PetType.fixedTextScaler,
      style: const TextStyle(
        color: PetColors.textTertiary,
        fontSize: PetProfileSettingsStyle.sectionLabelSize,
        height: PetTextHeight.single,
        letterSpacing: PetProfileSettingsStyle.sectionLabelSpacing,
        fontWeight: PetTextWeight.heavy,
      ),
    );
  }
}

/// 分组卡：圆角玻璃卡 + 块之间自动插分隔线（危险组换浅红底 / 浅红边）。
class ProfileSettingsGroup extends StatelessWidget {
  const ProfileSettingsGroup({
    required this.children,
    this.danger = false,
    super.key,
  });

  final List<Widget> children;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return PetGlassCard(
      borderRadius: BorderRadius.circular(PetProfileSettingsStyle.cardRadius),
      shadows: danger
          ? PetProfileSettingsStyle.dangerShadows
          : PetProfileSettingsStyle.cardShadows,
      fill: danger
          ? PetProfileSettingsStyle.dangerFill
          : PetProfileSettingsStyle.cardFill,
      rim: danger ? PetProfileSettingsStyle.dangerRim : PetGlassCardStyle.rim,
      showGlint: !danger,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) ProfileSettingsDivider(danger: danger),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// 行间分隔线：左缩到文字起点（68dp），右侧 16dp。
class ProfileSettingsDivider extends StatelessWidget {
  const ProfileSettingsDivider({this.danger = false, super.key});

  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        left: PetProfileSettingsStyle.dividerIndent,
        right: PetSpacing.s4,
      ),
      child: SizedBox(
        height: PetProfileSettingsStyle.dividerHeight,
        child: ColoredBox(
          color: danger
              ? PetProfileSettingsStyle.dangerDivider
              : PetProfileSettingsStyle.dividerColor,
        ),
      ),
    );
  }
}

/// 柔色圆角图标（36dp；状态卡用 56dp）。
class ProfileIconTile extends StatelessWidget {
  const ProfileIconTile({
    required this.icon,
    required this.top,
    required this.bottom,
    required this.ink,
    this.size = PetProfileSettingsStyle.iconSize,
    super.key,
  });

  final IconData icon;
  final Color top;
  final Color bottom;
  final Color ink;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scale = size / PetProfileSettingsStyle.iconSize;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ),
        borderRadius: BorderRadius.circular(
          PetProfileSettingsStyle.iconRadius * scale,
        ),
        border: Border.all(color: PetProfileSettingsStyle.iconRim),
      ),
      child: Icon(icon, size: size * 0.5, color: ink),
    );
  }
}

/// 设置行左侧的成品贴纸图标：36dp 图标位、居中显示 30dp。
///
/// 「我的」页账户卡与账号与安全页共用；贴纸自带底色与立体阴影，所以不再套
/// [ProfileIconTile] 那层渐变底板 + 单色字形，图标位仍取
/// [PetProfileSettingsStyle.iconSize]。
class ProfileSettingsStickerIcon extends StatelessWidget {
  const ProfileSettingsStickerIcon(this.asset, {super.key});

  /// 贴纸资源路径（[PetAssets] 里的常量）。
  final String asset;

  static const double _stickerSize = 30;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: PetProfileSettingsStyle.iconSize,
      child: Center(
        child: Image.asset(
          asset,
          width: _stickerSize,
          height: _stickerSize,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
        ),
      ),
    );
  }
}

/// 行尾箭头相对几何中心的**下移量**：`›` 是两笔斜线，几何中心与文字视觉中线之间
/// 有约 1dp 的观感误差（用户口径 2026-10-26：「修改昵称右边的毛球的家长右边的箭头
/// 好像没有和文字水平」）。只改绘制、不改布局。
const double _chevronInkDrop = 1;

/// 设置行：图标 + 标题 / 副标题 + 行尾值 + 几何箭头。
///
/// [onTap] 为空 = 只读行（手机号）：不响应点击、不出箭头，语义仍完整朗读。
class ProfileSettingsTile extends StatelessWidget {
  const ProfileSettingsTile({
    required this.leading,
    required this.title,
    this.subtitle,
    this.value,
    this.onTap,
    this.danger = false,
    this.showChevron = true,
    this.semanticLabel,
    super.key,
  });

  final Widget leading;
  final String title;
  final String? subtitle;

  /// 行尾值（昵称 / 掩码手机号 / 已设置）；过长单行省略。
  final String? value;

  final VoidCallback? onTap;
  final bool danger;
  final bool showChevron;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final content = ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: PetProfileSettingsStyle.rowMinHeight,
      ),
      child: Padding(
        padding: PetProfileSettingsStyle.rowPadding,
        child: Row(
          children: [
            leading,
            const SizedBox(width: PetProfileSettingsStyle.iconGap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: TextStyle(
                      color: danger ? PetColors.coralDeep : PetColors.text,
                      fontSize: PetProfileSettingsStyle.titleSize,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: PetProfileSettingsStyle.subtitleGap),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.textSecondary,
                        fontSize: PetProfileSettingsStyle.subtitleSize,
                        height: PetTextHeight.title,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (value != null && value!.isNotEmpty) ...[
              const SizedBox(width: PetProfileSettingsStyle.rowTrailingGap),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: PetProfileSettingsStyle.valueMaxWidth,
                ),
                child: Text(
                  value!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    // 2026-11-12 用户口径（逐字）：「毛球的家长的文案怎么感觉是
                    // 绿色的，应该是深灰色呀」——行尾值从偏绿的 `textTertiary`
                    // （#8C9D93）改为中性深灰。
                    color: Color(0xFF4B4441),
                    fontSize: PetProfileSettingsStyle.valueSize,
                    height: PetTextHeight.title,
                  ),
                ),
              ),
            ],
            if (showChevron) ...[
              const SizedBox(width: PetProfileSettingsStyle.rowTrailingGap),
              ExcludeSemantics(
                // 用户口径 2026-10-26：「修改昵称右边的毛球的家长右边的箭头好像没有和
                // 文字水平」——`›` 的墨迹在 13dp 盒里视觉重心比文字行框中心偏上约 1dp
                // （斜笔画的观感误差，几何中心其实已经对齐）。整行所有箭头统一下移这
                // 1dp，与行尾文字 / 标题的视觉中线对齐；`Transform` 只改绘制不改布局，
                // 行高与点击区一行未动。
                child: Transform.translate(
                  offset: const Offset(0, _chevronInkDrop),
                  child: const PetChevron(
                    height: PetProfileSettingsStyle.chevronHeight,
                    color: PetColors.textTertiary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
    // 读屏只用这一份完整语义（标题 / 副标题 / 行尾值），卡内文字与箭头不再逐段重复。
    final label =
        semanticLabel ??
        <String>[
          title,
          if (subtitle != null && subtitle!.isNotEmpty) subtitle!,
          if (value != null && value!.isNotEmpty) value!,
        ].join('，');
    final semanticsChild = ExcludeSemantics(child: content);
    if (onTap == null) {
      return Semantics(container: true, label: label, child: semanticsChild);
    }
    return PetPressable(
      onTap: onTap,
      semanticLabel: label,
      borderRadius: PetProfileSettingsStyle.rowPressRadius,
      // 行自带分隔线 / 底边，按压缩放会让边压进下一行。
      feedback: PetPressFeedback.none,
      child: semanticsChild,
    );
  }
}

/// 账号与安全页的状态卡：图标 + 标题 + 状态胶囊 + 一句结论。
///
/// 2026-10-26 用户口径「账号与安全页面顶部的账号安全使用跟入口一样的」：左侧那枚
/// 渐变底板盾牌可以换成**成品贴纸**（[imageAsset]，目前传的就是「我的 → 设置」里
/// 「账号与安全」那一行同款 `PetAssets.profileSecurityIcon`）；不传时仍是盾牌字形。
class ProfileStatusHero extends StatelessWidget {
  const ProfileStatusHero({
    required this.title,
    required this.description,
    required this.statusLabel,
    required this.safe,
    this.imageAsset,
    super.key,
  });

  final String title;
  final String description;
  final String statusLabel;
  final bool safe;

  /// 左侧图标贴纸（相对 [PetProfileSettingsStyle.heroIconSize] 居中显示 42dp）；
  /// 为空时退回原来的盾牌字形。
  final String? imageAsset;

  @override
  Widget build(BuildContext context) {
    return PetGlassCard(
      borderRadius: BorderRadius.circular(PetProfileSettingsStyle.cardRadius),
      shadows: PetProfileSettingsStyle.heroShadows(),
      accent: PetProfileSettingsStyle.shieldInk,
      aurora: true,
      fill: PetProfileSettingsStyle.cardFill,
      child: Padding(
        padding: PetProfileSettingsStyle.heroPadding,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            switch (imageAsset) {
              final asset? => SizedBox.square(
                dimension: PetProfileSettingsStyle.heroIconSize,
                child: Center(
                  child: Image.asset(
                    asset,
                    width: 42,
                    height: 42,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              null => const ProfileIconTile(
                icon: LucideIcons.shield,
                top: PetProfileSettingsStyle.shieldTileTop,
                bottom: PetProfileSettingsStyle.shieldTileBottom,
                ink: PetProfileSettingsStyle.shieldInk,
                size: PetProfileSettingsStyle.heroIconSize,
              ),
            },
            const SizedBox(width: PetProfileSettingsStyle.heroGap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: PetType.fixedTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetProfileSettingsStyle.heroTitleSize,
                            height: PetTextHeight.single,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ),
                      const SizedBox(width: PetSpacing.s2),
                      _ProfileStatusPill(label: statusLabel, safe: safe),
                    ],
                  ),
                  const SizedBox(height: PetProfileSettingsStyle.heroBodyGap),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetProfileSettingsStyle.heroBodySize,
                      height: PetTextHeight.body,
                    ),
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

/// 安全提示条（浅绿底 + 锁 + 一句话）。
class ProfileSafetyTip extends StatelessWidget {
  const ProfileSafetyTip({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(
        minHeight: PetProfileSettingsStyle.tipMinHeight,
      ),
      padding: PetProfileSettingsStyle.tipPadding,
      decoration: BoxDecoration(
        color: PetProfileSettingsStyle.tipFill,
        borderRadius: BorderRadius.circular(PetProfileSettingsStyle.tipRadius),
        border: Border.all(color: PetProfileSettingsStyle.tipBorder),
      ),
      child: Row(
        children: [
          const Icon(
            LucideIcons.lock,
            size: PetProfileSettingsStyle.tipIconSize,
            color: PetProfileSettingsStyle.shieldInk,
          ),
          const SizedBox(width: PetSpacing.s2),
          Expanded(
            child: Text(
              text,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetProfileSettingsStyle.tipTextSize,
                height: PetTextHeight.title,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileStatusPill extends StatelessWidget {
  const _ProfileStatusPill({required this.label, required this.safe});

  final String label;
  final bool safe;

  @override
  Widget build(BuildContext context) {
    final foreground = safe
        ? PetProfileSettingsStyle.safeFg
        : PetProfileSettingsStyle.incompleteFg;
    final background = safe
        ? PetProfileSettingsStyle.safeBg
        : PetProfileSettingsStyle.incompleteBg;
    return Container(
      height: PetProfileSettingsStyle.pillHeight,
      padding: PetProfileSettingsStyle.pillPadding,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(
          PetProfileSettingsStyle.pillHeight / 2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: PetProfileSettingsStyle.pillDotSize,
            height: PetProfileSettingsStyle.pillDotSize,
            decoration: BoxDecoration(
              color: foreground,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: PetProfileSettingsStyle.pillDotGap),
          Text(
            label,
            maxLines: 1,
            textScaler: PetType.fixedTextScaler,
            style: TextStyle(
              color: foreground,
              fontSize: PetProfileSettingsStyle.pillFontSize,
              height: PetTextHeight.fixed,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
