import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../pet_food/pet_food_messages.dart';
import '../pet_food/pet_food_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/comic_icon.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/pet_food_safety_widgets.dart';

import '../theme/pet_typography.dart';

/// 食物**详情页**：从「能不能吃」列表点某张卡进来。
///
/// ## 版式（照用户给的参考图）
///
/// 顶栏是**当前食物的结论**（能吃 / 注意 / 不能吃，随左右滑动切换），页面自上而下两块：
///
/// 1. **横向轮播的大卡**——左右露出相邻食物的卡边，可以左右滑着一条条翻。每张卡是
///    「**整张纯白** + 1:1 的食物图 + 食物名（居中）」；
/// 2. **一整段说明卡**——「为什么」与「怎么喂」接成一段（危险档再追一句误食怎么办）。
///
/// 说明卡原先卡底还有一条细分隔线 + 两枚反馈按钮（没啥用 / 有帮助），用户口径 2026-12-03
/// 要求「删除下面的没啥用和有帮助两个按钮以及上面的一条横线」——现在整张卡就只有正文，
/// 随之删掉了反馈状态（`_helpful`）、回调（`_rate`）与那枚 `_FeedbackButton`。
///
/// ## 大卡的三轮调整（都在 2026-10-16）
///
/// 1. 初版是「浅珊瑚底 + 分类图形 + 结论胶囊」；
/// 2. 照参考图改成「**彩色渐变描边** + 1:1 图 + 名字 + 两档结论（喵星人 / 汪星人）」；
/// 3. 用户当轮再改：「删除顶部卡片的一圈描边」「整个卡片都是白色」（暖白底 `#FFFDF9` 配页面
///    暖色底，真机上读起来"名称那块有点黄"）「删除喵星人能吃喝汪星人能吃模块」——于是描边、
///    暖白底与那行结论全部去掉，卡片只剩纯白 + 图 + 名字。
///
/// ## 为什么做成轮播
///
/// 参考图两侧露着邻卡的边，而用户在这个页面本来就常常"看完一条再看下一条"；做成轮播后
/// 不必退回列表再点一次。翻页时下面那段说明跟着当前这一条换。
///
/// ## 数据与状态
///
/// 条目由列表页传进来（[items] + [initialIndex]），受众 [audience] 决定结论与说明口径。
/// 页面会把条目再收敛一次：**只保留与起始条目同一结论的那一档**（见 `initState`），
/// 所以左右滑动不会跨到「能吃 / 注意 / 不能吃」的另一档，顶栏标题也不会跟着跳。
class PetFoodDetailPage extends ConsumerStatefulWidget {
  const PetFoodDetailPage({
    required this.items,
    required this.initialIndex,
    required this.audience,
    super.key,
  });

  /// 可以左右翻看的条目（列表当前档位的可见条目，顺序与列表一致）。
  final List<PetFoodItem> items;

  /// 进来时停在列表里被点的那一条。
  final int initialIndex;

  /// 看谁的清单：两档结论里哪一档是"它"。
  final PetFoodAudience audience;

  @override
  ConsumerState<PetFoodDetailPage> createState() => _PetFoodDetailPageState();
}

class _PetFoodDetailPageState extends ConsumerState<PetFoodDetailPage> {
  /// 相邻卡露出的比例（参考图里两侧各露出一点边）。
  static const double _viewportFraction = 0.86;

  /// 大卡高度里留给文字的预算：食物名那一行 + 上下内边距。
  ///
  /// 实测：名称 22dp × 行高 1.25 × 固定字号缩放 [PetType.fixedScale]（1.04）≈ **28.6dp**，
  /// 再加名称下方 [PetSpacing.s4]（16）= **44.6dp**。原先写 44 正好差 0.6dp，
  /// 卡里的 `Column` 因此每张都报一次 `BOTTOM OVERFLOWED BY 0.6 PIXELS`（用户反馈：
  /// 「食物详情页的食物名称那里，显示错误」——就是那条黄黑溢出条）。取 48，留 3.4dp 余量，
  /// 字体回退换字面时也不会再顶出来。
  static const double _cardTextBudget = 48;

  late final PageController _pages;

  late final List<PetFoodItem> _items;

  int _index = 0;

