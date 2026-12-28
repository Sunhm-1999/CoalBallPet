import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../data/pet_breed_catalog.dart';
import '../pet_breed_wiki/pet_breed_wiki_messages.dart';
import '../pet_breed_wiki/pet_breed_wiki_models.dart';
import '../theme/gradient_icon_tokens.dart';
import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'pet_avatar_image.dart';
import 'pet_chevron.dart';
import 'pet_circle_stamp.dart';
import 'pet_pressable.dart';
import 'pet_segment_tabs.dart';

import '../theme/pet_typography.dart';

// —— 版式常量：这一族组件所有间距 / 尺寸只在这里定义（AGENTS §51）——

/// 词条卡左侧那张品种图的方形展示盒边长。
const double _breedThumbSize = 96;

/// 入口按钮的**可见高度**（dp）。
///
/// 内容预算是「图形 [_listGlyphSize] + 间距 [PetSpacing.s1] + 最多两行文案」：
/// 52 + 4 + 2×15.6 ≈ 87.2，取整到 92。中文标签恒为一行（余量更大），英文
/// （`Good for beginners` 一类）折成两行也不会顶破。
const double _listButtonHeight = 76;

/// 按钮图形层的边长。
///
/// 2026-10-26 起这排按钮不再有面片（只有图标 + 文案），同日两轮「放大图标」→
/// 三枚入口贴纸的边长。
///
/// 历史：26 → 40 → 52（用户 2026-10-26「三个图标大一些」）→ **36**（2026-10-28
/// 「统一品种百科…参考能不能吃页面」：全页图片图标统一到 36 这一档，与首页那三枚
/// 入口不再是两种体量）。高度随之 92 → [_listButtonHeight]。
const double _listGlyphSize = 36;

/// 三枚按钮之间的横向间距（与页面里其它「一排三枚」同档）。
const double _listButtonGap = PetSpacing.s2;

/// 品种卡里的**中性灰**文字色。
///
/// 2026-11-24 用户口径（逐字）：「怎么感觉品种百科页面的品种下面的小文案是绿色的，
/// 然后详情文案也是绿色的，应该是灰色的呀」——`textSecondary` / `textTertiary` 都带
/// 一点绿调（#5F7568 / #8C9D93），这一页的两处小文案改用中性偏暖灰，与卡片底色同族。
const Color _breedSummaryInk = PetColors.textNeutral;
const Color _breedDetailInk = PetColors.textNeutralTertiary;

/// 物种分段控件里**选中胶囊**的可见高度（= 轨道内高，52dp）。
///
/// 2026-12-04 换材质后这条数字的来历变了：改前是「暖白条内衬 6×2 + 52 的 tab 盒 = 64」，
/// 现在它**直接就是**轨道内高（轨道 62 − 描边 1×2 − 内衬 4×2 = 52，见
/// [_speciesTrackHeight]）。两种口径下档名与头像尺寸一个字节没动，可点区高度仍是这 52dp：
/// 42dp 的选中头像在这个定高盒里仍上下各留 5dp。
///
/// 2026-11-24 用户口径（逐字）：「品种百科页面里的汪星人和喵星人的切换红色按钮太大了，
/// 圆角也不合适」——内容高从 52 收到 **44**（轨道外高 54），头像同步 34 → 28。
const double _speciesTabHeight = 44;

/// 物种分段控件的**轨道外高**：52 的内容高 + 玻璃轨道自己的描边与内衬（各 1 / 4dp）。
///
/// 改前那条暖白条是 64（6×2 内衬 + 52）。换轨道后内衬由 6 收到 4（与全 App 分段控件同
/// 一档），外高因此是 62——比分段控件默认的 46 高一档（这一条坐在搜索框下面、右侧还有两枚
/// 3D 头像，46 会把头像压回 28dp 那一档），比任务中心分签的 52 更宽松。
const double _speciesTrackHeight =
    _speciesTabHeight +
    (PetSegmentTabs.trackPadding + PetSegmentTabs.trackBorderWidth) * 2;

