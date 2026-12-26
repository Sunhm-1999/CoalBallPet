/// 设备写接口的幂等键池。
///
/// 契约要求（见 `codex/api/device_control_app_integration.md` 第 0.3 节）：
/// 同一次用户操作及其重试复用同一个幂等键，用户重新发起一次新操作要生成
/// 新键。调用方用「操作签名」取键——签名相同即复用同一个键（重试），
/// 参数变化（新操作）自动换新键；操作成功后 [release] 释放该签名。
library;

import '../first_use/first_use_repository.dart' show SecureUuidV7Generator;

final class DeviceIdempotencyKeyPool {
  DeviceIdempotencyKeyPool({String Function()? keyFactory})
    : _keyFactory = keyFactory ?? SecureUuidV7Generator().generate;

  final String Function() _keyFactory;
  final Map<String, String> _keys = <String, String>{};

  /// 取该签名当前有效的幂等键；无则生成一个规范小写 UUID v7。
  String keyFor(String signature) => _keys.putIfAbsent(signature, _keyFactory);

  /// 操作成功（或用户放弃该操作）后释放签名，下次点击视为新操作。
  void release(String signature) {
    _keys.remove(signature);
  }

  void clear() {
    _keys.clear();
  }
}
