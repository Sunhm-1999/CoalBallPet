import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../orders/device_service_package_models.dart';
import '../orders/orders_models.dart';
import '../pages/profile_page_widgets.dart';
import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'furball_toast.dart';
import 'order_common_widgets.dart';
import 'pet_flat_button.dart';
import 'pet_pressable.dart';
import 'pet_sticker_icon.dart';
import 'profile_formatters.dart';

import '../theme/pet_typography.dart';

/// 「实付金额」那种**读数**用的数字排布：等宽数字（`￥1,288` 与 `￥12` 的位数
/// 对齐时小数点不跳）。只改数字的字宽，不改字号 / 字重 / 行高。
const List<FontFeature> orderAmountFontFeatures = <FontFeature>[
  FontFeature.tabularFigures(),
];

/// 订单分类的**小图标块**：实色渐变底板 + 单色负形图形，62dp。
///
/// 沿革：2026-11-01 需求方按分类各出了一张小图标（会员卡 / 毛线球 / 相机+云 / 小票），
/// 替下更早那块「浅青→奶油渐变底 + 会/球/服/单 一个字」的字块；2026-12 图标口径整体
/// 换成**实色渐变扁平 + 单色负形图形**，四张 320×320 的漫画贴纸位图随之下线——它们是
/// 「平涂底 + 暖墨勾线 + 第二/第三种颜色细节」，正是这一轮要收掉的画法。
///
/// 现在四类各取一支底板色相（会员=紫、毛球=橙红、设备云服务=天蓝、契约外=暖灰）与
/// 一枚字形（奖章 / 硬币 / 云 / 小票），由 [ComicIcon] 画成「渐变底板 + 暖白负形」，
/// 与底栏、分签、其余图标是同一份实现（§57：不留第二套图标画法）。
///
/// 几何仍是 62dp 方块（原来那条 `size` 参数一行未动），因此卡片高度与右侧文案的
/// 起点都不变。
class OrderCategoryIcon extends StatelessWidget {
  const OrderCategoryIcon({required this.category, this.size = 62, super.key});

  final OrdersUserOrderCategory category;

  /// 方块边长；卡片与订单详情都传默认值 62。
  final double size;

  @override
  Widget build(BuildContext context) {
    final face = switch (category) {
      OrdersUserOrderCategory.membership => PetColors.iconFaceViolet,
      OrdersUserOrderCategory.points => PetColors.iconFaceCoral,
      OrdersUserOrderCategory.deviceService => PetColors.iconFaceSky,
      OrdersUserOrderCategory.care => PetColors.iconFaceSky,
      OrdersUserOrderCategory.unspecified => PetColors.iconFaceStone,
    };
    final glyph = switch (category) {
      OrdersUserOrderCategory.membership => LucideIcons.award,
      OrdersUserOrderCategory.points => LucideIcons.badgeDollarSign,
      OrdersUserOrderCategory.deviceService => LucideIcons.cloud,
      OrdersUserOrderCategory.care => LucideIcons.hospital,
      OrdersUserOrderCategory.unspecified => LucideIcons.receiptText,
    };
    return ComicIcon(glyph, size: size, color: face, plate: true);
  }
}

/// 我的页订单卡：展示使用法币购买会员或毛球的真实订单。
///
/// 卡面信息来自 [OrdersUserOrder]，文案映射见本文件底部辅助函数。
/// 待支付且未超过支付窗口的订单在卡底右侧提供「取消订单」文字按钮与「去支付」
/// 珊瑚胶囊（回调分别由 [onCancel] / [onPay] 提供）；已过期订单不再提供操作入口。
///
/// 版式：自上而下是**内容行**（分类图标 + 商品名 / 规格 / 状态文本 + 右侧垂直
/// 居中的金额读数）→ 可选的右侧操作簇。操作簇靠右成组，不再让两个实底按钮分居
/// 卡片两端。
///
/// 卡面材质与分类小图标见 [OrderCardStyle] / [OrderCategoryIcon]。
class ProfileOrderCard extends StatelessWidget {
  const ProfileOrderCard({
    required this.order,
    required this.messages,
    required this.onTap,
    this.onPay,
    this.onCancel,
    this.cancelLoading = false,
    super.key,
  });

  final OrdersUserOrder order;
  final ProfileMessageCatalog messages;
  final VoidCallback onTap;

  /// 去支付回调；只有待支付订单（未过期）且回调非空时才渲染按钮。
  final VoidCallback? onPay;

  /// 取消订单回调；仅在待支付且回调非空时渲染按钮。
  final VoidCallback? onCancel;

  /// 取消请求进行中：按钮显示 loading 并禁用。
  final bool cancelLoading;

  bool get _expired => order.state == OrdersUserOrderPaymentState.expired;

  /// 已过期与已取消都是终态，状态字统一走中性暖灰，不再用品牌珊瑚色提示可操作。
  bool get _mutedState =>
      _expired || order.state == OrdersUserOrderPaymentState.canceled;