/// 三个榜单各自的图标**素材**（2026-10-16 入包）。
///
/// 用户口径（当次，附三张图）：「把品种百科那三个榜单图标换成这三个，三个图标和文案要大一些
/// 哦，但是还是在一排」。取义：新手友好 → 小狗扒着绿色对勾；高陪伴 → 小猫抱爱心；
/// 家庭友好 → 小狗待在房子里。三张都是 724×724 透明底 PNG（`assets/pet_app/breed_ranking/`）。
///
/// 2026-12 起**列表页那排入口按钮不用它了**（改成负形字形，见 [petBreedWikiListGlyph]）：
/// 这三张是多色插画，按负形口径压成单色之后只剩三个白圆，读不出「哪一枚是哪一枚」。
/// 榜单页顶部的 `_RankHero`（96dp）与词条详情页的「上榜」仍用这三张图，尺寸与用法未动。
String petBreedWikiListIconAsset(PetBreedWikiList list) => switch (list) {
  PetBreedWikiList.newbieFriendly => PetAssets.breedRankingBeginner,
  PetBreedWikiList.companion => PetAssets.breedRankingCompanion,
  PetBreedWikiList.familyFit => PetAssets.breedRankingFamily,
};

/// 三枚入口按钮的图形层：**单色负形图形**（Knockout Monochrome Glyph）。
///
/// 用户口径 2026-12（附这三枚的截图）：「这个改成按钮：实色渐变扁平（Solid-Gradient Flat）
/// —— 属于 Flat 2.0 / 半扁平（Semi-flat）这一家族的一个子型；图形层叫单色负形图形
/// （Knockout Monochrome Glyph）」。
///
/// 形状各自接住原来那张插画里的主符号：新手友好 → 对勾盘、高陪伴 → 爱心、家庭友好 → 房子。
/// 画法统一交给 [ComicIcon]：压在彩色面片上的白色图标只画**纯白负形**、不再套第二层底板
/// （那句话见 [PetGradientIcons] 的「什么时候有底板」一节），所以这里只提供字形、不提供颜色。
IconData petBreedWikiListGlyph(PetBreedWikiList list) => switch (list) {
  PetBreedWikiList.newbieFriendly => LucideIcons.badgeCheck,
  PetBreedWikiList.companion => LucideIcons.heart,
  PetBreedWikiList.familyFit => LucideIcons.house,
};

/// 搜索框下面那排分类**按钮**（新手友好 / 高陪伴 / 家庭友好）。
///
/// **版式**：三枚等分横排的**实色渐变扁平按钮**。整枚面片是**一层**同色相渐变（左上受光、
/// 右下收深，见 [PetGradientIcons.gradient]），面上只有两层内容——一支暖白的负形字形
/// （[petBreedWikiListGlyph]）和一行暖白文案。没有描边、没有高光、没有内暗、没有落影
/// （Flat 2.0 / 半扁平的口径；阴影属于承载它的卡片层，这一排就落在页面底上）。
///
/// 版式沿革：2026-12-03 的口径是「不要按钮背景」（画成「图标 + 字」的裸排）；2026-12 的口径
/// 反过来——**要按钮**，并且指定了材质（原文见 [petBreedWikiListGlyph]）。按钮内部仍是
/// 「图形在上、文案在下」的竖排：这五个字与图形**横排**并在一枚按钮里，在 360~390dp 的机器
/// 上会被挤成省略号。
///
/// 这三枚是**入口**，不是筛选项：点一下进对应榜单页（见 `PetBreedWikiPage`），因此没有
/// 「选中 / 未选中」两态——三枚面片长得一样，靠色相与字形区分。
class PetBreedWikiListChips extends StatelessWidget {
  const PetBreedWikiListChips({
    required this.messages,
    required this.onSelected,
    super.key,
  });

  final PetBreedWikiMessageCatalog messages;
  final ValueChanged<PetBreedWikiList> onSelected;

  @override
  Widget build(BuildContext context) {
    // 用 `Row` + `Expanded`（而不是 `Wrap`）**强制三枚横排、各占三等分**：`Wrap` 在内容超宽
    // 时会折行，读起来就成了「从上往下排」——正是用户 2026-12-03 反馈过的那一条。三等分之后
    // 每枚在自己的列里居中，宽度不够时文案自身省略，不会再换行。
    //
    // 三等分的宽度预算（最窄的 320dp 屏）：(320 − 2×[PetSizes.pageGutter] − 2×[_listButtonGap])
    // ÷ 3 ≈ 90dp，减去左右各 [PetSpacing.s2] 的留白还剩 ≈ 74dp；五个汉字在
    // [PetType.compactButton] 档上约 68dp，正好落得下。
    return Row(
      children: [
        for (final list in PetBreedWikiList.values) ...[
          if (list.index > 0) const SizedBox(width: _listButtonGap),
          Expanded(
            child: _ListButton(
              key: ValueKey<String>('pet-breed-wiki-list-${list.name}'),
              imageAsset: petBreedWikiListIconAsset(list),
              label: messages.listLabel(list),
              onTap: () => onSelected(list),
            ),
          ),
        ],
      ],
    );
  }
}

