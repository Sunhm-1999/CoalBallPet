import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/merchant_providers.dart';
import '../merchant/merchant_booking_models.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/profile_shared_widgets.dart';
import '../widgets/profile_utility_widgets.dart';
import 'merchant_booking_page.dart';
import 'merchant_bookings_page.dart';

/// 「我的预约」：「我的」页的**页内二级面**，展示当前账号的商户到店预约单
/// （`GET /furball_home/merchants/bookings`）。
///
/// 2026-11-04 服务端下线旧的护理预约台账接口之后，这一页不再有第二条数据源：内容
/// 本体就是 [MerchantBookingsBody]（状态筛选 + 分页 + 加载 / 失败 / 空三态），本页只
/// 负责页壳（页头 / 页底 / 页内转场），与独立整页 [MerchantBookingsPage] 共用同一份
/// 内容，不再另写一套列表。
class MyAppointmentsPage extends ConsumerWidget {
  const MyAppointmentsPage({super.key, this.onBack, this.embedded = false});

  /// 页内二级面（「我的」→「预约」）模式下的返回：交还给「我的」页的 surface 栈。
  /// 为 null 时按独立整页路由处理（`Navigator.pop`）。
  final VoidCallback? onBack;

  /// 是否作为「我的」页的**页内二级面**渲染：为真时不铺自己的页底（页底由所在页面
  /// 统一提供），打开/返回走页内 surface 转场，与「我的订单」同一套。
  final bool embedded;

  void _back(BuildContext context) {
    final onBack = this.onBack;
    if (onBack != null) {
      onBack();
      return;
    }
    Navigator.of(context).pop();
  }

  /// 进预约单详情；返回后刷新一次列表（取消 / 改约 / 评价都会改状态）。
  Future<void> _openBooking(
    BuildContext context,
    WidgetRef ref,
    MerchantBooking booking,
  ) async {
    await Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => MerchantBookingPage(orderNo: booking.orderNo),
      ),
    );
    if (!context.mounted) return;
    unawaited(ref.read(merchantBookingsProvider.notifier).load());
  }

  /// 「暂无预约」空态块的高度：按可视高度扣掉页头与内容内衬，得到「筛选条以下」
  /// 的剩余高度，让空态在这块里居中（视觉上就是页面上下居中）。
  ///
  /// 组成：`pageHeight` − 安全区 − 页头 76 − content 上内衬 4 −（下内衬 34 + 安全区）
  /// − 筛选条 30 − 筛选条与内容的间距 12。下限 200，避免小屏/横屏算出负值。
  static double _emptyStateHeight({
    required double pageHeight,
    required double safeTop,
    required double safeBottom,
  }) {
    const header = PetSizes.pageHeaderHeight;
    const topInset = 4.0;
    const bottomInset = 34.0;
    const filterBar = 30.0;
    const filterGap = PetSpacing.s3;
    final available =
        pageHeight -
        safeTop -
        header -
        topInset -
        bottomInset -
        safeBottom -
        filterBar -
        filterGap;
    return available < 200 ? 200 : available;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(merchantMessagesProvider);
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      key: const ValueKey('my-appointments-page'),
      backgroundColor: Colors.transparent,
      body: ProfileTextScaleScope(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth < PetLayout.contentMaxWidth
                ? constraints.maxWidth
                : PetLayout.contentMaxWidth;
            return Center(
              child: SizedBox(
                width: width,
                height: constraints.maxHeight,
                child: ProfileUtilityPage(
                  title: messages.bookingsTitle,
                  safeTop: safeTop,
                  safeBottom: safeBottom,
                  onBack: () => _back(context),
                  // 页内二级面不铺自己的页底：页底就是「我的」页那一张（与
                  // 「我的订单」一致），转场时背景不动、只有内容滑入。
                  background: embedded ? null : const PetAppBackground(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      MerchantBookingsBody(
                        messages: messages,
                        // 2026-11-23 用户口径（逐字）：「暂无预约的提示模块应该要在页面
                        // 上下居中显示」——按可视高度把「筛选条以下」的可用高度算给空态块，
                        // 让「暂无预约」在这一块里居中（不用 fillViewport + Expanded：
                        // 筛选条是横向 ListView，IntrinsicHeight 撑不住它）。
                        emptyHeight: _emptyStateHeight(
                          pageHeight: constraints.maxHeight,
                          safeTop: safeTop,
                          safeBottom: safeBottom,
                        ),
                        onOpen: (booking) =>
                            unawaited(_openBooking(context, ref, booking)),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
