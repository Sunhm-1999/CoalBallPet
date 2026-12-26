import 'package:flutter/foundation.dart';

/// 调试日志总开关（网络层与业务层共用的唯一实现）。
///
/// - release/profile 恒短路：`kDebugMode` 是编译期常量，[appLogEnabled] 因此也是
///   const；`if (appLogEnabled)` 分支在 AOT 编译时被消除，分支内的字符串插值
///   不会执行，日志调用退化为空函数调用；
/// - debug 联调默认开启（开发者约定：debug 运行依赖日志定位问题）；
/// - 需要在 debug 下做帧数据对比时，用
///   `--dart-define=FURBALL_API_LOGS=false` 临时关闭全部调试日志。
///
/// 说明：Flutter 的 `debugPrint` 在 release 下**不会**被编译消除（框架只在
/// `foundation/print.dart` 里做 1KB/s 节流），因此业务日志必须经本开关短路。
const bool appLogEnabled =
    kDebugMode && bool.fromEnvironment('FURBALL_API_LOGS', defaultValue: true);

/// 联网/业务联调日志出口。
///
/// 调用点如涉及高频路径（每条 MQTT 消息、每个播放事件、每次语音 partial 结果），
/// 用 `if (appLogEnabled) appLog(...)` 包一层，避免 release 下构建参数字符串；
/// 冷路径（失败/异常分支）直接 [appLog] 即可。
void appLog(String message) {
  if (!appLogEnabled) return;
  debugPrint(message);
}
