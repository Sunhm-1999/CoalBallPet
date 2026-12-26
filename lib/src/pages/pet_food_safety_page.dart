import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/pet_food_usage_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../data/pet_food_safety_catalog.dart';
import '../pet_food/pet_food_popularity.dart';
import '../home/home_models.dart';
import '../pet_food/pet_food_messages.dart';
import '../pet_food/pet_food_models.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/app_disclaimer_button.dart';
import '../widgets/comic_icon.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/pet_flat_button.dart';
import '../widgets/pet_food_safety_widgets.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_search_field.dart';
import 'pet_food_detail_page.dart';
import 'pet_food_scan_flow.dart';

import '../theme/pet_typography.dart';

/// 「能不能吃」页：**当前选中的宠物**什么能吃、什么不能吃，并能切换到别的宠物或品种。
///
/// ## 页面结构
///
/// 顶部一条**悬浮置顶区**：搜索框 + 三档切换（宠物切换已下线，见下）；下面是当前那一档
/// 的两列食物网格 + 空态；底部是拍照识别吸底入口，顶栏右侧是免责说明。
///
/// ## 搜索框（2026-10-22 恢复）
///
/// 用户口径 2026-10-21：「不需要顶部的搜索框了」→ 2026-10-22：「需要在顶部增加食物的
/// 搜索框」。搜索**只搜食物、且跨三档**（搜东西是「我要找这一条」，不受当前档位限制，
/// 用户口径 2026-10-16）：有搜索词时切换条收起、结果显示为一份跨档清单；清空后回到
/// 原来的档位。匹配走知识库自己的 `PetFoodItem.matches`（中文名 / 英文名 / 别名）。
///
/// ## 宠物不在这一页切换
///
/// 「看谁的清单」由一级页「今天吃什么」带进来的 [initialAudience] 决定，这一页不渲染
/// 宠物卡、也没有「换宠物」弹层——用户要换宠物，回一级页换。
///
/// ## 数据从哪来
///
/// 走包内**离线知识库** [petFoodSafetyCatalog]（服务端网关没有对应接口，见该表注释）：
/// 进页即有内容，没有 loading / 失败 / 重试态——这类「无网络依赖的静态清单」不该
/// 假装有异步状态（§38 管的是真异步，不是本地常量表）。
///
/// ## 状态归属
///
/// * **受众**（看谁的清单）、**搜索词**、**筛选档**都是这一页的瞬时 UI 状态，留在
///   `State` 里（§24 允许）；账号下的宠物清单来自共享的 [homePetsProvider]（§16），
///   本页不另存一份。
/// * 受众初值：入口带进来的 [initialPet]（首页当前展示的那只，最权威）→ 其次账号下
///   第一只 → 最后回落**物种通用清单**（没有宠物时这一页仍然可用）。
///
/// ## 为什么不传整个宠物对象
///
/// 只接 [initialPet] 一个可选入参：`petId` 用来在共享清单里对上号，对不上号
/// （分享来的宠物 / 快照还没到）时直接用这一份档案本身，清单照样能看。
class PetFoodSafetyPage extends ConsumerStatefulWidget {
  const PetFoodSafetyPage({this.initialPet, this.initialAudience, super.key});

  /// 入口页当前展示的宠物；为空时按账号清单第一只 / 物种通用清单兜底。
  final HomePet? initialPet;

  /// 从「今天吃什么」页进来时带上的受众（可能是账号宠物，也可能是品种档）：
  /// 保证那页切换到谁，这一页看的就是谁。
  final PetFoodAudience? initialAudience;

  @override
  ConsumerState<PetFoodSafetyPage> createState() => _PetFoodSafetyPageState();
}

class _PetFoodSafetyPageState extends ConsumerState<PetFoodSafetyPage> {
  /// 「正在识别…」在拍摄页里的**最短停留时长**。
  ///
  /// 用户口径 2026-10-20：「点击确认识别你要再当前页面里转圈呀，转几圈进入下一页面」——
  /// 拍摄页那枚 `CircularProgressIndicator` 完整转一圈约 1.33s，取 1.5s 读作「转了一圈多」；
  /// 再长会让付费识别显得拖沓。真实请求（百炼智能体）通常比这慢，本值只在请求**快于**
  /// 1.5s 时补足，识别时间不额外叠加。

