import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../app/providers/pet_guide_providers.dart';
import '../home/home_models.dart';
import '../pet_guide/pet_guide_breed_profile.dart';
import '../pet_guide/pet_guide_content.dart';
import '../pet_guide/pet_guide_messages.dart';
import '../pet_guide/pet_guide_models.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/decode_size.dart';
import '../widgets/app_disclaimer_button.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/pet_guide_section_fallback.dart';
import '../widgets/pet_guide_subject_widgets.dart';
import '../widgets/pet_pressable.dart';
import 'pet_guide_section_page.dart';

import '../theme/pet_typography.dart';

/// 新手指南的**入口页**（毛球小屋宠物卡下方快捷入口的第一枚）。
///
/// 2026-10-20 重构：从「按物种分两版」改成「**按当前宠物 + 品种**定制」，交互与
/// 「能不能吃」同一套——
/// ① 顶部当前宠物卡（头像 / 名字 / 品种 / 「换宠物」，与「能不能吃」的宠物卡同款，
///    见 [PetGuideSubjectCard]）——页面**第一块就是它**；
/// ② 三条重点（该品种类型档的「先做这几件事」，见 [PetGuideBreedSpotlight]）；
/// ③ 2×2 四章入口（章节插画 + 第几步 + 章名，见 [_GuideChapterGrid]）——点一张进那一章；
/// ④ 每章内容 = 品种专属卡 + 物种通用卡（见 [PetGuideContent]）。
///
/// 2026-10-20 精简（用户口径：「每个标题都要带着一个副标题，很不好」「又成了那种左右
/// 滑动切换菜单的形式，不好」「文案太多了，内容都超载了，一定不高级、简洁」）：删掉
/// 横向滚动的章节胶囊、当前章展开的条目清单、所有标题下的说明副标题；入口页只剩
/// 「宠物卡 + 三条重点 + 四章入口」。
///
/// 2026-10-20 重排（用户口径：「新手指南页面的排版、ui 很奇怪」）：页面原来叠着
/// 宠物卡 / 重点卡 / 四张章节卡三种白块，重点卡里还自带一条与模块标题同构的
/// 「竖条 + 粗体」，读起来像三个同级标题。现在重点区退成**模块内的清单**
/// （珊瑚小标签 + 三条序号），只保留宠物卡与章节卡两种白块；两段内容各挂一枚同级
/// 小标签（「先做这几件事」「四步看完」），间距也按「块内 12 / 块间 24」分开。
///
/// 版式骨架：顶栏返回 + 居中标题 + 右上角免责说明，下面直接是宠物卡。原先那层
/// 「新手养宠，先做这四件事」的暖白渐变标题卡已按用户口径 2026-10-20 整块删除
/// （「怎么新手指南的顶部还有新手养宠，先做这四件事模块」）。
class PetGuidePage extends ConsumerStatefulWidget {
  const PetGuidePage({
    this.initialPet,
    required this.fallbackSpecies,
    super.key,
  });

  /// 进屋时的宠物（首页按当前展示的宠物算好传进来）；为空时走物种通用档。
  final HomePet? initialPet;

  /// 没有可用的宠物档案时按哪个物种开（首页预览兜底立绘没有 petId 的情况）。
  final PetGuideSpecies fallbackSpecies;

  @override
  ConsumerState<PetGuidePage> createState() => _PetGuidePageState();
}

class _PetGuidePageState extends ConsumerState<PetGuidePage> {
  /// 首页带进来的初始主体（没有宠物时是物种通用档）。
  PetGuideSubject get _initialSubject => widget.initialPet == null
      ? PetGuideSubject.generic(species: widget.fallbackSpecies)
      : PetGuideSubject.fromHomePet(widget.initialPet!);

  /// 把「会话内选择 + 账号宠物清单」解析成这一帧真正要展示的主体。
  ///
  /// 为什么要用清单里的**最新档案**：用户在别的页面改了名字 / 品种，`homePetsProvider`
  /// 会更新，而 Provider 里存的还是切换那一刻的旧值。按 petId 对上号就重建一次，
  /// 页内切宠物只改一次状态，不在页面里另存一份宠物数据（§16）。
  PetGuideSubject _resolveSubject(
    PetGuideSubject? selected,
    List<HomePet> pets,
  ) {
    if (selected == null) {
      if (widget.initialPet != null) {
        for (final pet in pets) {
          if (pet.petId == widget.initialPet!.petId) {
            return PetGuideSubject.fromHomePet(pet);
          }
        }
        return _initialSubject;
      }
      // 首页拿不到宠物、但账号里其实有宠物：默认第一只，避免开着通用版却看不见它。
      if (pets.isNotEmpty) return PetGuideSubject.fromHomePet(pets.first);
      return _initialSubject;
    }
    if (selected.petId == null) return selected;
    for (final pet in pets) {
      if (pet.petId == selected.petId) return PetGuideSubject.fromHomePet(pet);
    }
    // 分享宠物 / 快照还没到：就直接用 Provider 里那份档案本身。
    return selected;
  }

