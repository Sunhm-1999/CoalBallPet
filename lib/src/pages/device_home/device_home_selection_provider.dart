import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 设备主页当前选中的设备（设备 id）。
///
/// 设备轨点选、管理面板点选与页面头「管理」共用这一份状态：面板里选一台 → 回到
/// 主页就切到那台，不离开当前页（v2「多设备原地切换」）。
final deviceHomeSelectionProvider =
    NotifierProvider<DeviceHomeSelectionNotifier, String?>(
      DeviceHomeSelectionNotifier.new,
    );

class DeviceHomeSelectionNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? id) => state = id;
}