/// 一枚分类按钮：**实色渐变面片 + 暖白负形图形 + 暖白文案**。
///
/// 面片只有一层渐变（[PetGradientIcons.gradient]，同色相、左上受光右下收深），图形与文案
/// 都取 [PetGradientIcons.knockout]（与页面画布同族的暖白）——这就是用户口径里的「单色负形
/// 图形」：读作底板被挖掉的那一层，而不是再叠一种彩度去画细节。图形走 [ComicIcon]（白色图标
/// 压在彩色面片上时它只画纯白负形、不再套底板，见 `PetGradientIcons.isInverse`）。
///
/// 文案两行封顶（中文恒为一行）：英文标签（`Good for beginners`）在 320dp 宽的机器上折两行，
/// 再长就省略，不会顶破 [_listButtonHeight]。
class _ListButton extends StatelessWidget {
  const _ListButton({
    required this.imageAsset,
    required this.label,
    required this.onTap,
    super.key,
  });

  /// 成品 3D 贴纸（用户口径 2026-10-26：「替换新手友好、高陪伴、家庭友好的图标」）：
  /// 与榜单页 hero、词条详情页「上榜」同一份素材（[petBreedWikiListIconAsset]）。
  final String imageAsset;

  final String label;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // 用户口径 2026-10-26：「去除新手友好那一排背后的卡片，放大图标，只要图标和文案」
    // ——三枚入口按钮不再有彩色渐变的**面片**，整排回到「贴纸 + 文案」的裸排；图标相应
    // 由 26dp 放大到 [_listGlyphSize]，文案改为页面墨色（不再需要彩色底承托白字）。
    return PetPressable(
      onTap: onTap,
      borderRadius: PetRadius.control,
      semanticLabel: label,
      feedback: PetPressFeedback.subtle,
      child: SizedBox(
        height: _listButtonHeight,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              imageAsset,
              width: _listGlyphSize,
              height: _listGlyphSize,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              cacheWidth: (_listGlyphSize * 3).round(),
              excludeFromSemantics: true,
            ),
            const SizedBox(height: PetSpacing.s1),
            Text(
              label,
              textScaler: PetType.fixedTextScaler,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.label,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
                fontFamily: PetFonts.sans,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 页面顶部的**物种选择**（汪星人 / 喵星人）——「品种百科」列表页的第一组选项。
///
/// 用户口径 2026-10-19：「品种百科的页面，应该汪星人、喵星人是第一选项，不应该在卡片里，
/// 应该先选择汪星人还是喵星人」——这两枚 Tab 原先长在品种列表那张大卡的最上沿（卡内第一
/// 行），现在**提到卡片外面**，并单独有自己的暖白圆角条（不再属于内容卡）。同日晚些时候
/// 用户再补一句「搜索框应该在选择汪星人、喵星人的上面哦」：搜索框因此在页面最顶，这两枚
/// Tab 紧随其后，不再往卡里找。
///
/// 用户口径 2026-12-04（附本控件截图）：「这个改成分段控件：外形是胶囊型，材质是『玻璃轨道 +
/// 实心珊瑚高光胶囊』」——外形换成**胶囊**（整条走满圆角）、材质换成与全 App 分段控件同一份
/// 的**玻璃轨道 + 实心珊瑚高光胶囊**。这两件东西都不在这一页另写：
///
/// * **轨道 + 选中胶囊**全部来自全 App 唯一的分段控件 [PetSegmentTabs]（与「我的资产」
///   「我的订单」「养宠政策」「能不能吃」同一份实现，AGENTS §56/§58）——轨道的半透明系统灰
///   [PetColors.taskSkinGlassTrack]、方向光 [PetColors.taskSkinGlassTrackSheen]、白丝边
///   [PetColors.taskSkinGlassTrackBorder]，选中片的 [PetAccentCapsuleFace]（珊瑚渐变 + 一层
///   珊瑚柔影），都取的那一份，本文件不新立色值（§51）；
/// * 这一页只负责传**两档的值与档名**、**档名前那两枚 3D 头像**（[_SpeciesAvatar]）与
///   **轨道高度 / 字号**（见 [_speciesTrackHeight]）。
///
/// 选中态的表达随之由「文字转珊瑚 + 加粗」换成**珊瑚胶囊 + 白字 w900**（压在饱和珊瑚面上只能
/// 用 [PetColors.onCoral]，与主行动按钮同一档前景）；头像「选中放大」这条视觉口径**保留**
/// （28 → 42dp，见 [_SpeciesAvatar]），所以点一下仍是"长大 + 兜上一枚珊瑚胶囊"的过渡。
/// 原来的暖白圆角条（[PetColors.surface] 底 + [PetRadius.cardLarge] 圆角 + 6dp 内衬）随之下线。
class PetBreedWikiSpeciesTabs extends StatelessWidget {
  const PetBreedWikiSpeciesTabs({
    required this.selected,
    required this.messages,
    required this.onSelected,
    super.key,
  });

  final PetBreedSpecies selected;
  final PetBreedWikiMessageCatalog messages;
  final ValueChanged<PetBreedSpecies> onSelected;

  @override
  Widget build(BuildContext context) {
    return PetSegmentTabs<PetBreedSpecies>(
      key: const ValueKey('pet-breed-wiki-species-picker'),
      value: selected,
      tabs: [
        for (final species in PetBreedSpecies.values)
          (species, messages.speciesTabLabel(species)),
      ],
      // 两枚 Tab 的定位 key 逐字保留（出图与回归用的都是这一对）。
      tabKeyBuilder: (species) =>
          ValueKey<String>('pet-breed-wiki-species-${species.name}'),
      onChanged: onSelected,
      height: _speciesTrackHeight,
      // 2026-10-29 用户口径（逐字）：「选择的按钮样式不对，不是统一的那种红色带投影的」
      // ——选中胶囊补上 **4dp 深红底座**（`PetAccentCapsuleFace` 的 depth），与全 App
      // 红色主行动按钮同一套「珊瑚渐变 + 底座 + 柔影」；轨道内的柔影仍由轨道裁到内腔，
      // 底座让选中项读成实体按键而不是平贴色块。
      //
      // 2026-11-10 用户口径（逐字）：「品种百科页面的汪星人和喵星人的红色切换按钮，
      // 底部也被挡住了」——默认 `clipThumbShadows: true` 把向下溢出的底座 / 投影裁在
      // 轨道内腔里，4dp 底座几乎整条被吃掉；关掉这层裁剪，底座落进轨道那圈 4dp 内衬
      // （与「养宠政策」「我的订单」「我的资产」「进食详情」「食物清单」同一口径）。
      thumbDepth: 4,
      clipThumbShadows: false,
      // 2026-10-29 用户口径：「你的切换按钮咋不是方的，改一下」——轨道与选中片
      // 从胶囊（999）换成圆角方形（当时取 14）。
      //
      // 2026-11-23 用户口径（逐字）：「汪星人和喵星人的选中按钮的圆角太方了，改为跟顶部的
      // 搜索框一样的圆角」——搜索框外圈是 `PetRadius.control`（**16**），这里随之从
      // `glassControl`(14) 改成 16；品种选择页与品种百科页共用这一份，两边一起走。
      // 2026-11-24 用户口径（逐字）：「圆角也不合适」→「圆角不够呀」——高度收到 44
      // 之后 12 太方，取 **18**（44 高的约 41%，圆润但不到半圆）。
      radius: 18,
      // 档名字号沿用改前的 [PetType.body]：这一条下面就是三枚榜单入口，字号掉一档会让
      // 「先选猫还是狗」这条主线读起来比筛选榜单还轻。
      fontSize: PetTextSize.body,
      leadingBuilder: (context, species, isSelected) => _SpeciesAvatar(
        // 图片图标（用户口径 2026-12-03）：汪星人 → 比格犬头像，喵星人 → 橘猫头像。
        iconAsset: species == PetBreedSpecies.dog
            ? PetAssets.petDogIcon
            : PetAssets.petCatIcon,
        selected: isSelected,
      ),
    );
  }
}

/// 档名前那枚物种头像：**未选中小、选中的大**（28 → 42dp，切换时 160ms 过渡）。
class _SpeciesAvatar extends StatelessWidget {
  const _SpeciesAvatar({required this.iconAsset, required this.selected});

  /// 物种头像的**图片资源**（[PetAssets.petDogIcon] / [PetAssets.petCatIcon]）。
  ///
  /// 用户口径 2026-12-03：把原来那两枚 Material 图标（`pets_rounded` / `cruelty_free_rounded`）
  /// 换成需求方给的两张 3D 头像，并"稍微大一些"（19 → [iconSize]）。
  final String iconAsset;

  final bool selected;

  /// 头像边长：未选中 [iconSize] / 选中 [iconSizeSelected]。
  ///
  /// 用户口径 2026-12-03：「把品种百科里面的汪星人、喵星人的图标替换成上面的，然后图标稍微
  /// 大一些」→ 19 → 28dp；同日再补「选中不止是文字变红，前面的图标也是会适当变大」
  /// → 选中 34dp；用户复核后说**「放大不够」**，于是把两档差距拉开到 **28 → 42dp（1.5 倍）**：
  /// 两枚头像一个明显小、一个明显大，"现在看的是哪一类"扫一眼就能认出来。
  ///
  /// 2026-12-04 换玻璃轨道 + 珊瑚胶囊之后这条视觉口径**没动**：42dp 仍落在选中胶囊
  /// （[_speciesTabHeight] = 52dp）的内腔里，上下各留 5dp——头像再大就会顶到胶囊圆角上，
  /// 把自己切成一片方图。
  /// 两枚物种 Tab 的头像边长：**选中 / 未选中统一同一档**。
  ///
  /// 2026-10-29 用户口径（逐字）：「汪星人和喵星人的选择按钮不是统一的呀」→「图标有点
  /// 太小了」——取消未选中 36 / 选中 42 的两档缩放（读成一大一小、不像同一组控件），
  /// 两档统一到 **34dp**；两张素材也已按同一最长边归一，视觉量级一致。
  static const double iconSize = 28;
  static const double iconSizeSelected = 28;

  /// 缩放过渡时长（160ms，与分段控件文字转色同一档）。
  static const Duration _duration = Duration(milliseconds: 160);

  @override
  Widget build(BuildContext context) {
    // 尺寸走 `AnimatedContainer`：点一下是"长大"的过渡，而不是硬跳。它由分段控件放在
    // 定高的胶囊/轨道里，所以头像缩放不会改变 tab 自身高度、不会顶动下面的榜单与列表。
    return AnimatedContainer(
      duration: _duration,
      curve: Curves.easeOut,
      width: selected ? iconSizeSelected : iconSize,
      height: selected ? iconSizeSelected : iconSize,
      child: Image.asset(
        iconAsset,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}

/// 一条品种词条卡：**左图 + 右文**（品种名 / 「详情 ›」/ 一句简介 / 标签）。
///
/// 参考图版式：外层浅灰白圆角卡，左边放品种立绘，右边四行信息，右上角是「详情 ›」。
/// 整卡可点（点进词条详情），所以右上那枚箭头只是**指示**，不需要单独热区。
///
/// 两处按用户口径 2026-12-03 收口：立绘**不再套白底方框**（「品种头像不要白色的背景卡片」）、
/// 品种名后面**不再追别名**（「怎么名称后面还有名称，甚至还有英文」）。
class PetBreedWikiCard extends StatelessWidget {
  const PetBreedWikiCard({
    required this.breed,
    required this.messages,
    required this.onTap,
    this.rank,
    this.mine = false,
    super.key,
  });

  /// 一个常见主品种（名字取自归并后的主名，图 / 别名取自目录代表条目，介绍取自词条）。
  final PetBreedWikiBreed breed;

  /// 名次（榜单页从 TOP4 起给）；`null` ＝ 列表页那种不带名次的卡。
  final int? rank;

  /// 账号里是否养着这一支主品种（同主名、不同毛色合并，见 `petBreedWikiMineIndex`）。
  ///
  /// 为 `true` 时在**卡片左上角**压一枚「在养」小胶囊（用户口径 2026-10-19：「在养的标签
  /// 要放在卡片左上角」）。列表页由页面传；榜单页不传（那里已有 TOP 名次徽标，两个角标叠在
  /// 一起会互相打架，而且榜单的名次不该被账号归属影响）。
  final bool mine;

  final PetBreedWikiMessageCatalog messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final language = messages.language;
    final option = breed.option;
    final entry = breed.entry;
    final name = breed.displayName(language);
    return PetPressable(
      key: ValueKey<String>('pet-breed-wiki-card-${breed.name}'),
      onTap: onTap,
      borderRadius: PetRadius.card,
      semanticLabel: messages.entryDetailSemantic(name),
      feedback: PetPressFeedback.subtle,
      // 左上角「在养」斜角标的细白描边要完整画出来（描边会超出标签边界 0.75dp）。
      clip: false,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(PetSpacing.s3),
            decoration: BoxDecoration(
              // 2026-11-24 用户口径（逐字）：「怎么品种百科的每一条宠物卡片不是纯白色的呀」
              // ——卡面从 `surfaceMuted`（带薄荷调的浅底）改成**纯白** `PetColors.surface`；
              // 仍**不画描边**（用户口径 2026-12-03：「外面有一层红色的描边，要去掉」），
              // 白卡落在页面暖色底上本来就分得开。
              color: PetColors.surface,
              borderRadius: BorderRadius.circular(PetRadius.card),
            ),
            child: Row(
              // 头像**垂直居中**、贴最左（用户口径 2026-10-16：「头像在卡片上下居中，然后在最左边」）；
              // 名次徽标挂在头像左上角（同一条口径：「TOP4 往下应该挂在头像左上角」）。
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    _thumb(option),
                    if (rank case final rank?)
                      Positioned(
                        left: -PetSpacing.s1 - 2,
                        top: -PetSpacing.s1 - 2,
                        child: _RankBadge(rank: rank),
                      ),
                  ],
                ),
                const SizedBox(width: PetSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        // 名称与右侧「详情 ›」**垂直居中**对齐（用户口径 2026-10-19：「品种百科
                        // 里面入口的详情，感觉和左边的名称不在一行」）：名称 15dp、详情 12dp，
                        // 按顶部（`start`）对齐时小字整体偏上，读起来像掉了一行。
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(child: _title(name)),
                          const SizedBox(width: PetSpacing.s2),
                          _detailEntry(),
                        ],
                      ),
                      // 介绍与标签来自词条；没写词条的主品种只显示名字与图（不留空行）。
                      if (entry != null) ...[
                        const SizedBox(height: PetSpacing.s1 + 2),
                        Text(
                          entry.displaySummary(language),
                          textScaler: PetType.fixedTextScaler,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _breedSummaryInk,
                            fontSize: PetTextSize.caption,
                            height: PetTextHeight.title,
                            fontFamily: PetFonts.sans,
                          ),
                        ),
                        const SizedBox(height: PetSpacing.s2),
                        Wrap(
                          spacing: PetSpacing.s1 + 2,
                          runSpacing: PetSpacing.s1 + 2,
                          children: [
                            for (final tag in entry.displayTags(language))
                              PetBreedWikiTagPill(label: tag),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (mine)
            Positioned(
              // 右下角盖一枚半透明章（用户口径 2026-10-19：跟盖章一样的水印）。
              right: PetSpacing.s3,
              bottom: PetSpacing.s3,
              // 形态与结果页那枚结论章共用 [PetCircleStamp]（AGENTS §56：第二处即收敛）。
              child: PetCircleStamp(
                label: messages.mineBadge,
                color: PetColors.coralDeep,
                // 用户口径 2026-10-26：「在养的水印颜色稍微重一点」——透明度由默认
                // 0.42 提到 0.58（仍然透出卡面，但比原来更压得住）。
                opacity: 0.58,
              ),
            ),
        ],
      ),
    );
  }

  /// 品种图：**直接放立绘，不再套白底方框**（用户口径 2026-12-03：「品种头像不要白色的背景
  /// 卡片」）。
  ///
  /// 改前是一个 `Colors.white` 底 + `surfaceBorder` 描边的圆角方框——在同样近白的卡片底
  /// （[PetColors.surfaceMuted]）上，它读起来就是"卡里又嵌了一张白卡"。现在只保留尺寸与圆角
  /// 裁剪：立绘自己带底，直接落在卡面上。
  Widget _thumb(PetBreedOption option) {
    return SizedBox(
      width: _breedThumbSize,
      height: _breedThumbSize,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PetRadius.sm),
        child: PetAvatarImage(
          asset: option.avatarAsset,
          imageKey: ValueKey<String>('pet-breed-wiki-thumb-${option.name}'),
          fit: BoxFit.contain,
          alignment: Alignment.center,
          decodeWidth: (_breedThumbSize * 2).round(),
        ),
      ),
    );
  }

  /// 品种名**单独一行**。
  ///
  /// 用户口径 2026-12-03：「怎么名称后面还有名称，甚至还有英文」——改前这里是
  /// 「品种名 · 别名（最多 3 个）」，而目录里的 `aliases` 是**搜索用的同义词表**
  /// （见 `pet_breed_catalog.dart`：`哈士奇` 的别名是「西伯利亚雪橇犬 / husky / siberian
  /// husky」；`哈士奇-幼犬` 的别名是一串"幼犬哈士奇 / 小哈士奇"之类的变体），它服务于
  /// 关键词命中，**不该出现在卡面上**。所以这一行现在只画主名，别名仍照旧参与搜索。
  Widget _title(String name) {
    return Text(
      name,
      textScaler: PetType.fixedTextScaler,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: PetColors.text,
        fontSize: PetTextSize.cardTitle,
        height: PetTextHeight.single,
        fontWeight: PetTextWeight.heavy,
        fontFamily: PetFonts.sans,
      ),
    );
  }

