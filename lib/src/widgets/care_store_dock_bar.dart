import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'pet_glass_surface.dart';
import 'pet_pressable.dart';
import 'pet_sticker_icon.dart';

/// 置底门店条内容行的高度：一枚 40dp 门店图标。
const double careStoreDockContentHeight = PetSizes.controlSmall;

/// 悬浮条**条身**的高度（不含上下的留白与安全区）：上下一档 12dp 内边距 + 内容行高。
const double careStoreDockHeight =
    careStoreDockContentHeight + PetSpacing.s3 * 2;

/// 悬浮条从正文底边到屏幕底（安全区之外）占用的总高度。
///
/// 正文列表按它给底部留白，滚到最底时最后一张卡停在条的上方，不被条盖住。
const double careStoreDockTotalHeight =
    CareStoreDockStyle.topGap +
    careStoreDockHeight +
    CareStoreDockStyle.bottomGap;

/// 护理页底部常驻的「附近门店」悬浮条（护理笔记 / 日常护理详情共用）。
///
/// 历史：2026-10-27 两页先做成「贴在页底的白卡」，与正文白卡同色同描边，读不出
/// 「已经置底」（用户口径 2026-10-28：「底部这个置底的不是很明显，可以加个底吗」）；
/// 随后改成铺满左右、贴住屏幕底的通栏底栏——置底读出来了，但用户口径 2026-10-28
/// 第二轮（附参考图 2）：「这个置底的方式不是很对，可以参考图2的样式吗」。
///
/// 第二轮按参考图落地成**悬浮底栏**：四周留白、四角全圆、从正文与安全区之间「浮」起来，
/// 不再是一条压着屏幕边的页脚。条内内容与点按行为一行未改——只放模块名 + 一行说明
/// （护理笔记是「看看附近 N 家门店 / 到店做更省心…」，护理详情是「附近门店 / 最近一家
/// 门店」），整条点开门店列表；不放门店价格与套餐。
///
/// 2026-10-28 第三轮（用户口径「置底的这个样式的胶囊后面是透明的啦」）：参考图那条
/// 胶囊**压在正文上**——后面与四周看见的是页面内容，条身自己是半透明玻璃。因此条身
/// 从 97% 白实面换成全 App 唯一那份 `PetGlassSurface`（[CareStoreDockStyle.fill] +
/// 背景模糊 + 发丝白边 + 顶缘受光），两页也把条改回「浮在正文之上」（见
/// `CarePageScaffold.bottomOverlay`）：正文从条后面滚过，滚到最底时最后一张卡仍停在
/// 条上方（各页按 [careStoreDockTotalHeight] 留白）。
class CareStoreDockBar extends StatelessWidget {
  const CareStoreDockBar({
    required this.title,
    required this.detail,
    required this.semanticLabel,
    required this.onTap,
    required this.titleStyle,
    required this.detailStyle,
    super.key,
  });

  /// 第一行（护理笔记「看看附近 N 家门店」/ 护理详情「附近门店」）。
  final String title;

  /// 第二行（护理笔记「到店做更省心，也可以先电话问问」/ 护理详情最近一家门店）。
  final String detail;

  /// 读屏文案：两行合起来的那一句，由各页的文案目录给。
  final String semanticLabel;

  final VoidCallback onTap;

  /// 两行字号档由调用页给：护理详情的字号整体上浮了一档，不能在这一份里写死。
  final TextStyle titleStyle;
  final TextStyle detailStyle;

  @override
  Widget build(BuildContext context) {
    // 条身四周留白：左右一档，下缘让出安全区再抬一档——安全区那一条留在点按区之外。
    // 这圈留白本身**不画任何东西**：压在上面的正文从这里透出来（用户口径
    // 「胶囊后面是透明的」），落影之外就是页面。
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final radius = BorderRadius.circular(CareStoreDockStyle.radius);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        CareStoreDockStyle.sideInset,
        CareStoreDockStyle.topGap,
        CareStoreDockStyle.sideInset,
        safeBottom + CareStoreDockStyle.bottomGap,
      ),
      // 条身走全 App 唯一那份玻璃面：半透明底 + 实时背景模糊 + 发丝白边 + 顶缘受光；
      // 落影仍用这一族的两级暖棕影（上一轮那块 97% 白实面由玻璃面取代）。
      child: PetGlassSurface(
        borderRadius: radius,
        fill: CareStoreDockStyle.fill,
        blurSigma: CareStoreDockStyle.blurSigma,
        shadows: CareStoreDockStyle.shadow,
        // 按压反馈 / 点击热区都跟着悬浮条的圆角走（不再像通栏底栏那样铺到屏幕两边缘）。
        child: PetPressable(
          onTap: onTap,
          borderRadius: CareStoreDockStyle.radius,
          semanticLabel: semanticLabel,
          child: Padding(
            padding: const EdgeInsets.all(PetSpacing.s3),
            child: ConstrainedBox(
              // 一档最小高度（= 门店图标高），两行文案比它高时按文案撑开，不裁字。
              constraints: const BoxConstraints(
                minHeight: careStoreDockContentHeight,
              ),
              child: Row(
                children: <Widget>[
                  // 2026-10-30 用户口径（附「商店.png」）：「看看附近的门店左边的图标
                  // 换为这个」＋「稍微小一点，和别踩坑那个差不多」——成品 3D 贴纸按
                  // 28dp 贴（与护理笔记「别踩坑 · 就医信号」标题左侧那枚同一档），
                  // 40dp 的行槽位不变、图标在其中垂直居中。
                  const PetStickerIcon(PetAssets.careStoreDockIcon, size: 28),
                  const SizedBox(width: PetSpacing.s3),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: PetType.fixedTextScaler,
                          style: titleStyle,
                        ),
                        const SizedBox(height: PetSpacing.s1),
                        Text(
                          detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: PetType.fixedTextScaler,
                          style: detailStyle,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: PetSpacing.s2),
                  const ComicIcon(
                    LucideIcons.chevronRight,
                    size: 20,
                    color: PetColors.textTertiary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
