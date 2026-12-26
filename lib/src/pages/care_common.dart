import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../care/care_knowledge.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_footer_safe_area.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/task_page_header.dart';

import '../theme/pet_typography.dart';

/// 日常护理 8 屏共用的页面骨架：渐变页头 + 上叠内容面板 + 可选底部操作栏。
///
/// 数值取复刻总纲 §2.2 / §3.4：
/// - 页头内容行 76（全 App 统一档），内容面板上叠 16、顶部圆角 24；
/// - 滚动区左右 12、卡间距 12；
/// - 底部栏白底 + 上描边 + 轻阴影，主按钮 48。
class CarePageScaffold extends StatelessWidget {
  const CarePageScaffold({
    required this.title,
    required this.child,
    this.bottomBar,
    this.bottomOverlay,
    this.onBack,
    this.backSemanticLabel,
    this.padding = const EdgeInsets.fromLTRB(12, 12, 12, 16),
    this.scrollable = true,
    super.key,
  });

  final String title;
  final Widget child;
  final Widget? bottomBar;

  /// **浮在正文之上**的底部浮层（目前唯一消费方是护理笔记页的「附近门店」悬浮条）。
  ///
  /// 与 [bottomBar] 的区别只在占位：`bottomBar` 是 `Column` 的一行，会把正文顶上去、
  /// 正文永远滚不到它后面；浮层走 `Stack` + `Positioned(bottom: 0)`，**不占**正文
  /// 高度，正文从它后面滚过（用户口径 2026-10-28：参考图那条胶囊后面的页面内容是
  /// 透出来的）。因此用浮层的页面必须自己按浮层高度在滚动区底部留白（护理笔记页 /
  /// 护理详情页都用 `careStoreDockTotalHeight`）；浮层本身也**不许**画整条底色——
  /// 留白处要能看见正文。
  final Widget? bottomOverlay;

