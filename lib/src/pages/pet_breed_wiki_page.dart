import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../data/pet_breed_catalog.dart';
import '../data/pet_breed_wiki_catalog.dart';
import '../pet_breed_wiki/pet_breed_wiki_messages.dart';
import '../pet_breed_wiki/pet_breed_wiki_models.dart';
import '../pet_breed_wiki/pet_breed_wiki_pets.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/app_disclaimer_button.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/pet_breed_wiki_widgets.dart';
import '../widgets/pet_search_field.dart';
import 'pet_breed_wiki_detail_page.dart';
import 'pet_breed_wiki_rank_page.dart';

import '../theme/pet_typography.dart';

/// 「品种百科」页：搜索任一犬猫品种，看它的性格、特点与该注意的饲养事项。
///
/// ## 版式（照用户给的参考图）
///
/// 自上而下：**搜索框**（胶囊 + 尾部「搜索」）→ **汪星人 / 喵星人**（用户口径 2026-10-19：
/// 「搜索框应该在选择汪星人、喵星人的上面哦」）→ **三枚分类按钮**（新手友好 / 高陪伴 /
/// 家庭友好，实色渐变扁平，点一下进那一类的榜单页，见 [PetBreedWikiListChips]）→
/// **一张暖白大卡**，卡里是词条卡列表（左图 + 右文 + 「详情 ›」）。
///
/// 物种 Tab 原先在大卡顶部，后来提到整页顶部；本轮再按用户口径把**搜索框放回它上面**——
/// 进页先看到「想查什么」，再定"看猫还是看狗"。榜单页的顶栏仍不需要第二份物种切换
///（见 [PetBreedWikiRankPage]），进榜直接沿用这里选中的物种。
///
/// ## 数据
///
/// 词条来自包内离线表 [petBreedWikiCatalog]（性格介绍 / 标签 / 榜单），品种名、别名、
/// 头像、毛色取自共享的 `petBreedCatalog`——两处不重复存同一份数据（§59）。目录里查不到
/// 的词条会被静默跳过（见 `petBreedWikiOptionOf`），不会画出没有图、没有别名的空卡。
///
/// ## 状态
///
/// 物种、搜索词都是这一页的瞬时 UI 状态，留在 `State` 里（§24 允许）；没有网络请求，也没有
/// 自己的 Provider。
class PetBreedWikiPage extends ConsumerStatefulWidget {
  const PetBreedWikiPage({super.key});

  @override
  ConsumerState<PetBreedWikiPage> createState() => _PetBreedWikiPageState();
}

class _PetBreedWikiPageState extends ConsumerState<PetBreedWikiPage> {
  final TextEditingController _search = TextEditingController();

  /// 当前物种 Tab；进页时**跟随账号里第一只宠物的物种**（用户口径 2026-10-19：只养猫的
  /// 用户进页要直接看到自家猫的品种卡，否则「在养」置顶根本不在当前列表里），账号里没有
  /// 可识别物种时仍开在狗。
  late PetBreedSpecies _species;

  @override
  void initState() {
    super.initState();
    _species = _defaultSpecies();
  }

