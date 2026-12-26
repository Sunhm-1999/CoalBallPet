import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// 页面级贴底底栏实际使用的**底部安全区**。
///
/// 为什么只折半（2026-11-24 全 App 底栏统一，依据 2026-09-21 主 Tab 底栏的同一
/// 次修复）：iOS 的 Home Indicator 安全区约 34dp。底栏如果把它**整段**叠在设计
/// 内距上（`设计底距 + safeBottom`），iOS 的底栏就会比 Android 高出一整段安全区，
/// 按钮下面空出一大片；Android 的 `safeBottom` 通常是 0（手势导航约 24），所以
/// 同一个公式只在 iOS 上明显。主 Tab 底栏已经验证过「安全区只折算一半」既不会把
/// 内容压进手势区、又不会让整条栏明显偏高，页面级底栏沿用同一口径。
///
/// 其他平台原样返回，保证 Android / 桌面逐像素不变。
///
/// [safeBottom] 可选：组件已经把安全区作为参数拿进来时传它，避免再读一次
/// `MediaQuery`（也保证 widget 测试注入的模拟安全区仍按同一规则折算）。
double petFooterSafeBottom(BuildContext context, {double? safeBottom}) {
  final value = safeBottom ?? MediaQuery.paddingOf(context).bottom;
  return defaultTargetPlatform == TargetPlatform.iOS ? value / 2 : value;
}