  final VoidCallback? onBack;
  final String? backSemanticLabel;
  final EdgeInsets padding;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    // 两种底部件都不占正文高度：栏（`bottomBar`）自带白底并接住安全区，浮层由调用方
    // 自己留白，安全区也算在浮层自己的留白里——正文都不该被安全区再顶一次。
    final contentBottom = bottomBar == null && bottomOverlay == null
        ? padding.bottom + safeBottom
        : padding.bottom;
    final content = scrollable
        ? ListView(
            padding: EdgeInsets.fromLTRB(
              padding.left,
              padding.top,
              padding.right,
              contentBottom,
            ),
            children: <Widget>[child],
          )
        : Padding(
            padding: EdgeInsets.fromLTRB(
              padding.left,
              padding.top,
              padding.right,
              contentBottom,
            ),
            child: child,
          );
    return Scaffold(
      backgroundColor: PetColors.taskSkinCanvas,
      body: Stack(
        children: [
          const Positioned.fill(
            child: ColoredBox(color: PetColors.taskSkinCanvas),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: safeTop + _headerHeight + _headerOverlap,
            child: const DecoratedBox(
              decoration: BoxDecoration(gradient: PetColors.taskSkinGradient),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: safeTop,
            child: TaskPageHeader(
              title: title,
              height: _headerContentHeight,
              backSemanticLabel:
                  backSemanticLabel ??
                  MaterialLocalizations.of(context).backButtonTooltip,
              onBack: onBack ?? () => Navigator.of(context).pop(),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: safeTop + _headerHeight - _headerOverlap,
            bottom: 0,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(PetRadius.cardLarge),
              ),
              child: ColoredBox(
                color: PetColors.taskSkinCanvas,
                child: _CarePagePanel(
                  content: content,
                  bottomBar: bottomBar,
                  bottomOverlay: bottomOverlay,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const double _headerHeight = 92;

  /// 标题内容行的高度：与全 App 页头同一档，标题在行内垂直居中。
  static const double _headerContentHeight = PetSizes.pageHeaderHeight;

  /// 内容面板上叠在色块上的高度：92 − 76 = 16，面板顶边落在统一页头下沿。
  static const double _headerOverlap = 16;
}

/// [CarePageScaffold] 的内容面板：正文一列 + 可选 [CarePageScaffold.bottomBar]。
///
/// 有 [CarePageScaffold.bottomOverlay] 时，先把这一列 `Positioned.fill` 铺满面板，
/// 再把浮层贴在面板底边叠上去——浮层因此**不占**正文高度，正文从它后面滚过
/// （浮层自己不画整条底色，留白处看见的就是正文）。
class _CarePagePanel extends StatelessWidget {
  const _CarePagePanel({
    required this.content,
    required this.bottomBar,
    required this.bottomOverlay,
  });

  final Widget content;
  final Widget? bottomBar;
  final Widget? bottomOverlay;

  @override
  Widget build(BuildContext context) {
    final column = Column(
      children: [
        Expanded(child: content),
        ?bottomBar,
      ],
    );
    final overlay = bottomOverlay;
    if (overlay == null) return column;
    return Stack(
      children: [
        Positioned.fill(child: column),
        Positioned(left: 0, right: 0, bottom: 0, child: overlay),
      ],
    );
  }
}

/// 护理流里「回到护理首页」的返回口径：预约单 / 服务回执这类已经走完一段流程的
/// 页面，返回键直接回护理首页（原型 `goBack` 的 `{7:1, 9:1}`），不再一屏一屏退。
///
/// 护理首页有两个落脚点（用户口径 2026-10-22）：深链落地时是独立页
/// （`careHome`），从任务中心「日常护理」分签进来时那一页就是护理首页本体
/// （`taskCenter`）。两处都要停住，不能一路退回首页。
void popToCareHome(BuildContext context) {
  Navigator.of(context).popUntil(
    (route) =>
        route.settings.name == 'careHome' ||
        route.settings.name == 'taskCenter' ||
        route.isFirst,
  );
}

/// 底部固定操作栏（原型 `.bottom-bar`）。
///
/// 三种形态严格按原型：
/// - 门店套餐页：左「已选套餐 + 套餐名」，中间 20dp 墨色价格（`¥` 10dp），右侧 124dp
///   主按钮；
/// - 选择时间页：左「合计 + ¥108」（12dp 加粗），右侧主按钮，**没有**中间那枚大价格；
/// - 收银台：只有一枚整宽主按钮（原型 `.main-btn.block`）。
class CareBottomBar extends StatelessWidget {
  const CareBottomBar({
    required this.button,
    this.label,
    this.value,
    this.price,
    this.wideButton = false,
    super.key,
  });

  final Widget button;

  /// 左侧小标签（`已选套餐` / `合计`）。
  final String? label;

  /// 左侧 12dp 加粗值（套餐名 / `¥108`）。
  final String? value;

  /// 中间那枚 20dp 墨色价格（只有门店套餐页有）；不带 `¥`，符号单独小一档。
  final String? price;

  /// 收银台：不排左侧文案，按钮铺满整条。
  final bool wideButton;

  @override
  Widget build(BuildContext context) {
    final safeBottom = petFooterSafeBottom(context);
    final content = wideButton
        ? SizedBox(width: double.infinity, child: button)
        : Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (label != null)
                      Text(
                        label!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.textTertiary,
                          fontSize: PetTextSize.micro,
                          height: PetTextHeight.single,
                          fontWeight: PetTextWeight.bold,
                        ),
                      ),
                    if (value != null) ...[
                      const SizedBox(height: 1),
                      Text(
                        value!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.caption,
                          height: PetTextHeight.single,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (price != null) ...[
                const SizedBox(width: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: <Widget>[
                    const Text(
                      '¥',
                      textScaler: PetType.fixedTextScaler,
                      style: TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.micro,
                        height: PetTextHeight.fixed,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Text(
                      price!,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.section,
                        height: PetTextHeight.fixed,
                        letterSpacing: -0.6,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(width: 12),
              SizedBox(width: 124, child: button),
            ],
          );
    return Container(
      padding: EdgeInsets.fromLTRB(12, 8, 12, 8 + safeBottom),
      decoration: BoxDecoration(
        color: PetColors.taskSkinSurface.withValues(alpha: 0.97),
        border: const Border(top: BorderSide(color: PetColors.taskSkinBorder)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: PetColors.text.withValues(alpha: 0.04),
            offset: const Offset(0, -8),
            blurRadius: 20,
          ),
        ],
      ),
      child: content,
    );
  }
}

/// 护理笔记页的**白卡外壳**：白底 + 16 圆角 + 1dp 薄荷描边（原型 `.knowledge`）。
///
/// 「为什么做 / 做法 / 别踩坑」与疫苗清单卡共用这一层，页面不再各画一份同样的
/// 圆角描边（AGENTS §56–§60）。
class CareSurfaceCard extends StatelessWidget {
  const CareSurfaceCard({
    required this.child,
    this.padding = const EdgeInsets.all(PetSpacing.s3),
    super.key,
  });

  final Widget child;

  /// 卡内边距；默认一档 12，与原型一致。
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    // 2026-12-25：Miuix / HyperOS 的 squircle 卡面；色层与描边仍取现有护理页 token。
    return Container(
      padding: padding,
      decoration: const ShapeDecoration(
        color: PetColors.taskSkinSurface,
        shape: MiuixSquircleBorder(
          cornerRadius: PetRadius.control,
          side: BorderSide(color: PetColors.taskSkinBorder),
        ),
      ),
      child: child,
    );
  }
}

/// 护理分签页脚的次级入口（2026-12-03）：1dp 细线 + 居中一行小字 + 尾部 chevron。
///
/// 用户口径（逐字）：「这是一行小字，放在最底部」「已经做过了？手动记一次」→
/// 「做过啦？补记一次」。仍然是**非固定底部、低优先级**的入口，只是从
/// 「漂浮的红字链接」收成了「页面页脚」：细线给出页面收口，居中 + chevron 说明
/// 它是一行可点的工具，不再和奖励条抢珊瑚。
class CareFooterAction extends StatelessWidget {
  const CareFooterAction({required this.label, required this.onTap, super.key});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(
            color: PetColors.taskSkinBorder,
            width: CareFooterActionStyle.borderWidth,
          ),
        ),
      ),
      child: Semantics(
        button: true,
        label: label,
        onTap: onTap,
        child: ExcludeSemantics(
          child: PetPressable(
            borderRadius: 0,
            onTap: onTap,
            child: SizedBox(
              height: CareFooterActionStyle.height,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.careFooterInk,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.single,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    const SizedBox(width: CareFooterActionStyle.gap),
                    const Icon(
                      LucideIcons.chevronRight,
                      size: CareFooterActionStyle.chevronSize,
                      color: PetColors.careFooterInk,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 48dp 珊瑚主按钮（护理流各页统一）。
class CarePrimaryButton extends StatelessWidget {
  const CarePrimaryButton({
    required this.label,
    required this.onTap,
    this.loading = false,
    this.enabled = true,
    this.green = false,
    this.secondary = false,
    this.height = 48,
    super.key,
  });

  final String label;
  final VoidCallback? onTap;
  final bool loading;
  final bool enabled;
  final bool green;
  final bool secondary;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (secondary) {
      return PetPressableButton(
        label: label,
        onTap: enabled ? onTap : null,
        height: height,
      );
    }
    if (green) {
      return PetPressable(
        borderRadius: PetRadius.round,
        enabled: enabled && onTap != null,
        onTap: onTap,
        child: Container(
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[PetColors.careSuccessStart, PetColors.success],
            ),
            borderRadius: BorderRadius.circular(PetRadius.round),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.onCoral,
              fontSize: PetTextSize.label,
              height: PetTextHeight.fixed,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      );
    }
    final enabledNow = enabled && onTap != null;
    // 2026-10-30 用户口径（逐字）：「选时间按钮还是不是使用统一的那种」——红色主按钮
    // 不再由本页自画（原先是胶囊 + 自备渐变 / 投影），直接走全 App 唯一的
    // [PetPrimaryActionButton]：方一些的圆角（[PetRadius.glassControl]）+ 一层珊瑚柔影，
    // 与其它页的主按钮同一材质、同一投影。
    return PetPrimaryActionButton(
      label: label,
      onTap: enabledNow ? onTap : null,
      loading: loading,
      height: height,
      fontSize: PetTextSize.label,
    );
  }
}

/// 白底描边次按钮（原型 `.main-btn.secondary`）：48dp 胶囊、1dp 薄荷描边、无落影。
class PetPressableButton extends StatelessWidget {
  const PetPressableButton({
    required this.label,
    required this.onTap,
    this.height = 48,
    super.key,
  });

  final String label;
  final VoidCallback? onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: PetPressable(
        borderRadius: PetRadius.round,
        enabled: onTap != null,
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: PetColors.taskSkinSurface,
            borderRadius: BorderRadius.circular(PetRadius.round),
            border: Border.all(color: PetColors.taskSkinBorder),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              // 2026-10-30 用户口径（逐字）：「预约单页面底部的取消预约按钮里面文案是
              // 绿色的，改为黑色」，同日再改「取消预约太粗了，文案」——次行动按钮
              // 文字从灰绿换暖墨，字重 w900 → **w600**（清晰但不加粗）。
              color: PetColors.text,
              fontSize: PetTextSize.label,
              height: PetTextHeight.fixed,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ),
      ),
    );
  }
}

/// 小节行：左标题 + 右说明。
class CareSectionLine extends StatelessWidget {
  const CareSectionLine({required this.title, this.hint, super.key});

  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetTextSize.label,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
        const Spacer(),
        if (hint != null)
          Text(
            hint!,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.bold,
            ),
          ),
      ],
    );
  }
}

/// 门店标签小胶囊（附近门店卡与门店页共用）。
///
/// 服务端 `tags`（连锁 / 可停车 / 可开票…）统一长这样：薄荷底 + 薄荷描边 + 10dp 字。
/// 两处都读这一份，颜色与几何只写一遍（AGENTS §56–§60）。
class CareStoreTagChip extends StatelessWidget {
  const CareStoreTagChip({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: PetColors.successSoft,
        borderRadius: BorderRadius.circular(PetRadius.xs2),
        border: Border.all(color: PetColors.successLine),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textScaler: PetType.fixedTextScaler,
        style: const TextStyle(
          color: PetColors.success,
          fontSize: PetTextSize.micro,
          height: PetTextHeight.single,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}

/// 门店「评分 + 评价数」信息行（可选距离靠右）：附近门店卡与门店页共用（§56–§60）。
///
/// 参考美团 / 大众点评的商户卡（用户口径 2026-10-30：「参考美团或者大众的」）：
/// - 星级与分数、评价数在**同一行**、同一段 `Text.rich` 里（`★ 4.9  128 条评价`），
///   基线天然对齐；分数与评价数同级，之间只留一个词距，不插「·」把它们拆成两段；
/// - 距离属于另一类信息：非空时作为行尾右对齐的次要信息，与评分行同屏同基线
///   （评分行放不下时先省略评分行，距离始终可见）；
/// - 星级 + 分数用 [PetColors.rating] / w900，评价数与距离用
///   [PetColors.textTertiary] / w700；字号 [PetType.micro]、行高 1.4；
/// - 整行单行展示，放不下时省略号收尾（不换行、不挤压左侧门店图那一列）。
class CareStoreRatingLine extends StatelessWidget {
  const CareStoreRatingLine({
    required this.reviewCountText,
    required this.rating,
    required this.reviews,
    this.distance = '',
    this.showStars = false,
    super.key,
  });

  /// 评价数的**已格式化**文案（`128 条评价` / `128 reviews`）。
  ///
  /// 2026-11-04 由 `messages` 参数化而来：同一行还要给商户新链路（`merchant`）
  /// 用，而那条链路有自己的文案目录。传格式化好的整句，本组件就不再依赖某个
  /// 具体目录类型（AGENTS §59），几何与配色一行未变。
  final String reviewCountText;

  /// 服务端评分（0 表示未下发，不展示）。
  final double rating;

  /// 服务端评价数（0 表示未下发，不展示）。
  final int reviews;

  /// 距离文案（`820m` / `1.2km`），展示在行尾；空串表示不展示。
  final String distance;

  /// 是否在分数前画五颗星（按评分四舍五入到半颗）。
  ///
  /// 2026-11-05 附近门店卡按参考图补上「星级 + 分数 + 评价数」的读数；门店详情
  /// 表头仍用默认的纯文本版（false），两处共用同一份配色与行高。
  final bool showStars;

  @override
  Widget build(BuildContext context) {
    const meta = TextStyle(
      color: PetColors.textTertiary,
      fontSize: PetTextSize.micro,
      height: PetTextHeight.title,
      fontWeight: PetTextWeight.bold,
    );
    final ratingSpans = <InlineSpan>[
      if (rating > 0)
        TextSpan(
          // 画了五颗星就不再在分数前重复一颗「★」，避免同一行出现两组星。
          text: showStars
              ? rating.toStringAsFixed(1)
              : '★ ${rating.toStringAsFixed(1)}',
          style: const TextStyle(
            color: PetColors.rating,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      if (reviews > 0) ...[
        if (rating > 0) const TextSpan(text: '  '),
        TextSpan(text: reviewCountText),
      ],
    ];
    // 没有评分时距离退化成单独一行靠左展示（门店页遇到新店未出分的情况）。
    if (ratingSpans.isEmpty && !showStars) {
      return distance.isEmpty
          ? const SizedBox.shrink()
          : CareStoreDistanceText(distance: distance);
    }
    final ratingText = Text.rich(
      TextSpan(children: ratingSpans),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textScaler: PetType.fixedTextScaler,
      style: meta,
    );
    if (showStars) {
      return Row(
        children: <Widget>[
          if (rating > 0) ...[
            CareRatingStars(rating: rating),
            const SizedBox(width: PetSpacing.s1),
          ],
          Expanded(child: ratingText),
          if (distance.isNotEmpty) ...[
            const SizedBox(width: PetSpacing.s2),
            CareStoreDistanceText(distance: distance),
          ],
        ],
      );
    }
    if (distance.isEmpty) return ratingText;
    // 评分行与距离共用同一份 meta 样式，按字母基线对齐（不同字重的行盒高度
    // 理论上有细微差异，用 baseline 对齐比顶部对齐更稳）。
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(child: ratingText),
        const SizedBox(width: PetSpacing.s2),
        CareStoreDistanceText(distance: distance),
      ],
    );
  }
}

/// 门店卡的距离读数：`⌖ 859m`。
///
/// 用户口径（2026-11-05）：附近门店的「距离」要有一档明确的大小，不能混在评分
/// 文案里读不出来。这里把距离从评分行的 [PetType.micro] 提到 [PetType.caption]、
/// 字重 w800 并配一枚小定位图标；附近门店卡与门店详情页信息卡共用这一份，
/// 距离样式只写一遍（AGENTS §56）。
class CareStoreDistanceText extends StatelessWidget {
  const CareStoreDistanceText({required this.distance, super.key});

  final String distance;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          const WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: EdgeInsets.only(right: 2),
              child: Icon(
                LucideIcons.navigation,
                size: 12,
                color: PetColors.textTertiary,
              ),
            ),
          ),
          TextSpan(text: distance),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textScaler: PetType.fixedTextScaler,
      style: const TextStyle(
        color: PetColors.textSecondary,
        fontSize: PetTextSize.caption,
        height: PetTextHeight.title,
        fontWeight: PetTextWeight.heavy,
      ),
    );
  }
}

/// 评分星级：五颗 12dp 小星，按评分就近取整到半颗（4.3 → 4.5）。
///
/// [CareStoreRatingLine.showStars] 与门店详情头部（`_StoreHeaderCard`）共用；
/// 未出分（0）时不画。
class CareRatingStars extends StatelessWidget {
  const CareRatingStars({required this.rating, super.key});

  final double rating;

  static const double _size = 12;

  IconData _iconFor(int index) {
    final rounded = (rating.clamp(0, 5) * 2).round() / 2;
    if (rounded >= index + 1) return LucideIcons.star;
    if (rounded >= index + 0.5) return LucideIcons.starHalf;
    return LucideIcons.star;
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (var index = 0; index < 5; index++)
          Icon(_iconFor(index), size: _size, color: PetColors.rating),
      ],
    );
  }
}

/// 护理项的状态胶囊（原型 `.care-state` 三档 + 「必打」红）：warn 橙 / info 绿 / mute 灰 /
/// danger 红。
///
/// 护理列表与护理笔记顶部状态卡共用这一枚，颜色只此一份；字号 / 高度按页面自己的
/// 字号档传入（默认沿用原型 9 / 16，护理笔记页按参考图 2 用 12 / 20）。
class CareStatePill extends StatelessWidget {
  const CareStatePill({
    required this.label,
    required this.tone,
    this.fontSize = FlowType.micro,
    this.height = 16,
    super.key,
  });

  final String label;
  final CareStateTone tone;

  /// 胶囊文字档 / 胶囊高（默认沿用原型那一档 9 / 16）。护理笔记页按参考图 2 抬字号时
  /// 传入 12 / 20；护理首页的行卡保持默认。
  final double fontSize;
  final double height;

  @override
  Widget build(BuildContext context) {
    final (face, border, ink) = switch (tone) {
      CareStateTone.warn => (
        PetColors.taskSkinRewardSoft,
        PetColors.careWarnLine,
        PetColors.taskSkinReward,
      ),
      CareStateTone.info => (
        PetColors.successSoft,
        PetColors.successLine,
        PetColors.success,
      ),
      CareStateTone.mute => (
        PetColors.taskSkinSurfaceMuted,
        PetColors.taskSkinBorder,
        PetColors.textTertiary,
      ),
      CareStateTone.danger => (
        PetColors.dangerSoft,
        PetColors.coralLine,
        PetColors.danger,
      ),
    };
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: face,
        borderRadius: BorderRadius.circular(PetRadius.xs2 - 1),
        border: Border.all(color: border),
      ),
      // 胶囊只按文字宽度收身：这里不能给 Container 传 `alignment`——带 alignment 的
      // Container 会把子级撑到父级允许的最大宽度，放进拉伸列（疫苗记录弹层）时整枚
      // 胶囊就抻成一条长条。用 widthFactor 1 的 Center 既垂直居中又只占文字宽度。
      child: Center(
        widthFactor: 1,
        child: Text(
          label,
          maxLines: 1,
          textScaler: PetType.fixedTextScaler,
          style: TextStyle(
            color: ink,
            fontSize: fontSize,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ),
    );
  }
}

/// 1dp 虚线分隔（原型里的 `1px dashed`）：4 / 4 的短划。
///
/// 护理流里「预约信息 / 预约单 / 知识分区」的虚线全是同一条，页面不再各画一份
/// （AGENTS §56–§60）；颜色默认取薄荷描边。
class CareDashedDivider extends StatelessWidget {
  const CareDashedDivider({
    this.color = PetColors.taskSkinBorder,
    this.dash = 4,
    this.gap = 4,
    super.key,
  });

  final Color color;
  final double dash;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 1,
      child: CustomPaint(
        painter: _CareDashPainter(color: color, dash: dash, gap: gap),
      ),
    );
  }
}

