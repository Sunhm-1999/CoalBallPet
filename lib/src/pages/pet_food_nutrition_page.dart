import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../data/pet_breed_catalog.dart';
import '../data/pet_food_safety_catalog.dart';
import '../home/home_models.dart';
import '../pet_food/pet_food_daily_plan.dart';
import '../pet_food/pet_food_messages.dart';
import '../pet_food/pet_food_models.dart';
import '../pet_food/pet_food_shop_catalog.dart';
import '../pet_food/pet_food_week_nutrition.dart';
import 'pet_food_detail_page.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_solid_action_face.dart';
import '../widgets/comic_icon.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/pet_hint_bubble.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/pet_food_safety_widgets.dart';

import '../theme/pet_typography.dart';

/// 「7日营养餐」页的**营养说明独立页**。
///
/// 用户口径 2026-10-21（逐字）：「营养说明还是变为一个跟能不能吃一样的按钮入口，放在
/// 能不能吃的右边，然后点击后到单独的页面，里面就是针对这个品种的所需要的营养的具体
/// 说明页面」。
///
/// 版式：顶部「毛小球形象 + 尖尾气泡（这个品种这周主要要注意什么）」→ 本周重点大标题 +
/// 三枚胶囊 → 营养元素标题条（横向滚动，标题即营养元素名称）+ 当前选中项的白色说明卡
/// （本周搭配天数 + 目的说明 + 本周实际来源），标题条与说明卡之间可点选 / 左右滑动切换。
/// 内容仍按 **当前品种 + 这一周实际排期**生成，不写通用长文。
///
/// 用户口径 2026-10-22：「营养说明页面删除顶部的宠物模块」——页首那排
/// 「品种头像 + 品种名 + 特征行」整块下线，进来直接从本周重点开始。
///
/// 内容口径（用户口径 2026-10-22）：「你的营养说明肯定是根据这个品种制定的一周的搭配
/// 的营养来的」——每一块都由 `petFoodWeekPlansFor` 为这只宠物生成的
/// **这一周实际搭配**推导：
/// * 重点胶囊 = 每个需求档在本周实际出现的天数；
/// * 蛋白轮换 = 本周搭配里实际用到的蛋白来源（含主食罐）；
/// * 主食打底 = 本周实际用到的主食罐；
/// * 气泡里的注意点 = 本周占比最高的需求档建议 + 实际天数（原来单列的「这个品种要注意」
///   一块已并入气泡，避免同一段文案出现两次）；
/// * 加餐 = 本周实际排到的补充品（营养膏 / 鱼油 / 洁齿骨…）与次数。
/// 不写固定套话。
///
/// 呈现口径（用户口径 2026-10-22）：「不要纯文字，要是图标加名称」——蛋白、主食、
/// 加餐三块都改成**图标 + 名称**的小条目（食物走实拍图，成品走分类 / 商品图形），
/// 加餐条目再跟一枚「×N」次数；文字只留标题与一句脚注。
///
/// 用户口径 2026-10-22：「去除营养说明下面的去看本周搭配和换一只宠物按钮」——页底
/// 这两个按钮整块去掉，内容读完即止，回上一页走顶栏返回；因此页内也不再需要换宠物
/// 与回传受众，页面是无状态只读页。
class PetFoodNutritionPage extends ConsumerWidget {
  const PetFoodNutritionPage({required this.audience, super.key});

