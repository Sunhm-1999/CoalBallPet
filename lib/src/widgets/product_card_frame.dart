import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'home_liquid_glass_rim.dart';
import 'pet_glass_surface.dart';

/// 商品/福利卡统一外层框架：描边底衬 + 圆角裁剪 + 玻璃卡面。
///
/// 商城好物与福利兑换的商品卡共用该骨架，视觉与内容通过参数传入；
/// 后续调整卡片圆角、阴影或描边只改这一处。
///
/// 卡面材质（用户口径 2026-10-08 第二轮：App 整体换成参考图那套「极光底 + 玻璃面」）：
/// 原来是一层**不透明**奶白 `#FFFCFA`，现在换成 [PetGlassSurface] 的**静态玻璃**档——
/// 半透明奶白（[PetColors.productCardFace]，色相与原卡面一致）+ 顶缘受光，极光底透过
/// 卡面浮上来一层。
///
/// 顶缘那道光是**兜底档**；要「光落在指定位置」的卡（福利中心货架商品卡）传 [highlight]，
/// 换成沿卡一圈的定向高光。
///
/// 这里刻意**不做实时背景模糊**（`blurSigma: 0`）：卡面铺在静态极光底上，没有内容可糊；
/// 一屏可见五六张卡，每张各挂一枚 `BackdropFilter` 是白付离屏渲染（与
/// `taskSkinGlassTrack` 同一条口径）。外框那 0.8dp 暖色底衬与落影照旧，卡片轮廓仍由它定。
class ProductCardFrame extends StatelessWidget {
  const ProductCardFrame({
    super.key,
    this.height,
    required this.visual,
    required this.content,
    this.highlight,
  });

  /// 卡片固定高度；**不传时按内容撑高**（「兑换记录」那种单行卡片用它，
  /// 以免为了套骨架而改动既有卡片尺寸）。
  final double? height;

  /// 卡面上部的商品视觉区（固定高度）。
  final Widget visual;

  /// 卡面下部的信息区；调用方传入 `Expanded` 以占满剩余高度。
  final Widget content;

  /// 卡面的**定向高光剖面**（沿卡一圈的扫掠渐变）；不传＝沿用玻璃面自带的
  /// 「整条顶缘受光短线」（[PetGlassSurface.showTopGlint]）。
  ///
  /// 货架商品卡传 [PetColors.productCardHighlight]（上方中间一条主光 + 右侧中间偏上
  /// 一条次光，用户口径 2026-11-29）：那一档要的是「光落在两个位置」，而玻璃面自带的
  /// 是**压满整条顶缘**的一根短线，两者不能并存——传了它就把自带那根让出去。
  /// 绘制实现仍是全 App 唯一那份玻璃边（[HomeLiquidGlassRim]），这里只给剖面。
  final Gradient? highlight;

  @override
  Widget build(BuildContext context) {
    final highlight = this.highlight;
    final face = PetGlassSurface(
      // 静态玻璃：不采样背景（见类注释）。
      blurSigma: 0,
      borderRadius: BorderRadius.circular(21.2),
      fill: PetColors.productCardFace,
      // 卡片轮廓交给外面那 0.8dp 底衬，这里不再画第二道边。
      rimWidth: 0,
      showTopGlint: highlight == null,
      child: Column(children: [visual, content]),
    );
    return Container(
      height: height,
      padding: const EdgeInsets.all(0.8),
      decoration: BoxDecoration(
        color: const Color(0xFFE5E7EB),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C0F172A),
            offset: Offset(0, 9),
            blurRadius: 20,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21.2),
        // 定向高光画在内容**之上**（铺满照片的封面区也必须露出这道光），
        // 半径与卡面裁剪一致，光因此贴着卡内沿一圈走。
        child: highlight == null
            ? face
            : Stack(
                fit: StackFit.expand,
                children: [
                  face,
                  HomeLiquidGlassRim(
                    radius: 21.2,
                    highlight: highlight,
                    // 只留高光那两层：厚度带与四角高光晕是首页模块卡的口径，
                    // 这一族卡的边缘语言只有「一条光 + 0.8dp 底衬」。
                    innerShading: false,
                  ),
                ],
              ),
      ),
    );
  }
}
