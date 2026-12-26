/// 比较两次传给原生高德地图的参数是否**内容等价**（递归比较嵌套 Map / List）。
///
/// 为什么不能用 `mapEquals`：`NativeAmapWidget` 每次 build 都会调用
/// `_androidCreationParams()` 新建 Map 与 List（标记集合、折线点集、围栏多边形
/// 与圆），而浅比较只看顶层 value 的 `==`，`List`/`Map` 的 `==` 是引用相等，
/// 于是**每次重建都判为「不同」** → 把整份地图几何（标记/折线/多边形/圆，
/// 可能上千个点）重新序列化并过一次平台通道。运动轨迹播放时地图子树每 80ms
/// 重建一次，等于每秒约 12.5 次全量重发。
///
/// 本函数递归进入嵌套结构，只在内容真的变化时才返回 false，从而让
/// `didUpdateWidget` 能真正短路；同一引用的对象（含上层缓存复用的标记图标
/// 字节 `Uint8List`）直接判等，避免逐字节比较。
bool amapCreationParamsEqual(Map<String, dynamic> a, Map<String, dynamic> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final key in a.keys) {
    if (!b.containsKey(key)) return false;
    if (!_amapValueEqual(a[key], b[key])) return false;
  }
  return true;
}

bool _amapValueEqual(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null) return false;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key)) return false;
      if (!_amapValueEqual(a[key], b[key])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (!_amapValueEqual(a[index], b[index])) return false;
    }
    return true;
  }
  // 其余为 num / String / bool 等值语义类型。
  return a == b;
}
