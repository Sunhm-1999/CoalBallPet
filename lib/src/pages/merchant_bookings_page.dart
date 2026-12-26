import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/merchant_providers.dart';
import '../merchant/merchant_booking_models.dart';
import '../merchant/merchant_bookings_notifier.dart';
import '../merchant/merchant_failure.dart';
import '../merchant/merchant_messages.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_toast.dart';
import '../widgets/maoqiu_orb_empty_state.dart';
import '../widgets/order_common_widgets.dart';
import '../widgets/pet_chevron.dart';
import '../widgets/pet_pressable.dart';
import 'care_common.dart';
import 'merchant_booking_page.dart';
import 'merchant_common.dart';
import 'merchant_sheets.dart';

import '../theme/pet_typography.dart';

/// 「我的预约」（契约 §3.8）：状态筛选 + 分页。
///
/// 两种宿主共用同一份内容：
/// - 独立整页（本类，从附近门店页进入）；
/// - 「我的」→「预约」页内二级面（`MyAppointmentsPage` 复用 [MerchantBookingsBody]）。
///
/// 因此内容本体**不自带滚动**（宿主给），与护理那页的结构一致。
class MerchantBookingsPage extends ConsumerWidget {
  const MerchantBookingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(merchantMessagesProvider);
    return CarePageScaffold(
      title: messages.bookingsTitle,
      child: MerchantBookingsBody(
        messages: messages,
        onOpen: (booking) => unawaited(_openAndReload(context, ref, booking)),
      ),
    );
  }

  /// 进详情，回来后刷新一次列表（取消 / 改约 / 评价都会改状态）。
  static Future<void> _openAndReload(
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
}

/// 「我的预约」内容本体（无页头骨架、不自带滚动）。
///
/// 页面在首次依赖变化后拉第一页；从详情返回由宿主重新 `load()`（本组件不监听路由）。
class MerchantBookingsBody extends ConsumerStatefulWidget {
  const MerchantBookingsBody({
    required this.messages,
    required this.onOpen,
    this.emptyHeight = 260,
    super.key,
  });

  final MerchantMessages messages;
  final ValueChanged<MerchantBooking> onOpen;

  /// 空态块的高度：把「暂无预约」的毛球说明放进这么高的一块里居中。
  ///
  /// 2026-11-23 用户口径（逐字）：「暂无预约的提示模块应该要在页面上下居中显示」——
  /// 宿主（`我的预约` 二级面）会按可视高度算好传进来；附近门店那条可滚动宿主不传，
  /// 仍用原来的 260。
  ///
  /// 为什么不用 `fillViewport + Expanded`：筛选条本身是**横向 `ListView`**，而
  /// `ProfileUtilityPage` 的 fillViewport 会给 child 套 `IntrinsicHeight`——viewport
  /// 不支持 intrinsic 尺寸，整页会直接报错变空白。所以这里用显式高度，不引入 flex。
  final double emptyHeight;

  @override
  ConsumerState<MerchantBookingsBody> createState() =>
      _MerchantBookingsBodyState();
}

