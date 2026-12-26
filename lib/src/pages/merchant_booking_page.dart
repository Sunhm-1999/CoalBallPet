import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/merchant_providers.dart';
import '../first_use/first_use_repository.dart' show SecureUuidV7Generator;
import '../merchant/merchant_booking_models.dart';
import '../merchant/merchant_failure.dart';
import '../merchant/merchant_messages.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_chevron.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/store_phone_call.dart';
import 'care_common.dart';
import 'merchant_common.dart';
import 'merchant_review_page.dart';
import 'merchant_sheets.dart';
import 'merchant_store_page.dart';

import '../theme/pet_typography.dart';

/// 预约单详情（契约 §3.9–§3.13）：状态 / 票券信息 / 可用操作。
///
/// 状态与可用操作**全部读服务端字段**（§4.3 那张表），不按时间自己推导；
/// 还在推进（待接单 / 待改约 / 待服务 / 服务中）的单每 3 秒静默刷新一次。
/// 所有写操作（取消 / 改约 / 评价）都以服务端返回的订单为准更新页面，
/// 失败只弹一句 toast，不清空详情。
///
/// 2026-11-17 起没有支付、核销码与退款：历史支付单（`PENDING_PAYMENT`）按
/// 「历史待支付订单」中性展示，不给支付入口；历史核销单（`PENDING_VERIFY`）
/// 同理不再展示任何核销码。
class MerchantBookingPage extends ConsumerStatefulWidget {
  const MerchantBookingPage({
    required this.orderNo,
    this.rebookOnOpen = false,
    super.key,
  });

  final String orderNo;

  /// 从「商家超时未接单」通知进来时为 true：首帧加载完后自动打开改约时段弹层，
  /// 用户点通知详情里的「重新预约」不用再点第二次。
  final bool rebookOnOpen;

  @override
  ConsumerState<MerchantBookingPage> createState() =>
      _MerchantBookingPageState();
}

class _MerchantBookingPageState extends ConsumerState<MerchantBookingPage> {
  Timer? _pollTimer;
  bool _loadScheduled = false;

