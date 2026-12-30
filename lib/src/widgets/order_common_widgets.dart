import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

import '../theme/pet_typography.dart';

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

/// 订单页族唯一一份卡片容器：白卡、16dp 圆角、统一轻阴影。
///
/// 三个消费方共用这一份：①「我的订单」列表卡（`ProfileOrderCard`，2026-11-01 起的
/// 口径）；② 订单详情页顶部那张「状态 + 金额 + 商品」hero；③ 详情页「订单信息」区块。
/// 列表卡与详情页两块因此共用同一种白卡外壳，不再因页面不同而换成第二套材质。
///
/// [padding] 默认 14：列表卡沿用既有几何，详情页两块按 4 的倍数落在 16。
class OrderCardFrame extends StatelessWidget {
  const OrderCardFrame({
    super.key,
    required this.child,
    this.height,
    this.padding = _defaultPadding,
  });

  /// 列表卡沿用至今的内边距（卡内可用宽 = 卡宽 − 2×本值 − 2×描边宽）。
  static const double _defaultPadding = 14;

  final Widget child;
  final double? height;
  final double padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: EdgeInsets.all(padding),
      decoration: PetCardDecoration.surface(),
      child: child,
    );
  }
}

/// 订单详情区块统一容器：白卡 + 小标题 + 内容。
///
/// 卡面就是 [OrderCardFrame] 那一块，本类只加「标题 → 内容」版式。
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
