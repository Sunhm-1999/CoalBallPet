import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../home/home_controller_notifier.dart';
import '../network/api_transport_types.dart';
import '../orders/orders_models.dart';
import '../orders/orders_repository.dart';
import 'profile_transactions_controller_notifier.dart';

final class ProfileWalletData {
  const ProfileWalletData({this.walletSummary, this.taskCenter});

  final OrdersWalletSummary? walletSummary;
  final OrdersTaskCenter? taskCenter;
}

final class ProfileDataControllerNotifier extends Notifier<ProfileWalletData> {
  RequestCancellation? _walletCancellation;
  RequestCancellation? _taskCancellation;

  @override
  ProfileWalletData build() {
    ref.onDispose(() {
      _walletCancellation?.cancel();
      _taskCancellation?.cancel();
    });
    return const ProfileWalletData();
  }

  Future<OrdersResult<OrdersWalletSummary>?>? _walletInFlight;

  /// 拉取钱包余额。
  ///
  /// 同一刻只发一次：7 处调用点（资料页/任务中心/云服务/相机 AI/毛球明细/
  /// 问答/发分享）在相邻页面相继挂载时会同刻调用，此前每次调用都**取消上一个
  /// 在飞请求再重发**，N 个调用方 = N 次往返 + (N−1) 次白取消；合并后共享同一
  /// 在飞结果，取消语义仅保留给 dispose。形制与 `authenticated_api_client.dart`
  /// 的 `_refreshInFlight` 一致。
  Future<OrdersResult<OrdersWalletSummary>?> loadWallet() {
    final existing = _walletInFlight;
    if (existing != null) return existing;
    late final Future<OrdersResult<OrdersWalletSummary>?> operation;
    operation = _loadWalletOnce().whenComplete(() {
      if (identical(_walletInFlight, operation)) _walletInFlight = null;
    });
    _walletInFlight = operation;
    return operation;
  }

  Future<OrdersResult<OrdersWalletSummary>?> _loadWalletOnce() async {
    final repository =
        ref.read(ordersRepositoryProvider) ??
        PreviewOrdersRepository(language: ref.read(appLanguageProvider));
    _walletCancellation?.cancel();
    final cancellation = RequestCancellation();
    _walletCancellation = cancellation;
    final result = await repository.getWalletSummary(
      cancellation: cancellation,
    );
    if (cancellation.isCancelled) return null;
    switch (result) {
      case OrdersSucceeded<OrdersWalletSummary>(:final value):
        state = ProfileWalletData(
          walletSummary: value,
          taskCenter: state.taskCenter,
        );
        return result;
      case OrdersFailed<OrdersWalletSummary>():
        return result;
    }
  }

  Future<OrdersResult<OrdersTaskCenter>?> loadTaskCenter() async {
    final repository =
        ref.read(ordersRepositoryProvider) ??
        PreviewOrdersRepository(language: ref.read(appLanguageProvider));
    _taskCancellation?.cancel();
    final cancellation = RequestCancellation();
    _taskCancellation = cancellation;
    final petId = ref.read(homePageStateProvider).snapshot?.pet.petId;
    final result = await repository.getTaskCenter(
      petId: petId,
      cancellation: cancellation,
    );
    if (cancellation.isCancelled) return null;
    switch (result) {
      case OrdersSucceeded<OrdersTaskCenter>(:final value):
        state = ProfileWalletData(
          walletSummary: state.walletSummary,
          taskCenter: value,
        );
        return result;
      case OrdersFailed<OrdersTaskCenter>():
        return result;
    }
  }

  void updateWalletSummary(OrdersWalletSummary summary) {
    state = ProfileWalletData(
      walletSummary: summary,
      taskCenter: state.taskCenter,
    );
  }

  /// 以「服务端返回的最新余额」刷新共享钱包——单一真源实现：
  /// 资料页/首页/毛球明细等共享余额统一以 `profileData.walletSummary` 为准，
  /// 各付费流程（兑换/签到/爱心/日记激活/问答扣费/云服务开通…）只调用
  /// 本方法一处；台账充值/爱心聚合与签到页门禁所需值由其各自流程状态承载，
  /// 不再维护 profileSnapshot 钱包副本（§4 P2-4）。
  void updateWalletFromBalance(int balance) {
    final summary = state.walletSummary;
    if (summary != null) {
      final next = OrdersWalletSummary(
        balance: balance,
        earnedThisMonth: summary.earnedThisMonth,
        spentThisMonth: summary.spentThisMonth,
        purchasedBalance: summary.purchasedBalance,
        activityBalance: summary.activityBalance,
        updatedAt: summary.updatedAt,
      );
      updateWalletSummary(next);
    }
    ref
        .read(profileTransactionsStateProvider.notifier)
        .updatePointPurchaseBalance(balance);
  }
}

final profileDataStateProvider =
    NotifierProvider<ProfileDataControllerNotifier, ProfileWalletData>(
      ProfileDataControllerNotifier.new,
    );
