import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 商品/福利卡统一卡片：白卡 + 满铺头图 + 统一轻阴影。
///
/// 商城好物与福利兑换的商品卡共用该骨架，视觉与内容通过参数传入；
/// 后续调整卡片圆角、阴影或描边只改这一处。
class ProductCardFrame extends StatelessWidget {
  const ProductCardFrame({
    super.key,
    this.height,
    required this.visual,
    required this.content,
  });

  /// 卡片固定高度；**不传时按内容撑高**（「兑换记录」那种单行卡片用它，
  /// 以免为了套骨架而改动既有卡片尺寸）。
  final double? height;

  /// 卡面上部的商品视觉区（固定高度）。
  final Widget visual;

  /// 卡面下部的信息区；调用方传入 `Expanded` 以占满剩余高度。
  final Widget content;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: PetCardDecoration.surface(),
      child: Column(children: [visual, content]),
    );
  }
}
