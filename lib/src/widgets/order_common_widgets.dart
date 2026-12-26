import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_directed_edge_light.dart';

import '../theme/pet_typography.dart';

/// 订单卡的**卡面材质**（用户口径 2026-11-01：「订单卡片样式要 iPhone 的高级感，尺寸不变」）。
///
/// 与 [OrderCardFrame] 的几何分开收口：这里只有颜色、渐变与光边，
/// **几何（内边距 / 圆角 / 描边宽 / 卡片尺寸）一律不在这里改**——
/// 「尺寸不变」是这次改版的硬口径，几何留 [OrderCardFrame] 一处，材质只这一份。
///
/// 面不是一块死板的纯色，而是「奶白瓷面 + 一点自上而下的受光」：
/// 白光落在上缘（[surfaceTop]），往下收到暖一档的 [surfaceBottom]；轮廓由
/// 1dp 的 [border]（暖棕 8%）勾出，比改造前那条 `#EEE1DA` 更轻、更「刻」。
///
/// 落影沿用全 App 卡片投影的暖棕 `5D3A2B` 两级档
/// （[PetShadows.lookLibraryCard] 同一族：贴地一层 + 环境一层），
/// 不引入新色相。
abstract final class OrderCardStyle {
  /// 卡面受光渐变的亮端（上缘）。
  static const surfaceTop = Color(0xFFFFFFFF);

  /// 卡面受光渐变的暗端（下缘，比亮端暖一档）。
  static const surfaceBottom = Color(0xFFF5F8FC);

  /// 那层「自上而下」的受光：角度接近竖直、只偏一点点，读成顶光而不是斜切。
  static const surfaceGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[surfaceTop, surfaceBottom],
  );

  /// 卡面描边：暖棕 8%。比原来那条 `#EEE1DA` 淡一档，轮廓更像「刻出来的」。
  static const border = Color(0x0E0F172A);

  /// 描边宽度。**改造前后同为 1**：卡内可用宽 = 卡宽 − 2×内边距 − 2×描边宽，
  /// 动这里就会连带移动内容的横向位置。
  static const borderWidth = 1.0;

  /// 卡内的圆角块（分类小图标位）：底衬与圆角。
  static const iconTileRadius = 17.0;

  /// 圆角块兜底分支的底（素材缺失时用）。
  static const iconTileFallbackGradient = LinearGradient(
    colors: <Color>[Color(0xFFDCEEEE), Color(0xFFFFE8C7)],
  );

  /// 圆角块兜底分支里那个字的墨色。
  static const iconTileFallbackInk = Color(0xFF5C8C88);

  // —— 边光（`PetDirectedEdgeLight` 的三段取值）——
  //
  // 与「当前毛球」那块暖白瓷面同一套语言：[edgeLightTop] / [edgeLightLeft] 是
  // 顶缘与左上那两段纯白定向光，[edgeShade] 是没被光扫到的下缘 / 右侧那条极弱暗边。
  // 取值直接对齐 `PetColors.pointsCapsuleEdge*`（同一枚瓷面语言），只是不走那三枚
  // token 的名字——它们属于「毛球余额胶囊」那一家族，订单卡借的是同一套光，
  // 不是同一个组件。

  /// 顶缘受光那一段的亮端（纯白）。
  static const edgeLightTop = Color(0xFFFFFFFF);

  /// 左缘受光那一段的亮端（70% 白）。
  static const edgeLightLeft = Color(0xB3FFFFFF);

  /// 下缘 / 右侧的极弱暗边（16% 暖棕）。
  static const edgeShade = Color(0x29A53A21);
}

/// 订单号的**展示串**：超过 [maxLength] 位走中段省略（首 [head] 位 + … + 末 [tail] 位）。
///
/// 为什么是中段而不是尾部省略：订单号末几位才是用户嘴里那个「尾号」，
/// 尾省略会把唯一能对上的那一段吃掉。短的订单号（或契约外形态）原样返回，
/// 不做任何截断。
///
/// **只影响展示**：复制按钮写进剪贴板的始终是订单号原样全串。
///
/// 2026-10-29 从 `profile_orders_widgets.dart` 的私有实现提到这里：预约单详情页
/// （`care_order_page.dart`）的「订单号」行要用同一条口径，两处共用一个实现（§58）。
String formatOrderNoForDisplay(
  String orderNo, {
  int maxLength = 18,
  int head = 8,
  int tail = 6,
}) {
  if (orderNo.length <= maxLength) return orderNo;
  return '${orderNo.substring(0, head)}…'
      '${orderNo.substring(orderNo.length - tail)}';
}