  /// 通知直入的「重新预约」只自动弹一次，用户关掉后不再反复弹。
  bool _rebookQueued = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loadScheduled) return;
    _loadScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(merchantBookingProvider(widget.orderNo).notifier).load(),
      );
    });
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      // App 在后台 / 本页被别的页面盖住时不轮询；回到前台 / 回到本页后的下一拍
      // 会立刻补一次最新状态。
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
      final route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) return;
      final booking = ref.read(merchantBookingProvider(widget.orderNo)).booking;
      if (booking == null) return;
      // 轮询只为状态刷新（商家接单 / 到店 / 完成都会改 status）：只刷还会推进的单，
      // 终态与历史单（`PENDING_PAYMENT` / `PENDING_VERIFY`）不再发请求。
      final shouldPoll =
          !booking.status.isTerminal &&
          booking.status != MerchantBookingStatus.pendingPayment &&
          booking.status != MerchantBookingStatus.pendingVerify;
      if (!shouldPoll) return;
      unawaited(
        ref.read(merchantBookingProvider(widget.orderNo).notifier).refresh(),
      );
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(merchantMessagesProvider);
    final state = ref.watch(merchantBookingProvider(widget.orderNo));
    final booking = state.booking;
    if (booking == null) {
      return CarePageScaffold(
        title: messages.bookingTitle,
        child: state.hasError
            ? MerchantFailureView(
                message: _failureText(state.failure, messages),
                messages: messages,
                onRetry: () => unawaited(
                  ref
                      .read(merchantBookingProvider(widget.orderNo).notifier)
                      .load(),
                ),
              )
            : const MerchantLoading(),
      );
    }
    // 通知详情里的「重新预约」：页面数据回来后自动弹一次改约时段；
    // 只有仍可改约（商家拒绝 / 接单超时且状态允许）时才弹，状态已经变化就停在详情页。
    if (widget.rebookOnOpen && !_rebookQueued) {
      _rebookQueued = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final latest = ref
            .read(merchantBookingProvider(widget.orderNo))
            .booking;
        if (latest == null ||
            !latest.isAcceptTimedOut ||
            !latest.status.canReschedule) {
          return;
        }
        unawaited(_reschedule(latest));
      });
    }
    final primary = _primaryAction(booking, messages);
    final actions = _secondaryActions(booking);
    return CarePageScaffold(
      title: messages.bookingTitle,
      bottomBar: _bottomBar(primary, booking, messages),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _StatusHeader(booking: booking, messages: messages),
          const SizedBox(height: PetSpacing.s3),
          _BookingTicket(booking: booking, messages: messages),
          if (booking.status == MerchantBookingStatus.cancelled &&
              booking.cancelReason.trim().isNotEmpty) ...[
            const SizedBox(height: PetSpacing.s3),
            _InfoBanner(text: booking.cancelReason, tone: _BannerTone.muted),
          ],
          if (booking.status == MerchantBookingStatus.pendingReschedule) ...[
            const SizedBox(height: PetSpacing.s3),
            _InfoBanner(
              text: booking.isAcceptTimedOut
                  ? messages.acceptTimeoutInfo
                  : messages.rejectRescheduleInfo(booking.rejectReasonText),
              tone: _BannerTone.warning,
            ),
          ],
          const SizedBox(height: PetSpacing.s3),
          _SectionCard(
            title: messages.noticeSectionTitle,
            child: MerchantNoticeList(items: messages.bookingNoticeItems),
          ),
          const SizedBox(height: PetSpacing.s3),
          _OrderInfoCard(booking: booking, messages: messages),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: PetSpacing.s3),
            _ActionList(actions: actions, busy: state.busy, messages: messages),
          ],
          const SizedBox(height: PetSpacing.s4),
        ],
      ),
    );
  }

  /// 底部操作栏：有主操作就用主操作；没有主操作时退成「联系门店」，
  /// 与参考版式底部的商家电话栏一致（门店电话缺失则不画这条栏）。
  Widget? _bottomBar(
    Widget? primary,
    MerchantBooking booking,
    MerchantMessages messages,
  ) {
    if (primary != null) {
      return CareBottomBar(wideButton: true, button: primary);
    }
    if (booking.storePhone.isEmpty) return null;
    return CareBottomBar(
      wideButton: true,
      button: CarePrimaryButton(
        label: messages.callStore,
        secondary: true,
        onTap: () => unawaited(
          openStoreDialer(
            context,
            phone: booking.storePhone,
            failedMessage: messages.callStoreFailed,
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ 动作

  Widget? _primaryAction(MerchantBooking booking, MerchantMessages messages) {
    // 2026-11-17 起没有支付与核销：主操作只剩「改约 / 重新预约 / 去评价 / 再次预约」。
    // 历史 `PENDING_PAYMENT` 单不再给支付入口（支付体系已下线），按历史订单展示。
    if (booking.status == MerchantBookingStatus.pendingReschedule) {
      // 商家主动拒绝显示「改约」；接单超时显示「重新预约」，两者都复用原预约单。
      return CarePrimaryButton(
        label: booking.isAcceptTimedOut
            ? messages.rebookTimedOutBooking
            : messages.rescheduleBooking,
        onTap: () => _reschedule(booking),
      );
    }
    if (booking.canReview) {
      return CarePrimaryButton(
        label: messages.reviewBooking,
        onTap: () => _openReview(booking),
      );
    }
    if (booking.status.canRebook) {
      return CarePrimaryButton(
        label: messages.rebookBooking,
        onTap: () => _rebook(booking),
      );
    }
    return null;
  }

  List<_BookingAction> _secondaryActions(MerchantBooking booking) {
    final actions = <_BookingAction>[];
    if (booking.status.canCancel) {
      actions.add(
        _BookingAction(
          label: (m) => m.cancelBooking,
          danger: true,
          onTap: () => _cancel(booking),
        ),
      );
    }
    if (booking.status.canReschedule) {
      actions.add(
        _BookingAction(
          label: (m) => m.rescheduleBooking,
          onTap: () => _reschedule(booking),
        ),
      );
    }
    if (booking.status.canRebook && booking.canReview) {
      actions.add(
        _BookingAction(
          label: (m) => m.rebookBooking,
          onTap: () => _rebook(booking),
        ),
      );
    }
    return actions;
  }

  Future<void> _cancel(MerchantBooking booking) async {
    final messages = ref.read(merchantMessagesProvider);
    final reason = await showMerchantCancelSheet(
      context: context,
      messages: messages,
    );
    if (reason == null || !mounted) return;
    final ok = await ref
        .read(merchantBookingProvider(widget.orderNo).notifier)
        .cancel(reason: reason);
    if (!mounted) return;
    _toastResult(ok, messages.cancelSucceeded, messages);
  }

  Future<void> _reschedule(MerchantBooking booking) async {
    final messages = ref.read(merchantMessagesProvider);
    final slot = await showMerchantRescheduleSheet(
      context: context,
      storeId: booking.storeId,
      messages: messages,
      currentDate: booking.appointmentDate,
      currentStartTime: booking.slotStart,
    );
    if (slot == null || !mounted) return;
    final target = '${slot.date.toIso8601String()}T${slot.startTime}';
    final ok = await ref
        .read(merchantBookingProvider(widget.orderNo).notifier)
        .reschedule(
          appointmentDate: slot.date,
          slotStart: slot.startTime,
          idempotencyKey: _rescheduleKeyFor(target),
        );
    if (!mounted) return;
    if (ok) _forgetRescheduleKey();
    _toastResult(
      ok,
      booking.isAcceptTimedOut
          ? messages.rebookTimedOutSucceeded
          : messages.rescheduleSucceeded,
      messages,
    );
  }

  Future<void> _openReview(MerchantBooking booking) async {
    final ordered = await Navigator.of(context).push<bool>(
      petSlideRoute<bool>(
        pageBuilder: (_) => MerchantReviewPage(orderNo: booking.orderNo),
      ),
    );
    if (!mounted || ordered != true) return;
    unawaited(
      ref.read(merchantBookingProvider(widget.orderNo).notifier).refresh(),
    );
  }

  void _rebook(MerchantBooking booking) {
    unawaited(
      Navigator.of(context).push<void>(
        petSlideRoute<void>(
          pageBuilder: (_) => MerchantStorePage(
            request: MerchantStoreRequest(storeId: booking.storeId),
          ),
        ),
      ),
    );
  }

  /// 改约的幂等键：**同一个目标（日期 + 时段）重试必须复用同一个 key**（契约 §2），
  /// 换了目标才生成新的；成功后就地清掉。
  String? _rescheduleTarget;
  String? _rescheduleKey;

  String _rescheduleKeyFor(String target) {
    if (_rescheduleTarget == target && _rescheduleKey != null) {
      return _rescheduleKey!;
    }
    _rescheduleTarget = target;
    _rescheduleKey = SecureUuidV7Generator().generate();
    return _rescheduleKey!;
  }

  void _forgetRescheduleKey() {
    _rescheduleTarget = null;
    _rescheduleKey = null;
  }

  /// 操作结果提示：成功一句，失败按分类一句（`cancelled` 静默）。
  void _toastResult(bool ok, String successText, MerchantMessages messages) {
    if (ok) {
      showFurballToast(context, message: successText);
      return;
    }
    final failure = ref
        .read(merchantBookingProvider(widget.orderNo))
        .actionFailure;
    final text = _failureText(failure, messages);
    if (text.isNotEmpty) showFurballToast(context, message: text);
    // 契约 §2 的恢复动作：状态冲突 → 刷新订单后按新状态置灰；订单已不存在 → 回列表。
    switch (failure) {
      case MerchantFailureKind.conflict:
        unawaited(
          ref.read(merchantBookingProvider(widget.orderNo).notifier).refresh(),
        );
      case MerchantFailureKind.notFound:
        // 失败不自动 pop：错误提示必须留在当前页，不能盖到列表上
        // （2026-12-03 失败不自动跳转口径）。
        break;
      default:
        break;
    }
  }

  String _failureText(MerchantFailureKind? failure, MerchantMessages messages) {
    if (failure == null) return messages.loadFailedHint;
    final text = messages.failureText(failure);
    return text;
  }
}

/// 预约单详情的可用操作（标签延迟到页面里取，避免把文案目录塞进数据类）。
final class _BookingAction {
  const _BookingAction({
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final String Function(MerchantMessages) label;
  final VoidCallback onTap;
  final bool danger;
}

class _ActionList extends StatelessWidget {
  const _ActionList({
    required this.actions,
    required this.busy,
    required this.messages,
  });

  final List<_BookingAction> actions;
  final bool busy;
  final MerchantMessages messages;

  @override
  Widget build(BuildContext context) {
    return CareSurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          for (var index = 0; index < actions.length; index++) ...[
            if (index > 0)
              const Divider(height: 1, color: PetColors.taskSkinBorder),
            PetPressable(
              borderRadius: PetRadius.control,
              onTap: busy ? null : actions[index].onTap,
              enabled: !busy,
              semanticLabel: actions[index].label(messages),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PetSpacing.s3,
                  vertical: PetSpacing.s3,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        actions[index].label(messages),
                        textScaler: PetType.fixedTextScaler,
                        style: TextStyle(
                          color: actions[index].danger
                              ? PetColors.coral
                              : PetColors.text,
                          fontSize: PetTextSize.caption,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                    const PetChevron(height: 14),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 状态头：状态名 + 一句提示（参考「订单详情」顶部的大号状态，图标换成本流的四态图）。
class _StatusHeader extends StatelessWidget {
  const _StatusHeader({required this.booking, required this.messages});

  final MerchantBooking booking;
  final MerchantMessages messages;

  @override
  Widget build(BuildContext context) {
    final done = booking.status == MerchantBookingStatus.done;
    // 主状态提示：`DONE` 的评价话术只按服务端 `canReview` 说——canReview=false
    // 时这里不能出现「欢迎评价 / 去评价」的暗示。主状态文案本身**只读 status**，
    // 不按时间推导。
    final hint = switch ((done, booking.isReviewed, booking.canReview)) {
      (true, true, _) => messages.reviewedHint,
      (true, false, true) => messages.bookingStatusHint(booking),
      (true, false, false) => messages.doneNoReviewHint,
      _ => messages.bookingStatusHint(booking),
    };
    final accent = done ? PetColors.success : PetColors.coral;
    return Row(
      children: <Widget>[
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: done ? PetColors.successSoft : PetColors.coralSoft,
            borderRadius: BorderRadius.circular(PetRadius.control),
          ),
          alignment: Alignment.center,
          child: Icon(_statusIcon(booking.status), size: 24, color: accent),
        ),
        const SizedBox(width: PetSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                messages.bookingStatusLabel(booking),
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.section,
                  height: PetTextHeight.single,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
              if (hint.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  hint,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  static IconData _statusIcon(MerchantBookingStatus status) {
    return switch (status) {
      MerchantBookingStatus.pendingPayment => LucideIcons.clock,
      MerchantBookingStatus.pendingAccept => LucideIcons.hourglass,
      MerchantBookingStatus.pendingReschedule => LucideIcons.calendarCog,
      MerchantBookingStatus.waiting => LucideIcons.calendarCheck,
      MerchantBookingStatus.serving => LucideIcons.pawPrint,
      MerchantBookingStatus.pendingVerify => LucideIcons.history,
      MerchantBookingStatus.done => LucideIcons.circleCheck,
      MerchantBookingStatus.noShow => LucideIcons.calendarX,
      MerchantBookingStatus.cancelled => LucideIcons.circleX,
      MerchantBookingStatus.refunded => LucideIcons.undo2,
      MerchantBookingStatus.unknown => LucideIcons.circleHelp,
    };
  }
}

/// 票券信息卡：门店 → 服务 / 到店时间 → 到店信息。
///
/// 2026-11-17 起没有金额，原来的撕口虚线 / 半圆缺口与金额两行一并删除；
/// 卡本身仍是「到店凭证」的版式（门店行 + 分隔线 + 明细行）。
class _BookingTicket extends StatelessWidget {
  const _BookingTicket({required this.booking, required this.messages});

  final MerchantBooking booking;
  final MerchantMessages messages;

  @override
  Widget build(BuildContext context) {
    final appointmentLabel = messages.appointmentLabel(
      booking.appointmentDate,
      booking.slotStart,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(PetRadius.control),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: PetColors.taskSkinSurface,
          borderRadius: BorderRadius.circular(PetRadius.control),
          border: Border.all(color: PetColors.taskSkinBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                PetSpacing.s3,
                PetSpacing.s2,
                PetSpacing.s3,
                PetSpacing.s2,
              ),
              child: _StoreRow(booking: booking),
            ),
            const Divider(
              height: 1,
              thickness: 1,
              color: PetColors.taskSkinBorder,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                PetSpacing.s3,
                PetSpacing.s3,
                PetSpacing.s3,
                PetSpacing.s3,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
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
                  const SizedBox(height: PetSpacing.s1),
                  // 预约时间与地址 / 电话 / 宠物同一版式：左标签、右读数。
                  _DetailRow(
                    label: messages.appointmentFieldLabel,
                    value: appointmentLabel,
                  ),
                  if (booking.storeAddress.isNotEmpty)
                    _DetailRow(
                      label: messages.addressFieldLabel,
                      value: booking.storeAddress,
                    ),
                  if (booking.storePhone.isNotEmpty)
                    _DetailRow(
                      label: messages.phoneFieldLabel,
                      value: booking.storePhone,
                    ),
                  if (booking.petName.isNotEmpty)
                    _DetailRow(
                      label: messages.petFieldLabel,
                      value: booking.petName,
                    ),
                  if (booking.durationMin > 0)
                    _DetailRow(
                      label: messages.durationFieldLabel,
                      value: messages.durationLabel(booking.durationMin),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 卡顶门店行：只展示门店名。联系门店统一走页面底部那个按钮。
class _StoreRow extends StatelessWidget {
  const _StoreRow({required this.booking});

  final MerchantBooking booking;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        const Icon(LucideIcons.store, size: 18, color: PetColors.coral),
        const SizedBox(width: PetSpacing.s1 + 2),
        Expanded(
          child: Text(
            booking.storeName,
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
        ),
      ],
    );
  }
}

/// 详情行：左标签右值（凭证卡与订单信息卡共用，比表单行大一档）。
class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.medium,
            ),
          ),
          const SizedBox(width: PetSpacing.s3),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 白卡小节：卡内标题 + 正文（「使用须知」「订单信息」共用）。
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CareSurfaceCard(
      padding: const EdgeInsets.fromLTRB(
        PetSpacing.s4,
        PetSpacing.s3,
        PetSpacing.s4,
        PetSpacing.s3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            title,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.body,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: PetSpacing.s2),
          child,
        ],
      ),
    );
  }
}

/// 订单信息卡：订单编号（带复制）+ 下单 / 完成 / 取消时间。
///
/// 只展示服务端真实下发的字段；空时间整行不画。
class _OrderInfoCard extends StatelessWidget {
  const _OrderInfoCard({required this.booking, required this.messages});

  final MerchantBooking booking;
  final MerchantMessages messages;

  @override
  Widget build(BuildContext context) {
    final createdAt = booking.createdAt;
    final completedAt = booking.completedAt;
    final cancelledAt = booking.cancelledAt;
    return _SectionCard(
      title: messages.orderInfoSectionTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _OrderNumberRow(orderNo: booking.orderNo, messages: messages),
          if (createdAt != null)
            _DetailRow(
              label: messages.createdAtLabel,
              value: messages.dateTimeLabel(createdAt),
            ),
          if (completedAt != null)
            _DetailRow(
              label: messages.completedAtLabel,
              value: messages.dateTimeLabel(completedAt),
            ),
          if (cancelledAt != null)
            _DetailRow(
              label: messages.cancelledAtLabel,
              value: messages.dateTimeLabel(cancelledAt),
            ),
        ],
      ),
    );
  }
}

/// 订单编号 + 复制。
class _OrderNumberRow extends StatelessWidget {
  const _OrderNumberRow({required this.orderNo, required this.messages});

  final String orderNo;
  final MerchantMessages messages;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          Text(
            messages.orderNoLabel,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.medium,
            ),
          ),
          const SizedBox(width: PetSpacing.s3),
          Expanded(
            child: Text(
              orderNo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: PetSpacing.s2),
          PetPressable(
            borderRadius: PetRadius.round,
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: orderNo));
              if (!context.mounted) return;
              showFurballToast(context, message: messages.orderNoCopied);
            },
            semanticLabel: messages.copyOrderNo,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: PetSpacing.s2,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(PetRadius.round),
                border: Border.all(color: PetColors.taskSkinBorder),
              ),
              child: Text(
                messages.copyOrderNo,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.coral,
                  fontSize: PetTextSize.micro,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _BannerTone { warning, muted }

/// 一句话横幅（取消原因 / 待改约说明）。
class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.text, required this.tone});

  final String text;
  final _BannerTone tone;

  @override
  Widget build(BuildContext context) {
    final warning = tone == _BannerTone.warning;
    return Container(
      padding: const EdgeInsets.all(PetSpacing.s3),
      decoration: BoxDecoration(
        color: warning ? PetColors.dealSoft : PetColors.surfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.sm),
        border: Border.all(
          color: warning ? PetColors.dealLine : PetColors.surfaceBorder,
        ),
      ),
      child: Text(
        text,
        textScaler: PetType.fixedTextScaler,
        style: TextStyle(
          color: warning ? PetColors.deal : PetColors.textSecondary,
          fontSize: PetTextSize.micro,
          height: PetTextHeight.body,
          fontWeight: PetTextWeight.bold,
        ),
      ),
    );
  }
}
