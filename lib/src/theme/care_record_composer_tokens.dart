import 'package:flutter/material.dart';

import 'pet_tokens.dart';

/// 健康记录发布页（疫苗 / 驱虫 / 就医 / 用药）的专属 token。
///
/// 暖色档案底、白色发布卡与「立即发布」黑色胶囊按钮只服务这四个发布页，
/// 不改动档案其他页面与全局主行动按钮的配色。
abstract final class CareRecordComposerStyle {
  static const int maxPhotos = 9;
  static const int photoColumns = 3;
  static const int titleMaxLength = 30;
  static const int contentMaxLength = 200;
  static const int contentMinLines = 5;
  static const double photoGap = PetSpacing.s2;
  static const double photoAddSize = 32;
  static const double photoRemoveVisualSize = 24;
  static const double photoRemoveGlyphSize = 14;
  static const double photoContentGap = PetSpacing.s8;
  static const double fieldGap = PetSpacing.s3;
  static const double counterGap = PetSpacing.s1;
  static const double dateGap = PetSpacing.s6;
  static const double publishGap = PetSpacing.s4;
  static const double publishMinHeight = 56;
  static const double publishIndicatorSize = 20;
  static const EdgeInsets cardPadding = EdgeInsets.all(PetSpacing.s5);
  static const EdgeInsets photoRemovePadding = EdgeInsets.all(PetSpacing.s1);

  static const Color photoTileFace = Color(0xFFF4F5FA);
  static const Color photoAddFace = PetColors.surfaceBorder;
  static const Color photoAddInk = PetColors.textSecondary;
  static const Color actionFace = PetColors.text;
  static const Color actionInk = PetColors.surface;

  static BoxDecoration cardDecoration() {
    return BoxDecoration(
      color: PetColors.surface,
      borderRadius: BorderRadius.circular(PetRadius.feature),
      boxShadow: PetShadows.card,
    );
  }
}