  /// 默认物种：账号宠物列表里第一只有明确物种的那只。
  ///
  /// 宠物「没填品种」也参与判断（物种本身是可靠的）：页面开对猫 / 狗比匹配到具体品种更
  /// 重要；一只都认不出才回落 [PetBreedSpecies.dog]（保持原有默认）。
  PetBreedSpecies _defaultSpecies() {
    for (final pet in ref.read(homePetsProvider)) {
      final species = petBreedWikiSpeciesOf(pet);
      if (species != null) return species;
    }
    return PetBreedSpecies.dog;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// 非「在养」品种的排序档位。
  ///
  /// 在养品种的排序键是**宠物下标**（远小于这个基数），非在养统一加这个基数 → 在养永远
  /// 排在前面，同一档内再按词条表原顺序（[index]）兜底，顺序稳定、不随排序实现抖动。
  static const int _notMineRank = 1 << 20;

  /// 当前物种的全部品种：**在养的置顶** → 词条表原顺序。
  ///
  /// 置顶规则（用户口径 2026-10-19）：账号里养着这一支的品种卡排最前；多只不同品种时按
  /// 宠物在账号列表里的顺序；同品种不同毛色已由 [petBreedWikiMineIndex] 归并成同一个 key，
  /// 不会重复置顶。非在养的保持词条表原顺序。
  ///
  /// **不再按搜索词过滤**（用户口径 2026-10-20：品种百科的搜索要跟食物搜索一样，结果做成
  /// 搜索框下面**单独的一块卡片**，而不是把下面的词条列表过滤掉）——搜索命中由页面另外算，
  /// 命中时下面那块列表整块不显示。
  List<PetBreedWikiBreed> _orderedBreeds(Map<String, PetBreedWikiMine> mine) {
    final breeds = petBreedWikiBreeds(petBreedWikiCatalog);
    final indexed = <({PetBreedWikiBreed breed, int index})>[
      for (var i = 0; i < breeds.length; i++) (breed: breeds[i], index: i),
    ];
    int rankOf(({PetBreedWikiBreed breed, int index}) entry) {
      final mineEntry = mine[petBreedWikiBreedKey(entry.breed)];
      return mineEntry?.order ?? (_notMineRank + entry.index);
    }

    indexed.sort((a, b) {
      final diff = rankOf(a) - rankOf(b);
      return diff != 0 ? diff : a.index - b.index;
    });
    return <PetBreedWikiBreed>[
      for (final entry in indexed)
        if (entry.breed.option.species == _species) entry.breed,
    ];
  }

  void _openDetail(PetBreedWikiBreed breed) {
    // 进详情前先收起键盘：返回时焦点不会回到搜索框，键盘就不会被重新拉起
    // （用户口径 2026-10-20：「搜索后点击详情，再返回不要拉起键盘」）。
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(
      Navigator.of(context).push<void>(
        petSlideRoute<void>(
          pageBuilder: (_) => PetBreedWikiDetailPage(breed: breed),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = PetBreedWikiMessageCatalog(ref.watch(appLanguageProvider));
    final homeMessages = ref.watch(homeMessagesProvider);
    // 「在养」索引：key = 物种 + 归并后的主品种名（同品种不同毛色只算一条）。
    final mine = petBreedWikiMineIndex(ref.watch(homePetsProvider));
    final breeds = _orderedBreeds(mine);
    // 搜索中：结果单独成一块（见下面 slivers 的 if 分支），下面的物种 tab / 榜单 / 词条
    // 列表整块不显示——与「能不能吃」的搜索一致，不做「把列表过滤掉一部分」那种效果。
    final searching = _search.text.trim().isNotEmpty;
    final results = searching
        ? breeds
              .where((breed) => petBreedWikiBreedMatches(breed, _search.text))
              .toList(growable: false)
        : breeds;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    // 键盘高度：页面**不随键盘压缩**（用户口径 2026-10-20：「点击搜索框，页面背景图片被顶上去了」），
    // 底部留白要自己补出来，否则最后一张词条卡会被键盘挡住、滚不到底。
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    return HomeDetailFrame(
      title: messages.pageTitle,
      messages: homeMessages,
      // 顶栏最右边加一枚**免责说明**（用户口径 2026-12-03：「能不能吃和品种百科页面标题的最
      // 右边都要加一个免责说明」）：这一页的性格 / 能力 / 适养结论都是编辑整理的一般性参考，
      // 个体差异大，入口常驻顶栏、随时可点。**点它进独立页**（用户口径 2026-10-19：「都是点击
      // 进入一个单独的页面，就跟协议一样」；改前是弹确认弹窗）。`centerTitleInHeader` 随之打开，
      // 尾部多一枚按钮后标题仍对齐整条头部的中线。
      trailing: AppDisclaimerButton(
        title: messages.disclaimerTitle,
        message: messages.disclaimerCopy,
        messages: homeMessages,
        // 2026-10-28 用户口径（逐字）：「继续统一品种百科除了返回按钮的其他图片图标的
        // 尺寸大小，参考能不能吃页面」——与新手指南 / 能不能吃同档 36dp。
        iconSize: 36,
      ),
      centerTitleInHeader: true,
      trailingWidth: AppDisclaimerButton.width,
      // 不压缩 body：页面底是铺满的固定背景图，压缩它会让背景跟着变矮、重新裁切，
      // 读起来就是「点一下搜索框，背景被顶上去了」（与「能不能吃」页同一处理）。
      resizeToAvoidBottomInset: false,
      child: CustomScrollView(
        key: const ValueKey('pet-breed-wiki-scroll'),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          // 搜索框是**页面第一项**（用户口径 2026-10-19：「搜索框应该在选择汪星人、喵星人的
          // 上面哦」），并且**跟着页面一起滚**（用户口径 2026-12-03：「品种百科和能不能吃的
          // 页面顶部的搜索栏跟着页面可以一起滑动，不要固定」）。
          //
          // 改前这里包的是 `PetStickySearchBar`（`SliverPersistentHeader` + `pinned: true`）：
          // 往下翻时它一直贴在顶栏下面。现在换成普通 sliver——搜索框就是列表的第一项，翻页时
          // 与内容一起移出屏幕。留白口径（上下各 [PetSpacing.s3]、左右 [PetSizes.pageGutter]）
          // 与原吸顶栏逐像素相同，因此静止时的位置一点没变，变的只是"会不会跟着滚"。
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              PetSizes.pageGutter,
              PetSpacing.s3,
              PetSizes.pageGutter,
              PetSpacing.s3,
            ),
            sliver: SliverToBoxAdapter(
              child: PetSearchField(
                fieldKey: const ValueKey('pet-breed-wiki-search'),
                controller: _search,
                hintText: messages.searchHint,
                clearSemanticLabel: messages.searchClearSemantic,
                height: PetSearchField.largeHeight,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ),
          // 搜索中：结果单独一块卡片（用户口径 2026-10-20：跟食物搜索一样，不要过滤下面
          // 那个列表）——物种 tab / 榜单 / 词条列表整块让位，只铺命中的品种卡。
          if (searching) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                PetSizes.pageGutter,
                0,
                PetSizes.pageGutter,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: _WikiSearchResults(
                  results: results,
                  mine: mine,
                  messages: messages,
                  onEntryTap: _openDetail,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: safeBottom + keyboardInset + PetSpacing.s6,
              ),
            ),
          ] else ...[
            // 物种 Tab 排在**搜索框下面**（用户口径 2026-10-19：「搜索框应该在选择汪星人、
            // 喵星人的上面哦」）：进页先看到搜索，再看到猫狗切换；下面的榜单与词条仍只在
            // 当前物种里生效。
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                PetSizes.pageGutter,
                0,
                PetSizes.pageGutter,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: PetBreedWikiSpeciesTabs(
                  selected: _species,
                  messages: messages,
                  onSelected: (value) => setState(() => _species = value),
                ),
              ),
            ),
            // 三枚榜单入口：一条**独立 sliver**（不再和词条列表塞进同一个
            // `SliverToBoxAdapter` 的 `Column`——理由见 [_WikiBoard] 的类文档）。
            SliverPadding(
              // 上 8 / 下 12（用户口径 2026-12-03：「应该图标和新手友好那三个模块整体应该在顶部
              // 搜索栏和下面的卡片居中，现在有点偏下」）。
              //
              // 搜索框移到最上面、猫狗切换紧随其后之后：这三枚榜单离上面那排切换器 8dp、
              // 离下面的大卡 12dp，视觉重心落在「切换器—榜单—卡片」这条竖线的中段，不再
              // 因为搜索框与切换器各自 12dp 的底边距叠成 24dp 而整体下坠。
              //
              // 这 12dp 由本条 sliver 的**下内衬**给（改前是 `Column` 里那句
              // `SizedBox(height: PetSpacing.s3)`）：两者在滚动几何上等价，词条列表因此能
              // 从 `Column` 里独立出来、成为下面那条惰性 sliver。
              padding: const EdgeInsets.fromLTRB(
                PetSizes.pageGutter,
                PetSpacing.s2,
                PetSizes.pageGutter,
                PetSpacing.s3,
              ),
              sliver: SliverToBoxAdapter(
                // 三枚榜单是**入口按钮**（用户口径 2026-10-16：「点击品种百科的那三个（榜单）
                // 进入的页面排版差不多这样」）：点一下进各自的榜单页，不就地筛选列表。
                // 2026-12 起它们是「实色渐变扁平」按钮（见 [PetBreedWikiListChips]），
                // 因此不再有「选中态」——回调里也就不再需要处理 `null`（取消筛选那条语义）。
                child: PetBreedWikiListChips(
                  messages: messages,
                  onSelected: (value) {
                    unawaited(
                      Navigator.of(context).push<void>(
                        petSlideRoute<void>(
                          pageBuilder: (_) => PetBreedWikiRankPage(
                            list: value,
                            species: _species,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            // 词条列表：**惰性 sliver**（只建滚动可见的那几张卡，见 [_WikiBoard]）。
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                PetSizes.pageGutter,
                0,
                PetSizes.pageGutter,
                0,
              ),
              sliver: _WikiBoard(
                breeds: breeds,
                mine: mine,
                messages: messages,
                emptyTitle: messages.emptyTitle,
                emptyCopy: messages.emptyCopy,
                onEntryTap: _openDetail,
              ),
            ),
            // 底部留白 = 安全区 + 键盘高度：页面不压缩后，键盘占的高度由这里补出来。
            SliverToBoxAdapter(
              child: SizedBox(
                height: safeBottom + keyboardInset + PetSpacing.s6,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 搜索命中的品种：**单独一块卡片区**（用户口径 2026-10-20：「品种百科里面搜索应该是跟
/// 食物搜索一样，底下是单独的卡片，而不是过滤列表里面的东西」）。
///
/// 命中时页面不再显示物种 tab / 榜单 / 词条列表，这块就贴在搜索框下面；每张卡仍复用列表
/// 同款 [PetBreedWikiCard]（含「在养」角标），点卡进详情。一条都没命中时沿用 [PetBreedWikiMessageCatalog.emptyTitle]
/// 那套空态卡，不留死路。
class _WikiSearchResults extends StatelessWidget {
  const _WikiSearchResults({
    required this.results,
    required this.mine,
    required this.messages,
    required this.onEntryTap,
  });

  final List<PetBreedWikiBreed> results;
  final Map<String, PetBreedWikiMine> mine;
  final PetBreedWikiMessageCatalog messages;
  final ValueChanged<PetBreedWikiBreed> onEntryTap;

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty) {
      return _WikiEmpty(title: messages.emptyTitle, copy: messages.emptyCopy);
    }
    return Column(
      key: const ValueKey('pet-breed-wiki-search-results'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < results.length; index++)
          Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : PetSpacing.s2 + 2),
            child: PetBreedWikiCard(
              breed: results[index],
              mine: mine.containsKey(petBreedWikiBreedKey(results[index])),
              messages: messages,
              onTap: () => onEntryTap(results[index]),
            ),
          ),
      ],
    );
  }
}

/// 词条列表：**惰性 sliver**——只构建 / 绘制滚动可见的那几张卡。
///
/// 2026-11-18 性能修复（用户口径：「点击品种百科到进入页面有明显卡顿」）。改前这里是
/// 「一个 [Column] + `for` 把当前物种的全部词条卡一次建出来」，整块塞在**一个**
/// `SliverToBoxAdapter` 里：
///
/// * 目录归并后狗档 **44** 张、猫档 22 张（见 [petBreedWikiBreeds]），而首屏只看得到
///   4~5 张——其余 40 来张的 build / layout / 绘制指令在推入转场的**第一帧**就全做完了；
/// * 每张卡自带 1 张品种图、8 段文本、4~5 枚标签胶囊，还有两个 [PetPressable] 的常驻
///   动画 controller 与 `AnimatedScale` / `AnimatedSlide` 各一枚——44 张叠在一起，首帧
///   远超一帧预算，读起来就是「点入口到进页面顿一下」；
/// * 44 张图在这一帧同时开始解码，而整列没有一处 `RepaintBoundary`：任何一张解码完成都会
///   把最近的边界（转场那层整页边界）标脏 → 进页后头几百毫秒反复整页重绘。
///
/// 换成 [SliverList.builder] 之后：首帧只建首屏那几张，其余滚进视口再建；[SliverList]
/// 默认给**每一项**包一层 `RepaintBoundary`，某张图解码完成只重绘它自己那一格；键盘弹出 /
/// 切换物种 / 清空搜索这些整页 rebuild 也不用再重排 44 张卡。
///
/// **几何与改前逐 dp 一致**（本次不改任何视觉）：卡间距仍由每项自己的 [Padding] 承载
/// （首项 0、其余 `PetSpacing.s2 + 2`，与改前 `Column` 里那一条同值），左右留白仍由调用方
/// 的 [SliverPadding] 给，列表底部留白仍是页面里那条独立 spacer——滚动总高不变，末屏位置
/// 不会漂（`docs/客户端性能优化建议.md` §6 P1 记过「转 sliver 后末屏高度漂移」的教训）。
///
/// 列表仍然**不做自己的滚动**：整页共用外面那条 `CustomScrollView`——里面再套一层滚动列表
/// 会出现"手指在卡内滑、页面不动"的死角，而且两套滚动位置要各自维护。
///
/// 用户口径 2026-10-19：「删除品种百科，宠物列表后面的白色卡片」——改前这一列词条统一铺在
/// 一张暖白大卡（[PetColors.surface] + 大圆角）上，现在那层卡撤掉，词条卡（自己就是浅色
/// 卡，见 [PetBreedWikiCard]）直接落在页面背景上。
class _WikiBoard extends StatelessWidget {
  const _WikiBoard({
    required this.breeds,
    required this.mine,
    required this.messages,
    required this.emptyTitle,
    required this.emptyCopy,
    required this.onEntryTap,
  });

  final List<PetBreedWikiBreed> breeds;

  /// 「在养」索引（key 与 [petBreedWikiBreedKey] 同一拼法）。
  final Map<String, PetBreedWikiMine> mine;

  final PetBreedWikiMessageCatalog messages;
  final String emptyTitle;
  final String emptyCopy;
  final ValueChanged<PetBreedWikiBreed> onEntryTap;

  @override
  Widget build(BuildContext context) {
    // 空态仍是一张卡（与改前同一个 widget、同一个 key），只是换成 sliver 包装。
    if (breeds.isEmpty) {
      return SliverToBoxAdapter(
        child: _WikiEmpty(title: emptyTitle, copy: emptyCopy),
      );
    }
    return SliverList.builder(
      key: const ValueKey('pet-breed-wiki-board'),
      itemCount: breeds.length,
      // 每项自带**上间距**（首项 0）：与改前 `Column` 里那条 `Padding` 逐 dp 一致，
      // 换成 sliver 之后卡与卡的缝隙、以及列表总高都不变。
      itemBuilder: (context, index) => Padding(
        padding: EdgeInsets.only(top: index == 0 ? 0 : PetSpacing.s2 + 2),
        child: PetBreedWikiCard(
          breed: breeds[index],
          mine: mine.containsKey(petBreedWikiBreedKey(breeds[index])),
          messages: messages,
          onTap: () => onEntryTap(breeds[index]),
        ),
      ),
    );
  }
}

class _WikiEmpty extends StatelessWidget {
  const _WikiEmpty({required this.title, required this.copy});

  final String title;
  final String copy;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('pet-breed-wiki-empty'),
      width: double.infinity,
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: BoxDecoration(
        color: PetColors.surfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.card),
        border: Border.all(color: PetColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.label,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.heavy,
              fontFamily: PetFonts.sans,
            ),
          ),
          const SizedBox(height: PetSpacing.s1),
          Text(
            copy,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textNeutral,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontFamily: PetFonts.sans,
            ),
          ),
        ],
      ),
    );
  }
}