  /// 进入时的受众（宠物 / 品种档 / 物种通用档）：这一页只说明当前这一只的品种营养。
  final PetFoodAudience audience;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = PetFoodMessageCatalog(ref.watch(appLanguageProvider));
    final homeMessages = ref.watch(homeMessagesProvider);
    // 与「能不能吃」页同一份体重口径：服务端档案填过就按真实体重算，没有才按品种参考体重。
    final petWeightKg = audience.weightKg;
    final week = petFoodWeekPlansFor(
      audience: audience,
      catalog: petFoodSafetyCatalog,
      weightKg: petWeightKg,
    );
    // 气泡点名的品种（用户口径 2026-10-22：「气泡里面的文案要有品种」）：账号宠物取
    // 落库品种（带毛色也认得出），品种档取目录展示名，物种通用档回落物种名。
    final breedLabel = _nutritionBreedLabel(audience, messages);
    final content = _NutritionContent.build(
      audience,
      messages,
      week,
      breedLabel,
    );
    final nutrientPlan = petFoodWeekNutrientsFor(
      week,
      isCat: audience.species == HomePetSpecies.cat,
    );
    // 每周参考量用与搭配份量**同一份体重**：服务端档案填过体重就是真实体重，没有才是品种
    // 成年参考体重（见 `pet_food_portion.dart`）。
    final referenceWeightKg = week.days.first.combo.referenceWeightKg;
    final isCat = audience.species == HomePetSpecies.cat;
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return HomeDetailFrame(
      title: messages.weekNutritionTitle,
      messages: homeMessages,
      child: ListView(
        key: const ValueKey('pet-food-nutrition-scroll'),
        // 2026-10-27 用户口径：「一周所需营养下面的切换还是不能滑到页面左右边缘」——
        // 内容列不再统一吃左右 gutter：左右边距改由各段自己补（[_nutritionGutter]），
        // 「一周所需营养」那条标题条则整宽铺开，viewport 从屏幕左缘到右缘，
        // 滑动时 chip 能贴到屏幕两边。
        padding: EdgeInsets.fromLTRB(
          0,
          PetSpacing.s4,
          0,
          safeBottom + PetSpacing.s6,
        ),
        children: [
          // 气泡里那句就是「这个品种这周主要要注意什么」（用户口径 2026-10-22）：
          // 与下面原「这个品种要注意」模块是同一段文案，所以那一块已删除（避免重复）。
          _nutritionGutter(
            _NutritionIntro(
              text: messages.weekNutritionNeedLine(
                content.breedLabel,
                content.focusLabels,
              ),
            ),
          ),
          // 体重依据文案已按用户口径 2026-10-23 删除：这一页不再显示
          // 「按体重 X kg 估算 / 按品种参考体重 X kg 估算」，克数照旧按体重计算。
          const SizedBox(height: PetSpacing.s4),
          // 用户口径 2026-10-22：「删除那三个护关节那三个」——原来那排三枚重点条目
          // （护关节 5 天 / 控体重 3 天 / 美毛 2 天）整排下线，只保留「一周所需营养」
          // 大标题，下面直接接营养元素标题条。重点档本身仍参与元素卡介绍文案的拼接。
          if (content.focusNeeds.isNotEmpty) ...[
            // 标题左边一枚图标（用户口径 2026-10-22：「本周重点左边要加图标」）→
            // 同日改为「一周所需营养」并把图标换成餐食那一枚。
            //
            // 2026-10-28 用户口径（附 `icon-bowl.png` / `icon-nutrition.png`）：
            // 「更换能不能吃的营养说明里面的一周所需营养和营养图谱的图标」——这里的
            // 内置餐食图标换成成品贴纸（一碗粮 + 爱心 + 爪印），与下一段「营养图谱」
            // 同一套素材口径：28dp、透明底、不再按珊瑚色染色。
            _nutritionGutter(
              Row(
                children: <Widget>[
                  Image.asset(
                    PetAssets.weekNutritionIcon,
                    width: 28,
                    height: 28,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                  const SizedBox(width: PetSpacing.s2),
                  Expanded(
                    child: Text(
                      messages.weekNutritionFocusTitle,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.pageTitle,
                        height: PetTextHeight.single,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          // 大标题与下面营养元素标题条之间保持原间距 s4（16）。
          if (content.focusNeeds.isNotEmpty)
            const SizedBox(height: PetSpacing.s4),
          // 用户口径 2026-10-22：「整个营养卡片改为左右滑动切换，标题就是营养元素名称，
          // 然后点击哪个，下面显示对应的白色卡片」——竖排的营养卡收成「标题条 + 单张卡」。
          _NutrientSwitcher(
            nutrients: nutrientPlan,
            messages: messages,
            weightKg: referenceWeightKg,
            isCat: isCat,
            // 本周重点里占比最高的那一档：元素卡把它**写进介绍文案里**（用户口径
            // 2026-10-22：「文案合并介绍呀，而不是前面有个本周重点：」）。
            focusNeed: content.focusNeeds.isEmpty
                ? null
                : content.focusNeeds.first,
            audience: audience,
          ),
          // 营养图谱（用户口径 2026-10-22：「再底下加一个营养图谱……各占用了多少，
          // 扇形圆的那种」）：标题与「一周所需营养」同款——左边一枚图标 + section 大标题，
          // 下面才是环图卡（用户口径 2026-10-22：「营养图谱是个标题呀，跟一周所需营养
          // 一样，左边也有图标」）。
          //
          // 2026-10-28：内置扇形图标换成成品贴纸（四色扇形 + 中心爪印），与上一段
          // 「一周所需营养」同尺寸 28dp、同一套透明底素材口径。
          const SizedBox(height: PetSpacing.s5),
          _nutritionGutter(
            Row(
              children: <Widget>[
                Image.asset(
                  PetAssets.nutritionChartIcon,
                  width: 28,
                  height: 28,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
                const SizedBox(width: PetSpacing.s2),
                Expanded(
                  child: Text(
                    messages.weekNutritionChartTitle,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.section,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: PetSpacing.s2),
          _nutritionGutter(
            _NutrientShareChart(
              nutrients: nutrientPlan,
              messages: messages,
              weightKg: referenceWeightKg,
              isCat: isCat,
            ),
          ),
          // 用户口径 2026-10-22：「删除底部的整个毛球营养推荐模块」——页底那块按营养
          // 种类分组的商品推荐整块下线，营养需求卡之后直接结束，底部留白交给 ListView。
          // 内容读完即止。
        ],
      ),
    );
  }
}

/// 营养说明页内容列的左右 gutter。
///
/// 2026-10-27 用户口径：「一周所需营养下面的切换还是不能滑到页面左右边缘」——页面
/// `ListView` 不再统一吃左右 20dp，这一段段各自补回原来的边距；只有「一周所需营养」
/// 那条标题条不加（要整宽铺开，横滑才能贴到屏幕两边）。
Widget _nutritionGutter(Widget child) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: PetSizes.pageGutter),
  child: child,
);

class _NutritionIntro extends StatelessWidget {
  const _NutritionIntro({required this.text});

  final String text;

  /// 毛小球形象的边长（用户口径 2026-10-22：「毛小球的形象放大一些」）。
  /// 设备扫码页那枚是 96、会员空态 122；这里配 3~5 行气泡，取 88。
  static const double _petSize = 88;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        // 毛小球**在气泡外面**（用户口径 2026-10-22：「毛小球不要在卡片里面哦」）：
        // 形象在左、气泡在右。形象用「帮助与反馈」那枚全 App 唯一的毛球
        // （`MaoqiuButlerOrb`，4s 一轮眨眼 + 项圈铃铛轻摆），不是宠物品种立绘。
        const MaoqiuButlerOrb(
          size: _petSize,
          animationKeyPrefix: 'pet-food-nutrition-orb',
        ),
        // 间距取 s3：气泡的尖尾向左伸出 10dp（见 tailLeft），留出 12dp 才不会压到形象。
        const SizedBox(width: PetSpacing.s3),
        // 右边那句说明装进登录页同款**尖尾气泡**（用户口径 2026-10-22：「右边要做成
        // 气泡样式，类似于登录、注册页面顶部那个」）。
        Expanded(
          child: PetHintBubble(
            padding: const EdgeInsets.symmetric(
              horizontal: PetSpacing.s3,
              vertical: PetSpacing.s2,
            ),
            radius: PetRadius.card,
            tailSize: const Size(18, 18),
            tailLeft: -10,
            child: Text(
              text,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetHintBubbleSpec.textColor,
                fontSize: PetTextSize.body,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 一条「图标 + 名称」条目（蛋白来源 / 主食 / 加餐共用）。
///
/// 一条「图标 + 名称」条目：营养需求行下面那排来源胶囊用。
final class _NutritionEntry {
  const _NutritionEntry({
    required this.label,
    this.imageId,
    this.productId,
    this.icon,
  });

  /// 展示名（「鸡」/「低脂主食罐」/「关节营养膏」）。
  final String label;

  /// 食物实拍图 id（`assets/pet_app/food/<id>.webp`）；为空时看 [productId]。
  final String? imageId;

  /// 纯货架成品的商品图 id（`assets/pet_food/products/<id>.webp`）。
  ///
  /// 营养膏、鱼油这类没有对应食材的成品用它；再没有才回落 [icon]。
  final String? productId;

  /// 没有实拍图时的分类 / 商品图形。
  final IconData? icon;

  /// 点开详情页时用来查知识库条目的 id（食物图 id / 商品 id / 展示名兜底）。
  String get detailId => imageId ?? productId ?? label;
}

/// 营养需求区：横向滚动的营养元素标题 + 当前选中项的白色说明卡。
///
/// 用户口径 2026-10-22：「整个营养卡片改为左右滑动切换，标题就是营养元素名称，然后
/// 点击哪个，下面显示对应的白色卡片」。
///
/// 原来是一整张竖排 6~7 行的白卡（每行 = 名称 + 本周搭配天数 + 目的 + 来源胶囊），
/// 现在收成「标题条 + 单张卡」：标题条横向滚动（7 个元素名称一屏放不下），点标题或
/// 左右滑动卡片切换，下面只显示当前这一项。信息一条没少，但一屏只看一个。
class _NutrientSwitcher extends StatefulWidget {
  const _NutrientSwitcher({
    required this.nutrients,
    required this.messages,
    required this.weightKg,
    required this.isCat,
    required this.focusNeed,
    required this.audience,
  });

  final List<PetFoodWeekNutrient> nutrients;
  final PetFoodMessageCatalog messages;

  /// 估算每周参考量用的参考体重（kg）与物种（猫多一项牛磺酸）。
  final double weightKg;
  final bool isCat;

  /// 本周重点（占比最高那一档的需求档 key），写进元素卡的介绍文案里。
  final String? focusNeed;

  /// 当前受众：来源胶囊点进详情页时按它给结论。
  final PetFoodAudience audience;

  @override
  State<_NutrientSwitcher> createState() => _NutrientSwitcherState();
}

class _NutrientSwitcherState extends State<_NutrientSwitcher> {
  /// 左右滑动切换的位移阈值（dp）与甩动速度阈值（px/s）。
  static const double _swipeDistance = 40;
  static const double _swipeVelocity = 260;

  /// 标题条两侧的可见留白：滚动定位时至少留出这么多，选中标题不会贴边被切。
  static const double _revealEdge = PetSpacing.s4;

  int _index = 0;

  /// 最近一次切换的方向（1 = 往后翻，-1 = 往前翻），只用来给卡片滑入定方向。
  int _direction = 1;

  /// 一次手势里累计的水平位移，松手时用它判断够不够切换。
  double _dragDx = 0;

  final ScrollController _tabScroll = ScrollController();

  /// 标题条的 viewport 与每个标题的定位 key（把选中项滚进可见区要用）。
  final GlobalKey _tabStripKey = GlobalKey();
  List<GlobalKey> _tabKeys = <GlobalKey>[];

  @override
  void initState() {
    super.initState();
    _resetTabKeys();
  }

  @override
  void dispose() {
    _tabScroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _NutrientSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 换宠物 / 换品种会重算这一周的营养列表：数量一变就重建定位 key，并把选中项
    // 收回第一项（旧索引可能越界）。
    if (oldWidget.nutrients.length != widget.nutrients.length) {
      _resetTabKeys();
      _index = 0;
      _direction = 1;
    }
  }

  void _resetTabKeys() {
    _tabKeys = <GlobalKey>[
      for (var index = 0; index < widget.nutrients.length; index++) GlobalKey(),
    ];
  }

  void _select(int index) {
    if (widget.nutrients.isEmpty) return;
    final next = index.clamp(0, widget.nutrients.length - 1);
    if (next == _index) return;
    setState(() {
      _direction = next > _index ? 1 : -1;
      _index = next;
    });
    _revealSelectedTab();
  }

  /// 让选中的标题留在标题条的可见区里（左右滑动切换时，选中项可能在屏外）。
  void _revealSelectedTab() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_tabScroll.hasClients) return;
      final stripBox = _tabStripKey.currentContext?.findRenderObject();
      final tabBox = _tabKeys[_index].currentContext?.findRenderObject();
      if (stripBox is! RenderBox || tabBox is! RenderBox) return;

      final viewportLeft = stripBox.localToGlobal(Offset.zero).dx;
      final viewportRight = viewportLeft + stripBox.size.width;
      final tabLeft = tabBox.localToGlobal(Offset.zero).dx;
      final tabRight = tabLeft + tabBox.size.width;

      final position = _tabScroll.position;
      var target = position.pixels;
      if (tabLeft < viewportLeft + _revealEdge) {
        target -= viewportLeft + _revealEdge - tabLeft;
      } else if (tabRight > viewportRight - _revealEdge) {
        target += tabRight - (viewportRight - _revealEdge);
      } else {
        return;
      }
      final clamped = target.clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if ((clamped - position.pixels).abs() < 0.5) return;
      unawaited(
        _tabScroll.animateTo(
          clamped,
          duration: PetMotion.fast,
          curve: Curves.easeOut,
        ),
      );
    });
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    _dragDx = 0;
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    _dragDx += details.delta.dx;
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    final dragged = _dragDx;
    final velocity = details.primaryVelocity ?? 0;
    _dragDx = 0;
    if (dragged < -_swipeDistance || velocity < -_swipeVelocity) {
      // 往左滑 ⇒ 看下一项（与翻页方向一致）。
      _select(_index + 1);
    } else if (dragged > _swipeDistance || velocity > _swipeVelocity) {
      _select(_index - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.nutrients.isEmpty) return const SizedBox.shrink();
    final current =
        widget.nutrients[_index.clamp(0, widget.nutrients.length - 1)];
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : PetMotion.normal;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // 标题条：只放营养元素名称，横向可滑（一屏放不下 6~7 个）。
        //
        // 2026-10-27 用户口径：「一周所需营养下面的切换还是不能滑到页面左右边缘」——
        // 这条列表现在**整宽铺开**（页面 ListView 已不带左右 gutter），首尾各垫一个
        // gutter 的透明占位：静止时首项离屏幕 20dp，滑动时它可以继续滚到屏幕左缘甚至
        // 被裁掉，右端同理，所以两端都能滑到页面边缘。
        SingleChildScrollView(
          key: _tabStripKey,
          controller: _tabScroll,
          scrollDirection: Axis.horizontal,
          // 2026-11-24 用户口径（逐字）：「一周所需营养的下面的切换按钮离下面的卡片
          // 那么远」——留给投影的 30dp 占位去掉：`Clip.none` 下投影本来就不会被裁，
          // 溢出的部分落在下面那张卡之前，不需要用留白顶开版式。
          clipBehavior: Clip.none,
          child: Row(
            children: <Widget>[
              const SizedBox(width: PetSizes.pageGutter),
              for (final (index, nutrient) in widget.nutrients.indexed) ...[
                if (index > 0) const SizedBox(width: PetSpacing.s2),
                _NutrientTab(
                  key: _tabKeys[index],
                  label: widget.messages.weekNutrientTitle(
                    nutrient.nutrient.name,
                  ),
                  selected: index == _index,
                  onTap: () => _select(index),
                ),
              ],
              const SizedBox(width: PetSizes.pageGutter),
            ],
          ),
        ),
        const SizedBox(height: PetSpacing.s3),
        // 卡片区：左右滑动手势切换（阈值 40dp 或 260px/s），切换时卡片从一侧轻轻
        // 滑入；高度交给 `AnimatedSize` 过渡，切到来源多的那一项也不会跳。
        //
        // 页面 ListView 不再带左右 gutter（见 [_nutritionGutter]），卡片自己补回 20dp。
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: PetSizes.pageGutter),
          child: AnimatedSize(
            duration: motion,
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: _onHorizontalDragStart,
              onHorizontalDragUpdate: _onHorizontalDragUpdate,
              onHorizontalDragEnd: _onHorizontalDragEnd,
              child: AnimatedSwitcher(
                duration: motion,
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                // 只按**当前这张卡**的高度参与布局（用户口径 2026-10-22：「切换蛋白质和
                // 能量，底部的卡片会下去再出现，不对」）。
                //
                // 默认的 layoutBuilder 是 `Stack`，过渡期间新旧两张卡同时在场，取两者
                // 的**最大高度**：切到来源少的那一项时，容器先被旧卡撑高（底部内容被推下去），
                // 旧卡消失后再缩回来——看起来就是「下去再出现」。这里直接只量当前卡，
                // 旧卡不参与布局；高度仍由外层 `AnimatedSize` 平滑过渡到新卡高度。
                layoutBuilder: (currentChild, previousChildren) =>
                    currentChild ?? const SizedBox.shrink(),
                transitionBuilder: (child, animation) {
                  final slide = Tween<Offset>(
                    begin: Offset(0.06 * _direction, 0),
                    end: Offset.zero,
                  );
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: animation.drive(slide),
                      child: child,
                    ),
                  );
                },
                child: _NutrientDetailCard(
                  key: ValueKey<int>(_index),
                  nutrient: current,
                  messages: widget.messages,
                  weightKg: widget.weightKg,
                  isCat: widget.isCat,
                  focusNeed: widget.focusNeed,
                  audience: widget.audience,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 营养元素标题（**胶囊**）：选中珊瑚实底白字，未选中白底浅描边。
///
/// 用户口径 2026-10-22 选定「方案 A（胶囊标题条）」：原来是一行文字 + 下方一枚短
/// 指示条，选中态偏弱、点击区也小；换成胶囊后与页面里其它胶囊同一套读法。
class _NutrientTab extends StatelessWidget {
  const _NutrientTab({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// 胶囊高度：与「本周重点」那三枚胶囊（约 34dp）同一档。
  /// 档位高度：36 → **40**（与分段控件 44 轨道的内腔同档）；选中片再叠 4dp 底座，
  /// 通过 `OverflowBox` 向下溢出，柔影与底座都落在标题条底部留白里。
  static const double _faceHeight = 40;

  /// 选中片的 3D 底座厚度（与 `PetSegmentTabs.taskCenterSkin` 的 `thumbDepth` 同值）。
  static const double _thumbDepth = 4;

  /// 档位盒高 = 主面 + 底座：选中片「主面 40 + 底座 4」整块占满，未选中胶囊 40 贴在
  /// 盒顶、下方留出底座位，两态的主面顶边与高度完全对齐。
  static const double _boxHeight = _faceHeight + _thumbDepth;

  @override
  Widget build(BuildContext context) {
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : PetMotion.fast;
    // 2026-10-28 用户口径（逐字）：「一周所需营养的下面的还没改3d」——这排营养元素
    // 标题条的**选中档**换成 3D 实体按键（共享面片，总高仍是 36：主面 33 + 底座 3）；
    // 未选中档仍是那张白底细描边的小胶囊（未选中的不该有厚度，否则整排都在"浮"）。
    return PetPressable(
      onTap: onTap,
      borderRadius: PetRadius.round,
      semanticLabel: label,
      // 选中片的柔影与底座画到档位盒下沿那 4dp，这层不能裁。
      clip: false,
      child: SizedBox(
        height: _boxHeight,
        child: selected
            // 2026-11-24 用户口径（逐字）：「怎么选中的不见了」——上一版套了
            // `OverflowBox`，而横向 `Row` 给子项的是**无限宽**约束，面片在里面被压成
            // 0 宽（整块看不见）。现在不溢出：档位盒就是 44（主面 40 + 底座 4），
            // 面片按 `PetSegmentTabs` 同一组参数绘制，宽度由文案决定。
            ? PetSolidActionFace(
                height: _boxHeight,
                radius: PetRadius.round,
                depth: _thumbDepth,
                // 2026-11-24 用户口径（逐字）：「现在这个阴影是通用的那个红色按钮的
                // 阴影吗」——不覆盖 `boxShadow`，直接走 `PetSolidActionFace` 的默认口径
                // （与全 App 红色主按钮同一档柔影），只把下方空间留够，不让它被裁。
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PetSpacing.s3,
                  ),
                  child: Center(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.onCoral,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.single,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ),
                ),
              )
            : Padding(
                padding: const EdgeInsets.only(bottom: _thumbDepth),
                child: AnimatedContainer(
                  duration: motion,
                  curve: Curves.easeOut,
                  height: _faceHeight,
                  padding: const EdgeInsets.symmetric(
                    horizontal: PetSpacing.s3,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: PetColors.surface,
                    borderRadius: BorderRadius.circular(PetRadius.round),
                    border: Border.all(color: PetColors.surfaceBorder),
                  ),
                  child: AnimatedDefaultTextStyle(
                    duration: motion,
                    curve: Curves.easeOut,
                    style: const TextStyle(
                      // 2026-11-24 用户口径（逐字）：「未选中的按钮里面的文案是灰色
                      // 就行，这里又是绿色的」——`textSecondary` 带绿调，改中性灰。
                      color: PetColors.textNeutral,
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.bold,
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: PetType.fixedTextScaler,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

/// 当前选中营养的白色说明卡：本周搭配天数 + 每周参考量 + 目的说明 + 本周实际来源。
class _NutrientDetailCard extends StatelessWidget {
  const _NutrientDetailCard({
    required this.nutrient,
    required this.messages,
    required this.weightKg,
    required this.isCat,
    required this.focusNeed,
    required this.audience,
    super.key,
  });

  final PetFoodWeekNutrient nutrient;
  final PetFoodMessageCatalog messages;

  /// 估算每周参考量的参考体重（kg）与物种。
  final double weightKg;
  final bool isCat;

  /// 本周重点（占比最高那一档的需求档 key）：并进元素介绍文案里。
  final String? focusNeed;

  /// 当前受众：点来源胶囊进详情页时要按这只宠物给结论。
  final PetFoodAudience audience;

  /// 点来源胶囊：进这条食物的详情页。
  ///
  /// 只传**这一条**（`items: [item]`），详情页的横向轮播就翻不动——用户口径
  /// 2026-10-22：「只能看到单个的，不能左右切换」。
  void _openSource(BuildContext context, _NutritionEntry entry) {
    final id = entry.detailId;
    PetFoodItem? item;
    for (final candidate in petFoodSafetyCatalog) {
      if (candidate.id == id) {
        item = candidate;
        break;
      }
    }
    if (item == null) return;
    unawaited(
      Navigator.of(context).push<void>(
        petSlideRoute<void>(
          pageBuilder: (_) => PetFoodDetailPage(
            items: <PetFoodItem>[item!],
            initialIndex: 0,
            audience: audience,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final key = nutrient.nutrient.name;
    // 单卡只放一个营养，来源上限仍按原来的 4 条收（多了会换行成一堵墙）。
    // 水分不能只列食物：第一枚固定是「日常饮水」，后面才跟湿粮 / 汤罐这些食材来源
    // （用户口径 2026-10-22：「水分里面不对吧，要喝水的呀，怎么都是吃的」）。
    final sourceEntries = <_NutritionEntry>[
      if (nutrient.nutrient == PetFoodNutrient.water)
        _NutritionEntry(
          label: messages.weekNutritionWaterSource,
          // 饮用水也有实拍图了（用户口径 2026-10-22：「营养说明里面的也是，还是不是那个
          // 饮用水图」）：和食材一样走 `assets/pet_app/food/drinking-water.webp`。
          imageId: 'drinking-water',
        ),
      ...nutrient.sources.take(4).map(_nutritionSourceEntry),
    ];
    final weekly = petFoodWeeklyNutrientAmount(
      nutrient.nutrient,
      weightKg: weightKg,
      isCat: isCat,
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetRadius.card),
        border: Border.all(color: PetColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // 一行两条信息：**左边是这一周大约需要多少（珊瑚色强调），右边是本周排到的
          // 天数**（用户口径 2026-10-22：「本周搭配几天和右边的文案位置换一下」——
          // 原来天数在左、用量在右，现在对调）。两端分布，两边都按单行省略兜底，
          // 窄屏不挤成两行。
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Flexible(
                child: Text(
                  messages.weekNutritionWeeklyAmount(
                    '${_formatWeeklyAmount(weekly.value)} ${weekly.unit}',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
              const SizedBox(width: PetSpacing.s2),
              Flexible(
                child: Text(
                  messages.weekNutritionSourceDays(nutrient.sourceDays),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.textTertiary,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: PetSpacing.s2),
          // 说明文案本身就是一段介绍：通用目的句后面直接接「这周护关节，…」这种
          // 与本周重点相关的半句（用户口径 2026-10-22：「我的意思是文案合并介绍呀，
          // 而不是前面有个本周重点：」），不再单独起一行标签。
          Text(
            messages.weekNutrientIntro(key, focusNeed),
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.body,
              height: PetTextHeight.body,
            ),
          ),
          const SizedBox(height: PetSpacing.s3),
          if (sourceEntries.isEmpty)
            Text(
              messages.weekNutritionSources(
                messages.weekNutritionSourceFallback,
              ),
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.textTertiary,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
              ),
            )
          else
            Wrap(
              spacing: PetSpacing.s2,
              runSpacing: PetSpacing.s2,
              children: <Widget>[
                for (final entry in sourceEntries)
                  _NutritionSourcePill(
                    entry: entry,
                    onTap: () => _openSource(context, entry),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

_NutritionEntry _nutritionSourceEntry(PetFoodPlanItem item) {
  final productId = item.productId;
  // 有专属商品图的（含主食罐 / 汤罐 / 猫条这类虽有 foodId、但商品形态与食材不同的）
  // 优先用商品图；其余仍用食物实拍图。
  final hasProductImage =
      productId != null && petFoodProductImageIds.contains(productId);
  final foodId = item.food?.id;
  return _NutritionEntry(
    label: item.label,
    imageId: hasProductImage ? null : foodId,
    productId: hasProductImage ? productId : null,
    icon: item.productId == null
        ? petFoodCategoryIcon(item.category)
        : petFoodShopProductIcon(item.productId!),
  );
}

/// 来源条目胶囊：图标 + 名称，点一下进这条食物的详情页。
///
/// 用户口径 2026-10-22：「来源的食物那个按钮大一些，高度高一些，然后点击后到对应的
/// 食物详情页」——图标 18 → 24、字号 micro → caption、上下内距 s1 → s2。
class _NutritionSourcePill extends StatelessWidget {
  const _NutritionSourcePill({required this.entry, this.onTap});

  final _NutritionEntry entry;

  /// 点开详情；为空 = 只展示（找不到知识库条目时）。
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      padding: const EdgeInsets.fromLTRB(
        PetSpacing.s2,
        PetSpacing.s2,
        PetSpacing.s3,
        PetSpacing.s2,
      ),
      decoration: BoxDecoration(
        color: PetColors.surfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.round),
        border: Border.all(color: PetColors.surfaceBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _NutritionGlyph(entry: entry, size: 24),
          const SizedBox(width: PetSpacing.s1 + 2),
          Flexible(
            child: Text(
              entry.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return pill;
    return PetPressable(
      onTap: onTap,
      borderRadius: PetRadius.round,
      semanticLabel: entry.label,
      child: pill,
    );
  }
}

/// 条目图形：有实拍图（食物）画圆形实拍图；没有（营养膏 / 主食罐这类成品）或图片缺失时
/// 画「桃色圆底 + 珊瑚图形」，两种条目在一条流里看起来一样齐。
class _NutritionGlyph extends StatelessWidget {
  const _NutritionGlyph({required this.entry, required this.size});

  final _NutritionEntry entry;
  final double size;

  @override
  Widget build(BuildContext context) {
    final imageId = entry.imageId;
    final productId = entry.productId;
    final String? asset = imageId != null && imageId.isNotEmpty
        ? PetAssets.petFoodImage(imageId)
        : (productId != null && productId.isNotEmpty
              ? PetAssets.petFoodProductImage(productId)
              : null);
    if (asset != null) {
      return ClipOval(
        child: Image.asset(
          asset,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          errorBuilder: (context, error, stackTrace) => _iconGlyph(),
        ),
      );
    }
    return _iconGlyph();
  }

  Widget _iconGlyph() => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: PetColors.peach,
      shape: BoxShape.circle,
    ),
    child: ComicIcon(
      entry.icon ?? LucideIcons.utensils,
      size: size - 6,
      color: PetColors.coralDeep,
    ),
  );
}

/// 页面要渲染的全部内容（品种 / 特征 / 重点 / 蛋白 / 主食 / 加餐 / 品种提醒）。
final class _NutritionContent {
  const _NutritionContent({
    required this.breedLabel,
    required this.focusLabels,
    required this.focusNeeds,
  });

  /// 品种展示名（气泡句的主语）。
  final String breedLabel;

  /// 这周主要需要补的营养（需求档短名，最多三个；为空时落「均衡营养」）。
  final List<String> focusLabels;

  /// 本周重点的需求档 key（按出现天数降序，最多三个）。
  ///
  /// 页面上那排重点条目已下线（用户口径 2026-10-22：「删除那三个护关节那三个」），
  /// 这里仍保留：元素卡介绍文案要用第一档把「这一周护关节…」接上。
  final List<String> focusNeeds;

  factory _NutritionContent.build(
    PetFoodAudience audience,
    PetFoodMessageCatalog messages,
    PetFoodWeekPlan week,
    String breedLabel,
  ) {
    // 一天算一次：当天用哪个需求档的搭配，就记这一档一天。
    final focusDays = <String, int>{};
    for (final day in week.days) {
      focusDays[day.need] = (focusDays[day.need] ?? 0) + 1;
    }
    final focusEntries = focusDays.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
    final topFocus = focusEntries.take(3).toList();

    return _NutritionContent(
      breedLabel: breedLabel,
      focusLabels: <String>[
        if (topFocus.isEmpty)
          messages.weekFocusLabel('')
        else
          for (final entry in topFocus) messages.weekFocusLabel(entry.key),
      ],
      focusNeeds: <String>[for (final entry in topFocus) entry.key],
    );
  }
}

/// 气泡点名的**品种**：账号宠物取落库品种的规范展示名（「金毛巡回犬-奶白」这类带毛色的
/// 写法也认得出），品种档取目录展示名，物种通用档回落物种名。
///
/// 用户口径 2026-10-22：「气泡里面的文案要有品种」——原文案只有一段没主语的注意项。
String _nutritionBreedLabel(
  PetFoodAudience audience,
  PetFoodMessageCatalog messages,
) {
  final breed = audience.breed?.trim() ?? '';
  if (breed.isEmpty) return messages.speciesName(audience.species);
  final option = petBreedOptionFor(breed);
  return option?.displayName(messages.language) ?? breed;
}

/// 每周参考量的显示格式（单位另拼）：
/// * ≥ 1000 取整到 10（`10045` → `10050`）；
/// * ≥ 10 取整（`840.0` → `840`）；
/// * < 10 保留 1 位小数（牛磺酸 `0.8`），避免小数值被抹成 0 或 1。
String _formatWeeklyAmount(double value) {
  if (value >= 1000) return ((value / 10).round() * 10).toString();
  if (value >= 10) return value.round().toString();
  return value.toStringAsFixed(1);
}

/// 「营养图谱」里的一段：名称 + 每周参考量（克）+ 段色。
final class _NutrientSlice {
  const _NutrientSlice({
    required this.label,
    required this.grams,
    required this.color,
  });

  final String label;
  final double grams;
  final Color color;
}

/// 营养图谱：左边一圈环形占比图，右边逐项「色点 + 名称 + 百分比」。
///
/// 用户口径 2026-10-22：「还是一开始那种左边图，右边文案的好」——放弃绕圆引线那套，
/// 回到图在左、文字在右的稳定排法：图负责整体构成，右列负责逐项数字。
///
/// 口径：7 项全部进环（猫 7 / 犬 6），扇区角度 = 该项每周参考量 ÷ 总和 × 360°
/// （真实占比）；水分 / 能量与其它项单位不同，按各自数值参与，仅作构成示意。
class _NutrientShareChart extends StatelessWidget {
  const _NutrientShareChart({
    required this.nutrients,
    required this.messages,
    required this.weightKg,
    required this.isCat,
  });

  final List<PetFoodWeekNutrient> nutrients;
  final PetFoodMessageCatalog messages;
  final double weightKg;
  final bool isCat;

  @override
  Widget build(BuildContext context) {
    var total = 0.0;
    final slices = <_NutrientSlice>[];
    for (final nutrient in nutrients) {
      final amount = petFoodWeeklyNutrientAmount(
        nutrient.nutrient,
        weightKg: weightKg,
        isCat: isCat,
      );
      total += amount.value;
      slices.add(
        _NutrientSlice(
          label: messages.weekNutrientTitle(nutrient.nutrient.name),
          grams: amount.value,
          color: _nutrientColor(nutrient.nutrient),
        ),
      );
    }
    // 图例与环上的扇区都按占比从高到低排（用户口径 2026-10-22：「营养百分比从高到低
    // 排」）：读起来先看到水分 / 能量这种大头，再往下是小项。
    slices.sort((a, b) => b.grams.compareTo(a.grams));
    if (slices.isEmpty || total <= 0) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetRadius.card),
        border: Border.all(color: PetColors.surfaceBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          SizedBox.square(
            dimension: 116,
            child: CustomPaint(
              painter: _NutrientRingPainter(slices: slices, total: total),
            ),
          ),
          const SizedBox(width: PetSpacing.s4),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final (index, slice) in slices.indexed) ...[
                  if (index > 0) const SizedBox(height: PetSpacing.s2),
                  _NutrientShareLegend(
                    slice: slice,
                    percent: slice.grams / total,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 图例的一行：色点 + 营养名 + 百分比。
class _NutrientShareLegend extends StatelessWidget {
  const _NutrientShareLegend({required this.slice, required this.percent});

  final _NutrientSlice slice;
  final double percent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: slice.color, shape: BoxShape.circle),
        ),
        const SizedBox(width: PetSpacing.s1 + 2),
        Expanded(
          child: Text(
            slice.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: PetSpacing.s1),
        Text(
          _shareLabel(percent),
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetTextSize.caption,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ],
    );
  }
}

/// 环形占比图：360° 空心环，扇区按真实占比分角度，段间留一道细缝。
class _NutrientRingPainter extends CustomPainter {
  const _NutrientRingPainter({required this.slices, required this.total});

  final List<_NutrientSlice> slices;
  final double total;

  /// 环宽与段间留白（弧度）。
  static const double _stroke = 14;
  static const double _gap = 0.02;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - _stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke;
    var start = -math.pi / 2;
    for (final slice in slices) {
      final sweep = slice.grams / total * math.pi * 2;
      // 很小的那一档不再扣缝，否则会被缝吃光、在环上消失。
      final drawSweep = sweep > _gap * 2 ? sweep - _gap : sweep;
      paint.color = slice.color;
      canvas.drawArc(rect, start, math.max(drawSweep, 0.002), false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _NutrientRingPainter oldDelegate) =>
      oldDelegate.total != total || oldDelegate.slices != slices;
}

/// 营养项 → 图谱段色（沿用图标族色相）。
Color _nutrientColor(PetFoodNutrient nutrient) => switch (nutrient) {
  PetFoodNutrient.protein => PetColors.iconFaceCoral,
  PetFoodNutrient.fats => PetColors.iconFaceViolet,
  PetFoodNutrient.minerals => PetColors.iconFaceGreen,
  PetFoodNutrient.fiber => PetColors.iconFaceAmber,
  PetFoodNutrient.water => PetColors.iconFaceSky,
  PetFoodNutrient.energy => PetColors.iconFaceStone,
  PetFoodNutrient.taurine => PetColors.peach,
};

/// 占比的显示格式：≥10% 取整，1~10% 保留 1 位小数，<1% 标成 `<1%`
/// （牛磺酸这类占比很小的项不会被四舍五入成 0%）。
String _shareLabel(double percent) {
  final value = percent * 100;
  if (value >= 10) return '${value.round()}%';
  if (value >= 1) return '${value.toStringAsFixed(1)}%';
  return '<1%';
}
