import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'common_messages.dart';
import 'pet_bottom_sheet_surface.dart';
import 'pet_pressable.dart';
import 'prototype_dialog_close_button.dart';
import 'shared_pet_owner_tag.dart';

import '../theme/pet_typography.dart';

/// 弹层标题的字形（居中与左对齐两档共用一份，改只改这里）。
const TextStyle _titleStyle = TextStyle(
  color: PetColors.text,
  fontSize: PetTextSize.bodyLarge,
  height: PetTextHeight.title,
  fontWeight: PetTextWeight.heavy,
);

/// **居中档**弹层标题：底部弹窗居中标题统一 20（用户口径 2026-10-30）。
///
/// 左对齐档仍用 [_titleStyle]——那一档常见于列表弹层，本次只统一「居中主标题」。
const TextStyle _centeredTitleStyle = TextStyle(
  color: PetColors.text,
  fontSize: PetTextSize.pageTitle,
  height: PetTextHeight.title,
  fontWeight: PetTextWeight.heavy,
);

/// 「信息清单」弹层里的一行：圆形图标（或自定义前置）+ 标题 + 说明 + 右侧状态/动作。
final class PetInfoSheetRow {
  const PetInfoSheetRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.leading,
    this.id,
    this.subtitle,
    this.titleBadge,
    this.trailingLabel,
    this.trailingColor,
    this.trailingCheck = false,
    this.onTap,
    this.highlight = false,
  });

  final IconData icon;
  final Color iconColor;

  /// 自定义前置内容，替掉默认那枚 34dp 的圆形图标。
  ///
  /// 默认档（不传）服务「一行就是一个功能 / 等级」的清单；需要**凭图区分同类项**时
  /// 传它——例如「选择宠物」弹层里每行是一只宠物，全靠头像区分，一排同样的爪印图标
  /// 读起来分不出谁是谁（2026-10-16 「能不能吃」页接入时新增，AGENTS §59：差异用
  /// 参数表达，不复制一份弹层骨架）。尺寸由调用方给（推荐与图标同位 34dp）。
  final Widget? leading;

  final String title;
  final String? subtitle;

  /// 标题右侧那枚**分享来源小标**（如「小明分享的宠物」）。
  ///
  /// 2026-10-20 用户口径：「能不能吃里面的换宠物弹窗里面的由谁分享的这种样式跟切换宠物
  /// 弹窗里面的不一样，特别是颜色，统一跟切换宠物一样的」——分享标记不再拼进 [subtitle]
  /// （那里是全灰的说明文字），而是与「切换宠物」弹层同一支 [SharedPetOwnerTag]
  /// （青灰 / 12dp / w700）挂在宠物名右侧。为空时标题行保持原样。
  final String? titleBadge;

  /// 行的稳定标识，用于生成 `ValueKey`；**不传时回落 [title]**（既有调用方的 key 一字
  /// 不变）。
  ///
  /// 什么时候要传：同一份清单里可能出现**标题重名**的两行（例如两只宠物都叫「旺财」），
  /// 此时 `title` 生成的 key 会撞、同一父级下重复 key 会直接报错。传稳定 id 即可。
  final String? id;

  /// 右侧状态/动作文案（如「当前」「去开通 ›」）；为空时不占位。
  final String? trailingLabel;
  final Color? trailingColor;

  /// 行尾是否显示一枚**勾号**（表示"就是这一项"）。
  ///
  /// 复用 `pet_look_switch.dart` 里形象行那枚选中标记的样式（`check_circle_rounded`、
  /// 20dp、[PetColors.coral]、行内垂直居中），不再各页各画一个"当前"文字
  /// （用户口径 2026-10-16：「当前应该是一个勾号在右边居中」）。
  final bool trailingCheck;

  /// 有 [onTap] 时整行可点，并在弹层关闭后触发。
  final VoidCallback? onTap;

  /// 是否高亮整行（如「当前等级」）。
  final bool highlight;
}

