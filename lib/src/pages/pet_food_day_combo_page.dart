import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../pet_food/pet_food_daily_plan.dart';
import '../pet_food/pet_food_messages.dart';
import '../pet_food/pet_food_models.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_food_combo_artwork.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/profile_back_button.dart';
import 'pet_food_buy_stores_section.dart';
import 'pet_food_detail_page.dart';

import '../theme/pet_typography.dart';

/// 「7日营养餐」的**一天搭配详情页**（2026-10-22）。
///
/// 用户口径（逐字）：「把7日营养餐里面的三个套餐改掉，就变为一个搭配的概念，不是套餐了，
/// 就是一天需要什么食物搭配在一起」——原来一天三张「套餐详情」收成一页：
///
/// * 顶部是当天食物方图拼成的**搭配图区**（不再有套餐产品图）；
/// * 标题是按当天需求取的**搭配名**（「关节养护餐」…，统一「XX 餐」）+ 一天总量，
///   下一句说明「主食打底、鲜食≤10%」；
/// * 清单按「主食打底 / 蛋白 / 蔬果纤维 / 营养补充」分组，每件后面是**一天**的参考克数；
/// * 页底保留「去哪买」门店（买到清单里的宠物店商品）。
class PetFoodDayComboPage extends StatelessWidget {
  const PetFoodDayComboPage({
    required this.combo,
    required this.messages,
    required this.audience,
    super.key,
  });

  final PetFoodDayCombo combo;
  final PetFoodMessageCatalog messages;

  /// 当前受众：点清单里的食材进详情页时，结论要按这只宠物给
  /// （与「营养说明」页点来源胶囊同一套口径）。
  final PetFoodAudience audience;

  /// 详情页的分组顺序：与搭配生成时的展示顺序一致。
  static const List<PetFoodPlanItemRole> _roles = <PetFoodPlanItemRole>[
    PetFoodPlanItemRole.base,
    PetFoodPlanItemRole.protein,
    PetFoodPlanItemRole.fiber,
    PetFoodPlanItemRole.supplement,
  ];

  @override
  Widget build(BuildContext context) {
    final comboName = messages.dayComboName(combo.primaryNeed);
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    // 与旧详情页一致：不用带顶栏的 HomeDetailFrame，图区从屏幕最顶边（含状态栏）开始、
    // 无圆角，只有左上角返回键浮在图上。
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: PetColors.canvas,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        // 2026-10-27 用户口径（附转场截图）：「那个瞬间，闪的截图我给你了，看左下角」——
        // 这一页原来是**透明 Scaffold**，背景靠下层路由透出来：转场时下层首页正在左移，
        // 详情页的空白区就把那层移动中的内容透出来，读作"整块背景闪一下"、左下角尤其明显。
        // 现在页面自己铺不透明白底，不再依赖下层路由。
        backgroundColor: PetColors.canvas,
        body: Stack(
          children: [
            // 与首页 / 其它二级页同一张插画模糊底（原来靠透出下层拿到，现在自己画一份）。
            const Positioned.fill(child: PetAppBackground()),
            ListView(
              key: const ValueKey('pet-food-day-combo-detail-scroll'),
              padding: EdgeInsets.only(bottom: safeBottom + PetSpacing.s6),
              children: [
                _DayComboHero(combo: combo, topInset: safeTop),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PetSizes.pageGutter,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: PetSpacing.s5),
                      Text(
                        comboName,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.section,
                          height: PetTextHeight.single,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                      // 用户口径 2026-10-22：「删除搭配套餐详情页里面的多少样那一行文案」
                      // ——标题下面那行「N 样 · 一天约 Xg」整行去掉，克数只在下面每件
                      // 食物后面显示；标题与说明之间留原 s2。
                      const SizedBox(height: PetSpacing.s2),
                      Text(
                        messages.dayComboIntroFor(combo.primaryNeed),
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.textSecondary,
                          fontSize: PetTextSize.label,
                          height: PetTextHeight.body,
                        ),
                      ),
                      // 体重依据文案已按用户口径 2026-10-23 删除：这一页不再显示
                      // 「按体重 X kg 估算 / 按品种参考体重 X kg 估算」，克数照旧按体重计算。
                      const SizedBox(height: PetSpacing.s4),
                      // 一天的食物按角色分组：主食打底 / 蛋白 / 蔬果纤维 / 营养补充。
                      // 分组本身就是「搭配」的表达——不是三份套餐，而是这一天要凑齐的几类东西。
                      for (final role in _roles)
                        if (combo.itemsOfRole(role).isNotEmpty) ...[
                          _ComboRoleSection(
                            role: role,
                            items: combo.itemsOfRole(role),
                            messages: messages,
                            audience: audience,
                          ),
                          const SizedBox(height: PetSpacing.s4),
                        ],
                      // 用户口径 2026-10-23：「去除搭配详情页下面的这些克数是一天的那一段
                      // 文案」——清单读完直接到「去哪买」，中间那段份量口径整段下线。
                      //
                      // 2026-10-27 用户口径：「去哪买模块怎么离上面的距离有点远」→ 先收到
                      // 16dp，追加「还是有点远」后再收到 **s2（8dp）**。历史上它先是 12dp，
                      // 2026-10-21 因为「太近了」加到 24——那次「太近」是上方还压着「克数是
                      // 一天」那段文案，现在那段已删，8dp 是清单直接接标题的一档。
                      const SizedBox(height: PetSpacing.s2),
                      PetFoodBuyStoresSection(messages: messages),
                    ],
                  ),
                ),
              ],
            ),
            // 返回键浮在图上（与二级页同款玻璃圆钮）。
            Positioned(
              top: safeTop + PetSpacing.s1,
              left: PetSizes.pageGutter,
              child: ProfileBackButton(
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 一天的某类食物（主食 / 蛋白 / 蔬果纤维 / 营养补充）。
class _ComboRoleSection extends StatelessWidget {
  const _ComboRoleSection({
    required this.role,
    required this.items,
    required this.messages,
    required this.audience,
  });

  final PetFoodPlanItemRole role;
  final List<PetFoodPlanItem> items;
  final PetFoodMessageCatalog messages;
  final PetFoodAudience audience;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          messages.dayComboRoleTitle(role),
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetTextSize.label,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
        const SizedBox(height: PetSpacing.s2),
        for (final item in items) ...[
          _ComboItemRow(item: item, messages: messages, audience: audience),
          const SizedBox(height: PetSpacing.s2),
        ],
      ],
    );
  }
}

