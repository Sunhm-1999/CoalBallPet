import 'dart:async';

import 'package:flutter/services.dart';

/// 底部导航与选择卡真正发生切换时的一次性反馈。
///
/// 震动走 Flutter 的标准 [HapticFeedback]；点击音走原生通道播放随包携带的
/// 短音频。音频由 Android `SoundPool` / iOS System Sound 预加载，避免在点击时
/// 再初始化播放器。原生通道不可用时退回到系统点击音，不阻断切换本身。
abstract final class PetNavFeedback {
  static const MethodChannel _soundChannel = MethodChannel(
    'furball_home/nav_feedback',
  );

  /// 播放一次「切换」反馈：轻触震动与短促点击音同时发出。
  ///
  /// 仅在选中项真的发生变化时调用；点已经选中的 Tab（回顶）不会重复响铃。
  static Future<void> playSwitch() async {
    unawaited(_playHaptic());
    if (!await _playBundledSound()) {
      await _playFallbackSound();
    }
  }

  /// 宠物类型卡等选择控件发生时的一次短点击音。
  ///
  /// 只在选中项变化时调用；视觉按压由 `PetPressable` 承担，这里不叠加震动。
  static Future<void> playSelection() async {
    if (!await _playBundledSound()) {
      await _playFallbackSound();
    }
  }

  static Future<void> _playHaptic() async {
    try {
      await HapticFeedback.lightImpact();
    } on MissingPluginException {
      // 桌面 / Web 无触感硬件：静默跳过。
    } on PlatformException {
      // 系统拒绝震动时不影响音效和切换。
    }
  }

  static Future<bool> _playBundledSound() async {
    try {
      return await _soundChannel.invokeMethod<bool>('playSwitchSound') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<void> _playFallbackSound() async {
    try {
      await SystemSound.play(SystemSoundType.click);
    } on MissingPluginException {
      // 没有系统点击音的平台保持静音；震动已经完成反馈。
    } on PlatformException {
      // 系统点击音不可用时同样保持静默。
    }
  }
}
