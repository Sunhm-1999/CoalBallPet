import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../pet_policy/pet_policy_messages.dart';
import '../pet_policy/pet_policy_models.dart';
import '../theme/pet_policy_tokens.dart';
import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'furball_toast.dart';
import 'pet_pressable.dart';
import 'pet_segment_tabs.dart';

import '../theme/pet_typography.dart';

/// 顶栏右侧的「当前城市（区县） + chevron」胶囊（挂在 `HomeDetailFrame.trailing`）。
///
/// 样式与「新手指南」顶栏的物种切换器同一套：暖白面 + 发丝边 + 胶囊圆角，
/// 读起来是「当前是哪座城市」的状态指示，而不是一枚抢眼的按钮。
class PetPolicyCityChip extends StatelessWidget {
  const PetPolicyCityChip({
    required this.label,
    required this.locating,
    required this.messages,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool locating;
  final PetPolicyMessageCatalog messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: PetPolicyStyle.cityChipWidth,
      height: PetPolicyStyle.cityChipHeight,
      child: PetPressable(
        borderRadius: PetRadius.round,
        semanticLabel: messages.citySwitcherSemantic,
        feedback: PetPressFeedback.subtle,
        onTap: onTap,
        child: Container(
          padding: PetPolicyStyle.cityChipPadding,
          decoration: BoxDecoration(
            color: PetColors.surface,
            borderRadius: BorderRadius.circular(PetRadius.round),
            border: Border.all(color: PetColors.surfaceBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            // 图标与城市名统一按**中线**对齐（用户口径 2026-10-19：「顶部的图标和右边的
            // 文字不对齐」）：文字行高压到 1.0，12dp 的文字盒与 11dp 的定位图标同高。
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (locating) ...[
                const SizedBox.square(
                  dimension: PetPolicyStyle.spinnerSize,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.6,
                    color: PetColors.coral,
                  ),
                ),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.fixed,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
              if (!locating) ...[
                const SizedBox(width: 1),
                const ComicIcon(
                  LucideIcons.chevronDown,
                  size: PetPolicyStyle.smallIcon,
                  color: PetColors.textTertiary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 首屏横幅：暖白卡 + 墨色标题 + 政策图标。
///
/// 与首页 / 新手指南的卡片同族：`PetColors.surface` 面、`surfaceBorder` 发丝边、
/// `PetRadius.cardLarge` 圆角、`PetShadows.sm` 落影；渐变只从暖白过渡到浅桃，
/// 不另造一套「政务文档」底色。
class PetPolicyHero extends StatelessWidget {
  const PetPolicyHero({
    required this.cityName,
    required this.messages,
    super.key,
  });

  final String cityName;
  final PetPolicyMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: messages.heroSemantic(cityName),
      child: ExcludeSemantics(
        child: Container(
          height: PetPolicyStyle.heroHeight,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PetRadius.cardLarge),
            border: Border.all(color: PetColors.surfaceBorder),
            boxShadow: PetShadows.sm,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                PetColors.surface,
                PetColors.peach.withValues(alpha: 0.55),
              ],
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              const Positioned(
                right: PetPolicyStyle.heroPolicyIconRight,
                bottom: PetPolicyStyle.heroPolicyIconBottom,
                child: _HeroPolicyIcon(size: PetPolicyStyle.heroPolicyIconSize),
              ),
              Padding(
                padding: PetPolicyStyle.heroPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: messages.heroTitleLead,
                            style: const TextStyle(color: PetColors.text),
                          ),
                          TextSpan(
                            text: messages.heroTitleAccent,
                            style: const TextStyle(color: PetColors.text),
                          ),
                        ],
                      ),
                      maxLines: 2,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        fontSize: PetPolicyStyle.heroTitleSize,
                        height: PetPolicyStyle.heroTitleHeight,
                        fontWeight: PetTextWeight.heavy,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: PetPolicyStyle.heroTitleGap),
                    Text(
                      messages.heroSubtitle,
                      maxLines: 2,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.textSecondary,
                        fontSize: PetPolicyStyle.heroSubtitleSize,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.medium,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 横幅右下角的**政策图标**（文档 + 盾牌对勾）。
///
/// 用户口径 2026-10-19：「养宠政策的顶部怎么右边放了一个柯基犬的图片不对吧，
/// 应该是一个政策的图标」——直接复用首页快捷入口那枚成品图标（同一份资产、
/// 同一个语义），不再画宠物插画。
class _HeroPolicyIcon extends StatelessWidget {
  const _HeroPolicyIcon({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      PetAssets.petQuickPolicy,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      // 资产 320×320（画风见 `_HomeQuickEntryIcon`：2026-10-23 起是需求方给的 3D 成品图，
      // 与首页那枚共用同一份资产），展示 96dp；按 3x 解码足够清晰（§25）。
      cacheWidth: (size * 3).round(),
    );
  }
}

/// 四档政策页签：沿用全 App 唯一的 `PetSegmentTabs`（玻璃轨道 + 实心珊瑚高光胶囊）。
///
/// 这一页有 4 个等宽分段，390dp 屏每段约 86dp，「禁养品种」四字放得下；
/// 页签条在页面上是 **pinned** 的，长文滚动时随时可以换一档。
class PetPolicyTabBar extends StatelessWidget {
  const PetPolicyTabBar({
    required this.section,
    required this.messages,
    required this.onSelected,
    super.key,
  });

  final PetPolicySection section;
  final PetPolicyMessageCatalog messages;
  final ValueChanged<PetPolicySection> onSelected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: messages.tabBarSemantic,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          PetPolicyStyle.pageGutter,
          PetPolicyStyle.tabBarTopPadding,
          PetPolicyStyle.pageGutter,
          PetPolicyStyle.tabBarBottomPadding,
        ),
        child: PetSegmentTabs<PetPolicySection>(
          value: section,
          tabs: [
            for (final value in PetPolicySection.values)
              (value, messages.tabLabel(value)),
          ],
          tabKeyBuilder: (value) => ValueKey(value.key),
          onChanged: onSelected,
          // 2026-10-29 用户口径（逐字）：「养宠政策里面的切换模块的选择红色按钮好像跟
          // 通用的专属形象那种的不一样」——对齐首页「专属形象 / 小屋」入口那枚 3D 珊瑚
          // 实体键：底座 3 → **4**，并恢复珊瑚柔影（`thumbShadow: false` 那档只留厚度、
          // 看起来比别的红色按钮"干"）。阳光投影由 `PetSolidActionFace` 一直带着。
          thumbDepth: 4,
          thumbShadow: true,
          // 选中片的柔影 / 阳光投影不再被轨道裁掉：让它像首页「专属形象」那枚一样
          // 浮在轨道上，投影落进轨道那圈 4dp 内衬里（2026-10-29 用户口径）。
          clipThumbShadows: false,
          // 2026-10-28 用户口径（逐字）：「养宠政策的切换模块要有白色背景卡片」——
          // 整条轨道保留（描边 / 圆角 / 落影仍由 `PetSegmentTabs` 给），底色改成
          // **实色白**（不传时是半透明玻璃底，压在页面插画上不够"卡片"）。
          trackColor: Colors.white,
        ),
      ),
    );
  }
}

/// 内容白卡外壳：与选中页签相接的橙色描边纸面。
class PetPolicyContentCard extends StatelessWidget {
  const PetPolicyContentCard({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetPolicyStyle.contentRadius),
        border: Border.all(color: PetColors.surfaceBorder),
        boxShadow: PetShadows.sm,
      ),
      clipBehavior: Clip.antiAlias,
      padding: PetPolicyStyle.contentPadding,
      child: child,
    );
  }
}

/// 定位状态提示条（定位中 / 失败 / 未收录）。
///
/// 成功定位且城市已收录时**整块不进树**——不占一行「已定位到杭州」的废话。
class PetPolicyLocationNotice extends StatelessWidget {
  const PetPolicyLocationNotice({
    required this.status,
    required this.cityName,
    required this.geoCityName,
    required this.canOpenSettings,
    required this.messages,
    required this.onPickCity,
    required this.onRetry,
    required this.onOpenSettings,
    super.key,
  });

  final PetPolicyLocationStatus status;
  final String cityName;
  final String geoCityName;
  final bool canOpenSettings;
  final PetPolicyMessageCatalog messages;
  final VoidCallback onPickCity;
  final VoidCallback onRetry;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    if (status == PetPolicyLocationStatus.located ||
        status == PetPolicyLocationStatus.manual ||
        status == PetPolicyLocationStatus.unsupported) {
      // `unsupported` 就是「回落展示全国通用政策」：用户口径 2026-10-19——这种情况下
      // 正文顶部不再放「暂未收录 XX 的政策」那块提示条，直接读全国通用内容。
      return const SizedBox.shrink();
    }

    final (title, body, icon) = switch (status) {
      PetPolicyLocationStatus.locating => (
        messages.locatingNotice,
        null,
        LucideIcons.locateFixed,
      ),
      PetPolicyLocationStatus.denied => (
        messages.locationUnavailableTitle,
        messages.locationDeniedBody,
        LucideIcons.mapPinOff,
      ),
      PetPolicyLocationStatus.unsupported => (
        messages.unsupportedCityTitle(
          geoCityName.isEmpty ? cityName : geoCityName,
        ),
        messages.unsupportedCityBody,
        LucideIcons.globe,
      ),
      PetPolicyLocationStatus.failed => (
        messages.locationUnavailableTitle,
        messages.locationUnavailableBody(cityName),
        LucideIcons.mapPinOff,
      ),
      PetPolicyLocationStatus.located ||
      PetPolicyLocationStatus.manual => ('', null, LucideIcons.mapPin),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: PetPolicyStyle.sectionGap),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: PetColors.surfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.control),
        border: Border.all(color: PetColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ComicIcon(
                icon,
                size: PetPolicyStyle.sectionIcon,
                color: PetColors.coralDeep,
              ),
              const SizedBox(width: PetSpacing.s2),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
            ],
          ),
          if (body != null) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 26),
              child: Text(
                body,
                style: const TextStyle(
                  color: PetColors.textSecondary,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                ),
              ),
            ),
          ],
          if (status != PetPolicyLocationStatus.locating) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(left: 26),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (canOpenSettings)
                    PetPolicyActionChip(
                      label: messages.openLocationSettings,
                      icon: LucideIcons.settings,
                      onTap: onOpenSettings,
                    )
                  else
                    PetPolicyActionChip(
                      label: messages.retryLocate,
                      icon: LucideIcons.refreshCw,
                      onTap: onRetry,
                    ),
                  PetPolicyActionChip(
                    label: messages.citySheetTitle,
                    icon: LucideIcons.chevronDown,
                    onTap: onPickCity,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 定位状态（页面内部状态，见 `pet_policy_page.dart`）。
enum PetPolicyLocationStatus {
  locating,
  located,
  manual,
  unsupported,
  denied,
  failed,
}

/// 内容卡里的小号操作胶囊。
class PetPolicyActionChip extends StatelessWidget {
  const PetPolicyActionChip({
    required this.label,
    required this.icon,
    required this.onTap,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      onTap: onTap,
      borderRadius: PetRadius.round,
      semanticLabel: label,
      feedback: PetPressFeedback.subtle,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: PetPolicyStyle.actionChipMinHeight,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: PetColors.surface,
          borderRadius: BorderRadius.circular(PetRadius.round),
          border: Border.all(color: PetColors.surfaceBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ComicIcon(
              icon,
              size: PetPolicyStyle.inlineIcon,
              color: PetColors.coralDeep,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 小节标题：珊瑚图标 + 墨色标题（与全 App 卡片内小节同一套层级）。
class PetPolicySectionTitle extends StatelessWidget {
  const PetPolicySectionTitle({
    required this.title,
    this.icon,
    this.topGap = PetPolicyStyle.sectionGap,
    super.key,
  });

  final String title;
  final IconData? icon;
  final double topGap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: topGap),
      child: Row(
        children: [
          if (icon != null) ...[
            ComicIcon(
              icon,
              size: PetPolicyStyle.sectionIcon,
              color: PetColors.coral,
            ),
            const SizedBox(width: 6),
          ],
          // 标题走 [Expanded]：长标题（如「费用与时限」这类合并分区名）在窄屏上换行，
          // 不会顶出内容卡左右边；短标题仍是原来的左对齐，观感不变。
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetPolicyStyle.sectionTitleSize,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 圆点列表（办理条件 / 材料 / 注意事项共用）。
class PetPolicyBulletList extends StatelessWidget {
  const PetPolicyBulletList({
    required this.items,
    this.icon = LucideIcons.circleCheck,
    this.topGap = PetPolicyStyle.sectionTitleGap,
    super.key,
  });

  final List<String> items;
  final IconData icon;
  final double topGap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: topGap),
      child: Column(
        children: [
          for (final (index, item) in items.indexed) ...[
            if (index > 0) const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: ComicIcon(
                    icon,
                    size: PetPolicyStyle.smallIcon,
                    color: PetColors.coral,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetPolicyStyle.bodyFontSize,
                      height: PetTextHeight.body,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 办理流程：左侧序号圆盘 + 竖线，右侧一句说明。
class PetPolicySteps extends StatelessWidget {
  const PetPolicySteps({
    required this.steps,
    this.topGap = PetPolicyStyle.sectionTitleGap,
    super.key,
  });

  final List<String> steps;
  final double topGap;

  @override
  Widget build(BuildContext context) {
    if (steps.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: topGap),
      child: Column(
        children: [
          for (final (index, step) in steps.indexed)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: PetPolicyStyle.stepDisc,
                    child: Column(
                      children: [
                        Container(
                          width: PetPolicyStyle.stepDisc,
                          height: PetPolicyStyle.stepDisc,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: PetColors.peach,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${index + 1}',
                            textScaler: PetType.fixedTextScaler,
                            style: const TextStyle(
                              color: PetColors.text,
                              fontSize: PetTextSize.caption,
                              height: PetTextHeight.fixed,
                              fontWeight: PetTextWeight.heavy,
                            ),
                          ),
                        ),
                        if (index != steps.length - 1)
                          Expanded(
                            child: Container(
                              width: PetPolicyStyle.stepLineWidth,
                              margin: const EdgeInsets.symmetric(vertical: 3),
                              color: PetColors.surfaceBorder,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: PetPolicyStyle.stepGap),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        top: 3,
                        bottom: index == steps.length - 1 ? 0 : 14,
                      ),
                      child: Text(
                        step,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetPolicyStyle.bodyFontSize,
                          height: PetTextHeight.body,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 浅橙信息块（费用 / 时限 / 适用范围）。
class PetPolicyInfoBlock extends StatelessWidget {
  const PetPolicyInfoBlock({
    required this.label,
    required this.value,
    super.key,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: PetColors.surfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.sm),
        border: Border.all(color: PetColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: PetColors.coralDeep,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.label,
              height: PetTextHeight.body,
            ),
          ),
        ],
      ),
    );
  }
}

/// 胶囊组（线上渠道 / 禁养品种共用）。
class PetPolicyChips extends StatelessWidget {
  const PetPolicyChips({
    required this.items,
    this.numbered = false,
    this.topGap = PetPolicyStyle.sectionTitleGap,
    super.key,
  });

  final List<String> items;
  final bool numbered;
  final double topGap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: topGap),
      // 长文案（例如北京那条「北京市政务服务网（高效办成一件事·文明养犬）」）比窄屏的可用
      // 宽度还长：`Wrap` 只负责换行、不限制单个 child 的宽度，这一格就会顶出内容卡左右边。
      // 所以先量出可用宽度，再把每枚胶囊的最大宽度压到这一档，里面的名字用 [Flexible] 换行。
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (index, item) in items.indexed)
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: PetColors.peach,
                      borderRadius: BorderRadius.circular(PetRadius.xs),
                      border: Border.all(color: PetColors.surfaceBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (numbered) ...[
                          Text(
                            '${index + 1}'.padLeft(2, '0'),
                            textScaler: PetType.fixedTextScaler,
                            style: const TextStyle(
                              color: PetColors.text,
                              fontSize: PetPolicyStyle.badgeFontSize,
                              height: PetTextHeight.fixed,
                              fontWeight: PetTextWeight.heavy,
                            ),
                          ),
                          const SizedBox(width: 5),
                        ],
                        Flexible(
                          child: Text(
                            item,
                            textScaler: PetType.fixedTextScaler,
                            style: const TextStyle(
                              color: PetColors.text,
                              fontSize: PetTextSize.caption,
                              height: PetTextHeight.single,
                              fontWeight: PetTextWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// 「管理条例」内容：法规名 + 适用范围 + 条款原文。
class PetPolicyRegulationView extends StatelessWidget {
  const PetPolicyRegulationView({
    required this.city,
    required this.messages,
    super.key,
  });

  final PetPolicyCity city;
  final PetPolicyMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          city.lawTitle,
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetPolicyStyle.lawTitleSize,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          messages.lawMeta(city.updatedLabel),
          style: const TextStyle(
            color: PetColors.coralDeep,
            fontSize: PetTextSize.micro,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
        if (city.lawSummary.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          PetPolicyInfoBlock(
            label: messages.lawSummaryTitle,
            value: city.lawSummary,
          ),
        ],
        const SizedBox(height: 18),
        for (final (index, clause) in city.clauses.indexed) ...[
          if (index > 0) const SizedBox(height: PetPolicyStyle.clauseGap),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${clause.no} ',
                  style: const TextStyle(
                    color: PetColors.coralDeep,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                TextSpan(text: clause.text),
              ],
            ),
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetPolicyStyle.bodyFontSize,
              height: PetPolicyStyle.bodyLineHeight,
            ),
          ),
        ],
      ],
    );
  }
}

/// 「狗证办理」内容：条件 → 材料 → 流程 → 费用/时限 → 线上渠道 → 注意事项。
class PetPolicyLicenseView extends StatelessWidget {
  const PetPolicyLicenseView({
    required this.city,
    required this.messages,
    super.key,
  });

  final PetPolicyCity city;
  final PetPolicyMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PetPolicySectionTitle(
          title: messages.conditionsTitle,
          icon: LucideIcons.shieldCheck,
          topGap: 0,
        ),
        PetPolicyBulletList(
          items: city.conditions,
          icon: LucideIcons.circleCheck,
        ),
        PetPolicySectionTitle(
          title: messages.materialsTitle,
          icon: LucideIcons.fileText,
        ),
        PetPolicyBulletList(items: city.materials, icon: LucideIcons.fileText),
        PetPolicySectionTitle(
          title: messages.stepsTitle,
          icon: LucideIcons.listOrdered,
        ),
        PetPolicySteps(steps: city.steps),
        PetPolicySectionTitle(
          title: messages.feeAndTimelineTitle,
          icon: LucideIcons.wallet,
        ),
        PetPolicyInfoBlock(label: messages.feeTitle, value: city.fee),
        PetPolicyInfoBlock(label: messages.timelineTitle, value: city.timeline),
        if (city.onlineChannels.isNotEmpty) ...[
          PetPolicySectionTitle(
            title: messages.onlineTitle,
            icon: LucideIcons.smartphone,
          ),
          PetPolicyChips(items: city.onlineChannels),
        ],
        if (city.notes.isNotEmpty) ...[
          PetPolicySectionTitle(
            title: messages.notesTitle,
            icon: LucideIcons.info,
          ),
          PetPolicyBulletList(items: city.notes, icon: LucideIcons.info),
        ],
      ],
    );
  }
}

/// 「办理地点」内容：线上出口 + 线下网点卡（可复制地址 / 拨号）。
class PetPolicyOfficesView extends StatelessWidget {
  const PetPolicyOfficesView({
    required this.city,
    required this.messages,
    super.key,
  });

  final PetPolicyCity city;
  final PetPolicyMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (city.onlineChannels.isNotEmpty) ...[
          PetPolicySectionTitle(
            title: messages.officesOnlineTitle,
            icon: LucideIcons.smartphone,
            topGap: 0,
          ),
          PetPolicyChips(items: city.onlineChannels),
        ],
        PetPolicySectionTitle(
          title: messages.officesTitle,
          icon: LucideIcons.mapPin,
          topGap: city.onlineChannels.isEmpty ? 0 : PetPolicyStyle.sectionGap,
        ),
        // 全国档没有具体网点，`officesNote`（「网点包含登记窗口与指定免疫点…」）在这里只是
        // 一句重复的通用说明（用户口径 2026-10-19：「办理地点和禁养品种里有很多废话」）；
        // 留下面那句「暂未收录…先线上办理 / 12345」就够。
        if (!city.isNational)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              messages.officesNote,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
              ),
            ),
          ),
        if (city.offices.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              messages.officesEmpty,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetPolicyStyle.bodyFontSize,
                height: PetTextHeight.body,
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              children: [
                for (final (index, office) in city.offices.indexed) ...[
                  if (index > 0)
                    const SizedBox(height: PetPolicyStyle.officeGap),
                  _OfficeCard(
                    office: office,
                    messages: messages,
                    onCall: () => unawaited(_callOffice(context, office)),
                    onCopy: () => unawaited(_copyAddress(context, office)),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _copyAddress(
    BuildContext context,
    PetPolicyOffice office,
  ) async {
    await Clipboard.setData(ClipboardData(text: office.address));
    if (!context.mounted) return;
    showFurballToast(context, message: messages.copiedToast);
  }

  Future<void> _callOffice(BuildContext context, PetPolicyOffice office) async {
    final phone = _firstPhone(office.phone);
    if (phone.isEmpty) return;
    var opened = false;
    try {
      opened = await launchUrl(
        Uri(scheme: 'tel', path: phone),
        mode: LaunchMode.externalApplication,
      );
    } on Object {
      opened = false;
    }
    if (!opened && context.mounted) {
      showFurballToast(context, message: messages.callFailedToast);
    }
  }

  static String _firstPhone(String raw) {
    final match = RegExp(r'[0-9][0-9\-]{5,}').firstMatch(raw);
    return match?.group(0) ?? '';
  }
}

class _OfficeCard extends StatelessWidget {
  const _OfficeCard({
    required this.office,
    required this.messages,
    required this.onCall,
    required this.onCopy,
  });

  final PetPolicyOffice office;
  final PetPolicyMessageCatalog messages;
  final VoidCallback onCall;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final area = office.area.trim();
    return Semantics(
      container: true,
      label: messages.officeSemantic(office),
      child: Container(
        padding: PetPolicyStyle.officePadding,
        decoration: BoxDecoration(
          color: PetColors.surfaceMuted,
          borderRadius: BorderRadius.circular(PetRadius.sm),
          border: Border.all(color: PetColors.surfaceBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (area.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: PetColors.peach,
                      borderRadius: BorderRadius.circular(PetRadius.xs2),
                    ),
                    child: Text(
                      area,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.coralDeep,
                        fontSize: PetPolicyStyle.badgeFontSize,
                        height: PetTextHeight.single,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    office.name,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.label,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: ComicIcon(
                    LucideIcons.mapPin,
                    size: PetPolicyStyle.rowIcon,
                    color: PetColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    office.address,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.body,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                PetPressable(
                  onTap: onCopy,
                  borderRadius: 8,
                  semanticLabel: messages.copyAddressLabel,
                  child: const Padding(
                    padding: EdgeInsets.all(3),
                    child: ComicIcon(
                      LucideIcons.copy,
                      size: PetPolicyStyle.rowIcon,
                      color: PetColors.coralDeep,
                    ),
                  ),
                ),
              ],
            ),
            if (office.phone.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const ComicIcon(
                    LucideIcons.phone,
                    size: PetPolicyStyle.rowIcon,
                    color: PetColors.textSecondary,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      office.phone,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.body,
                      ),
                    ),
                  ),
                  PetPolicyActionChip(
                    label: messages.callLabel,
                    icon: LucideIcons.phone,
                    onTap: onCall,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 「禁养品种」内容：警示条 + 名单胶囊 + 适用范围说明。
class PetPolicyBannedView extends StatelessWidget {
  const PetPolicyBannedView({
    required this.city,
    required this.messages,
    super.key,
  });

  final PetPolicyCity city;
  final PetPolicyMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    // 全国档没有具体名单：不再叠「警示条 + 暂未收录 + 全国无统一名录」三段重复文案
    // （用户口径 2026-10-19：「办理地点和禁养品种里有很多废话，文案太多太杂」），
    // 只留一句最短的口径。
    if (city.isNational) {
      return Text(
        city.bannedNote.trim().isEmpty ? messages.bannedEmpty : city.bannedNote,
        style: const TextStyle(
          color: PetColors.textSecondary,
          fontSize: PetPolicyStyle.bodyFontSize,
          height: PetTextHeight.body,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: PetColors.dangerSoft,
            borderRadius: BorderRadius.circular(PetRadius.sm),
            border: Border.all(color: PetColors.danger.withValues(alpha: 0.28)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ComicIcon(
                LucideIcons.shieldAlert,
                size: PetPolicyStyle.sectionIcon,
                color: PetColors.danger,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      messages.bannedAlertTitle,
                      style: const TextStyle(
                        color: PetColors.danger,
                        fontSize: PetTextSize.label,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      messages.bannedAlertBody,
                      style: const TextStyle(
                        color: PetColors.danger,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.body,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (city.bannedBreeds.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              messages.bannedEmpty,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetPolicyStyle.bodyFontSize,
                height: PetTextHeight.body,
              ),
            ),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.only(top: 14),
            // 标题右侧那行「共 N 项」已按用户口径 2026-10-19 去掉（「不需要共30项文案」）。
            child: Text(
              messages.bannedTitle,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetPolicyStyle.sectionTitleSize,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
          PetPolicyChips(items: city.bannedBreeds, numbered: true),
        ],
        if (city.bannedNote.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              city.bannedNote,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
              ),
            ),
          ),
      ],
    );
  }
}

/// 页尾：来源链接 + 免责声明（所有页签共用，放在内容卡外面）。
///
/// 走全 App 的「surface + surfaceBorder + 大圆角」卡片语言；免责块用
/// `pointsCapsuleSurface`（与新手指南页尾那块同源），不再是单独的米色纸块。
class PetPolicyFooter extends StatelessWidget {
  const PetPolicyFooter({
    required this.city,
    required this.messages,
    super.key,
  });

  final PetPolicyCity city;
  final PetPolicyMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: const EdgeInsets.only(top: PetPolicyStyle.footerTopGap),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          decoration: BoxDecoration(
            color: PetColors.surface,
            borderRadius: BorderRadius.circular(PetRadius.cardLarge),
            border: Border.all(color: PetColors.surfaceBorder),
            boxShadow: PetShadows.xs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const ComicIcon(
                    LucideIcons.link,
                    size: PetPolicyStyle.smallIcon,
                    color: PetColors.coral,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    messages.sourcesTitle,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.label,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              for (final source in city.sources)
                _SourceRow(
                  source: source,
                  messages: messages,
                  onTap: () => unawaited(_openSource(context, source)),
                ),
            ],
          ),
        ),
        const SizedBox(height: PetPolicyStyle.footerBlockGap),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          decoration: BoxDecoration(
            color: PetColors.pointsCapsuleSurface,
            borderRadius: BorderRadius.circular(PetRadius.cardLarge),
            border: Border.all(color: PetColors.surfaceBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const ComicIcon(
                    LucideIcons.shieldCheck,
                    size: PetPolicyStyle.sectionIcon,
                    color: PetColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    messages.disclaimerTitle,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.label,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                messages.disclaimerBody(city.updatedLabel),
                style: const TextStyle(
                  color: PetColors.textSecondary,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openSource(BuildContext context, PetPolicySource source) async {
    final uri = Uri.tryParse(source.url);
    final opened =
        uri != null &&
        await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      showFurballToast(context, message: messages.sourceOpenFailed);
    }
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({
    required this.source,
    required this.messages,
    required this.onTap,
  });

  final PetPolicySource source;
  final PetPolicyMessageCatalog messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      onTap: onTap,
      borderRadius: PetRadius.xs,
      semanticLabel: messages.sourceSemantic(source.title),
      feedback: PetPressFeedback.none,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: ComicIcon(
                LucideIcons.externalLink,
                size: PetPolicyStyle.inlineIcon,
                color: PetColors.coralDeep,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                source.title,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                  decoration: TextDecoration.underline,
                  decorationColor: PetColors.surfaceBorder,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