  @override
  Widget build(BuildContext context) {
    // 规格行（商品名下面那行）**无论有没有内容都要占住同一行高**（用户口径
    // 2026-11-19：「每个订单的卡片样式大小应该是一样的」），实现见 [_OrderSpecSlot]。
    final specLine = _orderSpecLine(order, messages);
    return PetPressable(
      onTap: onTap,
      semanticLabel: messages.orderSemantic(_orderName(order, messages)),
      borderRadius: PetRadius.card,
      // 卡片本体关闭按压缩放/下沉：去支付按钮嵌在卡片内，按下按钮时外层
      // GestureDetector 也会收到 tapDown，若不关闭会把整卡带动下沉。按压
      // 反馈只保留在「去支付」按钮上，点击卡片其余区域仍正常进入详情。
      feedback: PetPressFeedback.none,
      // 卡面与边光整块收进共享的 `OrderCardFrame`（本次任务：详情页 hero 与
      // 「订单信息」也用同一份瓷面，第二处出现时先收敛，AGENTS §56/§58）；
      // 几何仍是列表卡原来那一套——内边距 14（[OrderCardFrame] 默认值）、
      // 圆角 [PetRadius.card]、描边 [OrderCardStyle.borderWidth]，卡片高度不变。
      child: OrderCardFrame(
        key: ValueKey('profile-order-${order.orderNo}'),
        boxShadow: PetShadows.lookLibraryCard,
        edgeLight: true,
        child: Column(
          children: [
            // 用户口径 2026-11-05（三件事一起改）：
            // ① 金额从卡底右下一行挪到**垂直方向正中间**——与分类图标、商品名同排，
            //    在整卡内容区里居中（改造前它单独占一行，压在右下角）；
            // ② 状态文本（待支付 / 已过期 / 已支付…）从卡顶右上角挪到**订单内容文本
            //    的下方**，跟着商品名与规格走；
            // ③ 订单号（含复制入口）整行退到卡片**左下角**——这一行已在本次任务里
            //    按用户口径整行去掉（见下方注释）。
            Row(
              children: [
                // 卡内图标块比订单详情页那枚小一档：列表卡右栏只剩「商品名 + 规格 +
                // 状态」三行，过大的方块会独自把卡顶高（用户口径 2026-10-14：「卡片
                // 整体高度可以缩一下」）。2026-10-30 用户口径：「我的订单页面所有的
                // 图标都太大了」——52 → **40**，与详情页统一。
                _OrderLeadingIcon(order: order, size: 40),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    // 商品名下方原本还有一行金额，与卡底右下的支付读数重复
                    // （同一笔订单同一个数字，一屏两张卡就是四处金额）。按用户
                    // 口径 2026-10-14 去掉，金额只保留右侧那一处。
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _orderName(order, messages),
                        textScaler: TextScaler.noScaling,
                        // 商品名**固定一行**（超长省略）：折行会把这张卡顶高一整行，
                        // 一屏里的卡片就又会高矮不一（本次任务：卡高必须一致）。
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          // 用户口径 2026-11-02（第二轮）：「卡片内中间文本太小」——
                          // 商品名由 13 抬到 [PetType.bodyLarge]（16，卡片标题那一档），
                          // 下面那行说明抬到 [PetType.caption]（12）。
                          fontSize: PetTextSize.bodyLarge,
                          height: PetTextHeight.body,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                      // 商品副标题只在它带来名称里没有的信息时才显示
                      // （设备云服务的服务端描述与名称重复，会员只留「每月到账」，
                      // 毛球充值的数量是独有信息）。判据见 [_orderSpecLine]——
                      // 订单详情 hero 商品行的第二行走的是同一份判据。
                      //
                      // 2026-11-19 用户口径（逐字）：「每个订单的卡片样式大小应该是
                      // 一样的」——差异就来自这里：这行原本是 `if (detail != null)`
                      // 条件渲染，会员 / 设备云服务这类「副标题与名称重复」的订单整行
                      // 不渲染，卡就矮一行（同一屏两张卡一眼能看出高矮）。现在改成
                      // **恒定槽位**：有内容写字，没内容留白，行高不变。
                      const SizedBox(height: 5),
                      _OrderSpecSlot(text: specLine),
                      // 状态文本：跟着商品名 / 规格往下排（用户口径 2026-11-05）。
                      const SizedBox(height: 5),
                      Text(
                        _orderStateLabel(order.state, messages),
                        textScaler: TextScaler.noScaling,
                        // 与商品名同一个理由：状态字永远一行，不能把卡顶高。
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _mutedState
                              ? const Color(0xFF4B5563)
                              : PetColors.coralDeep,
                          fontSize: PetTextSize.micro,
                          height: PetTextHeight.body,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                // 金额读数：与左侧内容块**同排并在整卡里垂直居中**（用户口径
                // 2026-11-05「金额挪到垂直方向正中间」）。Row 默认
                // `crossAxisAlignment: center`，行的最高项是左侧内容块，所以这一列
                // 自然落在内容区的纵向中线上。
                //
                // 只留数值（用户口径（本次任务）：「订单卡片内去掉『金额』文字」）：
                // 改造前这里是「金额 ￥xx」两段富文本，前面的标签由
                // `messages.paidAmountLabel` 给出。本次任务把详情页那处合计行也一并
                // 去掉（金额下沉到详情页 hero 右上角唯一一处大金额），该文案字段
                // 因此**全仓再无渲染点**（`ProfileMessageCatalog` 里保留着，
                // 见它的字段注释）。字号 / 字重 / 等宽数字逐项沿用改造前那半段读数，
                // 因此卡的右缘与行高都不动。
                Text(
                  _orderPrice(order, messages),
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.heavy,
                    fontFeatures: orderAmountFontFeatures,
                  ),
                ),
              ],
            ),
            // 卡底那行订单号（「订单号 xxxx」+ 复制入口）按用户口径（本次任务）
            // 「订单卡片下方的订单号去掉」整行去掉：卡面只剩内容行 + 可选的
            // 「去支付」按钮，卡片因此比改造前矮一行。订单号本身没有丢——订单详情
            // 「订单信息」区的订单编号一行仍在（带复制入口）。
            //
            // 待支付（未过期）订单的去支付入口：点击回调由页面执行续付拉起，
            // 按钮点击与卡片点击互不冲突（按钮自身的 GestureDetector 优先消费）。
            //
            if (onCancel != null || onPay != null) ...[
              const SizedBox(height: 10),
              // 2026-10-28 用户口径：列表卡操作改成右侧操作簇——「取消订单」降级为
              // 危险文字按钮，「去支付」保留珊瑚胶囊；两者靠右成组，不再用 Spacer
              // 把两个实底按钮顶到卡片两端。Wrap 负责英文长文案换行，避免溢出。
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (onCancel != null)
                      // PetFlatButtonFace 的面片带 alignment，在 Wrap 的有界宽度里
                      // 会铺满一整行；用 IntrinsicWidth 锁回「文字 + 内边距」的宽度。
                      IntrinsicWidth(
                        child: PetFlatButton(
                          key: ValueKey(
                            'profile-order-cancel-${order.orderNo}',
                          ),
                          label: messages.cancelOrderLabel,
                          tone: PetFlatButtonTone.dangerGhost,
                          height: 44,
                          fontSize: PetTextSize.caption,
                          fontWeight: PetTextWeight.bold,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                          ),
                          loading: cancelLoading,
                          onTap: cancelLoading ? null : onCancel,
                          semanticLabel: messages.cancelOrderLabel,
                        ),
                      ),
                    if (onPay != null)
                      IntrinsicWidth(
                        child: PetFlatButton(
                          key: ValueKey('profile-order-pay-${order.orderNo}'),
                          label: messages.payNowLabel,
                          tone: PetFlatButtonTone.primary,
                          height: 34,
                          fontSize: PetTextSize.caption,
                          fontWeight: PetTextWeight.heavy,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                          ),
                          onTap: cancelLoading ? null : onPay,
                          semanticLabel: messages.payNowLabel,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 订单卡正文里**规格行那一格**：恒定行高，有没有内容都占位。
///
/// 为什么要有这一层（用户口径 2026-11-19，逐字）：「每个订单的卡片样式大小应该是
/// 一样的」——改造前这一行按 `_orderSpecLine` 的判据**条件渲染**：会员（名称里已经
/// 写了周期）与设备云服务（服务端描述与名称重复）的订单整行不渲染，卡就比有副标题
/// 的订单（毛球充值、护理预约等）矮一行；一屏里混着两种订单时，卡片的发现框高矮
/// 不一，看着像两套卡。
///
/// 几何：槽位高 = [PetTextSize.caption] × [PetTextHeight.body]（18dp），与这一行
/// 有文字时的行盒**逐像素同高**（同一份字号 + 行高），因此有 / 无副标题的订单卡
/// 高度完全一致，正文块的三行（商品名 / 规格 / 状态）在所有卡上落在同一组纵坐标。
///
/// 内容超长时省略（[TextOverflow.ellipsis]）而不是折行：折行会顶高一整行，等于
/// 把这一层要保证的一致高度又还回去了。
class _OrderSpecSlot extends StatelessWidget {
  const _OrderSpecSlot({required this.text});

  /// 规格文案；null = 这张订单没有名称之外的规格信息（槽位留白）。
  final String? text;

  @override
  Widget build(BuildContext context) {
    final line = text;
    return SizedBox(
      height: PetTextSize.caption * PetTextHeight.body,
      width: double.infinity,
      child: line == null
          ? null
          : Text(
              line,
              textScaler: TextScaler.noScaling,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: PetColors.textWarmMuted,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
              ),
            ),
    );
  }
}

/// 订单号读数左侧那枚**小复制按钮**（最初口径：「订单号右边增加个复制按钮，
/// 点击后即可复制订单号」；本轮排版调整后落在读数左侧）。
///
/// 行为：把**原样**的 32 位商户订单号写进系统剪贴板，并弹一枚全局 toast 回执
/// （`Clipboard.setData` + [showFurballToast]，与设备设置页那行「设备编号」末尾的
/// 复制入口同一条路径）。不复用页面里的续付 / 详情回调：这一下点击只做复制。
///
/// **唯一消费方**是订单详情「订单信息」区的订单编号一行（用户口径：「订单详情的订单
/// 编号加个复制按钮，点击后复制订单号」）。
///
/// 几何：可见图标 [iconSize]15dp（与同一行读数同量级），触控区 [tapSize]40 宽 ×
/// [tapHeight]44 高。本次任务把触控区由 32×32 抬到 `PetSizes.touchTarget` 那一档：
/// 改造前它只有 32×32（理由是「这一行只有 22.7dp 高，抬到 44 会把行顶高一倍」），
/// 而同一枚按钮在「我的订单」列表卡上本来就是 28×28、两边都不达标；
/// 现在这一行的行高已经抬到 44（读数列统一按最小触控区排版），
/// 32 与 44 **不再影响行高**，所以直接补到无障碍档位（AGENTS §54）。
///
/// 手势：自己那层 `HitTestBehavior.opaque` 的 `GestureDetector` 先消费掉这一下；
/// 这一行落在订单详情里、没有外层整卡点击区，因此这一下只做复制。
class _OrderNoCopyButton extends StatelessWidget {
  const _OrderNoCopyButton({
    required this.orderNo,
    required this.messages,
    super.key,
  });

  /// 服务端下发的商户订单号（原样复制，不做任何拼接 / 截断）。
  final String orderNo;

  final ProfileMessageCatalog messages;

  /// 触控区宽（可见图标居中摆在里面）。
  ///
  /// 宽度不比高度（40 < 44）：这一枚是**读数左侧**的行内控件，占满 44 会把读数
  /// 往左再挤 4dp；图标 15 居中，40 已经有 ±12.5 的余量。
  static const double tapSize = 40;

  /// 触控区高：与同一行读数一起撑到全 App 的最小触控档（[PetSizes.touchTarget]）。
  static const double tapHeight = PetSizes.touchTarget;

  /// 可见图标边长。
  static const double iconSize = 15;

  void _copy(BuildContext context) {
    unawaited(Clipboard.setData(ClipboardData(text: orderNo)));
    showFurballToast(
      context,
      message: messages.orderNoCopied,
      duration: const Duration(milliseconds: 1500),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: messages.orderNoCopyLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _copy(context),
        child: const SizedBox(
          width: tapSize,
          height: tapHeight,
          child: Center(
            child: ComicIcon(
              LucideIcons.copy,
              size: iconSize,
              // 弱化灰（[PetColors.textTertiary]）：复制入口是附注级控件，
              // 不抢同一行订单号读数的墨色。
              color: PetColors.textTertiary,
            ),
          ),
        ),
      ),
    );
  }
}

/// 我的页订单详情内容：**hero（状态 + 金额 + 商品）+ 订单信息**两张卡。
///
/// 用户口径（本次任务）：「订单详情页面现在不好看，请帮我美化一下，要求 iPhone 高级感，
/// 且没有重复信息」。落在结构上就是两件事——
///
/// **① 去重（改造前同一屏最多三处重复）**
/// * 金额原本**两处**：商品信息区一行读数 +「订单信息」合计行「金额 ￥xx」。
///   本次下沉成 hero 右上角**唯一一处**大金额（金额是这一页唯一的主体，
///   压在 24 号字上就不再需要「金额」这个标签，`messages.paidAmountLabel` 因此
///   在这一页不再渲染）。
/// * 状态原本**两处**：hero 的大字 +「订单信息」支付方式行（待支付时那行的值
///   兜底成 `messages.pendingPaymentLabel`，与 hero 说的是同一句话）。本次只留 hero，
///   支付方式行未支付时显示 `—`（那是**字段**没有值，不是状态复述）。
/// * 商品原本**两处**：hero 一行 +「商品信息」一整块（三个子项里名称与规格都重复）。
///   本次把整块删掉、商品行并入 hero，「商品信息」这个区块标题随之不再存在。
///   去重判据仍走 [_orderSpecLine]：只有名称里没有的信息（会员的「每月到账 N 毛球」、
///   毛球充值的数量）才占第二行，与列表卡共用同一份。
///
/// **② iPhone 高级感**（不靠加装饰，靠层级与材质）
/// * **一个主体**：金额 [PetType.page]（24）/ w800 + 等宽数字（`orderAmountFontFeatures`），
///   整页最大最重的一处读数。
/// * **材质统一**：两块都是 [OrderCardFrame] 的暖白瓷面 + [PetShadows.lookLibraryCard]
///   两级暖影——与「我的订单」列表卡**同一块卡面**（列表点进来是同一张卡）。
///   改造前详情页用的是另一套白（`#FFFDFB` 实色 + `#EEE1DA` 描边、无落影，
///   与页脚那条 `#FFFDFB` 还各是一次），本次一并收口。
/// * **色只做状态**：hero 面是暖白瓷，品牌色只出现在那枚状态图标上
///   （见 [_heroStatusAccent]：已支付绿 / 待支付品牌珊瑚 / 已过期中性暖灰），
///   全页不再有大面积品牌色块。
/// * **两端一条轴**：标签一律 [PetColors.textSecondary] 且**左对齐**，读数一律
///   [PetColors.text] + w700 且**右对齐**——标签贴卡片左内边距，读数贴右内边距；
///   带复制按钮的行把按钮排在读数左侧。行与行之间**不画发丝线**，靠 44dp 行高
///   分组（参考图口径）。
/// * **间距归位**：块间距 [PetSpacing.s4]（16）、卡内边距 [PetSpacing.s4]、
///   标题到内容 [PetSpacing.s3]（12），全部落在 `PetSpacing` 的档位上
///   （改造前是 11 / 15 / 22 这种 4 的倍数之外的取值）。
///
/// **行为一行未改**：续付入口仍在页脚（页面宿主给），订单号复制仍走全 App 唯一那份
/// [_OrderNoCopyButton]，页面语义 key（`profile-order-detail-status` /
/// `profile-order-detail-copy-<订单号>`）原样保留。
///
/// 会员与毛球订单没有收货地址与物流轨迹，因此不展示收货信息和订单轨迹区块。
class OrderDetailContent extends StatelessWidget {
  const OrderDetailContent({
    required this.order,
    required this.messages,
    super.key,
  });

  final OrdersUserOrder order;
  final ProfileMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final extra = order.extra;
    final merchantName = extra?.merchantName.trim() ?? '';
    final scheduledAt = extra?.scheduledAt;
    final petName = extra?.petName.trim() ?? '';
    // 这一张卡里**实际会渲染的行**（顺序即版面顺序）。条件行（商家 / 预约时间 / 宠物）
    // 也落在这份数据里，翻页 / 窄屏时字段不会漏。
    final rows = <({String label, String value, Widget? trailing})>[
      (
        label: messages.orderNoFieldLabel,
        // 32 位定长订单号在窄屏读不完，展示走中段省略（首尾都留），
        // 复制出去的值仍是**原样全串**（见 [formatOrderNoForDisplay]）。
        value: formatOrderNoForDisplay(order.orderNo),
        // 订单编号读数左侧的复制入口（用户口径：「订单详情的订单编号加个复制按钮，
        // 点击后复制订单号」）——复用全 App 唯一那份订单号复制按钮。
        trailing: _OrderNoCopyButton(
          key: ValueKey('profile-order-detail-copy-${order.orderNo}'),
          orderNo: order.orderNo,
          messages: messages,
        ),
      ),
      (
        label: messages.orderedAtLabel,
        // 到秒（用户口径：「下单时间不要把秒去掉，保留时分秒」）——走单据页口径的
        // [formatLedgerTimestamp]，「毛球明细」那种一屏几十行的列表仍用
        // [formatLedgerTime] 的到分口径，两者不是同一件事。
        value: formatLedgerTimestamp(order.createdAt),
        trailing: null,
      ),
      (
        label: messages.paymentMethodFieldLabel,
        // 未支付订单同样展示下单时选中的渠道：渠道在创建订单时已经确定，
        // 不能因为还没付钱就空着（用户口径：支付方式那边没有显示内容）。
        value: order.pointAmount > 0
            ? messages.furballPayLabel
            : _paymentName(order.paymentMethod, messages),
        trailing: null,
      ),
      if (merchantName.isNotEmpty)
        (
          label: messages.careMerchantLabel,
          value: merchantName,
          trailing: null,
        ),
      if (scheduledAt != null)
        (
          label: messages.careScheduledLabel,
          value: formatLedgerTimestamp(scheduledAt),
          trailing: null,
        ),
      if (petName.isNotEmpty)
        (label: messages.speciesPetLabel, value: petName, trailing: null),
    ];
    // 行数据只在这里收一次；标签 / 读数 / 可选前置控件都交给 [OrderInfoLine]。
    // 标签左对齐、读数右对齐，行间不再画发丝线（参考图口径）。
    return Column(
      children: [
        _OrderDetailHeroCard(order: order, messages: messages),
        const SizedBox(height: PetSpacing.s4),
        OrderDetailSection(
          title: messages.orderInfoTitle,
          child: Column(
            children: [
              for (final row in rows)
                OrderInfoLine(
                  label: row.label,
                  value: row.value,
                  trailing: row.trailing,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 详情页 hero：**状态 + 金额 + 商品**三件事一张卡。
///
/// 版式（自上而下）：状态行（图标 + 状态字 ←flex→ 金额）→ 状态说明一行 →
/// 商品行（分类小图标 + 商品名 / 规格）。
///
/// 为什么金额与状态同排而不是各占一块：这一页的两个问题（多少钱 / 成没成）本来就是
/// 同一次判断，iOS 账单类页面也这么排——大金额压在右上，状态在左上，眼睛一遍读完；
/// 商品信息退成第二层，不再单独占一张卡（那张卡里三项有两项与这里重复）。
///
/// 字号沿用改造前那一档，**没有为了「高级感」整体改字号**：状态字 16/w800、
/// 状态说明 14、商品名 16/w700、金额 24/w800（唯一由 16 抬上来的一处，
/// 它是本次要立起来的主体）。
///
/// 文本缩放：本卡**不吃 `noScaling`**（与改造前 hero 一致，正文跟着系统字号放大）；
/// 窄屏 / 大字档下状态字与金额同排会先挤到「状态字省略号 + 金额完整」，
/// 因此金额取 `Flexible` 而不是 `Expanded`——钱那个数一个字符都不许少。
class _OrderDetailHeroCard extends StatelessWidget {
  const _OrderDetailHeroCard({required this.order, required this.messages});

  final OrdersUserOrder order;
  final ProfileMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final accent = _heroStatusAccent(order.state);
    final spec = _orderSpecLine(order, messages);
    return OrderCardFrame(
      key: const ValueKey('profile-order-detail-status'),
      boxShadow: PetShadows.lookLibraryCard,
      padding: PetSpacing.s4,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 2026-10-30 用户口径（逐字）：「订单详情页的排版应该也是顶部是图标加已
          // 取消，现在排版不对」——状态头改成与预约单页一致的**居中竖排**：图标在上、
          // 状态字在中、说明文案再下一行；原来那一行「图标 + 状态字 + 金额」的横向
          // 排版整块下线，金额移到下面的商品行右端。
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _OrderStatusMark(state: order.state),
                const SizedBox(height: PetSpacing.s3),
                Text(
                  _orderStateLabel(order.state, messages),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: accent,
                    fontSize: PetTextSize.page,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const SizedBox(height: PetSpacing.s1),
                Text(
                  _orderStateCopy(order.state, messages),
                  // 三行封顶：最长的两句（已过期 / 支付失败）在 320dp 窄屏 + 放大字号下
                  // 会折到四行以上，把 hero 顶得比商品行还高。
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.body,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: PetSpacing.s4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 详情页这枚分类图标同样收到 40：它只负责给商品行一个视觉锚点，
              // 62 / 48 都会把 hero 顶高一档（2026-10-30 用户口径：「我的订单页面
              // 所有的图标都太大了」——与列表卡统一成 40）。
              _OrderLeadingIcon(order: order, size: 40),
              const SizedBox(width: PetSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _orderName(order, messages),
                      // 两行封顶：服务端下发的套餐名可能很长（如「全能 AI · 包年 ·
                      // 高清」），放大字号下不封顶会把商品行顶到图标之外。
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: PetTextSize.body,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                    // 第二行只放**名称里没有的信息**（判据见 [_orderSpecLine]）。
                    if (spec != null) ...[
                      const SizedBox(height: PetSpacing.s1),
                      Text(
                        spec,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: PetColors.textSecondary,
                          fontSize: PetTextSize.label,
                          height: PetTextHeight.title,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: PetSpacing.s3),
              // 全页唯一一处金额读数：从状态行挪到商品行右端，与商品名同一基线。
              Text(
                _orderPrice(order, messages),
                textAlign: TextAlign.end,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.page,
                  height: PetTextHeight.single,
                  fontWeight: PetTextWeight.heavy,
                  fontFeatures: orderAmountFontFeatures,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 订单详情区块：给 [OrderDetailSectionFrame] 补上「整宽」这一条（详情页的所有区块
/// 都铺满正文宽）。
class OrderDetailSection extends StatelessWidget {
  const OrderDetailSection({
    required this.title,
    required this.child,
    super.key,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return OrderDetailSectionFrame(
      title: title,
      width: double.infinity,
      child: child,
    );
  }
}

/// 详情页 hero 左上角那枚状态图标：**它是全页唯一一处带品牌 / 语义色的元素**
/// （hero 面、区块卡面、页脚一律暖白瓷）。
///
/// 取「圆盘 + 图标」而不是只放一枚图标：圆盘给状态一个固定的视觉锚点（无论状态字
/// 两个字还是四个字，行左缘那一处重量不变）；底衬是状态色压到 14% 的浅色，
/// 实色留给图标本身——iOS 状态胶囊就是这个做法（浅底 + 实色符号），
/// 也比「实色圆盘 + 白图标」更轻，不跟右边那笔大金额抢。
class _OrderStatusMark extends StatelessWidget {
  const _OrderStatusMark({required this.state});

  final OrdersUserOrderPaymentState state;

  /// 圆盘直径（图标居中摆在里面）。
  static const double size = 28;

  /// 可见图标边长。
  static const double iconSize = 16;

  /// 成品贴纸档的显示边长（与预约单状态头同一档 56dp）。
  static const double stickerSize = 56;

  @override
  Widget build(BuildContext context) {
    // 2026-10-30 用户口径：「已取消、已支付、待支付的状态按钮使用跟预约单页面一样的」
    // ——这三档直接贴预约单同款成品贴纸（钱包叉 / 钱包勾 / 票据叉），其余状态
    // （退款中 / 已退款 / 失败 / 已过期…）仍走原来的圆盘 + 单色字形。
    final asset = switch (state) {
      OrdersUserOrderPaymentState.pendingPayment =>
        PetAssets.carePendingPaymentIcon,
      OrdersUserOrderPaymentState.paid => PetAssets.carePaidPaymentIcon,
      OrdersUserOrderPaymentState.canceled => PetAssets.careCanceledIcon,
      _ => null,
    };
    if (asset != null) {
      return SizedBox.square(
        dimension: stickerSize,
        child: Image.asset(
          asset,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
        ),
      );
    }
    final accent = _heroStatusAccent(state);
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          // 同色相压到 14%：`withValues` 而不是再写一枚浅色常量——底衬与图标
          // 必须同一个色相，分两处写迟早会漂。
          color: accent.withValues(alpha: 0.14),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: ComicIcon(
            _heroStatusIcon(state),
            size: iconSize,
            color: accent,
          ),
        ),
      ),
    );
  }
}

/// 「订单信息」里的一行：**标签左对齐、读数右对齐**（可选的前置控件）。
///
/// 标签贴卡片左内边距，读数贴右内边距；带复制按钮的行，按钮排在读数左侧，
/// 读数的右缘仍与其它行落在同一条竖线上。行与行之间不画分隔线（参考图口径）。
///
/// 行骨架（标签 + 读数 + 截断 + 左侧插槽）收在本组件一处，不为「多一枚复制按钮」
/// 另写一行同构的行（AGENTS §56/§58）。
///
/// 三级文字层级，**只由颜色与字重区分，不再动字号**：
/// * 标签：14 / 常规 / [PetColors.textSecondary]；
/// * 读数：14 / w700 / [PetColors.text]；
/// * 合计行（[emphasis]，目前**没有消费方**：金额已下沉到 hero 唯一一处）：
///   标签与读数一起上主墨色、读数只再加一档字重。
///
/// 触控与几何：整行最小高度 [PetSizes.touchTarget]——它同时把订单号那枚 40×44 的
/// 复制按钮装进来，不让这一行比其余行高。标签宽度只做 40% 的安全阀，极端字号 /
/// 英文档下退回省略号，不把读数挤成 0 宽。
class OrderInfoLine extends StatelessWidget {
  const OrderInfoLine({
    required this.label,
    required this.value,
    this.emphasis = false,
    this.trailing,
    super.key,
  });

  final String label;
  final String value;

  /// 是否按「合计行」加重一档（标签上主墨色、读数再加一档字重）。
  final bool emphasis;

  /// 读数**左侧的可选前置控件**：目前只有订单编号那一行用（复制按钮）。
  final Widget? trailing;

  /// 标签最多占行宽的比例（只作极端字号档的安全阀）。
  static const _labelMaxShare = 0.4;

  /// 标签样式：14 / 常规 / 次要墨色。
  static const labelStyle = TextStyle(
    color: PetColors.textSecondary,
    fontSize: PetTextSize.label,
    fontWeight: PetTextWeight.regular,
  );

  /// 合计行（[emphasis]）的标签：主墨色 + 一档字重（目前没有消费方）。
  static const _emphasizedLabelStyle = TextStyle(
    color: PetColors.text,
    fontSize: PetTextSize.label,
    fontWeight: PetTextWeight.bold,
  );

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: PetSizes.touchTarget),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Row(
            children: [
              // 标签贴左内边距；宽度只封顶到 40%，正常档取自身宽。
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * _labelMaxShare,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: emphasis ? _emphasizedLabelStyle : labelStyle,
                ),
              ),
              const SizedBox(width: PetSpacing.s3),
              // 右半列：前置控件（复制按钮）+ 读数，整组贴右缘。
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ?trailing,
                    Flexible(
                      child: Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.label,
                          fontWeight: emphasis
                              ? PetTextWeight.heavy
                              : PetTextWeight.bold,
                          // 数值（金额 / 时间 / 订单号）用等宽数字：换行时小数点与位数不跳。
                          fontFeatures: orderAmountFontFeatures,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 订单状态 → hero 的**强调色**（状态图标与状态字共用同一个色相）。
///
/// 走全 App 既有语义色 token，不新增色值（AGENTS §51）：已支付 [PetColors.success]、
/// 待支付用品牌珊瑚 [PetColors.coralDeep]（不是 [PetColors.coral]：14 号字压在暖白瓷面上
/// 要保住对比度，`coralDeep` 本来就是「品牌墨色」那一档）、
/// 已过期 / 其他终态走中性暖灰 [PetColors.textTertiary]。
///
/// 失败 / 退款走 [PetColors.danger]？不走：这一页的失败与退款都不是「需要用户马上
/// 处理的错误」，压在 hero 左上角会成为整页最响的一笔；它们的说明文案已经写清了
/// 结论（「支付未成功，如已扣款请联系客服核实」），图标取中性即可。
Color _heroStatusAccent(OrdersUserOrderPaymentState state) => switch (state) {
  OrdersUserOrderPaymentState.paid => PetColors.success,
  OrdersUserOrderPaymentState.pendingPayment => PetColors.coralDeep,
  _ => PetColors.textTertiary,
};

/// 订单状态 → hero 状态图标的图形（口径与 [ProfileMessageCatalog] 的七档状态一一对应）。
///
/// 全部取 `*_rounded` 家族，与同一行的圆角字体、圆盘底衬同一套语言。
IconData _heroStatusIcon(OrdersUserOrderPaymentState state) => switch (state) {
  OrdersUserOrderPaymentState.paid => LucideIcons.circleCheck,
  OrdersUserOrderPaymentState.pendingPayment => LucideIcons.clock,
  OrdersUserOrderPaymentState.failed => LucideIcons.circleAlert,
  OrdersUserOrderPaymentState.processing => LucideIcons.hourglass,
  OrdersUserOrderPaymentState.refunding => LucideIcons.refreshCw,
  OrdersUserOrderPaymentState.refunded => LucideIcons.undo2,
  OrdersUserOrderPaymentState.expired => LucideIcons.history,
  OrdersUserOrderPaymentState.canceled => LucideIcons.circleX,
  OrdersUserOrderPaymentState.unspecified => LucideIcons.circleHelp,
};

String _orderName(OrdersUserOrder order, ProfileMessageCatalog messages) {
  final membership = order.membership;
  if (membership != null) {
    final period = _periodName(membership.period, messages);
    // 2026-10-27 用户口径：「里面的名称不应该显示什么什么会员呀，而是应该跟铲屎官中心
    // 里面的一样，显示青铜铲屎官、白银铲屎官等等」——会员订单名直接用等级名
    //（[profileMembershipTierLabel]，与铲屎官中心同一份映射），不再走「X会员」那套。
    final tier = _orderTierName(membership.tier, messages);
    return period.isEmpty ? tier : '$tier · $period';
  }
  // 设备套餐：展示名称由服务端目录快照下发（如「7天云回看 · 包月」），不本地拼接。
  final devicePackage = order.devicePackage;
  if (devicePackage != null && devicePackage.name.isNotEmpty) {
    return devicePackage.name;
  }
  if (order.category == OrdersUserOrderCategory.deviceService) {
    return messages.deviceCloudPackageLabel;
  }
  final extra = order.extra;
  if (extra != null && extra.productName.trim().isNotEmpty) {
    return extra.productName.trim();
  }
  return switch (order.category) {
    OrdersUserOrderCategory.points => messages.topUpPointsOrderLabel,
    OrdersUserOrderCategory.care => messages.careOrderLabel,
    _ => messages.orderLabel,
  };
}

String _orderPrice(OrdersUserOrder order, ProfileMessageCatalog messages) {
  if (order.pointAmount > 0) {
    return messages.pointsAmountLabel(
      formatProfilePoints(order.pointAmount, english: messages.isEnglish),
    );
  }
  return formatProfilePriceMinor(order.amountMinor);
}

/// 商品名下面那行**规格文本**：**只保留名称里没有的信息**（用户口径 2026-11-02：
/// 「如果存在重复信息展示，就删掉，否则保留」）。
///
/// 同一份判据服务两处展示——「我的订单」列表卡的商品副标题，与订单**详情页**
/// 「商品信息」区的第二行（用户口径（本次任务）：详情页同样要去重，云回看订单那行
/// 「7 天云回看 · 有效 30 天」跟名称说的是同一件事，整行去掉）。
///
/// * 设备云服务订单：服务端描述（如「7 天云回看 · 有效 30 天」）与名称
///   （「7天云回看 · 包月」）说的是同一件事 → 返回 null，整行不渲染；
/// * 会员订单：名称里已经写了周期（「白银铲屎官 · 月卡」，2026-10-27 起订单档位名直接
///   用铲屎官中心的等级名），只留「每月到账 N 毛球」这句独有的内容；没有赠送毛球时返回 null；
/// * 毛球充值订单：「1000 毛球」是这一件商品上唯一写明数量的地方 → 原样保留；
/// * 其余（契约外分类的兜底）：**不渲染第二行**（用户口径 2026-11-19：「订单里的
///   法币订单是什么？？？去掉」——那行原本兜底成「法币订单」，对用户没有任何信息量）。
///
/// 代价（有意接受）：设备云服务订单不再单独陈列「有效 N 天」——名称里的
/// 「包月 / 包年」已经表达了周期。
String? _orderSpecLine(OrdersUserOrder order, ProfileMessageCatalog messages) {
  if (order.devicePackage != null) return null;
  final extra = order.extra;
  if (extra != null) {
    switch (order.category) {
      case OrdersUserOrderCategory.care:
        final parts = <String>[
          if (extra.merchantName.trim().isNotEmpty) extra.merchantName.trim(),
          if (extra.scheduledAt != null) formatLedgerTime(extra.scheduledAt!),
        ];
        if (parts.isNotEmpty) return parts.join(' · ');
        return null;
      default:
        break;
    }
  }
  final membership = order.membership;
  if (membership != null) {
    if (membership.monthlyPoints <= 0) return null;
    return messages.monthlyPointsLabel(
      formatProfilePoints(
        membership.monthlyPoints,
        english: messages.isEnglish,
      ),
    );
  }
  final points = order.points;
  if (points != null) {
    return messages.pointsAmountLabel(
      formatProfilePoints(points.points, english: messages.isEnglish),
    );
  }
  // 兜底不写字：改造前返回「法币订单」，用户口径 2026-11-19 要求去掉。
  // 列表卡那一行是恒定槽位（[_OrderSpecSlot]），返回 null 只留白、卡高不变。
  return null;
}

String _orderStateLabel(
  OrdersUserOrderPaymentState state,
  ProfileMessageCatalog messages,
) => switch (state) {
  OrdersUserOrderPaymentState.pendingPayment => messages.pendingPaymentLabel,
  OrdersUserOrderPaymentState.paid => messages.paidLabel,
  OrdersUserOrderPaymentState.failed => messages.paymentFailedLabel,
  OrdersUserOrderPaymentState.processing => messages.processingLabel,
  OrdersUserOrderPaymentState.refunding => messages.refundingLabel,
  OrdersUserOrderPaymentState.refunded => messages.refundedLabel,
  OrdersUserOrderPaymentState.expired => messages.expiredLabel,
  OrdersUserOrderPaymentState.canceled => messages.canceledLabel,
  OrdersUserOrderPaymentState.unspecified => messages.unknownStateLabel,
};

String _orderStateCopy(
  OrdersUserOrderPaymentState state,
  ProfileMessageCatalog messages,
) => switch (state) {
  OrdersUserOrderPaymentState.pendingPayment => messages.pendingPaymentCopy,
  OrdersUserOrderPaymentState.paid => messages.paidCopy,
  OrdersUserOrderPaymentState.failed => messages.paymentFailedCopy,
  OrdersUserOrderPaymentState.processing => messages.processingCopy,
  OrdersUserOrderPaymentState.refunding => messages.refundingCopy,
  OrdersUserOrderPaymentState.refunded => messages.refundedCopy,
  OrdersUserOrderPaymentState.expired => messages.expiredCopy,
  OrdersUserOrderPaymentState.canceled => messages.canceledCopy,
  OrdersUserOrderPaymentState.unspecified => messages.unknownStateCopy,
};

/// 会员订单的**等级 id**（`free/gold/platinum/diamond/black`，与铲屎官中心同一套）。
///
/// 后端订单档位与等级 id 的对应见 `pages/profile_page.dart` 的 `_membershipTierId`：
/// `gold → gold`、`platinum → platinum`、`diamond → diamond`、`premium → black`；
/// 这里额外把免费档落成 `free`（订单列表要显示「青铜铲屎官」，而不是「会员」），
/// 未知档返回 null（回退通用文案与分类图标）。
String? _orderTierId(OrdersMembershipTier tier) => switch (tier) {
  OrdersMembershipTier.free => 'free',
  OrdersMembershipTier.gold => 'gold',
  OrdersMembershipTier.platinum => 'platinum',
  OrdersMembershipTier.diamond => 'diamond',
  OrdersMembershipTier.premium => 'black',
  OrdersMembershipTier.unknown => null,
};

String _orderTierName(
  OrdersMembershipTier tier,
  ProfileMessageCatalog messages,
) {
  final tierId = _orderTierId(tier);
  return tierId == null
      ? messages.memberLabel
      : profileMembershipTierLabel(tierId, messages);
}

/// 订单卡的**行首图标**：会员订单显示所在档位的等级徽章（与铲屎官中心同一套素材），
/// 其它分类仍走 [OrderCategoryIcon]。
///
/// 2026-10-27 用户口径：「对应的订单前面的图标就显示对应的等级图标」。
class _OrderLeadingIcon extends StatelessWidget {
  const _OrderLeadingIcon({required this.order, required this.size});

  final OrdersUserOrder order;
  final double size;

  @override
  Widget build(BuildContext context) {
    final membership = order.membership;
    final tierId = membership == null ? null : _orderTierId(membership.tier);
    if (tierId == null) {
      // 2026-10-30 用户口径（附「指甲剪-爪印.png」）：「指甲修剪订单图标用这个」
      // ——护理类订单、商品名写明指甲的，直接贴指甲剪贴纸。
      if (_isNailTrimOrder(order)) {
        return PetStickerIcon(PetAssets.nailTrimOrderIcon, size: size);
      }
      // 2026-10-30 用户口径（附「宠物-洗澡.png」）：「基础洗护类型的订单使用这个
      // 图标」——护理类订单、商品名写明洗护 / 洗澡的，直接贴洗澡小狗贴纸。
      if (_isBathOrder(order)) {
        return PetStickerIcon(PetAssets.bathOrderIcon, size: size);
      }
      // 2026-10-30 用户口径（附「耳朵-清洁.png」）：「这个是耳部清洁的图标」——
      // 护理类订单、商品名写明耳部的，直接贴耳朵滴瓶贴纸。
      if (_isEarOrder(order)) {
        return PetStickerIcon(PetAssets.earOrderIcon, size: size);
      }
      // 2026-10-30 用户口径（附「药剂-驱虫.png」）：「这个是驱虫的订单图标」——
      // 护理类订单、商品名写明驱虫的，直接贴驱虫药剂贴纸。
      if (_isDewormOrder(order)) {
        return PetStickerIcon(PetAssets.dewormOrderIcon, size: size);
      }
      // 2026-10-30 用户口径（附「牙刷-牙齿.png」）：「这个是口腔洁牙的订单的图标」
      // ——护理类订单、商品名写明口腔 / 洁牙的，直接贴牙刷牙齿贴纸。
      if (_isDentalOrder(order)) {
        return PetStickerIcon(PetAssets.dentalOrderIcon, size: size);
      }
      // 2026-10-30 用户口径（附「打针-徽章.png」）：「这个是疫苗订单的」——护理类
      // 订单、商品名写明疫苗的，直接贴打针徽章贴纸（与护理笔记疫苗标题共用素材）。
      if (_isVaccineOrder(order)) {
        return PetStickerIcon(PetAssets.vaccineOrderIcon, size: size);
      }
      // 2026-10-30 用户口径（附「日历-刷子.png」）：「这个是护理预约的」——其余护理类
      // 订单（商品名没写明具体项目，含年度体检）统一贴日历刷子贴纸。
      if (order.category == OrdersUserOrderCategory.care) {
        return PetStickerIcon(PetAssets.careOrderIcon, size: size);
      }
      // 2026-10-30 用户口径（附「毛球.png」）：「增购毛球的订单用这个」——毛球充值
      // 订单直接贴彩色毛线球贴纸。
      if (order.category == OrdersUserOrderCategory.points) {
        return PetStickerIcon(PetAssets.pointsOrderIcon, size: size);
      }
      // 2026-10-30 用户口径（附「Ai.png」）：「全能ai订单都用这个」——全能 AI 套餐
      // （含「全能 AI + 云回看」组合包，名称以全能 AI 为主）贴蓝色 AI 贴纸；放在
      // 云回看判断之前，组合包因此显示 AI 图标。
      if (_isAllRoundAiOrder(order)) {
        return PetStickerIcon(PetAssets.allRoundAiOrderIcon, size: size);
      }
      // 2026-10-30 用户口径（附「云回看.png」）：「云回看订单都用这个」——云回看 /
      // 云存储 / AI + 云回看组合订单一律贴云朵播放贴纸（与通知身份带共用同一枚素材）。
      if (_isCloudPlaybackOrder(order)) {
        return PetStickerIcon(PetAssets.cloudRefreshIcon, size: size);
      }
      return OrderCategoryIcon(category: order.category, size: size);
    }
    return Image.asset(
      profileMembershipTierBadgeAsset(tierId),
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
  }
}

/// 是否「指甲修剪」订单：护理类，且商品名写明指甲（中英两套目录）。
bool _isNailTrimOrder(OrdersUserOrder order) {
  if (order.category != OrdersUserOrderCategory.care) return false;
  final text = (order.extra?.productName ?? '').toLowerCase();
  return text.contains('指甲') || text.contains('nail');
}

/// 是否「基础洗护」（洗澡美容）订单：护理类，且商品名写明洗护 / 洗澡（中英两套目录）。
bool _isBathOrder(OrdersUserOrder order) {
  if (order.category != OrdersUserOrderCategory.care) return false;
  final text = (order.extra?.productName ?? '').toLowerCase();
  return text.contains('洗护') ||
      text.contains('洗澡') ||
      text.contains('bath') ||
      text.contains('grooming');
}

/// 是否「耳部清洁」订单：护理类，且商品名写明耳部（中英两套目录）。
bool _isEarOrder(OrdersUserOrder order) {
  if (order.category != OrdersUserOrderCategory.care) return false;
  final text = (order.extra?.productName ?? '').toLowerCase();
  return text.contains('耳部') || text.contains('耳朵') || text.contains('ear');
}

/// 是否「驱虫」订单：护理类，且商品名写明驱虫（中英两套目录）。
bool _isDewormOrder(OrdersUserOrder order) {
  if (order.category != OrdersUserOrderCategory.care) return false;
  final text = (order.extra?.productName ?? '').toLowerCase();
  return text.contains('驱虫') || text.contains('deworm');
}

/// 是否「口腔洁牙」订单：护理类，且商品名写明口腔 / 洁牙（中英两套目录）。
bool _isDentalOrder(OrdersUserOrder order) {
  if (order.category != OrdersUserOrderCategory.care) return false;
  final text = (order.extra?.productName ?? '').toLowerCase();
  return text.contains('口腔') ||
      text.contains('洁牙') ||
      text.contains('dental') ||
      text.contains('teeth') ||
      text.contains('tooth');
}

/// 是否「疫苗」订单：护理类，且商品名写明疫苗（中英两套目录）。
bool _isVaccineOrder(OrdersUserOrder order) {
  if (order.category != OrdersUserOrderCategory.care) return false;
  final text = (order.extra?.productName ?? '').toLowerCase();
  return text.contains('疫苗') ||
      text.contains('vaccine') ||
      text.contains('shot');
}

/// 是否「全能 AI」订单：套餐类型为全能 AI 或「全能 AI + 云回看」组合，或商品名写明
/// 全能 AI（中英两套目录）。
bool _isAllRoundAiOrder(OrdersUserOrder order) {
  final package = order.devicePackage;
  if (package != null) {
    if (package.packageType == DeviceServicePackageType.allRoundAi ||
        package.packageType == DeviceServicePackageType.allRoundAiAndCloud) {
      return true;
    }
    if (_mentionsAllRoundAi(package.name)) return true;
  }
  return _mentionsAllRoundAi(order.extra?.productName ?? '');
}

bool _mentionsAllRoundAi(String name) {
  final text = name.toLowerCase();
  return text.contains('全能') ||
      text.contains('all-round') ||
      text.contains('all round');
}

/// 是否「云回看」订单：云回看 / 云存储 / 全能 AI + 云回看组合，或商品名写明云回看 /
/// 云存储（中英两套目录）。
bool _isCloudPlaybackOrder(OrdersUserOrder order) {
  final package = order.devicePackage;
  if (package != null) {
    final cloudPackage = switch (package.packageType) {
      DeviceServicePackageType.cloudPlayback3d ||
      DeviceServicePackageType.cloudPlayback7d ||
      DeviceServicePackageType.furballCloudPlayback ||
      DeviceServicePackageType.cloudStorage ||
      DeviceServicePackageType.allRoundAiAndCloud => true,
      _ => false,
    };
    if (cloudPackage) return true;
    if (_mentionsCloud(package.name)) return true;
  }
  return _mentionsCloud(order.extra?.productName ?? '');
}

bool _mentionsCloud(String name) {
  final text = name.toLowerCase();
  return text.contains('云回看') || text.contains('云存储') || text.contains('cloud');
}

String _periodName(
  OrdersMembershipPeriod period,
  ProfileMessageCatalog messages,
) => switch (period) {
  OrdersMembershipPeriod.month => messages.monthCardLabel,
  OrdersMembershipPeriod.quarter => messages.quarterCardLabel,
  OrdersMembershipPeriod.year => messages.yearCardLabel,
  OrdersMembershipPeriod.unknown => '',
};

String _paymentName(
  OrdersPaymentMethod method,
  ProfileMessageCatalog messages,
) => switch (method) {
  OrdersPaymentMethod.wechat => messages.wechatPayLabel,
  OrdersPaymentMethod.alipay => messages.alipayLabel,
  OrdersPaymentMethod.apple => messages.applePayLabel,
  OrdersPaymentMethod.unknown => messages.unknownPaymentLabel,
};
