import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../network/api_transport_types.dart';
import '../orders/orders_models.dart';
import '../orders/orders_repository.dart';

final class ProfileMembershipData {
  const ProfileMembershipData({
    this.center,
    this.schedule,
    this.loading = false,
  });

  final OrdersMembershipCenter? center;
  final OrdersMembershipSchedule? schedule;
  final bool loading;
}

final class ProfileMembershipControllerNotifier
    extends Notifier<ProfileMembershipData> {
  RequestCancellation? _cancellation;

  @override
  ProfileMembershipData build() {
    ref.onDispose(() => _cancellation?.cancel());
    return const ProfileMembershipData();
  }

  void update({
    required OrdersMembershipCenter center,
    OrdersMembershipSchedule? schedule,
  }) {
    state = ProfileMembershipData(
      center: center,
      schedule: schedule,
      loading: state.loading,
    );
  }

  Future<
    (
      OrdersResult<OrdersMembershipCenter>?,
      OrdersResult<OrdersMembershipSchedule>?,
    )
  >
  load({required bool refresh}) async {
    if (state.loading) return (null, null);
    if (!refresh && state.center != null) return (null, null);
    final repository = ref.read(ordersRepositoryProvider);
    if (repository == null) return (null, null);

    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    state = ProfileMembershipData(
      center: state.center,
      schedule: state.schedule,
      loading: true,
    );

    final centerResult = await repository.getMembershipCenter(
      cancellation: cancellation,
    );
    if (cancellation.isCancelled) return (null, null);
    switch (centerResult) {
      case OrdersFailed<OrdersMembershipCenter>():
        state = ProfileMembershipData(
          center: state.center,
          schedule: state.schedule,
          loading: false,
        );
        return (centerResult, null);
      case OrdersSucceeded<OrdersMembershipCenter>(:final value):
        final center = value;
        final scheduleResult = await repository.getMembershipSchedule(
          cancellation: cancellation,
        );
        if (cancellation.isCancelled) return (null, null);
        state = ProfileMembershipData(
          center: center,
          schedule: switch (scheduleResult) {
            OrdersSucceeded<OrdersMembershipSchedule>(:final value) => value,
            OrdersFailed<OrdersMembershipSchedule>() => null,
          },
          loading: false,
        );
        return (centerResult, scheduleResult);
    }
  }
}

final profileMembershipStateProvider =
    NotifierProvider<
      ProfileMembershipControllerNotifier,
      ProfileMembershipData
    >(ProfileMembershipControllerNotifier.new);
