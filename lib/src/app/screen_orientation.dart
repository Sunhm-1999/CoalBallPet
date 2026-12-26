import 'package:flutter/services.dart';

/// App 的默认方向：竖屏（手机转了页面不跟着翻）。
///
/// 全 App 只有两处「全屏看画面」会临时切横屏——设备直播全屏
/// （`pages/devices_page.dart` 的 `_openCameraLandscape`）与事件回看全屏
/// （`pages/devices_message_detail_widgets.dart` 的 `_CloudVideoFullscreenPage`）；
/// 它们的退出 / 销毁路径**必须**用本常量复位。
///
/// 不要用 `SystemChrome.setPreferredOrientations(const [])` 复位：空列表等于
/// 「跟随手机自动旋转」，全 App 的竖屏锁会就此失效（比如切后台或弹过键盘之后，
/// 再转手机页面又开始翻）。
const List<DeviceOrientation> appPortraitOrientations = <DeviceOrientation>[
  DeviceOrientation.portraitUp,
];

/// 「全屏看画面」允许的方向：左右横屏都收，用户怎么握都能看。
const List<DeviceOrientation> appFullscreenLandscapeOrientations =
    <DeviceOrientation>[
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ];
