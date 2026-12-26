import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/pet_guide_providers.dart';
import '../pet_guide/pet_guide_content.dart';
import '../pet_guide/pet_guide_messages.dart';
import '../pet_guide/pet_guide_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_guide_subject_widgets.dart';
import '../widgets/decode_size.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/pet_guide_card.dart';
import '../widgets/pet_guide_section_fallback.dart';

import '../theme/pet_typography.dart';

/// 新手指南的**章节页**（四个章节各一页，从入口页点卡进来）。
///
/// 版式：
/// ① 顶栏：返回键 + 栏目名「新手指南」 + 右上角免责说明入口（info 图标）；
/// ② 章节头：96dp 章节插画（压在白底座上）+ 「第一步」+ 章节大标题；
/// ③ 本章的要点卡（品种专属卡在前、物种通用卡在后，复用 [PetGuideCardTile]）；
/// ④ 页尾：只留内容自身的留白；「下一章」出口已按用户口径 2026-10-20 删除，
///   换章回到入口页（目录）点选。
///
/// 为什么单独成页：入口页是目录，一页只讲一件事才不会把四章压回一条长滚动文。
class PetGuideSectionPage extends ConsumerStatefulWidget {
  const PetGuideSectionPage({
    required this.initialSubject,
    required this.sectionId,
    super.key,
  });

  /// 进入时的宠物主体（入口页当前那一只）；会话内选择由 Provider 共享。
  final PetGuideSubject initialSubject;

  /// 本章的稳定标识。
  final PetGuideSectionId sectionId;

  @override
  ConsumerState<PetGuideSectionPage> createState() =>
      _PetGuideSectionPageState();
}

class _PetGuideSectionPageState extends ConsumerState<PetGuideSectionPage> {
  /// 当前宠物主体（`build` 里 `watch`；2026-10-20 起物种 / 品种都从它取）。
  PetGuideSubject get _subject =>
      ref.watch(petGuideSubjectSelectionProvider) ?? widget.initialSubject;

  @override
  void initState() {
    super.initState();
    // 直接深链进某一章（或从入口页进来）也算这一版看过了。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final subject =
          ref.read(petGuideSubjectSelectionProvider) ?? widget.initialSubject;
      ref.read(petGuideSeenProvider.notifier).markSeen(subject.species);
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petGuideMessagesProvider);
    final homeMessages = ref.watch(homeMessagesProvider);
    final subject = _subject;
    final version = PetGuideContent.of(subject);
    final section = version.sections.firstWhere(
      (section) => section.id == widget.sectionId,
      orElse: () => version.sections.first,
    );
    final index = version.sections.indexOf(section);

