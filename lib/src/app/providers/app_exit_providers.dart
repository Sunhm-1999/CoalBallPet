import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 应用退出动作（「不同意并退出」这类必须离开 App 的入口用）。
///
/// 为什么需要按平台分派（Flutter `SystemNavigator.pop` 的官方定义）：
/// - **Android**：把当前 Activity 出栈，应用真正退出；
/// - **iOS**：只是 `popViewControllerAnimated:`（root 是 `UINavigationController`
///   时）或 `dismissViewControllerAnimated:completion:`（栈顶是
///   `FlutterViewController` 时）——**不结束进程**。App 启动后
///   `FlutterViewController` 就是 root，对 root 调 dismiss 是空操作，于是
///   用户点了「不同意并退出」而画面毫无反应。
///
/// 要兑现「不同意并退出」的字面承诺，iOS 只能主动终止进程。Apple HIG 不鼓励
/// App 自行退出（Flutter 文档也提示 `exit` 会让平台看起来像崩溃），因此这里
/// **只在 iOS 走 `exit(0)`**，Android 保持既有 `SystemNavigator.pop()` 语义。
///
/// [forceExit] 可注入：单元测试据此断言 iOS 分支确实终止进程，又不必真的杀掉
/// 测试进程（`exit(0)` 在测试里会连带杀掉 test runner）。
Future<void> performAppExit({
  TargetPlatform? platform,
  void Function(int exitCode)? forceExit,
}) async {
  final target = platform ?? defaultTargetPlatform;
  final terminate = forceExit ?? exit;
  if (target == TargetPlatform.iOS) {
    terminate(0);
    return;
  }
  await SystemNavigator.pop();
}

/// 「退出 App」这个动作的注入点：页面只依赖它，测试可 override 成记录型 fake。
typedef AppExit = Future<void> Function();

final appExitProvider = Provider<AppExit>((ref) => performAppExit);