class _MerchantBookingsBodyState extends ConsumerState<MerchantBookingsBody> {
  bool _loadScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loadScheduled) return;
    _loadScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(merchantBookingsProvider.notifier).load());
    });
  }

  /// 列表内的「取消」：确认后直接调取消接口，成功/失败都重新拉列表。
  Future<void> _cancel(MerchantBooking booking) async {
    final messages = widget.messages;
    final reason = await showMerchantCancelSheet(
      context: context,
      messages: messages,
    );
    if (reason == null || !mounted) return;
    try {
      await ref
          .read(merchantApiProvider)
          .cancelBooking(booking.orderNo, reason: reason);
      if (!mounted) return;
      showFurballToast(context, message: messages.cancelSucceeded);
    } on Object catch (error) {
      if (!mounted) return;
      final kind = merchantFailureKindOf(error);
      if (kind != MerchantFailureKind.cancelled) {
        final text = messages.failureText(kind);
        showFurballToast(
          context,
          message: text.isEmpty ? messages.loadFailedHint : text,
        );
      }
    }
    if (!mounted) return;
    unawaited(ref.read(merchantBookingsProvider.notifier).load());
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(merchantBookingsProvider);
    final messages = widget.messages;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _StatusFilterBar(
          selected: state.status,
          messages: messages,
          onSelect: (status) => unawaited(
            ref.read(merchantBookingsProvider.notifier).selectStatus(status),
          ),
        ),
        const SizedBox(height: PetSpacing.s3),
        ..._body(state, messages),
      ],
    );
  }

  /// 「我的预约」的空态：毛小球 + 「暂无预约」（空列表与 `notFound` 共用）。
  ///
  Widget _emptyBookings(MerchantMessages messages) {
    return SizedBox(
      height: widget.emptyHeight,
      child: Center(
        child: MaoqiuOrbEmptyState(
          message: messages.bookingsNone,
          keyPrefix: 'merchant-bookings',
        ),
      ),
    );
  }

  List<Widget> _body(MerchantBookingsState state, MerchantMessages messages) {
    if (state.isLoading && state.bookings.isEmpty) {
      return const <Widget>[
        SizedBox(height: 220, child: Center(child: MerchantLoading())),
      ];
    }
    // 2026-11-10 用户口径（逐字）：「我的预约里面也是，不要显示内容已经不在了的提示，
    // 也要有毛小球形象和暂无预约的文案」——`notFound` 的「内容已经不在了。」与重试
    // 按钮不再露出，和空列表一样走毛小球空态。
    final contentGone =
        state.hasError && state.failure == MerchantFailureKind.notFound;
    if (contentGone && state.bookings.isEmpty) {
      return <Widget>[_emptyBookings(messages)];
    }
    if (state.hasError && state.bookings.isEmpty) {
      final text = state.failure == null
          ? ''
          : messages.failureText(state.failure!);
      return <Widget>[
        SizedBox(
          height: 240,
          child: MerchantFailureView(
            message: text.isEmpty ? messages.bookingsFailed : text,
            messages: messages,
            onRetry: () =>
                unawaited(ref.read(merchantBookingsProvider.notifier).load()),
          ),
        ),
      ];
    }
    if (state.bookings.isEmpty) {
      return <Widget>[_emptyBookings(messages)];
    }
    return <Widget>[
      Row(
        children: <Widget>[
          Text(
            messages.bookingsSectionTitle,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.caption,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const Spacer(),
          Text(
            messages.bookingCount(state.total),
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.micro,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ],
      ),
      const SizedBox(height: PetSpacing.s2),
      for (final booking in state.bookings)
        Padding(
          padding: const EdgeInsets.only(bottom: PetSpacing.s3),
          child: _MerchantBookingCard(
            booking: booking,
            messages: messages,
            onTap: () => widget.onOpen(booking),
            onCancel: () => _cancel(booking),
            onReschedule: () => widget.onOpen(booking),
          ),
        ),
      if (state.hasMore || state.loadingMore || state.loadMoreFailed)
        Center(
          child: state.loadingMore
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: PetSpacing.s2),
                  child: SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                )
              : MerchantOutlineButton(
                  label: state.loadMoreFailed
                      ? messages.loadMoreFailed
                      : messages.loadMore,
                  onTap: () => unawaited(
                    ref.read(merchantBookingsProvider.notifier).loadMore(),
                  ),
                ),
        ),
    ];
  }
}

/// 状态筛选条：全部 + 几个常用状态（横向滚动）。
///
/// `status` 是 `merchant_order.status` 原样值，`SERVING` / `WAITING` 是**持久化口径**
/// （不按时间推导），所以「服务中」给独立筛选项。2026-11-17 起核销下线，
/// 「待核销」筛选已删除；卡片主状态仍按 `status` 显示。
class _StatusFilterBar extends StatelessWidget {
  const _StatusFilterBar({
    required this.selected,
    required this.messages,
    required this.onSelect,
  });

  final MerchantBookingStatus? selected;
  final MerchantMessages messages;
  final ValueChanged<MerchantBookingStatus?> onSelect;

  /// 全部 + 用户真正会去找的档：待接单 / 待改约（商家拒绝）/ 待服务 / 服务中 /
  /// 已完成 / 未到店，再加两个终态（已取消 / 已结束）与历史待支付单。
  /// 查询参数就是 `status=<wireName>`。
  ///
  /// 2026-11-17 起「待核销」筛选已删除（核销下线）；`PENDING_PAYMENT` 只作为
  /// 「历史待支付订单」保留一档，方便用户回看存量单，卡上不再有支付按钮。
  static const List<MerchantBookingStatus> _filters = <MerchantBookingStatus>[
    MerchantBookingStatus.pendingPayment,
    MerchantBookingStatus.pendingAccept,
    MerchantBookingStatus.pendingReschedule,
    MerchantBookingStatus.waiting,
    MerchantBookingStatus.serving,
    MerchantBookingStatus.done,
    MerchantBookingStatus.noShow,
    MerchantBookingStatus.cancelled,
    MerchantBookingStatus.refunded,
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: _filters.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: PetSpacing.s2),
        itemBuilder: (context, index) {
          if (index == 0) {
            return MerchantPillChip(
              label: messages.filterAll,
              selected: selected == null,
              onTap: () => onSelect(null),
            );
          }
          final status = _filters[index - 1];
          return MerchantPillChip(
            label: messages.statusLabel(status),
            selected: selected == status,
            onTap: () => onSelect(status),
          );
        },
      ),
    );
  }
}

