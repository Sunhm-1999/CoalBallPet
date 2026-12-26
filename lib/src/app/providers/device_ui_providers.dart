// 设备页 UI 偏好（内存态）。
//
// 摄像头卡片边框样式偏好；通过 shared_preferences 跨重启持久化。
// 启动后由 `ui_preferences_bootstrap.dart` 异步恢复（§7.1 prefs 后置：
// 首帧先用默认值上屏，prefs 到达后原位写回），用户选择时异步落盘。

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../pages/devices_common_types.dart';

/// shared_preferences 实例（测试可 override 或使用
/// `SharedPreferences.setMockInitialValues`）。
final sharedPreferencesProvider = Provider<Future<SharedPreferences>>(
  (ref) => SharedPreferences.getInstance(),
);

/// 摄像头卡片边框样式存储键。
const cameraCardBorderStylePrefsKey = 'camera_card_border_style';

/// 从已打开的 [SharedPreferences] 恢复边框样式；
/// 未持久化或取值非法一律回退 [CameraCardBorderStyle.auto]。
CameraCardBorderStyle cameraCardBorderStyleFromPrefs(SharedPreferences prefs) {
  final raw = prefs.getString(cameraCardBorderStylePrefsKey);
  for (final style in CameraCardBorderStyle.values) {
    if (style.name == raw) return style;
  }
  return CameraCardBorderStyle.auto;
}

final class CameraCardBorderStyleNotifier
    extends Notifier<CameraCardBorderStyle> {
  CameraCardBorderStyleNotifier([
    this.initialStyle = CameraCardBorderStyle.auto,
  ]);

  /// 启动时从本地恢复的样式；未持久化过为 [CameraCardBorderStyle.auto]。
  final CameraCardBorderStyle initialStyle;

  /// 本次会话内用户是否已手动选择过样式；选择后启动恢复不再覆盖用户操作。
  bool _selected = false;

  @override
  CameraCardBorderStyle build() => initialStyle;

  void select(CameraCardBorderStyle style) {
    _selected = true;
    state = style;
    unawaited(_persist(style));
  }

  /// 启动后异步恢复本地偏好（§7.1 prefs 后置）：不落盘；
  /// 用户在恢复到达前已手动选择时保持用户选择。
  void restore(CameraCardBorderStyle style) {
    if (_selected) return;
    state = style;
  }

  Future<void> _persist(CameraCardBorderStyle style) async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      await prefs.setString(cameraCardBorderStylePrefsKey, style.name);
    } catch (_) {
      // 持久化失败不阻断 UI（如测试环境无插件实现）。
    }
  }
}

/// 摄像头卡片边框样式偏好（全局，默认自动）。
final cameraCardBorderStyleProvider =
    NotifierProvider<CameraCardBorderStyleNotifier, CameraCardBorderStyle>(
      CameraCardBorderStyleNotifier.new,
    );