  @override
  void initState() {
    super.initState();
    // 只保留与起始条目**同一结论**的条目：用户口径 2026-10-21（逐字）「左右滑动应该不会动，
    // 因为注意点击到详情，里面左右滑动只有注意的」——从「注意」点进来，左右滑也只能是
    // 「注意」档；即使调用方传的是跨档列表（如搜索结果），也不跨档。
    final target = widget.audience.verdictOf(widget.items[widget.initialIndex]);
    _items = widget.items
        .where((item) => widget.audience.verdictOf(item) == target)
        .toList(growable: false);
    _index = _items.indexOf(widget.items[widget.initialIndex]);
    _pages = PageController(
      viewportFraction: _viewportFraction,
      initialPage: _index,
    );
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final messages = PetFoodMessageCatalog(ref.watch(appLanguageProvider));
    final homeMessages = ref.watch(homeMessagesProvider);
    final item = _items[_index];
    // 当前这一条对当前宠物的结论：顶栏标题直接读它（用户口径 2026-10-21：
    // 「详情页标题就是能吃呀，如果左右滑动到其他的，就对应显示注意、不能吃」）。
    final verdict = widget.audience.verdictOf(item);
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return HomeDetailFrame(
      // 顶栏标题 = 当前食物的结论（能吃 / 注意 / 不能吃），翻页时跟着 _index 换。
      // 改前这里是栏目名「能不能吃」：标题与内容各说一件事，翻到「不能吃」的食物时
      // 顶栏还写着「能不能吃」，读起来像没给结论。
      title: messages.verdictLabel(verdict),
      messages: homeMessages,
      child: ListView(
        key: const ValueKey('pet-food-detail-scroll'),
        padding: EdgeInsets.fromLTRB(
          0,
          PetSpacing.s4,
          0,
          safeBottom + PetSpacing.s6,
        ),
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              // 卡宽 = 视口 × 轮播比例 − 页内左右留白（相邻卡之间那点缝）。
              final cardWidth =
                  constraints.maxWidth * _viewportFraction - PetSpacing.s2 - 2;
              return SizedBox(
                height: cardWidth + _cardTextBudget,
                child: PageView.builder(
                  controller: _pages,
                  itemCount: _items.length,
                  // 翻页即换内容：下面那段说明跟着当前这一条走。
                  onPageChanged: (index) => setState(() => _index = index),
                  itemBuilder: (context, index) =>
                      _FoodHeroCard(item: _items[index], messages: messages),
                ),
              );
            },
          ),
          const SizedBox(height: PetSpacing.s5),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PetSizes.pageGutter,
            ),
            child: PetFoodNoteCard(item: item, messages: messages),
          ),
          // 用户口径 2026-10-21：「删除能不能吃的食物详情页下面的你的宠物的整个模块」——
          // 说明卡之后不再列「我家宠物能不能吃」，详情页到底。
        ],
      ),
    );
  }
}

/// 轮播里的一张卡：**整张纯白**，里面是 1:1 的食物图与居中的食物名。
///
/// 用户口径 2026-10-16（当轮调整，三条一起）：
///
/// * **去掉那一圈彩色渐变描边**（原文「删除顶部卡片的一圈描边」）；
/// * **整卡纯白**：不再用暖白底（`PetColors.surface` 是 `#FFFDF9`，配上页面那条暖色底，
///   真机上读起来是「名称那块有点黄」），改用 [Colors.white]（工程里搜索框、图位等也是它）；
/// * **删掉「喵星人 / 汪星人」那行结论**：这一档是什么结论由列表所在的那一档（能吃 /
///   需谨慎 / 不能吃）表达，卡上不再重复一遍。
class _FoodHeroCard extends StatelessWidget {
  const _FoodHeroCard({required this.item, required this.messages});

  final PetFoodItem item;
  final PetFoodMessageCatalog messages;

  /// 1:1 图位里那枚图形的大小（工程没有实拍素材，用大号分类图形撑起这一格）。
  static const double _glyphSize = 92;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s1 + 1),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: PetColors.surface,
          borderRadius: BorderRadius.circular(PetRadius.cardLarge),
          // 纯白卡压在暖白的页面底上，边界本来就不明显；留一层最淡的落影把它托起来，
          // 不额外加描边（描边正是这一轮要去掉的那圈）。
          boxShadow: PetShadows.xs,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(PetSpacing.s3),
              child: AspectRatio(aspectRatio: 1, child: _imageBox()),
            ),
            Text(
              item.displayName(messages.language),
              textAlign: TextAlign.center,
              textScaler: PetType.fixedTextScaler,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.pageTitle,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
                fontFamily: PetFonts.sans,
              ),
            ),
            const SizedBox(height: PetSpacing.s4),
          ],
        ),
      ),
    );
  }

  /// 1:1 的图位：**实拍图优先**（2026-10-19 入包的 97 张 640×640 WebP，命名即食物 id）。
  ///
  /// 白底只作兜底：图片铺满时看不见；没有专属图或加载失败时，用 `errorBuilder` 回落成原来的
  /// 食物大类图标（与列表卡同一套回退口径）。
  Widget _imageBox() {
    // 图位在卡片的 `Padding` 之内（不贴卡边），所以卡自身的圆角裁不到它——这里给图片自己
    // 收一圈圆角（用户口径 2026-10-19：「然后里面的详情页也没有」）。圆角档与清单卡图区
    // 同一份（[PetRadius.control]），两处读起来是一套。
    return ClipRRect(
      borderRadius: BorderRadius.circular(PetRadius.control),
      child: ColoredBox(
        color: PetColors.onCoral,
        child: Image.asset(
          PetAssets.petFoodImage(item.id),
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          errorBuilder: (context, error, stackTrace) => Center(
            child: ComicIcon(
              petFoodCategoryIcon(item.category),
              size: _glyphSize,
              color: PetColors.coralDeep,
            ),
          ),
        ),
      ),
    );
  }
}