  Widget _detailEntry() => PetBreedWikiDetailEntry(messages: messages);
}

/// 词条卡 / 榜单立牌共用的「详情 ›」入口指示。
///
/// 型号只有一份：列表卡右上角与榜单 TOP3 立牌底部现在都是这一枚
///（用户口径 2026-10-19：「顶部的三个的查看详情改为跟下面的一样的详情加上一个箭头」）。
/// 整卡可点，所以它只是视觉指示，不再单独挂交互。
class PetBreedWikiDetailEntry extends StatelessWidget {
  const PetBreedWikiDetailEntry({required this.messages, super.key});

  final PetBreedWikiMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          messages.entryDetailLabel,
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: _breedDetailInk,
            fontSize: PetTextSize.caption,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.medium,
            fontFamily: PetFonts.sans,
          ),
        ),
        const SizedBox(width: PetSpacing.s1),
        const PetChevron(height: 12, color: _breedDetailInk),
      ],
    );
  }
}

/// 标签胶囊：浅黄底 + 深黄字（参考图里那排小胶囊）。列表卡与详情页共用一份。
class PetBreedWikiTagPill extends StatelessWidget {
  const PetBreedWikiTagPill({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s2 + 1,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: PetColors.warning.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(PetRadius.round),
      ),
      child: Text(
        label,
        textScaler: PetType.fixedTextScaler,
        maxLines: 1,
        softWrap: false,
        style: const TextStyle(
          color: PetColors.warning,
          fontSize: PetTextSize.micro,
          height: PetTextHeight.title,
          fontWeight: PetTextWeight.bold,
          fontFamily: PetFonts.sans,
        ),
      ),
    );
  }
}

