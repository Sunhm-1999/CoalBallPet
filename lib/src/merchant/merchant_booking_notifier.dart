import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/merchant_providers.dart';
import 'merchant_booking_models.dart';
import 'merchant_failure.dart';

/// 预约单详情的加载阶段。
enum MerchantBookingPhase { idle, loading, ready, error }

/// 预约单详情的唯一状态：订单本体 + 失败分类 + 是否有操作在飞。
///
/// 轮询（状态刷新）走 [MerchantBookingNotifier.refresh]：**不进入 loading**，
/// 失败也不清空已有订单，避免详情页在轮询时闪回骨架（§38）。
final class MerchantBookingState {
  const MerchantBookingState({
    this.phase = MerchantBookingPhase.idle,
    this.booking,
    this.failure,
    this.actionFailure,
    this.busy = false,
  });

  static const MerchantBookingState initial = MerchantBookingState();

  final MerchantBookingPhase phase;
  final MerchantBooking? booking;

  /// 首屏失败分类（页面给整页错误 + 重试）。
  final MerchantFailureKind? failure;

  /// 操作失败分类（取消 / 改约 / 评价）：页面只弹一句 toast，不清空详情。
  final MerchantFailureKind? actionFailure;
  final bool busy;

  bool get isLoading => phase == MerchantBookingPhase.loading;
  bool get hasError => phase == MerchantBookingPhase.error;

  MerchantBookingState copyWith({
    MerchantBookingPhase? phase,
    MerchantBooking? booking,
    MerchantFailureKind? failure,
    MerchantFailureKind? actionFailure,
    bool clearFailure = false,
    bool clearActionFailure = false,
    bool? busy,
  }) {
    return MerchantBookingState(
      phase: phase ?? this.phase,
      booking: booking ?? this.booking,
      failure: clearFailure ? null : (failure ?? this.failure),
      actionFailure: clearActionFailure
          ? null
          : (actionFailure ?? this.actionFailure),
      busy: busy ?? this.busy,
    );
  }
}

/// 预约单详情控制器（契约 §3.9–§3.13）。
///
/// 只依赖 `MerchantApi`；所有写操作都**以服务端返回的订单为准**更新状态，
/// 不本地推进状态机（契约 §8「不要在提交成功后本地改订单状态」）。
final class MerchantBookingNotifier extends Notifier<MerchantBookingState> {
  MerchantBookingNotifier(this.orderNo);

  /// family 参数：订单号。
  final String orderNo;

  int _generation = 0;
  bool _disposed = false;

  @override
  MerchantBookingState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
    });
    return MerchantBookingState.initial;
  }

  /// 首屏。
  Future<void> load() async {
    final generation = ++_generation;
    state = state.copyWith(
      phase: MerchantBookingPhase.loading,
      clearFailure: true,
      clearActionFailure: true,
    );
    try {
      final booking = await ref.read(merchantApiProvider).getBooking(orderNo);
      if (_disposed || generation != _generation) return;
      state = MerchantBookingState(
        phase: MerchantBookingPhase.ready,
        booking: booking,
      );
    } on Object catch (error) {
      if (_disposed || generation != _generation) return;
      final kind = merchantFailureKindOf(error);
      if (kind == MerchantFailureKind.cancelled) return;
      state = state.copyWith(
        phase: MerchantBookingPhase.error,
        failure: kind,
        busy: false,
      );
    }
  }

  /// 静默刷新（轮询 / 手动下拉）：不清空已有订单，失败也不改 phase。
  Future<void> refresh() async {
    final generation = _generation;
    try {
      final booking = await ref.read(merchantApiProvider).getBooking(orderNo);
      if (_disposed || generation != _generation) return;
      state = state.copyWith(
        phase: MerchantBookingPhase.ready,
        booking: booking,
        clearFailure: true,
      );
    } on Object {
      // 轮询失败保持现状：下一次 tick 再试（§38 不把轮询失败做成整页错误）。
    }
  }

  /// 取消预约（§3.10，`PENDING_ACCEPT` / `WAITING` 可取消）。
  Future<bool> cancel({String reason = ''}) => _mutate(
    () => ref.read(merchantApiProvider).cancelBooking(orderNo, reason: reason),
  );

  /// 改约（§3.11）。
  Future<bool> reschedule({
    required DateTime appointmentDate,
    required String slotStart,
    required String idempotencyKey,
  }) => _mutate(
    () => ref
        .read(merchantApiProvider)
        .rescheduleBooking(
          orderNo,
          appointmentDate: appointmentDate,
          slotStart: slotStart,
          idempotencyKey: idempotencyKey,
        ),
  );

  /// 提交评价（§3.13）。[images] 是 /review_images 上传后拿到的长期地址
  /// （最多 9 张，客户端已按服务端上限收口）。
  Future<bool> submitReview({
    required int rating,
    List<String> tags = const <String>[],
    String content = '',
    List<String> images = const <String>[],
  }) => _mutate(
    () => ref
        .read(merchantApiProvider)
        .submitBookingReview(
          orderNo,
          rating: rating,
          tags: tags,
          content: content,
          images: images,
        ),
  );

  Future<bool> _mutate(Future<MerchantBooking> Function() action) async {
    if (state.busy) return false;
    state = state.copyWith(busy: true, clearActionFailure: true);
    try {
      final booking = await action();
      if (_disposed) return false;
      state = state.copyWith(
        phase: MerchantBookingPhase.ready,
        booking: booking,
        busy: false,
      );
      return true;
    } on Object catch (error) {
      if (_disposed) return false;
      final kind = merchantFailureKindOf(error);
      if (kind == MerchantFailureKind.cancelled) {
        state = state.copyWith(busy: false);
        return false;
      }
      state = state.copyWith(busy: false, actionFailure: kind);
      return false;
    }
  }
}
