/// 今日状态：D1–D8 八态。
///
/// 口径来自《双设备状态方案》§01：按「动、睡、吃、位」四维组合判定。
/// 这里只做「发现 → 状态」的归纳；判定阈值在 FindingBuilder 里。
library;

import 'health_finding.dart';

enum PetState {
  /// 动够了、吃得正常、没有异常。
  good,

  /// 各项正常，比较安静（默认态）。
  calm,

  /// 动得比平时少，但吃睡正常。
  lowActivity,

  /// 动得明显少，可能没劲。
  unwell,

  /// 吃动双降，最需要警惕。
  dualDrop,

  /// 步态异常，可能疼痛。
  pain,

  /// 需要马上处理。
  urgent,

  /// 夜间不安。
  nightRestless,
}

/// 从今日发现归纳出一个主状态；推不出来时返回 null。
///
/// 宁可返回 null（界面只展示具体发现），也不硬套一个不准确的状态——
/// 误报会直接损伤信任（调研：315 曝光的产品就是这么翻车的）。
PetState? deriveState(List<HealthFinding> findings) {
  if (findings.isEmpty) return null;

  bool has(FindingCode code) =>
      findings.any((HealthFinding f) => f.code == code);

  // 急症优先。
  if (has(FindingCode.fenceExit) ||
      has(FindingCode.longStillness) ||
      has(FindingCode.noIntake)) {
    return PetState.urgent;
  }
  if (has(FindingCode.gaitAsymmetry)) return PetState.pain;
  if (has(FindingCode.dualDrop)) return PetState.dualDrop;
  if (has(FindingCode.nightWaking)) return PetState.nightRestless;
  if (has(FindingCode.activityDropHeavy)) return PetState.unwell;
  if (has(FindingCode.activityDropLight) || has(FindingCode.belowStandard)) {
    return PetState.lowActivity;
  }
  if (has(FindingCode.activityUp)) return PetState.good;
  if (has(FindingCode.allNormal)) return PetState.calm;
  return null;
}
