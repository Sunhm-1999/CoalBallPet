import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'profile_back_button.dart';

/// 任务页族的渐变页头内容行：返回键 + 居中标题 + 可选副标题。
///
/// 三个页面族共用同一副骨架：
/// - 「陪他成长」任务中心（`task_center_page.dart`）；
/// - 每日必做推送的「消息详情」（`pet_daily_task_message_page.dart`）；
/// - 日常护理 8 屏（`care_common.dart`）。
///
/// 页头背后的渐变块、内容面板的圆角上叠仍由页面自己画（各页的叠入量不同，
/// 一个接 ListView、一个接消息卡列表），这里只负责**内容行**的几何与文字。
///
/// 返回键全 App 统一走 [ProfileBackButton]（奶白圆面 + 深墨细 `‹`，44 触控 / 42 可见）。
/// 「陪他成长」页此前按原型另传过 33dp 白圆，2026-10 用户口径「app所有的返回按钮都用
/// 这个」后不再有例外，自定义返回键入口随之下线。
class TaskPageHeader extends StatelessWidget {
  const TaskPageHeader({
    required this.title,
    required this.backSemanticLabel,
    required this.onBack,
    this.subtitle,
    this.height = PetSizes.pageHeaderHeight,
    this.horizontalPadding = 16,
    this.titleFontSize = PetTextSize.pageTitle,
    this.titleHeight = PetTextHeight.single,
    this.subtitleFontSize = PetTextSize.micro,
    this.subtitleColor = PetColors.textSecondary,
    super.key,
  });

  /// 居中标题（默认 20 / 800，见 `PetTypography.pageTitle`）。
  final String title;

  /// 标题下的一行副标题（默认 10 / 600，`PetTypography.micro`）；null 时不占位。
  final String? subtitle;

  /// 返回键的无障碍语义（完整句子，由目录给出，页面不拼「返回」前缀）。
  final String backSemanticLabel;
  final VoidCallback onBack;

  /// 内容行高度（不含状态栏）；标题 + 副标题整块在这一行内**垂直居中**。
  /// 默认与全 App 页头同一档（[PetSizes.pageHeaderHeight]）。
  final double height;

  /// 内容行左右留白；「陪他成长」按原型取 15，其它页沿用 16。
  final double horizontalPadding;

  /// 标题 / 副标题的字号与色（「陪他成长」按原型 19 / 9.5、`#73645D` 覆盖）。
  final double titleFontSize;
  final double titleHeight;
  final double subtitleFontSize;
  final Color subtitleColor;

  @override
  Widget build(BuildContext context) {
    final sub = subtitle?.trim();
    return Container(
      // 撑满可用宽度：放进居中的 Column 时若按标题宽度收缩，左侧返回键会跟着标题
      // 被挤到中间；固定占满才能保证所有步骤的返回键都贴左。
      width: double.infinity,
      height: height,
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: 0,
            child: ProfileBackButton(
              onPressed: onBack,
              semanticLabel: backSemanticLabel,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 2026-11-17 用户口径（逐字）：「所有的标题和顶部的间距应该是一样的」
              // ——带副标题时原来把「标题 + 副标题」整块居中，标题中心因此比单行页头
              // 高半个副标题块（约 8dp）。这里在标题前补一块与副标题等高的留白，
              // 整块仍居中，标题被压下半个留白，正好回到 76dp 页头的 38dp 中线；
              // 副标题顺延到标题下方，不会压出页头（76dp 内仍留有余量）。
              if (sub != null && sub.isNotEmpty)
                SizedBox(height: subtitleFontSize * 1.2 + 2),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                // 标题压在浅色黄→薄荷页头上：走深色；字号 / 行高只允许调用方按
                // 「复刻原型」微调，字重与颜色一律走统一页标题口径。
                style: PetTypography.pageTitle.copyWith(
                  fontSize: titleFontSize,
                  height: titleHeight,
                ),
              ),
              if (sub != null && sub.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: PetTypography.micro.copyWith(
                    color: subtitleColor,
                    fontSize: subtitleFontSize,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
