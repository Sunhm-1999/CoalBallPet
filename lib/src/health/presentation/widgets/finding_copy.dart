/// 发现 / 关注度 / 置信度 → 界面文案与配色。
///
/// 领域层只给枚举和数值，文案全部在这里落到 l10n，避免把中文散进实体。
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/health_common.dart';
import '../../domain/entities/health_finding.dart';

extension FindingCopy on FindingCode {
  /// 一句话标题：说事实，不下病名。
  String title(AppLocalizations l10n) => switch (this) {
    FindingCode.activityDropLight => l10n.findingActivityDropLight,
    FindingCode.activityDropHeavy => l10n.findingActivityDropHeavy,
    FindingCode.intakeDrop => l10n.findingIntakeDrop,
    FindingCode.dualDrop => l10n.findingDualDrop,
    FindingCode.sleepSurge => l10n.findingSleepSurge,
    FindingCode.nightWaking => l10n.findingNightWaking,
    FindingCode.mealSkip => l10n.findingMealSkip,
    FindingCode.longStillness => l10n.findingLongStillness,
    FindingCode.fenceExit => l10n.findingFenceExit,
    FindingCode.noIntake => l10n.findingNoIntake,
    FindingCode.gaitAsymmetry => l10n.findingGaitAsymmetry,
    FindingCode.activityUp => l10n.findingActivityUp,
    FindingCode.belowStandard => l10n.findingBelowStandard,
    FindingCode.vomit => l10n.findingVomit,
    FindingCode.looseStool => l10n.findingLooseStool,
    FindingCode.fever => l10n.findingFever,
    FindingCode.scratchIncrease => l10n.findingScratchIncrease,
    FindingCode.vocalizationSpike => l10n.findingVocalizationSpike,
    FindingCode.allNormal => l10n.findingAllNormal,
  };

  /// 下一步：动词开头，能执行；没有建议时返回 null。
  String? nextStep(AppLocalizations l10n) => switch (this) {
    FindingCode.dualDrop => l10n.findingNextDualDrop,
    FindingCode.activityDropHeavy => l10n.findingNextActivityHeavy,
    FindingCode.activityDropLight => l10n.findingNextActivityLight,
    FindingCode.intakeDrop => l10n.findingNextIntakeDrop,
    FindingCode.sleepSurge => l10n.findingNextSleepSurge,
    FindingCode.nightWaking => l10n.findingNextNightWaking,
    FindingCode.mealSkip => l10n.findingNextMealSkip,
    FindingCode.belowStandard => l10n.findingNextBelowStandard,
    FindingCode.vomit => l10n.findingNextVomit,
    FindingCode.looseStool => l10n.findingNextLooseStool,
    FindingCode.fever => l10n.findingNextFever,
    FindingCode.scratchIncrease => l10n.findingNextScratch,
    FindingCode.vocalizationSpike => l10n.findingNextVocalization,
    FindingCode.allNormal => l10n.findingNextAllNormal,
    FindingCode.activityUp => l10n.findingNextActivityUp,
    FindingCode.longStillness ||
    FindingCode.fenceExit ||
    FindingCode.noIntake ||
    FindingCode.gaitAsymmetry => null,
  };
}

extension FindingLevelCopy on FindingLevel {
  String label(AppLocalizations l10n) => switch (this) {
    FindingLevel.urgent => l10n.findingLevelUrgent,
    FindingLevel.watch => l10n.findingLevelWatch,
    FindingLevel.normal => l10n.findingLevelNormal,
  };

  /// 状态色只用 success / warningDeep / danger（DESIGN §2.3）：
  /// 「需注意」用 warning #B06A1F 时，10px 正文只有 3.92–4.26:1，不合格；
  /// warningDeep 在 warningSurface 上是 5.02，在白底上是 5.5。
  Color get color => switch (this) {
    FindingLevel.urgent => HealthReportColors.danger,
    FindingLevel.watch => HealthReportColors.warningDeep,
    FindingLevel.normal => HealthReportColors.success,
  };

  Color get background => switch (this) {
    FindingLevel.urgent => HealthReportColors.dangerSurface,
    FindingLevel.watch => HealthReportColors.warningSurface,
    FindingLevel.normal => HealthReportColors.successSurface,
  };

  /// 不只靠颜色编码：图标与文字同时区分（WCAG 2.2 AA）。
  IconData get icon => switch (this) {
    FindingLevel.urgent => LucideIcons.circleAlert,
    FindingLevel.watch => LucideIcons.eye,
    FindingLevel.normal => LucideIcons.circleCheck,
  };
}

extension ConfidenceCopy on Confidence {
  String label(AppLocalizations l10n) => switch (this) {
    Confidence.high => l10n.reportConfidenceHigh,
    Confidence.medium => l10n.reportConfidenceMedium,
    Confidence.low => l10n.reportConfidenceLow,
  };
}

extension DataGapCopy on DataGap {
  String label(AppLocalizations l10n) => switch (this) {
    DataGap.collarOffline => l10n.gapCollarOffline,
    DataGap.feederOffline => l10n.gapFeederOffline,
    DataGap.noBaseline => l10n.gapNoBaseline,
    DataGap.estimatedIntake => l10n.gapEstimatedIntake,
    DataGap.multiPet => l10n.gapMultiPet,
    DataGap.deviceNotBound => l10n.gapDeviceNotBound,
    DataGap.unsupportedSensor => l10n.gapUnsupportedSensor,
    DataGap.missingWeight => l10n.gapMissingWeight,
  };
}