/// 1dp 虚线圆角描边（原型 `.note-takeaway` 的 `1px dashed var(--coral-line)`）。
///
/// 只画边、不参与布局：子级自己给底色 / 内距；虚线压在子级之上，四角连续。
class CareDashedBorder extends StatelessWidget {
  const CareDashedBorder({
    required this.child,
    required this.radius,
    this.color = PetColors.coralLine,
    super.key,
  });

  final Widget child;
  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _CareDashedRRectPainter(color: color, radius: radius),
      child: child,
    );
  }
}

class _CareDashPainter extends CustomPainter {
  const _CareDashPainter({
    required this.color,
    required this.dash,
    required this.gap,
  });

  final Color color;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    final step = dash + gap;
    var x = 0.0;
    while (x < size.width) {
      final end = x + dash < size.width ? x + dash : size.width;
      canvas.drawLine(Offset(x, 0), Offset(end, 0), paint);
      x += step;
    }
  }

  @override
  bool shouldRepaint(covariant _CareDashPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.dash != dash ||
      oldDelegate.gap != gap;
}

class _CareDashedRRectPainter extends CustomPainter {
  const _CareDashedRRectPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    const dash = 4.0;
    const gap = 3.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = distance + dash < metric.length
            ? distance + dash
            : metric.length;
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CareDashedRRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
