import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import 'health_record_models.dart';

/// 四项「记数据」的识别图形与配色。
///
/// 同一项在弹层圆底、详情页 hero、记录条目的圆点上都取同一份，不各写一套
/// （AGENTS §56/§58）。颜色全部来自 [PetColors] 的 `healthRecord*` token。
IconData healthRecordIcon(HealthRecordKind kind) => switch (kind) {
  HealthRecordKind.steps => LucideIcons.footprints,
  HealthRecordKind.food => LucideIcons.utensils,
  HealthRecordKind.water => LucideIcons.droplet,
  HealthRecordKind.sleep => LucideIcons.moonStar,
};

Color healthRecordAccent(HealthRecordKind kind) => switch (kind) {
  HealthRecordKind.steps => PetColors.healthRecordSteps,
  HealthRecordKind.food => PetColors.healthRecordFood,
  HealthRecordKind.water => PetColors.healthRecordWater,
  HealthRecordKind.sleep => PetColors.healthRecordSleep,
};
