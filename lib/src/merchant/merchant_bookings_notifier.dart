import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/merchant_providers.dart';
import 'merchant_booking_models.dart';
import 'merchant_failure.dart';

/// 「我的预约」列表的加载阶段。
enum MerchantBookingsPhase { idle, loading, ready, error }

/// 「我的预约」的唯一状态：状态筛选 + 分页台账 + 失败分类。
///
/// 契约 §3.8：`status` 为空 / `ALL` 表示全部；筛选切换时从第一页重新请求。
final class MerchantBookingsState {
  MerchantBookingsState({
    this.phase = MerchantBookingsPhase.idle,
    List<MerchantBooking> bookings = const <MerchantBooking>[],
    this.status,
    this.total = 0,
    this.page = 0,
    this.pageSize = MerchantBookingsNotifier.pageSize,
    this.loadingMore = false,
    this.loadMoreFailed = false,
    this.failure,
  }) : bookings = List<MerchantBooking>.unmodifiable(bookings);

  static final MerchantBookingsState initial = MerchantBookingsState();

  final MerchantBookingsPhase phase;
  final List<MerchantBooking> bookings;

  /// 当前筛选；`null` = 全部。
  final MerchantBookingStatus? status;
  final int total;
  final int page;
  final int pageSize;
  final bool loadingMore;
  final bool loadMoreFailed;
  final MerchantFailureKind? failure;

  bool get isLoading => phase == MerchantBookingsPhase.loading;
  bool get hasError => phase == MerchantBookingsPhase.error;
  bool get hasMore => page > 0 && page * pageSize < total;

  MerchantBookingsState copyWith({
    MerchantBookingsPhase? phase,
    List<MerchantBooking>? bookings,
    MerchantBookingStatus? status,
    bool clearStatus = false,
    int? total,
    int? page,
    int? pageSize,
    bool? loadingMore,
    bool? loadMoreFailed,
    MerchantFailureKind? failure,
    bool clearFailure = false,
  }) {
    return MerchantBookingsState(
      phase: phase ?? this.phase,
      bookings: bookings ?? this.bookings,
      status: clearStatus ? null : (status ?? this.status),
      total: total ?? this.total,
      page: page ?? this.page,
      pageSize: pageSize ?? this.pageSize,
      loadingMore: loadingMore ?? this.loadingMore,
      loadMoreFailed: loadMoreFailed ?? this.loadMoreFailed,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }
}

/// 「我的预约」控制器：首屏、状态筛选、加载更多与从详情返回后的刷新。
final class MerchantBookingsNotifier extends Notifier<MerchantBookingsState> {
  static const int pageSize = 20;

  int _generation = 0;
  bool _disposed = false;

  @override
  MerchantBookingsState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
    });
    return MerchantBookingsState.initial;
  }

  /// 首屏 / 回到本页：以服务端为准整表替换。
  Future<void> load() async {
    final generation = ++_generation;
    state = state.copyWith(
      phase: MerchantBookingsPhase.loading,
      loadingMore: false,
      loadMoreFailed: false,
      clearFailure: true,
    );
    try {
      final feed = await ref
          .read(merchantApiProvider)
          .listBookings(
            status: _statusQuery(state.status),
            page: 1,
            pageSize: pageSize,
          );
      if (_disposed || generation != _generation) return;
      state = MerchantBookingsState(
        phase: MerchantBookingsPhase.ready,
        bookings: feed.bookings,
        status: state.status,
        total: feed.total,
        page: feed.page,
        pageSize: feed.pageSize,
      );
    } on Object catch (error) {
      if (_disposed || generation != _generation) return;
      final kind = merchantFailureKindOf(error);
      if (kind == MerchantFailureKind.cancelled) {
        state = state.copyWith(phase: MerchantBookingsPhase.idle);
        return;
      }
      state = state.copyWith(phase: MerchantBookingsPhase.error, failure: kind);
    }
  }

  /// 切状态筛选：[status] 为 `null` 表示全部（契约 §3.8）。
  Future<void> selectStatus(MerchantBookingStatus? status) async {
    if (status == state.status) return;
    state = state.copyWith(
      status: status,
      clearStatus: status == null,
      clearFailure: true,
    );
    final generation = ++_generation;
    state = state.copyWith(phase: MerchantBookingsPhase.loading);
    try {
      final feed = await ref
          .read(merchantApiProvider)
          .listBookings(
            status: _statusQuery(status),
            page: 1,
            pageSize: state.pageSize,
          );
      if (_disposed || generation != _generation) return;
      state = MerchantBookingsState(
        phase: MerchantBookingsPhase.ready,
        bookings: feed.bookings,
        status: status,
        total: feed.total,
        page: feed.page,
        pageSize: feed.pageSize,
      );
    } on Object catch (error) {
      if (_disposed || generation != _generation) return;
      final kind = merchantFailureKindOf(error);
      if (kind == MerchantFailureKind.cancelled) {
        state = state.copyWith(phase: MerchantBookingsPhase.idle);
        return;
      }
      state = state.copyWith(phase: MerchantBookingsPhase.error, failure: kind);
    }
  }

  /// 追加下一页；同一时刻只允许一个加载更多请求，失败保留已加载内容。
  Future<void> loadMore() async {
    if (state.phase != MerchantBookingsPhase.ready ||
        state.loadingMore ||
        !state.hasMore) {
      return;
    }
    final generation = _generation;
    final nextPage = state.page + 1;
    state = state.copyWith(loadingMore: true, loadMoreFailed: false);
    try {
      final feed = await ref
          .read(merchantApiProvider)
          .listBookings(
            status: _statusQuery(state.status),
            page: nextPage,
            pageSize: state.pageSize,
          );
      if (_disposed || generation != _generation) return;
      final seen = <String>{for (final item in state.bookings) item.orderNo};
      final merged = <MerchantBooking>[
        ...state.bookings,
        for (final item in feed.bookings)
          if (seen.add(item.orderNo)) item,
      ];
      state = state.copyWith(
        phase: MerchantBookingsPhase.ready,
        bookings: merged,
        total: feed.total,
        page: feed.page,
        loadingMore: false,
      );
    } on Object catch (error) {
      if (_disposed || generation != _generation) return;
      if (merchantFailureKindOf(error) == MerchantFailureKind.cancelled) {
        state = state.copyWith(loadingMore: false);
        return;
      }
      state = state.copyWith(loadingMore: false, loadMoreFailed: true);
    }
  }

  static String _statusQuery(MerchantBookingStatus? status) =>
      status == null ? '' : status.wireName;
}
