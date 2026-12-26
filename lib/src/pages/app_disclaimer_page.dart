import 'package:flutter/material.dart';

import '../home/home_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/home_detail_frame.dart';

import '../theme/pet_typography.dart';

/// 免责说明**独立页**。
///
/// 用户口径 2026-10-19：「能不能吃和品种百科里面的免责说明都是点击进入一个单独的页面，就跟
/// 协议一样」。
///
/// 改前是点顶栏那四个字弹一个 `showFurballNoticeDialog` 确认弹窗：正文一长，弹窗里就得滚，
/// 读完还要按一次「知道了」——读免责这类"要看完的文字"时，弹窗本身就是一次打断。现在改成
/// 二级页：点进去、读完返回，与协议页（`AgreementH5Page`）同一形态——那页的骨架也是这套
/// [HomeDetailFrame]（顶栏标题 + 标准返回键 + 极光底）。
///
/// 页面**没有状态、不发请求**：文字在入口处就已经准备好（各 feature 的 `disclaimerCopy`），
/// 这里只负责排版。
class AppDisclaimerPage extends StatelessWidget {
  const AppDisclaimerPage({
    required this.title,
    required this.message,
    required this.messages,
    super.key,
  });

  /// 顶栏标题（两个 feature 都取各自的 `disclaimerTitle`：「免责说明」）。
  final String title;

  /// 免责说明全文；段落之间用**空行**分隔（各 feature 的文案里就是这么分段的）。
  final String message;

  /// 顶栏返回键等骨架文案（[HomeDetailFrame] 需要）。
  final HomeMessageCatalog messages;

  /// 正文卡的内衬（与页面其它文档卡同一档）。
  static const EdgeInsets _cardPadding = EdgeInsets.all(PetSpacing.s4);

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final paragraphs = _paragraphsOf(message);
    return HomeDetailFrame(
      title: title,
      messages: messages,
      child: ListView(
        key: const ValueKey('app-disclaimer-scroll'),
        padding: EdgeInsets.fromLTRB(
          PetSizes.pageGutter,
          PetSpacing.s4,
          PetSizes.pageGutter,
          safeBottom + PetSpacing.s6,
        ),
        children: [
          // 2026-10-20 用户口径：「免责说明页面里面怎么有个感叹号按钮」——页首那枚圆形
          // info 徽章（浅珊瑚圆底 + info 图标）读起来像一枚不能点的按钮，已整块删除：
          // 这一页只需要顶栏标题 + 正文，不再放任何装饰性图标。
          // 正文装在一张奶白卡里：这一页只有"一段文字"，落在极光底上不包卡会显得没着落，
          // 与 App 里其它文档式内容（词条卡、食物详情）同一套卡面语言。
          Container(
            width: double.infinity,
            padding: _cardPadding,
            decoration: BoxDecoration(
              color: PetColors.surface,
              borderRadius: BorderRadius.circular(PetRadius.card),
              border: Border.all(color: PetColors.surfaceBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < paragraphs.length; i++) ...[
                  if (i > 0) const SizedBox(height: PetSpacing.s4),
                  Text(
                    paragraphs[i],
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.label,
                      height: PetTextHeight.body,
                      fontFamily: PetFonts.sans,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 把全文按**空行**切成段落（首尾空白行忽略）。
///
/// 用行宽 1.8、段距 [PetSpacing.s4] 的排法：免责文字动辄三四段，段与段之间靠留白断开比靠
/// 空行本身更稳（`\n\n` 直接画出来会是一行多余的空白）。
List<String> _paragraphsOf(String message) {
  return message
      .split(RegExp(r'\n\s*\n'))
      .map((paragraph) => paragraph.trim())
      .where((paragraph) => paragraph.isNotEmpty)
      .toList(growable: false);
}
