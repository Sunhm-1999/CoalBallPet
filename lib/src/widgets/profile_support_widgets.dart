import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../theme/pet_icon_tones.dart';
import '../theme/pet_tokens.dart';
import '../theme/profile_center_tokens.dart';
import 'furball_toast.dart';
import 'pet_pressable.dart';
import 'pet_soft_icon_badge.dart';

import '../theme/pet_typography.dart';

enum SupportGlyph {
  help,
  about,
  agreement,
  privacy,
  orders,

  /// 「检查更新」入口。
  update,

  /// 「我的毛球」入口。
  furball,
}

/// 「我的」页菜单入口共用的标准矢量图标。
///
/// 订单、帮助与反馈、检查更新、关于煤球等服务入口统一用线性图形，不再使用位图
/// 贴纸或渐变底板；图标位与尺寸由 [ProfileMenuIconStyle] 统一约束，颜色按入口
/// 语义取 [PetIconTones]。
MiuixVectorIcon supportGlyphIcon(SupportGlyph kind) => switch (kind) {
  SupportGlyph.orders => MiuixIcons.os4.tasks,
  SupportGlyph.help => MiuixIcons.os4.help,
  SupportGlyph.about => MiuixIcons.os4.info,
  SupportGlyph.agreement => MiuixIcons.os4.file,
  SupportGlyph.privacy => MiuixIcons.os4.lock,
  SupportGlyph.update => MiuixIcons.os4.update,
  SupportGlyph.furball => MiuixIcons.os4.starred,
};

/// 菜单入口的图标配色：业务入口按语义分色，协议 / 隐私保持中性。
PetIconTone supportGlyphTone(SupportGlyph kind) => switch (kind) {
  SupportGlyph.orders => PetIconTones.amber,
  SupportGlyph.help => PetIconTones.green,
  SupportGlyph.update => PetIconTones.blue,
  SupportGlyph.about => PetIconTones.violet,
  SupportGlyph.furball => PetIconTones.orange,
  SupportGlyph.agreement || SupportGlyph.privacy => PetIconTones.stone,
};

/// 我的页底部统一菜单卡片壳：竖向排列若干 [rows]（通常为 [SupportRow]），
/// 行间以细分隔线分隔。
class ProfileMenuCard extends StatelessWidget {
  const ProfileMenuCard({required this.rows, super.key});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: PetCardDecoration.surface(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var index = 0; index < rows.length; index++) ...[
            if (index > 0)
              const SizedBox(
                height: 0.8,
                child: ColoredBox(color: Color(0xFFE5E7EB)),
              ),
            rows[index],
          ],
        ],
      ),
    );
  }
}

/// 「我的设备 / 我的宠物」半宽快捷卡：标题 + 数量。
class ProfileQuickEntryCard extends StatelessWidget {
  const ProfileQuickEntryCard({
    required this.label,
    required this.countLabel,
    required this.icon,
    required this.tone,
    required this.onTap,
    super.key,
  });