/// 一天搭配里的一件食物：左图右名，行尾是**一天**的参考克数。
///
/// 有知识库食材（[PetFoodPlanItem.food] 非空）的行可点，进对应食物的介绍页——
/// 用户口径 2026-10-23：「搭配套餐的详情页面，点击具体的那个食物，进入到对应食物的
/// 介绍页，跟营养说明里面的点击食品一样」。宠物店成品（`productId` 非空、`food` 为空）
/// 在知识库里没有条目，保持不可点。
class _ComboItemRow extends StatelessWidget {
  const _ComboItemRow({
    required this.item,
    required this.messages,
    required this.audience,
  });

  final PetFoodPlanItem item;
  final PetFoodMessageCatalog messages;
  final PetFoodAudience audience;

  static const double _thumb = 52;

  /// 点这一行进食材介绍页：与「营养说明」页点来源胶囊**同一套**——只传这一条
  /// （`items: [food]`），详情页的横向轮播就翻不动（用户口径 2026-10-22：
  /// 「只能看到单个的，不能左右切换」）。
  void _openFood(BuildContext context) {
    final food = item.food;
    if (food == null) return;
    unawaited(
      Navigator.of(context).push<void>(
        petSlideRoute<void>(
          pageBuilder: (_) => PetFoodDetailPage(
            items: <PetFoodItem>[food],
            initialIndex: 0,
            audience: audience,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        PetFoodComboThumb(item: item, size: _thumb),
        const SizedBox(width: PetSpacing.s3),
        Expanded(
          child: Text(
            item.label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.label,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ),
        if (item.grams > 0) ...[
          const SizedBox(width: PetSpacing.s2),
          Text(
            messages.dayComboItemGrams(item.grams),
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ],
      ],
    );
    if (item.food == null) return row;
    return PetPressable(
      key: ValueKey<String>('pet-food-combo-item-${item.label}'),
      onTap: () => _openFood(context),
      borderRadius: PetRadius.sm,
      semanticLabel: item.label,
      child: row,
    );
  }
}

/// 详情页顶部的**套餐产品大图**：整宽铺满 + 顶部状态栏渐隐、底部渐隐到页面底色。
///
/// 2026-10-23 用户口径：套餐产品图要放在「搭配入口和详情页顶部」。这一块原来是当天食物
/// 方图拼成的拼图区（2026-10-22「一天搭配」改版时的做法），现在换成每套搭配自己的
/// 960×640 产品图：图是完整一拍，不再有「4 张缩略图铺不满」的空场。
class _DayComboHero extends StatelessWidget {
  const _DayComboHero({required this.combo, required this.topInset});

  final PetFoodDayCombo combo;

  /// 状态栏高度：图区从屏幕顶边开始，状态栏与返回键压在最上面。
  final double topInset;

  /// 图区可见高度（不含状态栏）：960×640（3:2）在 390dp 宽下正好 260。
  static const double _contentHeight = 260;

  /// 底部渐隐高度：让产品图过渡到页面底色。
  static const double _bottomFade = 36;

  /// 顶部蒙层在状态栏之外再多盖一点：返回键压在浅色蒙层上才看得清。
  static const double _topExtra = 24;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: topInset + _contentHeight,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 暖色底：图片缺失时也不会露出纯白。
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [PetColors.surfaceMuted, PetColors.canvas],
              ),
            ),
          ),
          Image.asset(
            PetAssets.petFoodMealPlanComboHero(combo.primaryNeed),
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
            // 2026-10-27 用户口径：「点击搭配餐进入页面好像有问题，左下角会闪一个东西」
            // ——这张 960×640 横幅首次解码前只有下面的暖灰占位底，会先看到一块底色再
            // 蹦出图。这里让它解码完成后按 160ms 淡入（解码极快/同步命中缓存时直接出图，
            // 不加动画）；入口页跳转前还会先 `precacheImage`，正常路径首帧就有图。
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded) return child;
              return AnimatedOpacity(
                opacity: frame == null ? 0 : 1,
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                child: child,
              );
            },
            errorBuilder: (context, error, stackTrace) =>
                const SizedBox.shrink(),
          ),
          // 顶部渐隐：图从屏幕最顶边开始，状态栏图标与返回键压在浅色蒙层上。
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: topInset + _topExtra,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    PetColors.canvas,
                    PetColors.canvas.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          // 底部渐隐到页面底色：图区与下面的标题不硬切。
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: _bottomFade,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    PetColors.canvas.withValues(alpha: 0),
                    PetColors.canvas,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