  @override
  void initState() {
    super.initState();
    // 进页面即算「这一版看过了」：首页那枚入口的红点按物种灭。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final subject = _resolveSubject(
        ref.read(petGuideSubjectSelectionProvider),
        ref.read(homePetsProvider),
      );
      ref.read(petGuideSeenProvider.notifier).markSeen(subject.species);
    });
  }

  /// 打开某一章的独立页面。
  Future<void> _openSection(
    PetGuideSectionId id,
    PetGuideSubject subject,
  ) async {
    await Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) =>
            PetGuideSectionPage(initialSubject: subject, sectionId: id),
      ),
    );
  }

  /// 换宠物：只列账号里现有的宠物（与「能不能吃」同一套弹层口径）。
  Future<void> _openPetPicker(
    PetGuideSubject current,
    List<HomePet> pets,
  ) async {
    if (pets.isEmpty) return;
    final picked = await showPetGuidePetPicker(
      context,
      pets: pets,
      selectedPetId: current.petId,
      messages: ref.read(petGuideMessagesProvider),
      commonMessages: ref.read(commonMessagesProvider),
    );
    if (picked == null || !mounted) return;
    final subject = PetGuideSubject.fromHomePet(picked);
    ref.read(petGuideSubjectSelectionProvider.notifier).select(subject);
    ref.read(petGuideSeenProvider.notifier).markSeen(subject.species);
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petGuideMessagesProvider);
    final homeMessages = ref.watch(homeMessagesProvider);
    final pets = ref.watch(homePetsProvider);
    final subject = _resolveSubject(
      ref.watch(petGuideSubjectSelectionProvider),
      pets,
    );
    final profile = petGuideBreedProfileFor(
      breed: subject.breed,
      species: subject.species,
    );
    final version = PetGuideContent.of(subject);
    final breedLabel = petGuideBreedLabel(subject.breed, messages.language);
    // 「新手必做」三条：**品种级**文案优先（用户口径 2026-10-21：「必做肯定是针对
    // 品种的，一定要符合品种」），目录没覆盖的品种回落类型档，最后才是物种通用兜底。
    final mustDos = profile.mustDos.isNotEmpty
        ? profile.mustDos
        : PetGuideContent.genericQuickWins(subject.species);
    // 模块标题里的「谁」：**品种优先**（指南内容本来就是按品种定制的），没填品种时
    // 回落物种名。不再用宠物名——名字是「这是谁」的问题，已经由上面那张宠物卡回答；
    // 而且名字可能就叫「金毛」，写进标题会与品种简称撞在一起（用户口径 2026-10-20）。
    final guideOwnerName = breedLabel.isNotEmpty
        ? petGuideBreedTitleName(breedLabel)
        : messages.speciesName(subject.species);

    return HomeDetailFrame(
      title: messages.pageTitle,
      messages: homeMessages,
      backSemanticLabel: messages.backSemantic,
      // 一级页（入口页）**保留**右上角那枚免责说明入口（用户口径 2026-10-20 追加：
      // 「新手指南一级页面还是要有的呀」）；「删除感叹号」只针对「环境准备」这类
      // **章节二级页**（见 pet_guide_section_page.dart）。
      trailing: AppDisclaimerButton(
        title: messages.disclaimerTitle,
        message: messages.disclaimerBody,
        messages: homeMessages,
        // 2026-10-28 用户口径「新手指南右上角的图标大一些」：28 → 32；
        // 同日「能不能吃里面…其他图片按钮一样大」定了 36 这一档，两页对齐到 36。
        iconSize: 36,
      ),
      trailingWidth: AppDisclaimerButton.width,
      centerTitleInHeader: true,
      child: Semantics(
        // 给读屏用户的一句总述（视觉上是宠物卡 + 三条重点 + 四张入口卡）。
        container: true,
        header: true,
        label: subject.name == null || subject.name!.trim().isEmpty
            ? messages.pageIntro
            : messages.pageIntroFor(subject.name!.trim()),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            PetGuideStyle.pageGutter,
            PetGuideStyle.topInset,
            PetGuideStyle.pageGutter,
            PetGuideStyle.bottomInset,
          ),
          children: [
            // 顶部直接是宠物卡（用户口径 2026-10-20：「怎么新手指南的顶部还有新手养宠，
            // 先做这四件事模块」——顶部那层标题卡整块删除，页面从「这是谁的指南 + 换宠物」
            // 开始，与「能不能吃」的顶部结构一致）。
            PetGuideSubjectCard(
              subject: subject,
              breedLabel: breedLabel,
              messages: messages,
              onSwitch: pets.isEmpty
                  ? null
                  : () => unawaited(_openPetPicker(subject, pets)),
            ),
            const SizedBox(height: PetGuideStyle.entryHeroGap),
            // 宠物卡往下**整体**是「这一个品种的专门指南」（用户口径 2026-10-20：
            // 「除了顶部的切换，下面整体我需要体现是一个这个宠物的专门的新手指南模块」）：
            // 一行范围标题（「金毛巡回犬 · 新手必做」）领起下面的三条重点与四章入口。
            // 历史口径：右侧的「专属」小标、左侧的竖线都已删除，也不再拼「的新手指南」
            // （顶栏已经写了）；2026-10-20 方案 A 再补右半边的功能标签，让这行不只是名词。
            _GuideModuleHeader(
              title: guideOwnerName,
              trailingLabel: messages.guideMustDoLabel,
            ),
            const SizedBox(height: PetSpacing.s3),
            // 只留这一只宠物最该先做的三条；不再有「一句导语 / 补品种提示」这类
            // 叠在标题下的说明（用户口径 2026-10-20：「每个标题都要带着一个副标题，
            // 很不好」「文案太多了」）。
            // 用户口径 2026-10-20：「删除新手指南下面的先做这几件事的文案」——
            // 那枚小标签删掉，三条勾选清单直接接在范围标题下面。
            PetGuideBreedSpotlight(items: mustDos),
            // 两段内容之间用一档更大的间距分开；四章上面挂一枚**分组标签**
            // 「详细做法」——它回答「必做之后看什么」，和上面「新手必做」形成
            // 「先做 → 怎么做」的递进，也让四章不被误读成必做清单的延续。
            // 用户口径 2026-10-20：这枚标签不再叫「四步看完」（上一轮删掉的指令式
            // 文案），也不叫「四章内容」这类结构词；「详细做法」是用户语言。
            const SizedBox(height: PetSpacing.s6),
            // 分组标签与范围标题里的「新手必做」用同一套样式（18dp / w800 / 珊瑚墨色）：
            // 两处都是「这一段是干什么的」，大小一致才不会读成两个层级（用户口径
            // 2026-10-20：「怎么详细做法的文案大小和新手必做不一样」）。
            Row(
              children: [
                // 2026-10-20 用户提供的插画：书 + 放大镜＝「详细做法」，同样放在最左边。
                const _GuideLabelIcon(
                  asset: PetAssets.guideDetailsIcon,
                  contentHeightRatio: 0.80,
                ),
                const SizedBox(width: PetSpacing.s2),
                Flexible(
                  child: Text(
                    messages.guideDetailsTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: _guideFunctionLabelStyle,
                  ),
                ),
              ],
            ),
            const SizedBox(height: PetSpacing.s3),
            // 四章做成 2×2 卡片：章节插画 + 第几步 + 章名，没有条数 / 导语 / 结论。
            _GuideChapterGrid(
              sections: version.sections,
              species: subject.species,
              messages: messages,
              onOpen: (id) => unawaited(_openSection(id, subject)),
            ),
          ],
        ),
      ),
    );
  }
}