/// 预约卡：状态 + 服务名 + 门店 + 到店时间（无金额、无核销角标）。
///
/// 主状态文案**只读 `status`**（不按时间推导），也不再有独立的核销角标。
class _MerchantBookingCard extends StatelessWidget {
  const _MerchantBookingCard({
    required this.booking,
    required this.messages,
    required this.onTap,
    required this.onCancel,
    required this.onReschedule,
  });

  final MerchantBooking booking;
  final MerchantMessages messages;

  final VoidCallback onTap;
  final VoidCallback onCancel;
  final VoidCallback onReschedule;

  @override
  Widget build(BuildContext context) {
    final tone = _toneOf(booking.status);
    final statusLabel = messages.bookingStatusLabel(booking);
    return PetPressable(
      borderRadius: PetRadius.card,
      onTap: onTap,
      semanticLabel:
          '$statusLabel · ${booking.serviceName} · '
          '${messages.appointmentLabel(booking.appointmentDate, booking.slotStart)} · '
          '${booking.storeName}',
      child: OrderCardFrame(
        key: ValueKey('merchant-booking-${booking.orderNo}'),
        boxShadow: PetShadows.lookLibraryCard,
        edgeLight: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                // 左侧：有门店图就画门店图（头像 → 门头照），没有才回到状态图标。
                _leading(tone),
                const SizedBox(width: PetSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              booking.serviceName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textScaler: PetType.fixedTextScaler,
                              style: const TextStyle(
                                color: PetColors.text,
                                fontSize: PetTextSize.body,
                                height: PetTextHeight.title,
                                fontWeight: PetTextWeight.heavy,
                              ),
                            ),
                          ),
                          const SizedBox(width: PetSpacing.s2),
                          _StatusPill(label: statusLabel, tone: tone),
                        ],
                      ),
                      if (booking.storeName.isNotEmpty) ...[
                        const SizedBox(height: PetSpacing.s1),
                        Text(
                          booking.storeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: PetType.fixedTextScaler,
                          style: const TextStyle(
                            color: PetColors.textSecondary,
                            fontSize: PetTextSize.caption,
                            height: PetTextHeight.title,
                            fontWeight: PetTextWeight.medium,
                          ),
                        ),
                      ],
                      const SizedBox(height: PetSpacing.s2),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              messages.appointmentLabel(
                                booking.appointmentDate,
                                booking.slotStart,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textScaler: PetType.fixedTextScaler,
                              style: const TextStyle(
                                color: PetColors.textTertiary,
                                fontSize: PetTextSize.caption,
                                height: PetTextHeight.title,
                                fontWeight: PetTextWeight.medium,
                              ),
                            ),
                          ),
                          const SizedBox(width: PetSpacing.s2),
                          const PetChevron(height: 14),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_actions().isNotEmpty) ...[
              const SizedBox(height: PetSpacing.s2),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  for (var i = 0; i < _actions().length; i++) ...[
                    if (i > 0) const SizedBox(width: PetSpacing.s2),
                    MerchantOutlineButton(
                      label: _actions()[i].label,
                      onTap: _actions()[i].onTap,
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 卡上的快捷动作：取消（`PENDING_ACCEPT` / `WAITING`）与改约（含商家拒绝后的
  /// `PENDING_RESCHEDULE`）。2026-11-17 起不再有「支付」动作。
  List<({String label, VoidCallback onTap})> _actions() {
    final actions = <({String label, VoidCallback onTap})>[];
    if (booking.status.canCancel) {
      actions.add((label: messages.cancelBooking, onTap: onCancel));
    }
    if (booking.status.canReschedule) {
      actions.add((label: messages.rescheduleBooking, onTap: onReschedule));
    }
    return actions;
  }

  /// 卡左侧那枚 44dp 圆：有门店图就画门店图，没有才画状态图标。
  ///
  /// 两种形态的尺寸、留白完全一致（都是 44dp 圆形），所以有图 / 无图的卡在列表里
  /// 逐像素对齐，不会因为「这家店有头像」而把卡片撑高。
  Widget _leading(_StatusTone tone) {
    final icon = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: tone.background, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Icon(LucideIcons.calendarCheck, size: 22, color: tone.foreground),
    );
    final url = booking.storeAvatarUrl.trim();
    if (url.isEmpty) return icon;
    return MerchantStoreAvatar(
      avatarUrl: url,
      storeName: booking.storeName,
      messages: messages,
      fallback: icon,
    );
  }

  /// 状态色：**按「这张单现在归谁管」分四档**，不再是「同色系全塞一起」。
  ///
  /// 2026-11-05 用户口径（附「我的预约」截图）：「待核销、已取消、已完成、已退款几个
  /// 状态的颜色不够明显。没有主次区分感」。原实现里 `WAITING` / `SERVING` /
  /// `PENDING_VERIFY` / `DONE` 共用 `successSoft + success`，于是「还要到店」和
  /// 「已经结束」长得一模一样；「已退款」又和「待支付」「待改约」一起挤在暖色里。
  ///
  /// 现在四档：
  /// 1. **要你动手**（待改约 / 历史待支付）：暖红 / 金——同一眼能看见的急事；
  /// 2. **到店阶段**（待服务 / 服务中 / 历史待核销）：奖励橙；
  /// 3. **成功终结**（已完成）：绿；
  /// 4. **负向 / 已结束**（未到店 / 已结束 / 已取消）：红 / 蓝 / 灰，从重到轻排。
  ///
  /// 每档都配 1dp 同族描边：浅底胶囊压在白色卡面上，只有描边能把边界交代清楚，
  /// 这也是「不够明显」的一半原因（原先只有底色）。
  ///
  /// 颜色只由 `status` 决定（不按时间推导）；2026-11-17 起「是否已核销」不再是
  /// 独立角标（核销下线），历史值 `PENDING_VERIFY` / `REFUNDED` 只沿用同档颜色。
  static _StatusTone _toneOf(MerchantBookingStatus status) {
    return switch (status) {
      MerchantBookingStatus.pendingPayment => (
        background: PetColors.coralSoft,
        foreground: PetColors.coralDeep,
        border: PetColors.coralLine,
      ),
      MerchantBookingStatus.pendingReschedule => (
        background: PetColors.dealSoft,
        foreground: PetColors.deal,
        border: PetColors.dealLine,
      ),
      MerchantBookingStatus.pendingAccept => (
        background: PetColors.surfaceMuted,
        foreground: PetColors.textSecondary,
        border: PetColors.surfaceBorder,
      ),
      MerchantBookingStatus.waiting ||
      MerchantBookingStatus.serving ||
      MerchantBookingStatus.pendingVerify => (
        background: PetColors.taskSkinRewardSoft,
        foreground: PetColors.taskSkinReward,
        border: PetColors.careWarnLine,
      ),
      MerchantBookingStatus.done => (
        background: PetColors.successSoft,
        foreground: PetColors.success,
        border: PetColors.successLine,
      ),
      MerchantBookingStatus.noShow => (
        background: PetColors.dangerSoft,
        foreground: PetColors.danger,
        border: PetColors.coralLine,
      ),
      MerchantBookingStatus.refunded => (
        background: PetColors.infoSoft,
        foreground: PetColors.info,
        border: PetColors.infoLine,
      ),
      MerchantBookingStatus.cancelled || MerchantBookingStatus.unknown => (
        background: PetColors.surfaceMuted,
        foreground: PetColors.textTertiary,
        border: PetColors.surfaceBorder,
      ),
    };
  }
}

/// 预约单状态色（底色 / 文字色 / 1dp 描边色）。
typedef _StatusTone = ({Color background, Color foreground, Color border});

/// 预约单状态胶囊：浅底 + 1dp 同族描边 + 加粗小字。
///
/// 只给「我的预约」卡用；状态色由 `_MerchantBookingCard._toneOf` 一处给出（AGENTS §56–§60：
/// 颜色只此一份，列表 / 未来任何宿主都读同一张表）。
class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.tone});

  final String label;
  final _StatusTone tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s2,
        vertical: PetSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(PetRadius.xs),
        border: Border.all(color: tone.border),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textScaler: PetType.fixedTextScaler,
        style: TextStyle(
          color: tone.foreground,
          fontSize: PetTextSize.micro,
          height: PetTextHeight.single,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}

/// 供宿主（`MyAppointmentsPage`）判断是否该走商户链路时用同一个 key。
const String merchantBookingsBodyKey = 'merchant-bookings-body';
