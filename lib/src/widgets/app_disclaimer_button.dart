import 'dart:async';

import 'package:flutter/material.dart';

import '../home/home_messages.dart';
import '../pages/app_disclaimer_page.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';

/// 二级页顶栏最右边那枚**免责说明**入口：一枚 info 图标，点一下进免责说明独立页。
///
/// 用户口径演进：
/// * 2026-12-03：「能不能吃和品种百科页面标题的最右边都要加一个免责说明」；
/// * 2026-10-19：「点击进入一个单独的页面，就跟协议一样」——从弹窗改成二级页；
/// * 2026-10-20：「把能不能吃和品种百科页面右上角的免责说明改为其他形式，最好就是一个图标」。
///
/// ## 为什么用 info 图标
///
/// 「免责 / 说明」用 `info_outline` 最中性：盾牌更像安全承诺、感叹号更像警告，都不如
/// 一个信息图标准确；颜色走次级灰，不抢顶栏标题，也不和页面里的警告色混淆。
///
/// ## 与页面底部那段免责的关系
///
/// 「能不能吃」列表页原本在**页面最底部**还有一条 `PetFoodDisclaimer`；用户同一轮要求
/// 「删除能不能吃最下面的免责说明」——免责入口因此从"滚到底才看得到"改成"顶栏常驻"。
class AppDisclaimerButton extends StatelessWidget {
  const AppDisclaimerButton({
    required this.title,
    required this.message,
    required this.messages,
    this.semanticLabel,
    this.iconSize = defaultIconSize,
    this.iconAsset = PetAssets.foodDisclaimerHelpIcon,
    super.key,
  });

  /// 免责说明页的标题（两个 feature 都取各自的 `disclaimerTitle`）。
  final String title;

  /// 免责说明页的正文（全文，段落之间用空行分隔）。
  final String message;

  /// 顶栏返回键等骨架文案（[AppDisclaimerPage] 需要）。
  final HomeMessageCatalog messages;

  /// 图标的读屏标签；不传时用 [title]（「免责说明」）。
  final String? semanticLabel;

  /// 顶栏给这枚按钮的占位宽度（`HomeDetailFrame.trailingWidth` 取它）。
  ///
  /// 与返回键占位（44）等宽：图标按钮不再需要按文字宽度留位，标题自然落在整条顶栏的中线。
  static const double width = 44;

  /// 图标边长（热区仍由下面的 44dp 最小高度兜住）。
  ///
  /// 2026-10-26 用户口径「免责说明稍微大一些」：贴纸替代单色 info 字形之后视觉重量
  /// 偏轻，24 → **28dp**（3x 屏 84px，128 素材足够）；占位宽度 44 不变，标题仍居中。
  static const double defaultIconSize = 28;

  /// 本枚按钮的图标边长（默认 [defaultIconSize]）。
  ///
  /// 2026-10-28 用户口径（逐字）：「新手指南右上角的图标大一些」——新手指南页这一枚
  /// 传 32；其它页面不传、维持 28。占位宽度 [width] 仍是 44，顶栏标题照样居中。
  final double iconSize;

  /// 按钮的成品贴纸；默认问号气泡贴纸（[PetAssets.foodDisclaimerHelpIcon]）。
  /// 2026-10-29 用户口径「所有使用那个之前那个注意事项的图标都换为这个」——新手指南 /
  /// 品种百科 / 能不能吃三族全部改用它；调用方一般不必再传。
  final String iconAsset;

  @override
  Widget build(BuildContext context) {
    final label = semanticLabel ?? title;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // 进独立页（用户口径 2026-10-19：「点击进入一个单独的页面，就跟协议一样」）：走全 App
        // 二级页统一的左滑转场，返回键由 `HomeDetailFrame` 给。
        onTap: () => unawaited(
          Navigator.of(context).push<void>(
            petSlideRoute<void>(
              pageBuilder: (_) => AppDisclaimerPage(
                title: title,
                message: message,
                messages: messages,
              ),
            ),
          ),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            widthFactor: 1,
            // 2026-10-26 用户口径（附 `icon-report.png`）：「更换健康建议、免责说明的
            // 图标」——原来那枚单色 info 字形换成成品贴纸（奶油文件 + 橙色感叹号）；
            // 边长仍 24dp、热区仍由 44dp 最小高度兜住。
            child: Image.asset(
              iconAsset,
              width: iconSize,
              height: iconSize,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
    );
  }
}