/// 打开统一的信息清单底部弹层（等级奖励表 / 爱心权益「全部」共用）。
///
/// 骨架只有一份：标题（可带关闭按钮）+ 可选规则说明 + 可滚动清单行。
/// 各调用方通过 [rows] 参数化内容，不再各自复制弹层外壳（通用组件规范）。
Future<void> showPetInfoSheet(
  BuildContext context, {
  required String keyPrefix,
  required String title,
  String? subtitle,
  required List<PetInfoSheetRow> rows,
  bool centerTitle = false,
  CommonMessageCatalog messages = const CommonMessageCatalog.chinese(),
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => PetInfoSheet(
      keyPrefix: keyPrefix,
      title: title,
      subtitle: subtitle,
      rows: rows,
      centerTitle: centerTitle,
      messages: messages,
    ),
  );
}

/// 信息清单弹层本体（无遮罩；遮罩与点击外部关闭由 `showModalBottomSheet` 提供）。
class PetInfoSheet extends StatelessWidget {
  const PetInfoSheet({
    required this.keyPrefix,
    required this.title,
    required this.rows,
    this.subtitle,
    this.centerTitle = false,
    this.plainRows = false,
    this.messages = const CommonMessageCatalog.chinese(),
    super.key,
  });

  /// 生成 ValueKey 的前缀，如 `pet-like-reward` / `pet-like-perks`。
  final String keyPrefix;
  final String title;
  final String? subtitle;
  final List<PetInfoSheetRow> rows;

  /// 标题是否**整行居中**（关闭键仍在右上角，标题的居中点是整条中线）。
  ///
  /// 默认 `false`＝标题左对齐，既有调用方输出逐字不变；样式与「添加宠物」弹层
  /// `ProfilePetEntryChoiceSheet` 的居中标题同一口径（用户口径 2026-10-16）。
  final bool centerTitle;

  /// 行是否走**浅色选择卡**（未选中白底 + 发丝灰边；选中极淡暖粉 + 1.5dp 珊瑚边）。
  ///
  /// 只给「选宠物」这类弹层用（毛球小屋「切换宠物」/ 能不能吃「换宠物」/ 新手指南
  /// 「换宠物」）。2026-10-20 这一档曾收成「白底无描边、仅行尾勾号」；2026-11-23
  /// 用户口径改成方案 A（「珊瑚边 + 极淡暖粉底，文字不变」），行尾勾号保留。
  /// 其余清单弹层不传，输出仍保持原样。
  final bool plainRows;

  /// 通用文案来源（关闭按钮读屏）；默认中文，既有调用方输出逐字不变。
  final CommonMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.6;
    // 2026-11-24 用户口径（逐字）：「换宠物的弹窗里面的每一条宠物数据卡片的大小和
    // 里面的内容的大小要和切换宠物的保持一致，然后弹窗高度也要跟切换宠物一致，
    // 固定高度可以滑动」——选宠物档固定 348dp（与 `PetSwitchSheet` 同高），列表在
    // 这个高度里滚动。
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 标题行：关闭键恒在右上；标题默认左对齐，`centerTitle` 时改成整行居中
        // （与「添加宠物」那个弹层 `ProfilePetEntryChoiceSheet` 的标题口径一致，
        // 用户口径 2026-10-16）。用 Stack 而不是 Row：居中时标题的居中点是**整行
        // 中线**，不会被右侧那枚 40dp 关闭键挤偏。
        Stack(
          alignment: Alignment.center,
          children: [
            if (centerTitle)
              Padding(
                // 左右各留出关闭键的宽度，长标题不会钻到关闭键底下。
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  textScaler: PetType.fixedTextScaler,
                  style: _centeredTitleStyle,
                ),
              )
            else
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: _titleStyle,
                ),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: PrototypeDialogCloseButton(
                key: ValueKey<String>('$keyPrefix-sheet-close'),
                semanticLabel: messages.closeSemantic,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
        if (subtitle case final line?) ...[
          const SizedBox(height: 4),
          Text(
            line,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ],
        const SizedBox(height: 10),
        Flexible(
          child: ListView.separated(
            key: ValueKey<String>('$keyPrefix-sheet-list'),
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 18),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) => _PetInfoSheetTile(
              prefix: keyPrefix,
              row: rows[index],
              plainRows: plainRows,
            ),
          ),
        ),
      ],
    );
    return PetBottomSheetSurface(
      key: ValueKey<String>('$keyPrefix-sheet'),
      padding: plainRows
          ? const EdgeInsets.fromLTRB(19, 12, 19, 0)
          : const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: SafeArea(
        top: false,
        child: plainRows
            ? SizedBox(height: 348, child: body)
            : ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxHeight),
                child: body,
              ),
      ),
    );
  }
}