  /// 顶部悬浮置顶区的高度：
  ///
  /// 上留白 s4 + 搜索框 + （非搜索态）间隔 s3 + 三档切换条 + 下留白 s5。
  ///
  /// 列表顶部按它让位；搜索态下切换条收起（搜索结果跨三档，档位不再参与过滤），
  /// 高度同步变小，列表第一行仍紧贴搜索框下方。
  static double _topBarHeight({required bool searching}) =>
      PetSpacing.s4 +
      PetSearchField.largeHeight +
      (searching ? 0 : PetSpacing.s3 + PetSizes.controlLarge) +
      PetSpacing.s5;

  /// 清单的滚动控制器：切档 / 切宠物后要把清单拉回顶部（见 [_backToTop]）。
  final ScrollController _scroll = ScrollController();

  /// 食物搜索框：搜索**跨三档**（用户口径 2026-10-16：「搜索后下面的内容就变了，只展示
  /// 搜索到的食物列表」——搜东西时不受当前停在哪一档限制）。
  final TextEditingController _search = TextEditingController();

  /// 当前展示的结论档（= 三档切换按钮里选中的那一档）；页面开在「能吃」。
  ///
  /// 不再有"全部"这一档：用户口径 2026-10-16——一次只看一类，下面只展示这一档的条目。
  PetFoodVerdict _filter = PetFoodVerdict.safe;

  /// 已经预解码过的食物图 id（同一张不重复预取）。
  final Set<String> _precachedFoodIds = <String>{};

