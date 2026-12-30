import 'package:flutter/widgets.dart';

import 'pet_tokens.dart';

/// 健康记录发布页（疫苗 / 驱虫 / 就医 / 用药）的专属布局与限额 token。
///
/// 颜色、字体、按钮与卡片材质一律沿用 `pet_tokens.dart` /
/// `pet_archive_calendar_tokens.dart` 里的 App 标准口径；这里只登记发布页独有的
/// 图片数量、字数限制与间距。
abstract final class CareRecordComposerStyle {
  static const int maxPhotos = 9;
  static const int photoColumns = 3;
  static const int titleMaxLength = 30;
  static const int contentMaxLength = 200;
  static const int contentMinLines = 5;
  static const double photoGap = PetSpacing.s2;
  static const double photoRemoveVisualSize = 28;
  static const double photoContentGap = PetSpacing.s8;
  static const double fieldGap = PetSpacing.s3;
  static const double counterGap = PetSpacing.s1;
  static const double dateGap = PetSpacing.s6;
  static const double publishGap = PetSpacing.s4;
  static const EdgeInsets photoRemovePadding = EdgeInsets.all(PetSpacing.s1);
}