/// 入口页「功能标签」的统一文字样式：18dp / w800 / 墨色。
///
/// 两处共用：「<品种> · 新手必做」的后半截，以及四章上方的「详细做法」。
/// 用户口径 2026-10-20：「怎么详细做法的文案大小和新手必做不一样」——同一类标签
/// 不能两种字号，所以收敛成这一份；颜色走 [PetColors.text]（2026-11-19 标题去红）。
const TextStyle _guideFunctionLabelStyle = TextStyle(
  color: PetColors.text,
  fontSize: PetTextSize.section,
  height: PetTextHeight.single,
  fontWeight: PetTextWeight.heavy,
);

/// 功能标签前那枚插画图标（「新手必做」的清单、「详细做法」的书本）。
///
/// 素材是 2026-10-20 用户提供的 384×384 透明底 PNG，展示 24dp、按 3x 解码 72；
/// 图标只做装饰，读屏交给旁边的文字（`excludeFromSemantics`）。
class _GuideLabelIcon extends StatelessWidget {
  const _GuideLabelIcon({
    required this.asset,
    required this.contentHeightRatio,
  });

  final String asset;

  /// 这枚素材的**内容高度占画布高度的比例**（量过 alpha bbox）。
  ///
  /// 两枚素材的透明留白不一样（「新手必做」内容高占 96%、「详细做法」只占 80%），
  /// 同按一个边长铺出来会一大一小。这里按"内容实际多高"反算显示尺寸，两枚的**可见
  /// 高度**因此一致——用户口径 2026-10-28：「指的是新手必做、详细做法的呀」。
  final double contentHeightRatio;

