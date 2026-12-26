import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../network/api_transport_types.dart';
import '../orders/orders_models.dart';
import '../orders/orders_repository.dart';

/// 我的页「我的订单」列表数据：分页台账、筛选、加载状态与选中订单。
///
/// 订单覆盖会员、毛球、设备云服务、专属形象解锁、小屋软装/设备包与护理预约
/// 七类记录（`GET /orders`）；毛球兑换与实物商城订单不在此列，状态筛选由服务端完成。
final class ProfileOrdersData {
  const ProfileOrdersData({
    this.orders,
    this.currentPage = 0,
    this.hasMore = false,
    this.loading = false,
    this.loadingMore = false,
    this.error,
    this.filter = 'all',
    this.selectedOrder,
  });

  /// 已加载的订单台账；首次加载完成前为 null，用于区分空列表与未加载。
  final OrdersUserOrdersPage? orders;
  final int currentPage;
  final bool hasMore;
  final bool loading;
  final bool loadingMore;

  /// 首屏加载失败或加载更多失败的可展示错误文案；null 表示无错误。
  final String? error;

  /// 状态筛选：all 全部 / pending-payment 待支付 / paid 已支付，
  /// 与「我的订单」入口卡片和页面 Tab 共用同一取值。
  final String filter;

  /// 点击订单卡片进入详情页时选中的订单。
  final OrdersUserOrder? selectedOrder;

  ProfileOrdersData copyWith({
    OrdersUserOrdersPage? orders,
    int? currentPage,
    bool? hasMore,
    bool? loading,
    bool? loadingMore,
    String? error,
    bool clearError = false,
    String? filter,
    Object? selectedOrder = _unset,
  }) {
    return ProfileOrdersData(
      orders: orders ?? this.orders,
      currentPage: currentPage ?? this.currentPage,
      hasMore: hasMore ?? this.hasMore,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      error: clearError ? null : error ?? this.error,
      filter: filter ?? this.filter,
      selectedOrder: selectedOrder == _unset
          ? this.selectedOrder
          : selectedOrder as OrdersUserOrder?,
    );
  }
}

const _unset = Object();

final class ProfileOrdersControllerNotifier
    extends Notifier<ProfileOrdersData> {
  RequestCancellation? _cancellation;

  @override
  ProfileOrdersData build() {
    ref.onDispose(() => _cancellation?.cancel());
    return const ProfileOrdersData();
  }

  /// 切换状态筛选并清空已加载台账；返回 false 表示筛选未变化。
  /// 页面在收到 true 后跳回列表顶部并触发 [loadOrders]。
  bool changeFilter(String filter) {
    if (state.filter == filter) return false;
    _cancellation?.cancel();
    state = ProfileOrdersData(filter: filter);
    return true;
  }

  /// 记录进入详情页的订单；从详情页返回后列表仍保持原状态。
  void selectOrder(OrdersUserOrder order) {
    state = state.copyWith(selectedOrder: order);
  }

  /// 按订单号拉取详情，供外部入口直接打开订单详情使用。
  ///
  /// 不复用列表分页查找：目标订单可能在第二页之后，或者当前筛选是「待支付」。
  Future<OrdersResult<OrdersUserOrder>?> loadOrder(String orderNo) async {
    final repository = ref.read(ordersRepositoryProvider);
    if (repository == null) return null;
    final result = await repository.getUserOrder(orderNo: orderNo);
    if (result case OrdersSucceeded<OrdersUserOrder>(:final value)) {
      state = state.copyWith(selectedOrder: value);
    }
    return result;
  }

  /// 取消一笔待支付订单；成功后同步列表与详情里的同一笔订单。
  ///
  /// 「待支付」筛选下取消后的订单不再属于该筛选，必须重新拉第一页：只在本地删一条会
  /// 让后续 offset 分页整体前移，漏掉原本第二页的第一条。其余筛选用服务端返回的
  /// 已取消投影原地替换，不会改变总数。
  Future<OrdersResult<OrdersUserOrder>?> cancelOrder(String orderNo) async {
    final repository = ref.read(ordersRepositoryProvider);
    if (repository == null) return null;
    final result = await repository.cancelUserOrder(orderNo: orderNo);
    if (result case OrdersSucceeded<OrdersUserOrder>(:final value)) {
      state = state.copyWith(selectedOrder: value);
      if (state.filter == 'pending-payment') {
        await loadOrders();
      } else {
        final current = state.orders;
        if (current != null) {
          final merged = current.orders
              .map((order) => order.orderNo == orderNo ? value : order)
              .toList(growable: false);
          state = state.copyWith(
            orders: OrdersUserOrdersPage(
              orders: merged,
              total: current.total,
              page: current.page,
              pageSize: current.pageSize,
            ),
          );
        }
      }
    }
    return result;
  }

  /// 加载「我的订单」列表：首屏替换整页数据，加载更多时按页合并追加。
  ///
  /// 每次调用取消上一次未完成的请求；取消、重复加载与仓储不可用时
  /// 直接返回 null，不修改状态。错误文案来自 [OrdersMessageCatalog]。
  Future<OrdersResult<OrdersUserOrdersPage>?> loadOrders({
    bool loadMore = false,
  }) async {
    if (state.loading || state.loadingMore) return null;
    final page = loadMore ? state.currentPage + 1 : 1;
    if (loadMore && !state.hasMore) return null;
    final repository = ref.read(ordersRepositoryProvider);
    if (repository == null) return null;
    final filter = switch (state.filter) {
      'pending-payment' => OrdersUserOrderFilter.pendingPayment,
      'paid' => OrdersUserOrderFilter.paid,
      _ => OrdersUserOrderFilter.all,
    };

    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    state = state.copyWith(
      loading: loadMore ? null : true,
      loadingMore: loadMore ? true : null,
      clearError: !loadMore,
    );

    final result = await repository.getUserOrders(
      filter: filter,
      page: page,
      pageSize: 20,
      cancellation: cancellation,
    );
    if (cancellation.isCancelled) return null;
    switch (result) {
      case OrdersSucceeded<OrdersUserOrdersPage>(:final value):
        final existing = loadMore
            ? (state.orders?.orders ?? const <OrdersUserOrder>[])
            : const <OrdersUserOrder>[];
        final merged = <OrdersUserOrder>[...existing, ...value.orders];
        state = state.copyWith(
          orders: OrdersUserOrdersPage(
            orders: merged,
            total: value.total,
            page: value.page,
            pageSize: value.pageSize,
          ),
          currentPage: value.page,
          hasMore: value.orders.isNotEmpty && merged.length < value.total,
          loading: false,
          loadingMore: false,
          clearError: true,
        );
        return result;
      case OrdersFailed<OrdersUserOrdersPage>(:final failure):
        if (failure.kind == OrdersFailureKind.cancelled) return null;
        final message = ref
            .read(ordersMessagesProvider)
            .presentFailure(failure);
        state = state.copyWith(
          loading: false,
          loadingMore: false,
          error: message,
        );
        return result;
    }
  }
}

final profileOrdersStateProvider =
    NotifierProvider<ProfileOrdersControllerNotifier, ProfileOrdersData>(
      ProfileOrdersControllerNotifier.new,
    );
