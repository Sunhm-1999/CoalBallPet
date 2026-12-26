import 'dart:io';

/// 系统版本描述。
///
/// Android 形如 `Android 13, API level 33`，iOS 形如
/// `Version 17.0 (Build 21A342)`。直接透传系统原串，不在客户端二次解析——
/// 免得把版本号格式固化在 App 里，后端要拆分时自己按需处理。
String readAnalyticsOsVersion() => Platform.operatingSystemVersion;