    return HomeDetailFrame(
      // 顶栏固定写栏目名（用户口径 2026-10-20：「这种页面的顶部标题还是叫做新手指南，
      // 不然会有重复标题文案」）——章节名由下面的章节头承担，顶栏不再重复一遍。
      title: messages.pageTitle,
      messages: homeMessages,
      // 返回的是**入口页**（目录），不是毛球小屋。
      backSemanticLabel: messages.backToGuideSemantic,
      // 用户口径 2026-10-20（第二轮）：「删除新手指南、环境准备这种二级页面右上角的
      // 感叹号」——章节页顶栏那枚免责说明（info）入口整枚撤掉。
      centerTitleInHeader: true,
      child: Semantics(
        container: true,
        header: true,
        label: messages.sectionPageIntro(
          section.title,
          section.number,
          version.sections.length,
          section.cards.length,
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            PetGuideStyle.pageGutter,
            PetGuideStyle.sectionPageTopGap,
            PetGuideStyle.pageGutter,
            PetGuideStyle.bottomInset,
          ),
          children: [
            _SectionHero(
              section: section,
              species: subject.species,
              position: index,
              messages: messages,
            ),
            const SizedBox(height: PetGuideStyle.sectionPageHeroGap),
            // 2026-10-27 用户口径：「环境准备这类的页面，下面应该是一个整的白色卡片，
            // 只不过每个带序号的段落要空一行」——原来每条要点各是一张白卡（卡间 16dp
            // 空隙），现在收进**一张整白卡**，卡内每条之间留一行空隙（同样 16dp），
            // 序号节点仍在每条标题左侧。
            DecoratedBox(
              decoration: BoxDecoration(
                color: PetColors.surface,
                borderRadius: BorderRadius.circular(PetGuideStyle.cardRadius),
                border: Border.all(color: PetColors.surfaceBorder),
                boxShadow: PetShadows.xs,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(PetGuideStyle.cardRadius),
                child: Column(
                  children: [
                    for (
                      var cardIndex = 0;
                      cardIndex < section.cards.length;
                      cardIndex++
                    ) ...[
                      if (cardIndex > 0)
                        const SizedBox(height: PetGuideStyle.cardGap),
                      PetGuideCardTile(
                        key: ValueKey(
                          'pet-guide-card-${section.cards[cardIndex].id}',
                        ),
                        card: section.cards[cardIndex],
                        messages: messages,
                        stepIndex: cardIndex + 1,
                        accent: section.accent,
                        embedded: true,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 章节头：96dp 插画（白底座）+ 第几步 / 大标题。
class _SectionHero extends StatelessWidget {
  const _SectionHero({
    required this.section,
    required this.species,
    required this.position,
    required this.messages,
  });

  final PetGuideSection section;
  final PetGuideSpecies species;

  /// 该章在本版列表里的下标（取插画用，见 `PetGuideSection.iconAsset`）。
  final int position;

  final PetGuideMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    // 章节头 = 96dp 插画（白底座）+ 章名 + 一句副标题。
    //
    // 2026-10-20 用户口径：「删除环境准备页面顶部的第一步这个，要在环境准备的下面加个
    // 副标题进行总结解释」——步骤小字（第 N 步）整行删掉，章名下面补 `section.lead`
    // 作为这一章的总结说明。上一版曾把 lead 放在**插画下方**（像图注）被否过；现在是
    // 章名下面的一行说明，位置与入口页卡片导语一致。
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _SectionIconPlate(
          section: section,
          species: species,
          position: position,
        ),
        const SizedBox(width: PetGuideStyle.sectionIconGap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                section.title,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetGuideStyle.sectionPageTitleSize,
                  height: PetTextHeight.single,
                  fontWeight: PetTextWeight.heavy,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: PetGuideStyle.sectionPageCounterGap),
              Text(
                section.lead,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.textSecondary,
                  // 用户口径 2026-10-20：「环境准备标题下面的文案太小了，其他页面也是」——
                  // 12 → 14，与卡片正文同一档辅助字号。
                  fontSize: PetTextSize.label,
                  height: PetTextHeight.body,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 章节头图：96dp 插画压在一枚白色圆角底座上（新素材是「白底 + 深色描边」的插画，
/// 直接铺在暖白页面上会糊成一片，只剩一个飘着的轮廓）。
class _SectionIconPlate extends StatelessWidget {
  const _SectionIconPlate({
    required this.section,
    required this.species,
    required this.position,
  });

  final PetGuideSection section;
  final PetGuideSpecies species;
  final int position;

  @override
  Widget build(BuildContext context) {
    // 2026-10-28 用户口径「新手指南页面…图片图标的大小根据页面适配一下」：章节详情页
    // 的这枚大插画也按页面比例缩放（与入口页同一套 [guideVisualScaleOf]）。
    final iconSize =
        PetGuideStyle.sectionIconSize * guideVisualScaleOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(
          PetGuideStyle.sectionIconPlateRadius,
        ),
        border: Border.all(color: PetColors.surfaceBorder),
        boxShadow: PetShadows.xs,
      ),
      child: Padding(
        padding: const EdgeInsets.all(PetGuideStyle.sectionIconPlatePad),
        child: SizedBox.square(
          dimension: iconSize,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(
              PetGuideStyle.sectionIconRadius,
            ),
            child: RepaintBoundary(
              child: switch (section.iconAsset(species, position)) {
                // 素材缺失时直接走兜底块：`Image.asset('')` 会抛异常，
                // 不能靠 errorBuilder 兜（它只接解码失败）。
                null => PetGuideSectionFallback(accent: section.accent),
                final asset => Image.asset(
                  asset,
                  fit: BoxFit.cover,
                  // 展示 96dp：按屏幕像素比取解码宽，但不超过素材本身的 384。
                  cacheWidth: math.min(384, decodeWidthFor(context, iconSize)),
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (context, error, stackTrace) =>
                      PetGuideSectionFallback(accent: section.accent),
                ),
              },
            ),
          ),
        ),
      ),
    );
  }
}
