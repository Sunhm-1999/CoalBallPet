import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'comic_icon.dart';
import 'maoqiu_butler_orb.dart';
import 'pet_pressable.dart';

/// 首页养宠问答卡的毛球、光晕与右侧箭头圆尺寸。
const double _askOrbSize = 88;
const double _askOrbHaloSize = 72;
const double _askCtaArrowSize = 36;

/// 首页养宠问答入口卡的数据槽位。
///
/// 卡片本身只负责展示与一个整卡点击；问答页的会话、建议问题与追问不在这里预览。
final class HomeAskEntry {
  const HomeAskEntry({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.semanticLabel,
    required this.onTap,
  });

  final String id;

  /// 卡片标题（如「养宠问答」）。
  final String title;

  /// 标题下方的一句具体说明。
  final String subtitle;

  /// 底部问句条的视觉行动文案。
  final String ctaLabel;

  final String semanticLabel;

  /// 进问答页。
  final VoidCallback onTap;
}

/// 首页功能入口区：养宠问答入口卡。
///
/// 组件不承担业务状态，展示值由首页按 provider 计算后传入。
class HomePetFeatureGrid extends StatelessWidget {
  const HomePetFeatureGrid({this.ask, super.key});

  /// 数据源未装配时传 null，整块入口不渲染。
  final HomeAskEntry? ask;

  @override
  Widget build(BuildContext context) {
    if (ask case final entry?) {
      return _AskEntryCard(entry: entry);
    }
    return const SizedBox.shrink();
  }
}

/// 养宠问答入口：毛球 + 标题/说明 + 一条视觉 CTA。
///
/// 整张卡只有一个点击目标，气泡、自动打字与建议问题都不在首页重复出现。
class _AskEntryCard extends StatelessWidget {
  const _AskEntryCard({required this.entry});

  final HomeAskEntry entry;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      key: ValueKey('home-feature-${entry.id}'),
      borderRadius: PetRadius.card,
      semanticLabel: entry.semanticLabel,
      clip: false,
      onTap: entry.onTap,
      child: Container(
        decoration: PetCardDecoration.surface(),
        padding: const EdgeInsets.all(PetSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _AskOrb(),
                const SizedBox(width: PetSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PetTypography.pageTitle,
                      ),
                      const SizedBox(height: PetSpacing.s1),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const ExcludeSemantics(
                            child: Padding(
                              padding: EdgeInsets.only(top: PetSpacing.s1 / 2),
                              child: ComicIcon(
                                LucideIcons.sparkles,
                                size: 12,
                                color: PetColors.homeEntryAskDeep,
                              ),
                            ),
                          ),
                          const SizedBox(width: PetSpacing.s1),
                          Expanded(
                            child: Text(
                              entry.subtitle,
                              style: PetTypography.caption.copyWith(
                                color: PetColors.homeEntryCardCaption,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: PetSpacing.s3),
            _AskCtaBar(label: entry.ctaLabel),
          ],
        ),
      ),
    );
  }
}

/// 毛球 + 淡蓝光晕。沿用 [ButlerPainter] 的既有角色造型，不使用新插画。
class _AskOrb extends StatelessWidget {
  const _AskOrb();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: _askOrbSize,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Container(
              width: _askOrbHaloSize,
              height: _askOrbHaloSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    PetColors.surface,
                    PetColors.infoSoft,
                    PetColors.homeEntryAskSoft,
                  ],
                ),
                boxShadow: PetShadows.xs,
              ),
            ),
            const SizedBox.square(
              dimension: _askOrbSize,
              child: CustomPaint(painter: ButlerPainter()),
            ),
          ],
        ),
      ),
    );
  }
}

/// 视觉上的主 CTA；整张卡才是唯一的点击区域。
class _AskCtaBar extends StatelessWidget {
  const _AskCtaBar({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: PetSizes.controlLarge,
      padding: const EdgeInsets.only(left: PetSpacing.s3, right: PetSpacing.s2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(PetRadius.control),
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            PetColors.homeEntryAskBarStart,
            PetColors.homeEntryAskBarEnd,
          ],
        ),
      ),
      child: Row(
        children: [
          const ExcludeSemantics(
            child: ComicIcon(
              LucideIcons.sparkles,
              size: PetIconSize.inline,
              color: PetColors.homeEntryAskDeep,
            ),
          ),
          const SizedBox(width: PetSpacing.s2),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: PetTypography.body.copyWith(
                color: PetColors.homeEntryAskBarInk,
                fontWeight: PetTextWeight.medium,
              ),
            ),
          ),
          const SizedBox(width: PetSpacing.s2),
          ExcludeSemantics(
            child: Container(
              width: _askCtaArrowSize,
              height: _askCtaArrowSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: PetColors.referenceGradient,
                boxShadow: PetShadows.xs,
              ),
              child: const Icon(
                LucideIcons.arrowRight,
                size: PetIconSize.inline,
                color: PetColors.onCoral,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
