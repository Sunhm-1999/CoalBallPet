import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../network/api_transport_types.dart';
import '../orders/orders_models.dart';
import '../orders/orders_repository.dart';

final class ProfileTransactionsData {
  const ProfileTransactionsData({
    this.transactions,
    this.currentPage = 0,
    this.hasMore = false,
    this.ledgerLoading = false,
    this.ledgerLoadingMore = false,
    this.ledgerError,
    this.filter = 'all',
    this.ledgerYear = 2026,
    this.ledgerMonth = 8,
    this.periodSummary,
    this.periodLoading = false,
    this.periodError,
    this.pointPurchaseOptions,
    this.topupLoading = false,
    this.topupError,
    this.topupLoadScheduled = false,
  });

  final OrdersWalletTransactionsPage? transactions;
  final int currentPage;
  final bool hasMore;
  final bool ledgerLoading;
  final bool ledgerLoadingMore;
  final String? ledgerError;
  final String filter;
  final int ledgerYear;
  final int ledgerMonth;
  final OrdersWalletSummary? periodSummary;
  final bool periodLoading;
  final String? periodError;
  final OrdersPointPurchaseOptions? pointPurchaseOptions;
  final bool topupLoading;
  final String? topupError;
  final bool topupLoadScheduled;

  ProfileTransactionsData copyWith({
    OrdersWalletTransactionsPage? transactions,
    int? currentPage,
    bool? hasMore,
    bool? ledgerLoading,
    bool? ledgerLoadingMore,
    String? ledgerError,
    bool clearLedgerError = false,
    String? filter,
    int? ledgerYear,
    int? ledgerMonth,
    OrdersWalletSummary? periodSummary,
    bool? periodLoading,
    String? periodError,
    bool clearPeriodError = false,
    OrdersPointPurchaseOptions? pointPurchaseOptions,
    bool? topupLoading,
    String? topupError,
    bool clearTopupError = false,
    bool? topupLoadScheduled,
  }) {
    return ProfileTransactionsData(
      transactions: transactions ?? this.transactions,
      currentPage: currentPage ?? this.currentPage,
      hasMore: hasMore ?? this.hasMore,
      ledgerLoading: ledgerLoading ?? this.ledgerLoading,
      ledgerLoadingMore: ledgerLoadingMore ?? this.ledgerLoadingMore,
      ledgerError: clearLedgerError ? null : ledgerError ?? this.ledgerError,
      filter: filter ?? this.filter,
      ledgerYear: ledgerYear ?? this.ledgerYear,
      ledgerMonth: ledgerMonth ?? this.ledgerMonth,
      periodSummary: periodSummary ?? this.periodSummary,
      periodLoading: periodLoading ?? this.periodLoading,
      periodError: clearPeriodError ? null : periodError ?? this.periodError,
      pointPurchaseOptions: pointPurchaseOptions ?? this.pointPurchaseOptions,
      topupLoading: topupLoading ?? this.topupLoading,
      topupError: clearTopupError ? null : topupError ?? this.topupError,
      topupLoadScheduled: topupLoadScheduled ?? this.topupLoadScheduled,
    );
  }
}

