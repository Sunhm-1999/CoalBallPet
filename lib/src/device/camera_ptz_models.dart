/// 毛球摄像机云台（PTZ）领域模型。
///
/// 方向枚举与指令结果，对应服务端
/// `docs/ptz_control_app_api.md`（2026-08-21）的 StartPTZ / StopPTZ 契约。
library;

import '../config/app_config.dart';

/// 云台方向。`label` 与 HTML 原型方向键一致（上/下/左/右），
/// `apiName` 是服务端方向枚举名；`englishLabel` 只用于英文界面展示。
enum CameraPtzDirection {
  up('上', 'PTZ_DIRECTION_UP', 'Up'),
  down('下', 'PTZ_DIRECTION_DOWN', 'Down'),
  left('左', 'PTZ_DIRECTION_LEFT', 'Left'),
  right('右', 'PTZ_DIRECTION_RIGHT', 'Right');

  const CameraPtzDirection(this.label, this.apiName, this.englishLabel);

  /// 中文展示名（默认语言下的既有口径，逐字不变）。
  final String label;

  /// 服务端方向枚举名（请求/响应的 `direction` 字段）。
  final String apiName;

  /// 英文展示名；只用于英文界面展示，不参与任何接口匹配。
  final String englishLabel;

  /// 按语言取展示名。
  String displayLabel(AppLanguage language) =>
      language == AppLanguage.english ? englishLabel : label;
}

/// 一次云台指令（StartPTZ / StopPTZ）的成功结果。
final class CameraPtzCommandResult {
  const CameraPtzCommandResult({
    required this.license,
    required this.operatedAt,
    this.direction,
    this.speed,
  });

  /// 目标摄像机物理设备标识。
  final String license;

  /// 服务端受理指令时刻（Unix 毫秒，来自 int64 字符串）。
  final DateTime operatedAt;

  /// 本次下发的方向（仅 StartPTZ 响应回显）。
  final CameraPtzDirection? direction;

  /// 本次实际下发的速度档位（仅 StartPTZ 响应回显，`0` 会被服务端归一化为 `1`）。
  final int? speed;
}
