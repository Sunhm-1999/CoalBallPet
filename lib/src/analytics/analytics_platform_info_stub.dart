/// Web 等无 `dart:io` 的平台：读不到系统版本，返回空串（后端按缺省处理）。
String readAnalyticsOsVersion() => '';