/// 榜单页里卡片上那枚**名次徽标**（贴在头像左上角，用户口径 2026-10-16）。
///
/// 形状与配色走 App 现有的「浅色小胶囊」一档：暖黄浅底 + 同色相文字（底色由语义色浅档派生，
/// §51 不新造色值），两行是「TOP / 名次」。
class _RankBadge extends StatelessWidget {
  const _RankBadge({required this.rank});

  final int rank;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s1 + 2,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: PetColors.warning,
        borderRadius: BorderRadius.circular(PetRadius.sm),
        border: Border.all(color: PetColors.surface, width: 1.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'TOP',
            textScaler: PetType.fixedTextScaler,
            style: TextStyle(
              color: PetColors.onCoral,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.fixed,
              fontWeight: PetTextWeight.heavy,
              fontFamily: PetFonts.sans,
            ),
          ),
          Text(
            '$rank',
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.onCoral,
              fontSize: PetTextSize.label,
              height: PetTextHeight.fixed,
              fontWeight: PetTextWeight.heavy,
              fontFamily: PetFonts.sans,
            ),
          ),
        ],
      ),
    );
  }
}

/// 品种立绘：**透明底 PNG 直接铺满可用空间**（不套白底卡片，用户口径 2026-10-16）。
///
/// 榜单页的领奖台用它——容器给多大就画多大，所以这里不写死边长。
class PetBreedWikiAvatar extends StatelessWidget {
  const PetBreedWikiAvatar({
    required this.breed,
    this.decodeWidth = 300,
    super.key,
  });

