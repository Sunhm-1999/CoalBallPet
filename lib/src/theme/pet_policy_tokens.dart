import 'package:flutter/material.dart';

import 'pet_tokens.dart';
import 'pet_typography.dart';

/// 「养宠政策」页的几何与排版 token。
///
/// **视觉沿用全 App 既有那套**：暖白卡（`PetColors.surface` + `surfaceBorder` +
/// `PetShadows`）、珊瑚色强调、`PetRadius` 圆角、`PetSegmentTabs` 分段切换。
/// 这一页只额外定义「横幅多高、页签条多高、正文行距」这类版式数值；颜色一律取
/// `PetColors`，不在本文件另造一套色板（AGENTS §51 / §60）。
///
/// 背景也不在这一页接管：整页直接使用全 App 统一的 `PetAppBackground`
///（草坪插画 + 模糊 + 暖白蒙层），与首页 / 毛球小屋 / 设备页完全同一张底。
abstract final class PetPolicyStyle {
  /// 内容左右留白（与二级页同一套）。
  static const double pageGutter = PetSizes.pageGutter;

  /// 顶栏右侧城市胶囊宽度：要放下「余杭区」/「定位中」这类 3 字标签。
  static const double cityChipWidth = 96;
  static const double cityChipHeight = 34;
  static const EdgeInsets cityChipPadding = EdgeInsets.symmetric(
    horizontal: 10,
  );

  /// 顶栏给城市胶囊的占位（比胶囊略宽，给标题留出居中余量）。
  static const double cityChipTrailingWidth = 100;

  /// 首屏横幅：与首页卡片同族的暖白卡。
  static const double heroHeight = 148;

  /// 上下留白**对称**（14 / 14）：标题 + 副标题这一块才会在横幅里真正垂直居中。
  static const EdgeInsets heroPadding = EdgeInsets.fromLTRB(18, 14, 116, 14);
  static const double heroTitleSize = PetTextSize.page;
  static const double heroTitleHeight = 1.15;
  static const double heroTitleGap = 7;
  static const double heroSubtitleSize = PetTextSize.caption;
  static const double heroPolicyIconSize = PetImageSize.card;

  /// 政策图标**垂直居中**（与左侧「城市养犬政策」标题块落在同一条水平中线上）：
  /// 改前是贴底 12dp，图标中心比文字块低约 14dp，读起来就是"图标偏下"。
  static const double heroPolicyIconBottom =
      (heroHeight - heroPolicyIconSize) / 2;
  static const double heroPolicyIconRight = 12;

  /// 页签条（全 App 通用分段切换器）：上 8 / 下 6 的呼吸位 + 46 的本体。
  static const double tabBarTopPadding = 8;
  static const double tabBarBottomPadding = 6;
  static const double tabHeight = 46;

  /// 内容卡：与首页 / 新手指南同一套「surface + surfaceBorder + 大圆角」。
  static const double contentRadius = PetRadius.cardLarge;
  static const EdgeInsets contentPadding = EdgeInsets.fromLTRB(18, 20, 18, 22);

  /// 正文排版：长文行距比普通卡片略松，但仍跟随系统字号。
  static const double bodyFontSize = PetTextSize.body;
  static const double bodyLineHeight = 1.75;
  static const double clauseGap = 9;
  static const double sectionGap = 22;

  /// 内容卡内的小节标题 / 法规名 / 极小徽标字号。
  static const double sectionTitleSize = PetTextSize.section;
  static const double sectionTitleGap = 10;
  static const double lawTitleSize = PetTextSize.section;
  static const double badgeFontSize = PetTextSize.micro;

  /// 流程步骤的序号圆盘与连线。
  static const double stepDisc = 24;
  static const double stepLineWidth = 2;
  static const double stepGap = 14;

  /// 网点卡片 / 品种胶囊 / 选城选项。
  static const EdgeInsets officePadding = EdgeInsets.all(14);
  static const double officeGap = 10;
  static const double cityCellHeight = 42;
  static const double actionChipMinHeight = 30;

  /// 页尾（来源 + 免责声明）。
  static const double footerTopGap = 16;
  static const double footerBlockGap = 12;

  /// 图标尺寸。
  static const double spinnerSize = 11;
  static const double inlineIcon = PetIconSize.inline;
  static const double rowIcon = PetIconSize.inline;
  static const double smallIcon = PetIconSize.inline;
  static const double sectionIcon = PetIconSize.small;

  /// 城市选择弹层。
  static const double sheetHandleWidth = 36;
  static const double sheetHandleHeight = 4;
  static const double sheetHandleRadius = 2;
  static const double sheetMaxHeight = 560;
}