final class ProfileTransactionsControllerNotifier
    extends Notifier<ProfileTransactionsData> {
  RequestCancellation? _ledgerCancellation;
  RequestCancellation? _periodCancellation;
  RequestCancellation? _topupCancellation;
  int _periodGeneration = 0;

  @override
  ProfileTransactionsData build() {
    final now = ref.read(appClockProvider)().toUtc();
    ref.onDispose(() {
      _ledgerCancellation?.cancel();
      _periodCancellation?.cancel();
      _topupCancellation?.cancel();
    });
    return ProfileTransactionsData(
      ledgerYear: now.year,
      ledgerMonth: now.month,
    );
  }

  /// 切换明细筛选（全部/获取/消耗）并保留已渲染的明细行；返回 false 表示筛选未变化。
  ///
  /// 防闪烁：**不清空 `transactions`**。页面在“无数据 + 加载中”时才画「明细加载中…」
  /// 占位（`profile_page.dart` 的 `_ledgerPage`），旧实现把 `transactions` 置 null 会让
  /// 整块明细卡在切 Tab 的那一帧塌成一行占位、请求回来再整块挂回，一收一放就是切换
  /// 时的闪烁。保留旧行后新数据到位直接原地换行，布局不再塌缩；首次进入页面时
  /// `transactions` 本来就是 null，首次加载占位语义不变。
  ///
  /// `hasMore`/`currentPage` 归零：旧筛选的分页游标不能用于新筛选，且在拿到新筛选
  /// 首屏前禁止触发加载更多（否则新筛选的下一页会与旧筛选的行混排）。
  ///
  /// `ledgerError` 一并清空：错误属于上一次请求，切筛选时不得残留（否则会与新一次
  /// 加载同时在屏）。
  bool changeLedgerFilter(String value) {
    if (state.filter == value) return false;
    _ledgerCancellation?.cancel();
    state = ProfileTransactionsData(
      transactions: state.transactions,
      currentPage: 0,
      hasMore: false,
      ledgerLoading: false,
      ledgerLoadingMore: false,
      ledgerError: null,
      filter: value,
      ledgerYear: state.ledgerYear,
      ledgerMonth: state.ledgerMonth,
      periodSummary: state.periodSummary,
      periodLoading: state.periodLoading,
      periodError: state.periodError,
      pointPurchaseOptions: state.pointPurchaseOptions,
      topupLoading: state.topupLoading,
      topupError: state.topupError,
      topupLoadScheduled: state.topupLoadScheduled,
    );
    return true;
  }

  bool changeLedgerMonth(int year, int month) {
    if (state.ledgerYear == year && state.ledgerMonth == month) return false;
    _ledgerCancellation?.cancel();
    _periodCancellation?.cancel();
    _periodGeneration += 1;
    state = ProfileTransactionsData(
      transactions: null,
      currentPage: 0,
      hasMore: false,
      ledgerLoading: false,
      ledgerLoadingMore: false,
      ledgerError: null,
      filter: state.filter,
      ledgerYear: year,
      ledgerMonth: month,
      periodError: null,
      pointPurchaseOptions: state.pointPurchaseOptions,
      topupLoading: state.topupLoading,
      topupError: state.topupError,
      topupLoadScheduled: state.topupLoadScheduled,
    );
    return true;
  }

  void updatePeriodSummary(OrdersWalletSummary summary) {
    final now = ref.read(appClockProvider)().toUtc();
    if (state.ledgerYear != now.year || state.ledgerMonth != now.month) return;
    state = state.copyWith(
      periodSummary: summary,
      periodLoading: false,
      clearPeriodError: true,
    );
  }

  (DateTime, DateTime) _periodRange() {
    final start = DateTime.utc(state.ledgerYear, state.ledgerMonth);
    final end = DateTime.utc(state.ledgerYear, state.ledgerMonth + 1);
    return (start, end);
  }

  Future<OrdersResult<OrdersWalletSummary>?> loadLedgerPeriod() async {
    if (state.periodLoading) return null;
    final repository = ref.read(ordersRepositoryProvider);
    if (repository == null) return null;
    final (start, end) = _periodRange();

    _periodCancellation?.cancel();
    final cancellation = RequestCancellation();
    _periodCancellation = cancellation;
    final generation = ++_periodGeneration;
    state = state.copyWith(periodLoading: true, clearPeriodError: true);

    final result = await repository.getWalletSummary(
      startAt: start,
      endAt: end,
      cancellation: cancellation,
    );
    if (cancellation.isCancelled || generation != _periodGeneration) {
      return null;
    }
    switch (result) {
      case OrdersSucceeded<OrdersWalletSummary>(:final value):
        state = state.copyWith(
          periodSummary: value,
          periodLoading: false,
          clearPeriodError: true,
        );
        return result;
      case OrdersFailed<OrdersWalletSummary>(:final failure):
        if (failure.kind == OrdersFailureKind.cancelled) return null;
        final message = ref
            .read(ordersMessagesProvider)
            .presentFailure(failure);
        state = state.copyWith(
          periodLoading: false,
          clearPeriodError: true,
          periodError: message,
        );
        return result;
    }
  }

  Future<OrdersResult<OrdersWalletTransactionsPage>?> loadLedger({
    bool loadMore = false,
  }) async {
    if (state.ledgerLoading || state.ledgerLoadingMore) return null;
    final page = loadMore ? state.currentPage + 1 : 1;
    if (loadMore && !state.hasMore) return null;
    final direction = switch (state.filter) {
      'earned' => OrdersWalletTransactionDirection.credit,
      'spent' => OrdersWalletTransactionDirection.debit,
      _ => null,
    };
    final repository = ref.read(ordersRepositoryProvider);
    if (repository == null) return null;
    final (start, end) = _periodRange();

    _ledgerCancellation?.cancel();
    final cancellation = RequestCancellation();
    _ledgerCancellation = cancellation;
    state = state.copyWith(
      ledgerLoading: loadMore ? null : true,
      ledgerLoadingMore: loadMore ? true : null,
      clearLedgerError: !loadMore,
    );

    final result = await repository.getWalletTransactions(
      startAt: start,
      endAt: end,
      direction: direction,
      page: page,
      pageSize: 20,
      cancellation: cancellation,
    );
    if (cancellation.isCancelled) return null;
    switch (result) {
      case OrdersSucceeded<OrdersWalletTransactionsPage>(:final value):
        final existing = loadMore
            ? (state.transactions?.transactions ??
                  const <OrdersWalletTransaction>[])
            : const <OrdersWalletTransaction>[];
        final merged = <OrdersWalletTransaction>[
          ...existing,
          ...value.transactions,
        ];
        state = state.copyWith(
          transactions: OrdersWalletTransactionsPage(
            transactions: merged,
            total: value.total,
            page: value.page,
            pageSize: value.pageSize,
          ),
          currentPage: value.page,
          hasMore: value.transactions.isNotEmpty && merged.length < value.total,
          ledgerLoading: false,
          ledgerLoadingMore: false,
        );
        return result;
      case OrdersFailed<OrdersWalletTransactionsPage>(:final failure):
        if (failure.kind == OrdersFailureKind.cancelled) return null;
        final message = ref
            .read(ordersMessagesProvider)
            .presentFailure(failure);
        state = state.copyWith(
          ledgerLoading: false,
          ledgerLoadingMore: false,
          clearLedgerError: !loadMore,
          ledgerError: message,
        );
        return result;
    }
  }

  Future<OrdersResult<OrdersPointPurchaseOptions>?> ensureTopupLoaded({
    bool refresh = false,
  }) async {
    if (state.topupLoadScheduled) return null;
    if (!refresh && state.pointPurchaseOptions != null) return null;
    final repository = ref.read(ordersRepositoryProvider);
    if (repository == null) return null;

    state = state.copyWith(
      topupLoadScheduled: true,
      topupLoading: true,
      clearTopupError: true,
    );
    _topupCancellation?.cancel();
    final cancellation = RequestCancellation();
    _topupCancellation = cancellation;
    final result = await repository.getPointPurchaseOptions(
      cancellation: cancellation,
    );
    if (cancellation.isCancelled) return null;
    switch (result) {
      case OrdersSucceeded<OrdersPointPurchaseOptions>(:final value):
        state = state.copyWith(
          pointPurchaseOptions: value,
          topupLoading: false,
          topupLoadScheduled: false,
        );
        return result;
      case OrdersFailed<OrdersPointPurchaseOptions>(:final failure):
        if (failure.kind == OrdersFailureKind.cancelled) return null;
        final message = ref
            .read(ordersMessagesProvider)
            .presentFailure(failure);
        state = state.copyWith(
          topupLoading: false,
          topupLoadScheduled: false,
          clearTopupError: true,
          topupError: message,
        );
        return result;
    }
  }

  void updatePointPurchaseBalance(int balance) {
    final options = state.pointPurchaseOptions;
    if (options == null) return;
    state = state.copyWith(
      pointPurchaseOptions: OrdersPointPurchaseOptions(
        balance: balance,
        options: options.options,
      ),
    );
  }
}

final profileTransactionsStateProvider =
    NotifierProvider<
      ProfileTransactionsControllerNotifier,
      ProfileTransactionsData
    >(ProfileTransactionsControllerNotifier.new);