  final PetBreedWikiBreed breed;

  /// 解码宽度（§25：只指定一个维度，宽高比交给引擎）。
  final int decodeWidth;

  @override
  Widget build(BuildContext context) {
    return PetAvatarImage(
      asset: breed.option.avatarAsset,
      imageKey: ValueKey<String>('pet-breed-wiki-avatar-${breed.name}'),
      fit: BoxFit.contain,
      alignment: Alignment.center,
      decodeWidth: decodeWidth,
    );
  }
}

/// 五维能力图谱（雷达图）：五个同心五边形 + 一层填充多边形 + 顶点圆点 + 轴外的维度名。
///
/// 维度顺序＝[PetBreedWikiAbility.values]（陪伴需求 → 掉毛程度 → 训练难度 → 护理难度 →
/// 运动需求），从**正上方**开始顺时针排，与参考图一致。
class PetBreedWikiRadarChart extends StatelessWidget {
  const PetBreedWikiRadarChart({
    required this.scores,
    required this.labels,
    required this.minScore,
    required this.maxScore,
    this.height = 240,
    super.key,
  });

  /// 五个维度的分数，与 [labels] 一一对应。
  final List<int> scores;

  /// 五个维度的名字。
  final List<String> labels;

  final int minScore;
  final int maxScore;

