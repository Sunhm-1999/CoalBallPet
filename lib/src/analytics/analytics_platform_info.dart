// 系统版本读取的平台分支：Web 没有 `dart:io`，落到 stub 实现。
export 'analytics_platform_info_stub.dart'
    if (dart.library.io) 'analytics_platform_info_io.dart';