  /// 两处标签图标统一的**可见内容高度**（dp，乘页面比例前）。
  static const double _contentHeight = 32;

  @override
  Widget build(BuildContext context) {
    final size =
        _contentHeight / contentHeightRatio * guideVisualScaleOf(context);
    return Image.asset(
      asset,
      width: size,
      height: size,
      cacheWidth: (size * 3).round(),
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
  }
}

/// 入口页的**范围标题行**：左边品种简称、右边功能标签（「金毛巡回犬 · 新手必做」）。
///
/// 用户口径 2026-10-20：「除了顶部的切换，下面整体我需要体现是一个这个宠物的专门的
/// 新手指南模块」——宠物卡只负责「这是谁 / 换成谁」，这一行负责把下面三条重点与四章
/// 入口收进同一个「这个品种的指南」里。
///
/// 之后的两轮口径：
/// * 第一轮删掉「专属」小标与左侧竖条，也不再拼「的新手指南」——顶栏已经是「新手指南」；
/// * 第二轮（方案 A）用户口径：「现在就一个品种标签合适吗？起码下面是必须要做的事的」——
///   纯名词标签没有谓语，所以右半边补上功能标签「新手必做」，一行同时回答「谁的 / 什么」。
///
/// 布局为什么不用单个 `Text`：英文品种名可能很长（`Cavalier King Charles Spaniel`），
/// 单行省略会把「· 新手必做」整个截掉——而它才是这行的功能信息。所以品种那半截放进
/// `Flexible` 先省略，功能标签始终完整；两段按基线对齐，18dp 同高。
class _GuideModuleHeader extends StatelessWidget {
  const _GuideModuleHeader({required this.title, required this.trailingLabel});

  /// 品种简称（没品种时是物种名），如「金毛巡回犬」「狗狗」。
  final String title;

  /// 功能标签，如「新手必做」；由调用方从文案目录取。
  final String trailingLabel;

  @override
  Widget build(BuildContext context) {
    // 两段文字合成一个语义节点，读屏不会把「金毛巡回犬」和「· 新手必做」拆成两句念。
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 2026-10-20 用户提供的插画：清单 + 勾 + 星＝「新手必做」，放在这一行最左边。
          const _GuideLabelIcon(
            asset: PetAssets.guideMustDoIcon,
            contentHeightRatio: 0.96,
          ),
          const SizedBox(width: PetSpacing.s2),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.section,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
          // 分隔点与功能标签一起走珊瑚墨色：前半截是「谁的」，后半截是「要做什么」。
          Text(
            ' · $trailingLabel',
            maxLines: 1,
            textScaler: PetType.fixedTextScaler,
            style: _guideFunctionLabelStyle,
          ),
        ],
      ),
    );
  }
}

/// 四章入口：**2×2**，每张只有「章节插画 + 第几步 + 章名」。
///
/// 用户口径 2026-10-20：「入口有点太简陋了，起码有图标和标注第一步和第几步，2×2 排列」——
/// 在上一版「四行章名」的基础上补回图标与步骤，但仍然**不加条数 / 导语 / 结论**：
/// 一张卡只回答「这是第几步、叫什么」。
class _GuideChapterGrid extends StatelessWidget {
  const _GuideChapterGrid({
    required this.sections,
    required this.species,
    required this.messages,
    required this.onOpen,
  });