/// 行尾那枚「当前」勾号的边长。
///
/// 用户口径 2026-12-03：「换宠物的那个勾选怎么偏上，大小还不对」——偏上是位置问题（见
/// [_PetInfoSheetTile.build]），大小用这支常量统一：22dp 与行内 34dp 的圆形图标同一视觉量级，
/// 也仍大于正文。
const double _trailingCheckSize = 22;

class _PetInfoSheetTile extends StatelessWidget {
  const _PetInfoSheetTile({
    required this.prefix,
    required this.row,
    required this.plainRows,
  });

  final String prefix;
  final PetInfoSheetRow row;

  /// 浅色选择卡（见 [PetInfoSheet.plainRows]）：未选中白底发丝边，选中白底 + 珊瑚发丝框。
  final bool plainRows;

  @override
  Widget build(BuildContext context) {
    final trailingColor = row.trailingColor ?? PetColors.likeHeart;
    // 当前那行：白底 + 1.5dp 珊瑚发丝框，行尾再给一枚实心勾号；
    // 其余行：白底 + 一圈最淡的灰色描边，否则纯白行铺在奶白弹层上几乎没有边界。
    // 选中行尾勾号与未选中灰边沿用 2026-10-20 的既有交互。
    final selected = row.highlight || row.trailingCheck;
    final content = Container(
      // 2026-11-24：选宠物档与「切换宠物」的行完全对齐——高 70、四周内衬 10、
      // 圆角 18；其余清单行仍是原来的 12/10 内衬、自适应高度。
      height: plainRows ? 70 : null,
      padding: plainRows
          ? const EdgeInsets.all(10)
          : const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: plainRows
          ? BoxDecoration(
              // 2026-11-27 列表选中：白底 + 1.5dp 珊瑚发丝框；
              // 未选中仍是白底 + 发丝灰边。行尾勾号保留。
              color: selected ? PetListSelectStyle.face : PetColors.onCoral,
              borderRadius: const BorderRadius.all(Radius.circular(14)),
              border: selected
                  ? PetListSelectStyle.border
                  : Border.all(color: PetColors.surfaceBorder),
            )
          : BoxDecoration(
              color: row.highlight
                  ? PetColors.likeHeart.withValues(alpha: 0.08)
                  : PetColors.surfaceMuted,
              borderRadius: BorderRadius.circular(PetRadius.sm),
              border: Border.all(
                color: row.highlight
                    ? PetColors.likeHeart.withValues(alpha: 0.35)
                    : PetColors.surfaceBorder,
              ),
            ),
      child: Row(
        children: [
          // 前置：调用方给了 [PetInfoSheetRow.leading] 就用它（如宠物头像），
          // 否则仍是那枚 34dp 的圆形图标——既有调用方的输出逐像素不变。
          if (row.leading case final leading?)
            leading
          else
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: row.iconColor.withValues(alpha: 0.13),
                shape: BoxShape.circle,
              ),
              child: ComicIcon(row.icon, size: 18, color: row.iconColor),
            ),
          SizedBox(width: plainRows ? 12 : 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 状态标签与标题同一行：说明文字因此能用满整列宽度，
                // 不会被右侧标签挤成 `…`（`Expanded` + `Flexible` 同排会被
                // 平均分配空间，故标签只占自身宽度）。
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 标题与「分享来源」小标**同一块、左对齐**：小标紧跟在名字后面，
                    // 不贴行尾（用户口径 2026-10-20：「新手指南和能不能吃里面的换宠物弹窗
                    // 里面的 xxx 分享的宠物的文案还是在最右边了……参考切换宠物弹窗」）。
                    // 改前标题是直接 `Expanded(Text)`，整块把剩余宽度吃满，小标就被顶到
                    // 最右边、离名字很远；现在小标与标题同处一个左对齐的 `Row` 里，
                    // 标题过长时自己省略，小标仍在名字旁边。
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              row.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textScaler: PetType.fixedTextScaler,
                              // 2026-11-24：选宠物档与「切换宠物」同一档——
                              // 名字用 body / heavy，其余清单行仍是 label。
                              style: TextStyle(
                                color: PetColors.text,
                                fontSize: plainRows
                                    ? PetTextSize.body
                                    : PetTextSize.label,
                                height: PetTextHeight.title,
                                fontWeight: PetTextWeight.heavy,
                              ),
                            ),
                          ),
                          if (row.titleBadge case final badge?) ...[
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 150),
                              child: SharedPetOwnerTag(
                                key: ValueKey<String>(
                                  '$prefix-title-badge-$badge',
                                ),
                                text: badge,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    // 勾选**不在这里**了（见本行 `Row` 之后那段）：它原先与标题同处一行、
                    // 且这一行是 `crossAxisAlignment: start`，所以带副标题的行里勾号会贴在
                    // 标题那一行的顶部、读起来"偏上"（用户口径 2026-12-03：「换宠物的那个勾选
                    // 怎么偏上，大小还不对」）。现在它挂到整行的右端并垂直居中。
                    if (row.trailingLabel case final label?) ...[
                      const SizedBox(width: 8),
                      Text(
                        label,
                        maxLines: 1,
                        textScaler: PetType.fixedTextScaler,
                        style: TextStyle(
                          color: trailingColor,
                          fontSize: PetTextSize.caption,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ],
                  ],
                ),
                if (row.subtitle case final line?) ...[
                  const SizedBox(height: 2),
                  Text(
                    line,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: TextStyle(
                      // 2026-11-24：选宠物档的副标题与「切换宠物」一致（次级字色、
                      // 常规字重）；其余清单行保持三级字色 + medium。
                      color: plainRows
                          ? PetColors.textSecondary
                          : PetColors.textTertiary,
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.title,
                      fontWeight: plainRows
                          ? PetTextWeight.regular
                          : PetTextWeight.medium,
                    ),
                  ),
                ],
              ],
            ),
          ),
          // 行尾勾选：挂在**整行**右端并垂直居中（原先在标题行里、贴顶 ⇒「偏上」）。
          // 样式与毛球小屋「切换宠物」弹窗那枚**逐像素一致**：22dp 珊瑚实心圆 +
          // 14dp 白色对勾。改前是 `check_circle_rounded`（红圈 + 白勾），用户会读成
          // 「选中行还有一圈红色边框」（2026-10-20）。
          if (row.trailingCheck) ...[
            const SizedBox(width: PetSpacing.s2),
            Center(
              child: Container(
                width: _trailingCheckSize,
                height: _trailingCheckSize,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: PetColors.coral,
                  shape: BoxShape.circle,
                ),
                child: const ComicIcon(
                  LucideIcons.check,
                  size: 14,
                  color: PetColors.onCoral,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    if (row.onTap == null) return content;
    return PetPressable(
      key: ValueKey<String>('$prefix-sheet-row-${row.id ?? row.title}'),
      borderRadius: PetRadius.sm,
      semanticLabel: row.title,
      onTap: row.onTap,
      child: content,
    );
  }
}
