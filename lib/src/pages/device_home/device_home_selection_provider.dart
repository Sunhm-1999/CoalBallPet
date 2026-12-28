import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 设备主页当前选中的设备（设备 id）。
///
/// 顶部当前设备入口与设备主页共用这一份状态：切换弹层里选一台 → 主页就切到那台，
/// 不离开当前页（多设备原地切换）。
final deviceHomeSelectionProvider =
    NotifierProvider<DeviceHomeSelectionNotifier, String?>(
      DeviceHomeSelectionNotifier.new,
    );

class DeviceHomeSelectionNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? id) => state = id;
}