  final List<PetGuideSection> sections;
  final PetGuideSpecies species;
  final PetGuideMessageCatalog messages;
  final ValueChanged<PetGuideSectionId> onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var row = 0; row < sections.length; row += 2) ...[
          if (row > 0) const SizedBox(height: PetGuideStyle.entryCardGap),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _GuideEntryCard(
                    section: sections[row],
                    species: species,
                    position: row,
                    messages: messages,
                    onTap: () => onOpen(sections[row].id),
                  ),
                ),
                const SizedBox(width: PetGuideStyle.entryCardGap),
                Expanded(
                  child: row + 1 < sections.length
                      ? _GuideEntryCard(
                          section: sections[row + 1],
                          species: species,
                          position: row + 1,
                          messages: messages,
                          onTap: () => onOpen(sections[row + 1].id),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// 一张章节入口卡：**章节插画 + 第几步 + 章名**，整张可点。
///
/// 没有条数、导语、结论——上一版那种「标题下面再挂一行副标题」的读法被用户否掉
/// （2026-10-20：「每个标题都要带着一个副标题，很不好」）。
class _GuideEntryCard extends StatelessWidget {
  const _GuideEntryCard({
    required this.section,
    required this.species,
    required this.position,
    required this.messages,
    required this.onTap,
  });

  final PetGuideSection section;
  final PetGuideSpecies species;

  /// 该章在本版列表里的下标（取章节插画用，见 `PetGuideSection.iconAsset`）。
  final int position;

  final PetGuideMessageCatalog messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetGuideStyle.cardRadius),
        border: Border.all(color: PetColors.surfaceBorder),
        boxShadow: PetShadows.xs,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PetGuideStyle.cardRadius),
        child: PetPressable(
          borderRadius: 0,
          clip: false,
          semanticLabel: messages.openChapterSemantic(
            section.title,
            section.number,
          ),
          onTap: onTap,
          feedback: PetPressFeedback.subtle,
          child: Padding(
            padding: PetGuideStyle.entryCardPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // 卡内竖向三段：**插画 → 第一步 → 章名**，全部左对齐。
                // 用户口径 2026-10-20（方案 B）：步骤从右上角移到章名上方，读法是
                // 「第一步：环境准备」，并与章节页头的顺序（插画 / 步骤 / 标题）一致。
                //
                // 为什么不是「插画在左、步骤和章名在右」：2 列卡的内宽在 390dp 屏只有
                // 137dp、320dp 屏只有 102dp；章名 4 个汉字按 18dp 要 72dp，系统字号
                // 1.3~1.35 倍时约 94~97dp——插画占掉 56dp 后右侧只剩 69/46dp，章名会
                // 被截成「环境…」。所以插画保持单独一行、章名吃满卡宽（与上一版一致），
                // 只把步骤搬到章名正上方。
                _EntryIcon(
                  section: section,
                  species: species,
                  position: position,
                ),
                const SizedBox(height: PetGuideStyle.entryStepGap),
                // 步骤小字与章节页头同口径：12dp / w800 / 中性二级灰（5.35:1，达 AA）。
                // 上一版压在右上角用的是珊瑚深色，11dp 时只有约 3.8:1，小字不达标。
                Text(
                  messages.sectionStepLabel(section.number),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.heavy,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: PetGuideStyle.entryTitleGap),
                Text(
                  section.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  // 用户口径 2026-10-20：「章名用深墨黑（全部统一）」——四章标题统一走
                  // 主墨色；颜色只留给章节插画与章节页的序号节点，不用来区分文案
                  // （那会牺牲对比度，也会把标题读成彩色标签）。
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetGuideStyle.entryTitleSize,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 章节插画（白底方图 + 一圈发丝描边）：素材缺失时退到章节配色渐变块。
class _EntryIcon extends StatelessWidget {
  const _EntryIcon({
    required this.section,
    required this.species,
    required this.position,
  });

  final PetGuideSection section;
  final PetGuideSpecies species;
  final int position;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(PetGuideStyle.entryIconRadius);
    // 章节插画仍按 56 的基准缩放（2026-10-28 那条「图标一样大」的口径指的是
    // 「新手必做 / 详细做法」两处**标签图标**，不包含这张章节卡主图）。
    final iconSize = PetGuideStyle.entryIconSize * guideVisualScaleOf(context);
    return Container(
      width: iconSize,
      height: iconSize,
      decoration: BoxDecoration(color: PetColors.surface, borderRadius: radius),
      child: ClipRRect(
        borderRadius: radius,
        child: RepaintBoundary(
          child: switch (section.iconAsset(species, position)) {
            // 素材缺失时直接走兜底块：`Image.asset('')` 会抛异常，
            // 不能靠 errorBuilder 兜（它只接解码失败）。
            null => PetGuideSectionFallback(accent: section.accent),
            final asset => Image.asset(
              asset,
              fit: BoxFit.cover,
              // 展示 56dp：按屏幕像素比取解码宽，但不超过素材本身的 384。
              cacheWidth: math.min(384, decodeWidthFor(context, iconSize)),
              filterQuality: FilterQuality.medium,
              errorBuilder: (context, error, stackTrace) =>
                  PetGuideSectionFallback(accent: section.accent),
            ),
          },
        ),
      ),
    );
  }
}
