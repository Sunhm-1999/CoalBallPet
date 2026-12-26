import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../config/app_config.dart';
import 'devices_feeder_types.dart';
import 'devices_litter_types.dart';

final class FeederUiControllerNotifier extends Notifier<FeederUiState> {
  @override
  FeederUiState build() =>
      FeederUiState(language: ref.watch(appConfigProvider).language);

  void syncDeviceName(String name) {
    if (name.isEmpty || name == state.deviceName) return;
    state = state.copyWith(deviceName: name);
  }

  void saveDeviceName(String next) {
    if (next.isEmpty) return;
    state = state.copyWith(deviceName: next);
  }

  void completeFeed(int portions) {
    final grams = portions * 5;
    final now = DateTime.now();
    final time =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    // 演示记录 / 动态的展示文案；`type` / `amount` / `avatar` 是结构字段，
    // 与 `FeederUiState` 里的中英并列表同口径，任何语言下都不变。
    final english = state.language == AppLanguage.english;
    final nextRecords = List<FeederRecord>.of(state.records)
      ..insert(0, (
        type: 'manual',
        time: english ? 'Today $time' : '今天 $time',
        title: english ? 'Manual feeding' : '手动喂食',
        amount: grams,
        detail: english ? 'Bin 01 · Fed from the app' : '01 仓 · App 远程喂食成功',
      ));
    final nextEvents = List<FeederEvent>.of(state.events)
      ..insert(0, (
        time: english ? 'Just now' : '刚刚',
        title: english ? 'Manual feeding done' : '手动出粮完成',
        detail: english
            ? 'Bin 01 dispensed $grams g. The feeder is working normally.'
            : '01 仓出粮 $grams g，设备运行正常。',
        avatar: null,
      ));
    state = state.copyWith(
      todayFeedCount: state.todayFeedCount + 1,
      records: nextRecords,
      events: nextEvents,
    );
  }

  void togglePlan(String id) {
    state = state.copyWith(
      plans: [
        for (final plan in state.plans)
          if (plan.id == id) plan.copyWith(enabled: !plan.enabled) else plan,
      ],
    );
  }

  /// 本地演示态删除计划（真实接口保存/删除走 [DeviceSchedulesControllerNotifier]）。
  void removePlan(String id) {
    state = state.copyWith(
      plans: state.plans.where((plan) => plan.id != id).toList(growable: false),
    );
  }

  void savePlan({
    required String? id,
    required Set<String> days,
    required String time,
    required String title,
    required int portions,
  }) {
    final nextPlans = List<FeederPlan>.of(state.plans);
    final existingIndex = id == null
        ? -1
        : nextPlans.indexWhere((plan) => plan.id == id);
    if (existingIndex < 0) {
      nextPlans.add(
        FeederPlan(
          id: id ?? 'plan-${DateTime.now().millisecondsSinceEpoch}',
          days: days,
          time: time,
          title: title,
          portions: portions,
        ),
      );
    } else {
      nextPlans[existingIndex] = nextPlans[existingIndex].copyWith(
        days: days,
        time: time,
        title: title,
        portions: portions,
      );
    }
    state = state.copyWith(plans: nextPlans);
  }

  void setChildLock(bool value) {
    state = state.copyWith(childLock: value);
  }

  void addShareMember(String name) {
    // 成员名是身份（`removeShareMember` 按名字匹配），任何语言下都不翻译；
    // 头像占位字与「等待确认」说明走设备词表。
    final messages = ref.read(deviceMessagesProvider);
    state = state.copyWith(
      shareMembers: [
        FeederShareMember(
          mark: messages.inviteMark,
          name: name,
          detail: messages.deviceShareMemberPending,
        ),
        ...state.shareMembers,
      ],
    );
  }

  void removeShareMember(String name) {
    state = state.copyWith(
      shareMembers: state.shareMembers
          .where((member) => member.name != name)
          .toList(growable: false),
    );
  }
}

final feederUiStateProvider =
    NotifierProvider.autoDispose<FeederUiControllerNotifier, FeederUiState>(
      FeederUiControllerNotifier.new,
    );

final class LitterUiControllerNotifier extends Notifier<LitterUiState> {
  @override
  LitterUiState build() =>
      LitterUiState(language: ref.watch(appConfigProvider).language);

  void syncDeviceName(String name) {
    if (name.isEmpty || name == state.deviceName) return;
    state = state.copyWith(deviceName: name);
  }

  void saveDeviceName(String next) {
    if (next.isEmpty) return;
    state = state.copyWith(deviceName: next);
  }

  void toggleCleaningPlan(String id) {
    state = state.copyWith(
      cleaningPlans: [
        for (final plan in state.cleaningPlans)
          if (plan.id == id) plan.copyWith(enabled: !plan.enabled) else plan,
      ],
    );
  }

  /// 本地演示态删除清理计划（真实接口保存/删除走 [DeviceSchedulesControllerNotifier]）。
  void removeCleaningPlan(String id) {
    state = state.copyWith(
      cleaningPlans: state.cleaningPlans
          .where((plan) => plan.id != id)
          .toList(growable: false),
    );
  }

  void saveCleaningPlan({
    required String? id,
    required Set<String> days,
    required String time,
    required String title,
    required int delay,
  }) {
    final nextPlans = List<LitterCleaningPlan>.of(state.cleaningPlans);
    final existingIndex = id == null
        ? -1
        : nextPlans.indexWhere((plan) => plan.id == id);
    if (existingIndex < 0) {
      nextPlans.add(
        LitterCleaningPlan(
          id: id ?? 'clean-plan-${state.cleaningPlans.length + 1}',
          days: days,
          time: time,
          title: title,
          delay: delay,
          enabled: true,
        ),
      );
    } else {
      nextPlans[existingIndex] = nextPlans[existingIndex].copyWith(
        days: days,
        time: time,
        title: title,
        delay: delay,
      );
    }
    state = state.copyWith(cleaningPlans: nextPlans);
  }
}

final litterUiStateProvider =
    NotifierProvider.autoDispose<LitterUiControllerNotifier, LitterUiState>(
      LitterUiControllerNotifier.new,
    );
