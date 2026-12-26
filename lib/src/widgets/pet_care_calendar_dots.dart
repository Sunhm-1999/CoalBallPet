import 'package:flutter/material.dart';

import '../pet_care/pet_care_models.dart';
import '../theme/pet_tokens.dart';

/// 护理项在日历圆点上的**项目色**：六个色值全部复用现有色板 token，不新增色值。
///
/// 分工（同一颗 4dp 圆点在不同项目上的颜色，见用户口径 2026-10-12）：
/// 洗澡 = [PetColors.coral]、梳毛 = [PetColors.warning]、耳部 = [PetColors.info]、
/// 口腔 = [PetColors.success]、指甲 = [PetColors.checkinAccent]、
/// 驱虫 = [PetColors.playbackAov]。
///
/// 用户口径 2026-10-12（附截图红框）：手动记录日历下方的图例文字（「已记录 ● 洗澡 …」）
/// 已整行去掉，颜色与项目的对照只由日期格的读屏文案
/// （`PetCareMessageCatalog.careCalendarDayLabel`）承载，圆点本身不变。
Color petCareDotColor(PetCareKind kind) => switch (kind) {
  PetCareKind.bath => PetColors.coral,
  PetCareKind.brushing => PetColors.warning,
  PetCareKind.ears => PetColors.info,
  PetCareKind.dental => PetColors.success,
  PetCareKind.nails => PetColors.checkinAccent,
  PetCareKind.deworming => PetColors.playbackAov,
};