/// 订单页族**唯一一份暖白瓷面卡容器**（材质见 [OrderCardStyle]）。
///
/// 三个消费方共用这一份：①「我的订单」列表卡（`ProfileOrderCard`，2026-11-01 起的
/// 口径）；② 订单详情页顶部那张「状态 + 金额 + 商品」hero；③ 详情页「订单信息」区块。
/// ②③ 是本次任务按用户口径「详情页也要有 iPhone 的高级感、且没有重复信息」收进来的
/// ——改造前详情页两块用的是另一套白（`#FFFDFB` 实色 + `#EEE1DA` 描边、无落影），
/// 与列表卡点进来是同一条订单却是两种材质；收进这里之后两页只有一张卡面语言
/// （AGENTS §56/§58：同一结构已出现第二处就先收敛，不许先复制）。
///
/// [padding] 默认 14：**列表卡的几何是既有口径的硬约束**（卡片高度有守卫），
/// 详情页两块按 4 的倍数落在 16。描边宽 / 圆角 / 渐变三样一律不给参数——它们就是
/// 「同一块瓷面」的定义，放开就等于允许各页再长出第二套材质。
class OrderCardFrame extends StatelessWidget {
  const OrderCardFrame({
    super.key,
    required this.child,
    this.height,
    this.boxShadow,
    this.padding = _defaultPadding,
    this.edgeLight = false,
  });

  /// 列表卡沿用至今的内边距（卡内可用宽 = 卡宽 − 2×本值 − 2×描边宽）。
  static const double _defaultPadding = 14;

  final Widget child;
  final double? height;
  final List<BoxShadow>? boxShadow;
  final double padding;

  /// 是否压一层 [PetDirectedEdgeLight]（顶缘与左上那两段纯白定向光）。
  ///
  /// **默认关**：光边层与两级暖影都住在卡片边界那一圈，叠在一起是「光绕着影子描了
  /// 一圈」，在浅底上会读出一条脏边。列表卡本来就是这个叠法（2026-11-01 那次改版
  /// 就是这么定的，几何与观感都不动），照旧传 `true` 保留；详情页两块只走
  /// 「暖白瓷面 + 两级暖影」——iOS 分组卡本来也没有内描边高光，而 hero 里那笔
  /// 24 号大金额已经足够立起这一块。
  ///
  /// 光边是 `@P` 层、外沿贴边，**不占版面**——卡的宽高与内部可用宽一个像素都不动。
  final bool edgeLight;

  @override
  Widget build(BuildContext context) {
    final surface = Container(
      height: height,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        gradient: OrderCardStyle.surfaceGradient,
        border: Border.all(
          color: OrderCardStyle.border,
          width: OrderCardStyle.borderWidth,
        ),
        borderRadius: BorderRadius.circular(PetRadius.card),
        boxShadow: boxShadow,
      ),
      child: child,
    );
    if (!edgeLight) return surface;
    return Stack(
      children: [
        surface,
        const Positioned.fill(
          child: PetDirectedEdgeLight(
            radius: PetRadius.card,
            topLight: OrderCardStyle.edgeLightTop,
            leftLight: OrderCardStyle.edgeLightLeft,
            shade: OrderCardStyle.edgeShade,
          ),
        ),
      ],
    );
  }
}

/// 订单详情区块统一容器：**暖白瓷面卡 + 小标题 + 内容**。
///
/// 卡面就是 [OrderCardFrame] 那一块（同一份渐变 / 描边 / 圆角 + 两级暖棕落影），
/// 本类只加「标题 → 内容」这一小段版式，不再自己写一份底色与描边——
/// 改造前这里是 `#FFFDFB` 实色 + `#EEE1DA` 描边、**没有落影**，与列表卡点进来的
/// 那张瓷面卡不是一个白（用户口径（本次任务）：详情页要 iPhone 的高级感）。
///
/// 默认标题样式（用户口径（本次任务）：「订单详情页的订单信息内文本整体很小，请调大；
/// 商品信息内的文本也偏小」＋「没有重复信息」）：本次已由 [PetType.body]（16）/ w900 /
/// 主墨色**改为小标题档**（[PetType.compactButton] 13 / w800 / [PetType.fixedTextScaler]）。
/// 理由：标题与正文同为 16 时，卡内所有文字一个重量，读起来是「一堆同权重的文字」；
/// iOS 内嵌分组列表的分区标题本来就比行内容**小一档**，靠字重与位置分层。
/// 「商品信息」整块已在本次任务里并入详情页 hero（那一行信息本来就与 hero 里的商品行
/// 重复），所以本组件现在只有「订单信息」一个消费方。
class OrderDetailSectionFrame extends StatelessWidget {
  const OrderDetailSectionFrame({
    super.key,
    required this.title,
    required this.child,
    this.margin,
    this.width,
    this.titleStyle = const TextStyle(
      color: PetColors.text,
      fontSize: PetTextSize.label,
      fontWeight: PetTextWeight.heavy,
    ),
    this.textScaler = PetType.fixedTextScaler,
  });

  final String title;
  final Widget child;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final TextStyle titleStyle;
  final TextScaler textScaler;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: OrderCardFrame(
        padding: PetSpacing.s4,
        boxShadow: PetShadows.lookLibraryCard,
        child: SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, textScaler: textScaler, style: titleStyle),
              const SizedBox(height: PetSpacing.s3),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