  final String label;
  final String countLabel;
  final IconData icon;
  final PetIconTone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      onTap: onTap,
      semanticLabel: '$label，$countLabel',
      borderRadius: PetRadius.card,
      child: Container(
        height: ProfileQuickEntryStyle.height,
        padding: ProfileQuickEntryStyle.padding,
        decoration: PetCardDecoration.surface(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: TextScaler.noScaling,
              style: ProfileQuickEntryStyle.titleStyle,
            ),
            const SizedBox(height: ProfileQuickEntryStyle.countGap),
            Row(
              children: [
                Expanded(
                  child: Text(
                    countLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: TextScaler.noScaling,
                    style: ProfileQuickEntryStyle.countStyle,
                  ),
                ),
                const SizedBox(width: PetSpacing.s1),
                PetSoftIconBadge(
                  icon: icon,
                  tone: tone,
                  size: ProfileQuickEntryStyle.iconSize,
                  glyphSize: ProfileQuickEntryStyle.glyphSize,
                  radius: ProfileQuickEntryStyle.iconRadius,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 「检查更新」行：点击后行尾转圈 1.5 秒，再在页面中央弹出「已是最新版本」toast。
class ProfileCheckUpdateRow extends StatefulWidget {
  const ProfileCheckUpdateRow({
    required this.label,
    required this.resultMessage,
    super.key,
  });

  final String label;
  final String resultMessage;

  @override
  State<ProfileCheckUpdateRow> createState() => _ProfileCheckUpdateRowState();
}

class _ProfileCheckUpdateRowState extends State<ProfileCheckUpdateRow> {
  bool _checking = false;

  Future<void> _check() async {
    if (_checking) return;
    setState(() => _checking = true);
    await Future<void>.delayed(ProfileQuickEntryStyle.updateCheckDuration);
    if (!mounted) return;
    setState(() => _checking = false);
    showFurballToast(context, message: widget.resultMessage);
  }

  @override
  Widget build(BuildContext context) {
    return SupportRow(
      label: widget.label,
      kind: SupportGlyph.update,
      onTap: _checking ? _ignoreTap : _check,
      trailing: _checking
          ? const SizedBox.square(
              dimension: ProfileQuickEntryStyle.updateSpinnerSize,
              child: CircularProgressIndicator(
                strokeWidth: ProfileQuickEntryStyle.updateSpinnerStrokeWidth,
                color: ProfileQuickEntryStyle.updateSpinnerColor,
              ),
            )
          : null,
    );
  }

  static void _ignoreTap() {}
}

/// 「我的」页菜单入口的标准图标：固定 36dp 浅底版位内居中绘制 20dp 线性图形，
/// 保证所有入口的视觉中心落在同一条竖线上。
class SupportGlyphIcon extends StatelessWidget {
  const SupportGlyphIcon({required this.kind, super.key});

  final SupportGlyph kind;

  @override
  Widget build(BuildContext context) {
    return PetSoftIconBadge(
      vector: supportGlyphIcon(kind),
      tone: supportGlyphTone(kind),
      size: ProfileMenuIconStyle.slotSize,
      glyphSize: ProfileMenuIconStyle.iconSize,
      radius: ProfileMenuIconStyle.iconRadius,
    );
  }
}

class SupportRow extends StatelessWidget {
  const SupportRow({
    required this.label,
    required this.kind,
    required this.onTap,
    this.trailing,
    super.key,
  });

  final String label;
  final SupportGlyph kind;
  final VoidCallback onTap;

  /// 行尾的附加读数（2026-11-19 用户口径：「我的毛球右边箭头左边要显示
  /// 毛球数呀」——「我的毛球」入口行用它挂毛球读数）。默认 null：其余行逐像素不变。
  ///
  /// 2026-12-03 用户口径（逐字）：「把我的界面上，所有组件有>的都去掉」——行尾那枚
  /// 「›」已整块下线（行内不再画那枚 `PetChevron`），读数直接贴到行内衬右缘；
  /// 整行仍是 [PetPressable] 的一个可点节点，点击区与读屏语义不变。
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    // 图标统一为 24dp 线性图形（2026-12-28 用户口径：「把这些图片图标都去掉，
    // 改成标准的 icon 图标」「其他的 icon 图标…要统一一下大小」），行高、文字、
    // 点击区与读屏语义不变。
    return SizedBox(
      height: 54,
      child: PetPressable(
        onTap: onTap,
        semanticLabel: label,
        borderRadius: 0,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              SupportGlyphIcon(kind: kind),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    fontSize: PetTextSize.body,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
              if (trailing case final trailing?) ...[
                const SizedBox(width: 8),
                trailing,
              ],
              // 2026-12-03 用户口径（逐字）：「把我的界面上，所有组件有>的都去掉」——
              // 行尾箭头（共享 `PetChevron`）整块下线；行高、行首图标、文字与点击区不变。
            ],
          ),
        ),
      ),
    );
  }
}