  /// 画布高度（宽度撑满）。
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(
        painter: _RadarPainter(
          scores: scores,
          labels: labels,
          minScore: minScore,
          maxScore: maxScore,
          gridColor: PetColors.warning.withValues(alpha: 0.28),
          fillColor: PetColors.warning.withValues(alpha: 0.42),
          strokeColor: PetColors.warning,
          labelColor: PetColors.warning,
        ),
      ),
    );
  }
}

/// 雷达图的画笔（§51：颜色 / 字号由外面按 token 传进来，这里只做几何）。
class _RadarPainter extends CustomPainter {
  _RadarPainter({
    required this.scores,
    required this.labels,
    required this.minScore,
    required this.maxScore,
    required this.gridColor,
    required this.fillColor,
    required this.strokeColor,
    required this.labelColor,
  });

  final List<int> scores;
  final List<String> labels;
  final int minScore;
  final int maxScore;
  final Color gridColor;
  final Color fillColor;
  final Color strokeColor;
  final Color labelColor;

  /// 网格画几层（最外圈 = [maxScore]）。
  static const int _rings = 4;

  /// 轴外留给维度名的宽度（画布左右各留这么多）。
  static const double _labelGutter = 58;

  /// 维度名的字号与行高。
  static const double _labelFontSize = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final count = scores.length;
    if (count < 3) return;
    final center = Offset(size.width / 2, size.height / 2);
    // 半径：受高度（上下各留一点给标签）与宽度（左右各留 [_labelGutter]）双重约束。
    final radius = (size.height / 2 - _labelFontSize * 1.6).clamp(
      0.0,
      size.width / 2 - _labelGutter,
    );
    if (radius <= 0) return;

