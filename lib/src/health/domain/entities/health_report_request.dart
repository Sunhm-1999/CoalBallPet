/// 生成一份报告所需的输入。
///
/// 单独抽成实体而不是让 provider 读全局状态，是为了让健康域不依赖 pets /
/// onboarding 等其它 feature；由 presentation 层组装后传进来。
library;

import 'health_common.dart';
import 'health_report.dart';

class HealthReportRequest {
  const HealthReportRequest({
    required this.species,
    required this.periodStart,
    required this.periodEnd,
    this.kind = ReportKind.annual,
    this.breedName = '',
    this.ageYears,
    this.weightKg,
    this.deviceCount = 0,
    this.multiPet = false,
    this.today,
  });

  /// `cat` / `dog`。
  final String species;
  final String breedName;
  final int? ageYears;

  /// 用户填写的体重（kg）；缺失时进食 / 饮水标准无法换算。
  final double? weightKg;

  final DateTime periodStart;
  final DateTime periodEnd;
  final ReportKind kind;

  /// 已绑定设备数量，决定置信度上限。
  final int deviceCount;

  /// 是否多宠家庭（摄入无法归属到个体）。
  final bool multiPet;

  /// 计算基准日，默认今天。
  final DateTime? today;

  HealthAgeStage get ageStage => HealthAgeStage.fromAgeYears(ageYears);

  /// 周期天数。
  int get dayCount => periodEnd.difference(periodStart).inDays + 1;

  DateTime get anchor {
    final DateTime base = today ?? DateTime.now();
    return DateTime(base.year, base.month, base.day);
  }

  HealthReportRequest copyWith({
    String? species,
    String? breedName,
    int? ageYears,
    double? weightKg,
    int? deviceCount,
    bool? multiPet,
    DateTime? periodStart,
    DateTime? periodEnd,
    ReportKind? kind,
    DateTime? today,
  }) {
    return HealthReportRequest(
      species: species ?? this.species,
      breedName: breedName ?? this.breedName,
      ageYears: ageYears ?? this.ageYears,
      weightKg: weightKg ?? this.weightKg,
      deviceCount: deviceCount ?? this.deviceCount,
      multiPet: multiPet ?? this.multiPet,
      periodStart: periodStart ?? this.periodStart,
      periodEnd: periodEnd ?? this.periodEnd,
      kind: kind ?? this.kind,
      today: today ?? this.today,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is HealthReportRequest &&
        other.species == species &&
        other.breedName == breedName &&
        other.ageYears == ageYears &&
        other.weightKg == weightKg &&
        other.deviceCount == deviceCount &&
        other.multiPet == multiPet &&
        other.periodStart == periodStart &&
        other.periodEnd == periodEnd &&
        other.kind == kind &&
        other.today == today;
  }

  @override
  int get hashCode => Object.hash(
    species,
    breedName,
    ageYears,
    weightKg,
    deviceCount,
    multiPet,
    periodStart,
    periodEnd,
    kind,
    today,
  );
}