  /// 预解码当前清单前几张实拍图。
  ///
  /// 2026-10-27 用户口径：「进入能不能吃页面…闪一个东西」——食物卡图区底色是浅珊瑚
  /// （`PetColors.peach`），实拍图首次解码前会先露一下那块底色，看着像闪了一下。
  /// 进页 / 切档后先把首屏这几张塞进图片缓存，配合卡片的淡入，基本不会再看到底色。
  void _precacheTiles(List<PetFoodItem> tiles) {
    final targets = tiles.take(12).toList(growable: false);
    if (targets.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final item in targets) {
        if (_precachedFoodIds.add(item.id)) {
          unawaited(_precacheFoodImage(item.id));
        }
      }
    });
  }

  Future<void> _precacheFoodImage(String id) async {
    try {
      await precacheImage(AssetImage(PetAssets.petFoodImage(id)), context);
    } on Object {
      // 缺图 / 解码失败：卡片自己有 errorBuilder 兜底，这里静默。
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  /// 切档 / 切宠物后把清单拉回顶部。
  ///
  /// 不拉的话会停在上一次的滚动偏移上：各档条目数不同（「能吃」三十多条、「不能吃」
  /// 十几条），从长的一档切到短的那一档，用户看到的就是半空的一页。
  void _backToTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// 账号下的宠物（共享清单，本页不另存一份）。
  ///
  /// 收成静态方法而不是 getter：`build` 要 `watch`、事件回调要 `read`，两处都不能用
  /// 同一份 `ref.watch`（§19：事件回调里不 watch）。
  static List<PetFoodAudience> _audiencesOf(List<HomePet> pets) {
    return pets.map(PetFoodAudience.fromHomePet).toList(growable: false);
  }

  /// 当前受众：**一级页带进来的那只优先**（用户口径 2026-10-21：这一页不再做宠物切换），
  /// 其次 [initialPet]，再其次账号清单第一只，最后物种通用档兜底。
  PetFoodAudience _resolveAudience(List<PetFoodAudience> pets) {
    // 从「今天吃什么」带过来的受众优先：那页可能停在品种档（不在账号清单里）。
    final seeded = widget.initialAudience;
    if (seeded != null) {
      for (final pet in pets) {
        if (pet.id == seeded.id) return pet;
      }
      return seeded;
    }
    final initial = widget.initialPet;
    if (initial != null) {
      for (final pet in pets) {
        if (pet.id == initial.petId) return pet;
      }
      // 首页那只不在账号清单里（分享宠物 / 快照未到）：就用它自己这份档案。
      return PetFoodAudience.fromHomePet(initial);
    }
    if (pets.isNotEmpty) return pets.first;
    return const PetFoodAudience.generic(species: HomePetSpecies.dog);
  }

  /// 浏览态里某一档的全部条目（按当前受众物种判定）。
  List<PetFoodItem> _itemsFor(
    PetFoodAudience audience,
    PetFoodVerdict verdict,
    Map<String, int> usage,
  ) {
    final items = petFoodSafetyCatalog
        .where((item) => audience.verdictOf(item) == verdict)
        .toList();
    // 排序（用户口径 2026-10-22）：
    // 1. 本机点开过的排前面，按次数从高到低；
    // 2. 次数相同 / 没点过的，按默认热度表（苹果、香蕉、鸡肉…这些常查的在前）；
    // 3. 热度表外的按知识库目录顺序（用原始下标做末位关键字，避免非稳定排序打乱）。
    //
    // 三档（能吃 / 注意 / 不能吃）共用同一套规则。
    final indexed = items.indexed.toList();
    indexed.sort((a, b) {
      final byUsage = (usage[b.$2.id] ?? 0).compareTo(usage[a.$2.id] ?? 0);
      if (byUsage != 0) return byUsage;
      final rankA =
          petFoodPopularityRanks[a.$2.id] ?? petFoodPopularityFallbackRank;
      final rankB =
          petFoodPopularityRanks[b.$2.id] ?? petFoodPopularityFallbackRank;
      if (rankA != rankB) return rankA.compareTo(rankB);
      return a.$1.compareTo(b.$1);
    });
    return <PetFoodItem>[for (final entry in indexed) entry.$2];
  }

  /// 搜索命中的食物条目：**跨三档**（搜东西是「我要找这一条」，不受当前档位限制）。
  ///
  /// 匹配口径走知识库自己的模糊匹配（[PetFoodItem.matches]：中文名 / 英文名 / 别名，
  /// 含「整串包含」与「全字包含」两层），页面不另写一套。
  List<PetFoodItem> _searchItems(String query) {
    return petFoodSafetyCatalog
        .where((item) => item.matches(query))
        .toList(growable: false);
  }

  /// 点某张食物卡：进那条食物的详情页。
  ///
  /// 把**当前档位可见的全部条目**与点中那条的下标一起带过去：详情页顶部是横向轮播，
  /// 能左右滑着一条条翻（用户口径 2026-10-16，参考图两侧露着邻卡的边）。走全 App 统一的
  /// 二级页转场 [petSlideRoute]，返回一律 `pop`（§35）。
  ///
  /// 搜索框有焦点时（键盘正弹着）进详情前先收起，返回后也**不把键盘再拉起来**
  /// （用户口径 2026-10-22：「搜索后，点击食物查看详情，再返回，不要拉起键盘」）。
  ///
  /// 只 `unfocus()` 还不够：Navigator 在 push 时记住这一层的焦点、pop 时再还回来，
  /// 返回瞬间输入法会被重新唤起（用户口径 2026-10-22：「现在没拉起了，但是还是会看到
  /// 键盘」）。所以在两处都额外直接让输入法收起：
  /// * push 前：清焦点 + `TextInput.hide`，进详情时这一层不带输入法；
  /// * pop 回来后：先同步清一次（并 `TextInput.hide`），再等一帧清一次——路由恢复焦点
  ///   在 pop 完成时发生，晚一帧那次兜住它。
  Future<void> _openDetail(
    List<PetFoodItem> items,
    int index,
    PetFoodAudience audience,
  ) async {
    _dismissKeyboard();
    await Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => PetFoodDetailPage(
          items: items,
          initialIndex: index,
          audience: audience,
        ),
      ),
    );
    if (!mounted) return;
    _dismissKeyboard();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _dismissKeyboard();
    });
  }

  /// 收起键盘：清焦点 + 直接让输入法收起。
  ///
  /// `TextInput.hide` 是补在 `unfocus()` 之后的第二道：有些机型在焦点被路由还回来时
  /// 键盘已经开始上滑，只清焦点压不住，必须显式 hide 一次。
  void _dismissKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.hide'));
  }

  /// 拍照识别：拍一张 → 在拍摄页确认 → 弹消耗确认 → 识别 → 结果页。
  ///
  /// 流程本体在 `pet_food_scan_flow.dart`（营养搭配页「拍照查食物」入口共用同一份）；
  /// 这里只额外处理本页搜索框的键盘：进拍摄页前 / 返回后各收一次，避免返回时键盘
  /// 跟着路由还原弹回来（用户口径 2026-10-22）。
  Future<void> _openScan() async {
    _dismissKeyboard();
    final messages = PetFoodMessageCatalog(ref.read(appLanguageProvider));
    final audience = _resolveAudience(_audiencesOf(ref.read(homePetsProvider)));
    await openPetFoodScanFlow(
      context,
      ref,
      audience: audience,
      messages: messages,
      homePets: ref.read(homePetsProvider),
      entryPet: widget.initialPet,
    );
    if (!mounted) return;
    _dismissKeyboard();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _dismissKeyboard();
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = PetFoodMessageCatalog(ref.watch(appLanguageProvider));
    final homeMessages = ref.watch(homeMessagesProvider);
    final pets = _audiencesOf(ref.watch(homePetsProvider));
    final audience = _resolveAudience(pets);
    // 用户口径 2026-10-21：「不需要顶部的搜索框了」——这一页只剩三档清单，没有搜索态。
    // 用户口径 2026-10-22：「需要在顶部增加食物的搜索框」——搜索**跨三档**（搜东西不受
    // 当前档位限制）；搜索态下档位切换条收起，清空搜索词回到原来的档位清单。
    final query = _search.text.trim();
    final searching = query.isNotEmpty;
    final usage = ref.watch(petFoodUsageProvider);
    final tiles = searching
        ? _searchItems(query)
        : _itemsFor(audience, _filter, usage);
    // 首屏实拍图预解码（去重，只在 postFrame 里做，不阻塞这一帧的布局）。
    _precacheTiles(tiles);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    // 键盘高度：页面**不随键盘压缩**（见下面的 `resizeToAvoidBottomInset: false`），
    // 所以底部要自己把这段补出来，用户才滚得到最后一张卡。
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    return HomeDetailFrame(
      title: messages.pageTitle,
      messages: homeMessages,
      // 顶栏最右边加一枚**免责说明**（用户口径 2026-12-03：「能不能吃和品种百科页面标题的最
      // 右边都要加一个免责说明」）：**点它进独立页**（用户口径 2026-10-19：「都是点击进入一个
      // 单独的页面，就跟协议一样」；改前是弹确认弹窗）。原先那条免责放在页面最底部（要滚到底才
      // 看得到），同一轮用户要求「删除能不能吃最下面的免责说明」，入口因此整体搬到顶栏。
      // `centerTitleInHeader` 随之打开：尾部多了一枚按钮之后，标题仍要对齐整条头部的中线。
      trailing: AppDisclaimerButton(
        title: messages.disclaimerTitle,
        message: messages.disclaimerCopy,
        messages: homeMessages,
      ),
      centerTitleInHeader: true,
      trailingWidth: AppDisclaimerButton.width,
      // 不压缩 body：页面底是铺满的固定背景图，压缩它会让背景跟着变矮、重新裁切。
      resizeToAvoidBottomInset: false,
      // 顶栏＝默认标题栏 + 返回键；正文从悬浮置顶区（搜索框 + 三档切换）下面开始。
      child: LayoutBuilder(
        builder: (context, constraints) {
          // 悬浮条要在内容滑到顶部时**用页面背景把它盖住**：先记住正文尺寸，下面裁一片
          // 与整页背景同尺寸、顶部对齐的背景副本。
          final bodySize = constraints.biggest;
          return Stack(
            fit: StackFit.expand,
            children: [
              // 列表铺满整块正文：顶部先留出悬浮切换条的高度，滚到顶时第一行正好落在
              // 切换条下方；往上滑时内容从切换条下面穿过（被它挡住），读起来就是「悬浮置顶」。
              CustomScrollView(
                key: const ValueKey('pet-food-safety-scroll'),
                controller: _scroll,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  // 顶部让位：搜索框 + 切换条（搜索态下切换条收起，高度同步变小）。
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: _topBarHeight(searching: searching),
                    ),
                  ),
                  if (tiles.isNotEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        PetSizes.pageGutter,
                        0,
                        PetSizes.pageGutter,
                        0,
                      ),
                      sliver: SliverToBoxAdapter(
                        // 两列（用户口径 2026-10-16）：一屏左右各一张，不再一行一条通栏。
                        // 每格独立白卡（`framed` 默认 true）：切换已单独成卡，列表不再套大卡。
                        child: PetFoodTileGrid(
                          items: tiles,
                          messages: messages,
                          // 搜索结果跨三档混排：每张卡自己标出「能吃 / 注意 / 不能吃」
                          // （用户口径 2026-10-22）；档内浏览时结论已由档位表达，不标。
                          verdictOf: searching ? audience.verdictOf : null,
                          onSelect: (item) {
                            // 记一次本机使用次数：列表下次按它排序（见
                            // `_itemsFor`）。
                            ref
                                .read(petFoodUsageProvider.notifier)
                                .record(item.id);
                            // 收起键盘与「返回后不再拉起」都在 _openDetail 里处理。
                            unawaited(
                              _openDetail(tiles, tiles.indexOf(item), audience),
                            );
                          },
                        ),
                      ),
                    ),
                  if (tiles.isEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        PetSizes.pageGutter,
                        0,
                        PetSizes.pageGutter,
                        0,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: _PetFoodEmptyState(
                          messages: messages,
                          species: audience.species,
                          // 搜索无结果换一句更贴的说明（沿用旧版空态那组文案）；某一档为空时
                          // 仍用原来的档位文案。
                          title: searching ? messages.searchEmptyTitle : null,
                          hint: searching ? messages.searchEmptyCopy : null,
                          // 搜索不到时补一个「拍照识别食物」入口（用户口径 2026-10-22）。
                          onScan: searching
                              ? () => unawaited(_openScan())
                              : null,
                          // 搜索无结果时不再列「最常见的禁忌」（用户口径 2026-10-22）。
                          showSuggestions: !searching,
                          // 搜索空态整块居中（用户口径 2026-10-22）。
                          centered: searching,
                          onOpen: (item) {
                            final items = _itemsFor(
                              audience,
                              audience.verdictOf(item),
                              usage,
                            );
                            unawaited(
                              _openDetail(items, items.indexOf(item), audience),
                            );
                          },
                        ),
                      ),
                    ),
                  // 列表末尾的留白：**接替原来那条免责说明的位置**（免责已搬到顶栏，用户口径
                  // 2026-12-03）。安全区 + 键盘高度必须留着——这一页 `resizeToAvoidBottomInset: false`
                  // （背景图不跟着压缩），键盘弹起时的高度得由滚动区自己补出来，否则最后一张卡会被
                  // 键盘挡住、滚不到底。底部那条吸底拍照入口已按用户口径 2026-10-23 删除，不再让高度。
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: safeBottom + keyboardInset + PetSpacing.s6,
                    ),
                  ),
                ],
              ),
              // 顶部**悬浮置顶**：搜索框 + 三档切换（用户口径 2026-10-22：「上滑时，顶部的
              // 切换模块应该是悬浮置顶」）。铺在列表上方，内容从它下面滚过；切档后仍把列表
              // 拉回顶部（[_backToTop]）。
              //
              // 这一层用**页面背景本身**盖住滚过去的内容（用户口径 2026-10-22：「上滑时会被
              // 页面背景盖着那种」）：裁一片与整页背景同尺寸、顶部对齐的副本，内容滑到顶部就
              // 隐进背景里；不是纯色块，也不会出现「浅色卡片」。
              //
              // 搜索态下切换条收起（搜索结果跨三档，档位不参与过滤），只留搜索框。
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SizedBox(
                  height: _topBarHeight(searching: searching),
                  child: ClipRect(
                    child: Stack(
                      children: [
                        Positioned(
                          top: 0,
                          left: 0,
                          width: bodySize.width,
                          height: bodySize.height,
                          child: const PetAppBackground(),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            PetSizes.pageGutter,
                            PetSpacing.s4,
                            PetSizes.pageGutter,
                            0,
                          ),
                          child: Column(
                            children: [
                              _searchField(messages),
                              if (!searching) ...[
                                const SizedBox(height: PetSpacing.s3),
                                PetFoodVerdictSwitcher(
                                  selected: _filter,
                                  messages: messages,
                                  species: audience.species,
                                  onSelected: (verdict) {
                                    setState(() => _filter = verdict);
                                    _backToTop();
                                  },
                                ),
                              ],
                              // 底部那截留白（s5）：切换条 / 搜索框与第一行食物卡之间。
                              const Spacer(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// 顶部那只搜索框（控件见 [PetSearchField]），左右与列表同一档 gutter。
  Widget _searchField(PetFoodMessageCatalog messages) {
    return PetSearchField(
      fieldKey: const ValueKey('pet-food-search'),
      clearKey: const ValueKey('pet-food-search-clear'),
      controller: _search,
      hintText: messages.searchHint,
      clearSemanticLabel: messages.searchClearSemantic,
      height: PetSearchField.largeHeight,
      onChanged: (_) {
        // 每次输入都回到清单顶部：结果集变了，停在旧偏移会看到"半空"的一页。
        setState(() {});
        _backToTop();
      },
    );
  }
}

/// 搜索一条都没命中时的空态：一句解释 + 一排「最常见的禁忌」直达词。
///
/// 空态不留死路（与品种选择页的空态同一口径）：把当前物种下最该先知道的几条
/// [PetFoodVerdict.danger] 摆出来，点一下就等于替用户填好搜索词（并清掉筛选）。
class _PetFoodEmptyState extends StatelessWidget {
  const _PetFoodEmptyState({
    required this.messages,
    required this.species,
    required this.onOpen,
    this.onScan,
    this.title,
    this.hint,
    this.showSuggestions = true,
    this.centered = false,
  });

  final PetFoodMessageCatalog messages;
  final HomePetSpecies species;

  /// 标题覆盖：搜索无结果时传「没找到「xx」」；为空时用档位的空态标题。
  final String? title;

  /// 说明覆盖：搜索无结果时传搜索建议；为空时用档位的空态说明。
  final String? hint;

  /// 点一条「最常见的禁忌」：直接进那条食物的详情页。
  final ValueChanged<PetFoodItem> onOpen;

  /// 搜索无结果时给出的拍照识别入口；为空 = 不显示（档位为空的普通空态）。
  final VoidCallback? onScan;

  /// 是否显示「最常见的禁忌」那一组 chips。
  ///
  /// 搜索无结果时传 false（用户口径 2026-10-22：「不要下面的最常见的禁忌那个模块呀」）：
  /// 这一档的空态仍保留这组推荐。
  final bool showSuggestions;

  /// 整体居中（搜索无结果时用）：标题、说明、按钮都居中（用户口径 2026-10-22：
  /// 「没查到的提示在居中，然后下面就是直接对着食物拍照，帮你看能不能吃的提示文案居中」）。
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final suggestions = showSuggestions
        ? petFoodCommonDangers(species)
        : const <PetFoodItem>[];
    return Container(
      key: const ValueKey('pet-food-empty'),
      // 搜索空态只留文案（用户口径 2026-10-22：「不要有白色的背景卡片，只要文案」）；
      // 档位空态仍是一张白卡（那组推荐 chips 需要承载）。
      padding: centered
          ? const EdgeInsets.symmetric(vertical: PetSpacing.s4)
          : const EdgeInsets.all(PetSpacing.s4),
      decoration: centered
          ? null
          : BoxDecoration(
              color: PetColors.surface,
              borderRadius: BorderRadius.circular(PetRadius.cardLarge),
              border: Border.all(color: PetColors.surfaceBorder),
              boxShadow: PetShadows.sm,
            ),
      child: Column(
        crossAxisAlignment: centered
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Text(
            title ?? messages.verdictEmptyTitle,
            textAlign: centered ? TextAlign.center : TextAlign.start,
            textScaler: PetType.fixedTextScaler,
            style: TextStyle(
              color: PetColors.text,
              fontSize: centered ? PetType.section : PetType.label,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
              fontFamily: PetFonts.sans,
            ),
          ),
          const SizedBox(height: PetSpacing.s1),
          Text(
            hint ?? messages.verdictEmptyHint,
            textAlign: centered ? TextAlign.center : TextAlign.start,
            textScaler: PetType.fixedTextScaler,
            style: TextStyle(
              color: PetColors.textSecondary,
              fontSize: centered ? PetType.label : PetType.caption,
              height: PetTextHeight.body,
              fontFamily: PetFonts.sans,
            ),
          ),
          if (onScan != null) ...[
            const SizedBox(height: PetSpacing.s3),
            Align(
              alignment: centered ? Alignment.center : Alignment.centerLeft,
              child: PetFlatButton(
                key: const ValueKey('pet-food-empty-scan'),
                // 与底部那条逐字同款（用户口径 2026-10-22：「下面的按钮文案不是
                // 拍照识别食物吧」——底部写的是「拍照看能不能吃」）。
                label: messages.scanEntryTitle,
                onTap: onScan!,
                // 与页面底部那条「拍照识别」同一个主行动材质（用户口径 2026-10-22：
                // 「拍照识别的按钮应该跟能不能吃底部的一样呀」）。
                tone: centered
                    ? PetFlatButtonTone.primary
                    : PetFlatButtonTone.soft,
                height: centered ? PetFlatButtons.heightLarge : 38,
                // 字号 / 图标与底部那条逐项对齐：52dp 胶囊、16dp w900 白字、
                // 22dp 白色相机（同用 `ComicIcon` 的图标字体封装）。
                fontSize: centered ? PetType.body : PetType.caption,
                fontWeight: PetTextWeight.heavy,
                icon: centered
                    ? const ComicIcon(
                        LucideIcons.camera,
                        size: 22,
                        color: PetFlatButtons.primaryInk,
                      )
                    : const Icon(
                        LucideIcons.camera,
                        size: 16,
                        color: PetColors.coralDeep,
                      ),
              ),
            ),
          ],
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: PetSpacing.s3),
            Text(
              messages.searchEmptySuggestions,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.textTertiary,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.bold,
                fontFamily: PetFonts.sans,
              ),
            ),
            const SizedBox(height: PetSpacing.s2),
            Wrap(
              spacing: PetSpacing.s2,
              runSpacing: PetSpacing.s2,
              children: [
                for (final item in suggestions)
                  _SuggestionChip(
                    label: item.displayName(messages.language),
                    onTap: () => onOpen(item),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      key: ValueKey<String>('pet-food-suggestion-$label'),
      onTap: onTap,
      borderRadius: PetRadius.round,
      semanticLabel: label,
      feedback: PetPressFeedback.subtle,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: PetColors.dangerSoft,
          borderRadius: BorderRadius.circular(PetRadius.round),
        ),
        child: Text(
          label,
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: PetColors.danger,
            fontSize: PetTextSize.caption,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.bold,
            fontFamily: PetFonts.sans,
          ),
        ),
      ),
    );
  }
}

/// 页脚免责说明：这一页给的是通用参考，不能替代兽医诊断。
