import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// 相机权限状态。
///
/// 为什么不再用「是 / 否」两态：iOS 的权限行是**按需生成**的——从未
/// `AVCaptureDevice.requestAccess` 过的 App，系统设置里根本不会出现「相机」开关。
/// 把「从未申请过」（[notDetermined]）误判成「已被拒」，用户点「去开启」只会落到
/// 一页没有相机项的设置，永远开不出来（2026-11-24 用户口径（逐字）：「我现在 IOS
/// 跳转系统设置后没有相机，感觉像是 IOS 的本地权限没有开通相机」）。
///
/// 2026-12-03 再把「已被拒」拆成 [denied] / [deniedForever]：Android 的运行时权限
/// 在用户**拒绝一次**之后系统仍会再弹授权框（底部那张「仅此次允许 / 使用应用时
/// 允许 / 不允许」），只有「禁止后不再询问」（或 Android 11+ 连续拒绝两次）之后
/// 系统才彻底不弹。扫码页据此决定「去开启」是**先拉起系统授权框**还是**直接跳系统
/// 设置**——系统框只能由系统绘制，App 既改不了文案，也不能在系统不再弹之后强行
/// 再弹（2026-12-03 用户口径（逐字）：「这个需要相机权限才能扫描的应该是系统的
/// 底部相机权限弹窗，询问用户是否允许，是一直允许还是本次允许，这是一个系统级的
/// 弹窗」）。
enum CameraPermissionState {
  /// 已授权：可以直接挂相机。
  granted,

  /// 已被拒，但系统仍可能再弹授权框（目前只有 Android 首次拒绝后）。
  denied,

  /// 系统不会再弹授权框，只能去系统设置里手动打开（iOS 一旦拒绝；Android
  /// 「禁止后不再询问」/ 连续拒绝两次之后）。
  deniedForever,

  /// 从未申请过：必须**先主动申请**一次（Android / iOS 都会因此弹出系统授权框；
  /// iOS 还会因此在系统设置里生成「相机」开关）。
  notDetermined,

  /// 被设备管理 / 家长控制限制：去系统设置也开不了。
  restricted,
}

/// 一次「主动申请相机权限」的结果。
final class CameraPermissionRequestResult {
  const CameraPermissionRequestResult({
    required this.state,
    required this.dialogShown,
  });

  /// 申请结束后的最新状态。
  final CameraPermissionState state;

  /// 这次申请是否**真的弹出了**系统授权框。
  ///
  /// Android 在「禁止后不再询问」之后、iOS 在非 [CameraPermissionState.notDetermined]
  /// 时，`request` 只会立刻返回、不弹任何框；调用方据此决定要不要跳系统设置，
  /// 避免用户刚在系统框里点了「不允许」就被立刻丢进设置页。
  final bool dialogShown;

  bool get granted => state == CameraPermissionState.granted;
}

/// 相机权限通道（Android `ContextCompat.checkSelfPermission` /
/// iOS `AVCaptureDevice.authorizationStatus`）。
///
/// 为什么不直接用扫码器试出来：`QrScannerView` 失败后只能在 `errorBuilder` 里知道
/// 权限被拒，而那时相机视图已经在「黑底 ↔ 错误文案」之间重建过若干帧——用户读起来
/// 就是「进入一直在闪」。先查一次权限，没授权时直接渲染无权限版面、根本不挂相机，
/// 闪烁从根上消失（2026-11-20 用户口径）。
const MethodChannel _channel = MethodChannel('furball_home/camera_permission');

/// 查一次相机权限（**只查，不弹窗**）。
///
/// 非 Android / iOS（桌面、预览、测试）或通道不可用（老版本原生侧、模拟器）时一律
/// 按 [CameraPermissionState.granted] **乐观放行**，让扫码器自己按失败码兜底，
/// 不让预检把功能挡在门外。
Future<CameraPermissionState> checkCameraPermission() async {
  if (!Platform.isAndroid && !Platform.isIOS) {
    return CameraPermissionState.granted;
  }
  // 原生侧自 2026-12-03 起两端都提供多态 `status`：Android 用
  // `shouldShowRequestPermissionRationale` + 本地「申请过」标记分出
  // `denied` / `deniedForever` / `notDetermined`，iOS 用
  // `AVCaptureDevice.authorizationStatus` 分出 `notDetermined` / `restricted`。
  // 老版本原生侧没有该方法，退回布尔 `check`。
  try {
    final status = await _channel.invokeMethod<String>('status');
    final parsed = _parseStatus(status);
    if (parsed != null) return parsed;
  } on Object {
    // 老版本原生侧 / 通道不可用：退回布尔 check。
  }
  final granted = await _checkBoolean();
  return granted ? CameraPermissionState.granted : CameraPermissionState.denied;
}

/// 主动申请相机权限：能弹系统授权框就弹，返回申请后的状态与「是否真的弹过框」。
///
/// Android 的系统框就是底部那张「仅此次允许 / 使用应用时允许 / 不允许」，iOS 是
/// **只弹一次**的居中 Alert。两边都由系统绘制，App 无法改文案或选项；用户勾过
/// 「禁止后不再询问」之后，只能引导去系统设置。
Future<CameraPermissionRequestResult> requestCameraPermission() async {
  if (!Platform.isAndroid && !Platform.isIOS) {
    return const CameraPermissionRequestResult(
      state: CameraPermissionState.granted,
      dialogShown: false,
    );
  }
  try {
    final raw = await _channel.invokeMethod<Map<Object?, Object?>>('request');
    final state = _parseStatus(raw?['state'] as String?);
    if (state != null) {
      return CameraPermissionRequestResult(
        state: state,
        dialogShown: raw?['dialogShown'] == true,
      );
    }
  } on Object {
    // 老版本原生侧 / 通道不可用（含旧协议只回字符串）：退回预检结果，
    // 交给扫码器兜底。
  }
  final state = await checkCameraPermission();
  return CameraPermissionRequestResult(state: state, dialogShown: false);
}

/// 布尔口径的旧通道（Android，以及 iOS 老版本）。
///
/// 通道不可用时返回 `true`：**乐观放行**，不让预检把功能挡在门外。
Future<bool> _checkBoolean() async {
  try {
    final granted = await _channel.invokeMethod<bool>('check');
    return granted ?? true;
  } on Object {
    return true;
  }
}

CameraPermissionState? _parseStatus(String? value) => switch (value) {
  'granted' => CameraPermissionState.granted,
  'denied' => CameraPermissionState.denied,
  'deniedForever' => CameraPermissionState.deniedForever,
  'notDetermined' => CameraPermissionState.notDetermined,
  'restricted' => CameraPermissionState.restricted,
  _ => null,
};