    Offset pointAt(int index, double ratio) {
      // 从正上方开始、顺时针均分。
      final angle = -math.pi / 2 + index * 2 * math.pi / count;
      return Offset(
        center.dx + math.cos(angle) * radius * ratio,
        center.dy + math.sin(angle) * radius * ratio,
      );
    }

    Path ring(double ratio) {
      final path = Path();
      for (var i = 0; i < count; i++) {
        final p = pointAt(i, ratio);
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      return path..close();
    }

    // 网格：同心五边形。
    final gridPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = gridColor;
    for (var ringIndex = 1; ringIndex <= _rings; ringIndex++) {
      canvas.drawPath(ring(ringIndex / _rings), gridPaint);
    }
    // 从中心到各顶点的那几条轴线。
    for (var i = 0; i < count; i++) {
      canvas.drawLine(center, pointAt(i, 1), gridPaint);
    }

    // 数据多边形。
    final dataPath = Path();
    for (var i = 0; i < count; i++) {
      final ratio = ((scores[i] - minScore) / (maxScore - minScore)).clamp(
        0.0,
        1.0,
      );
      final p = pointAt(i, ratio);
      if (i == 0) {
        dataPath.moveTo(p.dx, p.dy);
      } else {
        dataPath.lineTo(p.dx, p.dy);
      }
    }
    dataPath.close();
    canvas.drawPath(dataPath, Paint()..color = fillColor);
    canvas.drawPath(
      dataPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = strokeColor,
    );
    // 顶点圆点。
    for (var i = 0; i < count; i++) {
      final ratio = ((scores[i] - minScore) / (maxScore - minScore)).clamp(
        0.0,
        1.0,
      );
      canvas.drawCircle(pointAt(i, ratio), 3.5, Paint()..color = strokeColor);
    }

    // 维度名：画在各轴外端之外。
    for (var i = 0; i < count; i++) {
      final painter = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(
            color: labelColor,
            fontSize: _labelFontSize,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.bold,
            fontFamily: PetFonts.sans,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout();
      final anchor = pointAt(i, 1.0 + _labelGutter / radius * 0.55);
      painter.paint(
        canvas,
        Offset(anchor.dx - painter.width / 2, anchor.dy - painter.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(_RadarPainter oldDelegate) =>
      !listEquals(scores, oldDelegate.scores) ||
      !listEquals(labels, oldDelegate.labels) ||
      oldDelegate.strokeColor != strokeColor;
}
