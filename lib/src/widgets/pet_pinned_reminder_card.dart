import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../pet_archive/pet_archive_messages.dart';
import '../pet_archive/pet_reminder_models.dart';
import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'pet_info_sheet.dart';
import 'pet_pressable.dart';
import 'pet_sticker_icon.dart';

import '../theme/pet_typography.dart';

/// 「陪他成长」页的提醒卡：一张写着护理 / 课程提醒的**备忘录**。
///
/// 版式对齐成熟的备忘录 / 清单应用（用户口径 2026-09-17 二次调整），一条提醒一行、
/// 主次分明：
/// - 纸面是**纯白**的一页纸（用户口径 2026-09-17：不要暖奶白底、不要粉色装订线），
///   描边与页面上其它卡同档；
/// - 抬头一行：一枚珊瑚色小图标 + 「备忘录」，右侧一个「翻日历」胶囊；
/// - 行首一枚**方框**：点一下就是「办完了」（实心绿勾 + 文案置灰），再点一下撤销；
/// - 正文三档字重：**标题**（主）→ 「上一次」小字（次）→ 到期时间 + 记录时间（最小）；
/// - 行尾一枚「⋯」：只放"改这条提醒"的三件事（编辑 / 置顶 / 收起），打勾不进菜单
///   （用户口径 2026-09-17：菜单里再写一遍「完成」既重复又难懂）；
/// - 条数超过 [collapsedCount] 时，纸尾是一条整宽的「展开全部 · 还有 N 条」，
///   点开就把这张纸铺满（页面本身可以继续下滑）。
///
/// 只渲染调用方传进来的提醒（口径见 [PetReminderState.memoOfGroup]）：
/// 「动作学习」传课程类（正在学的那门课的上课提醒）。护理类提醒不再走这张纸——
/// 按用户口径 2026-09-18 落到「日常护理」对应的护理项卡片上（照片带右上角一枚
/// 红点「预约信息」胶囊，见 `pages/task_center_page.dart`）。
class PetPinnedReminderCard extends StatefulWidget {
  const PetPinnedReminderCard({
    required this.reminders,
    required this.messages,
    required this.now,
    required this.onOpenCalendar,
    required this.onToggleDone,
    required this.onEdit,
    required this.onTogglePin,
    required this.onHide,
    this.historyNoteOf,
    this.highlightedReminderId,
    super.key,
  });

  final List<PetReminder> reminders;
  final PetArchiveMessageCatalog messages;
  final DateTime now;
  final VoidCallback onOpenCalendar;

  /// 行首方框：打勾办完；已经打过勾的那条再点一下撤销（当天仍留在纸上）。
  final void Function(PetReminder reminder) onToggleDone;

  /// 行尾「⋯」菜单里的三件事（编辑 / 置顶或取消置顶 / 从备忘录收起）。
  final void Function(PetReminder reminder) onEdit;
  final void Function(PetReminder reminder) onTogglePin;
  final void Function(PetReminder reminder) onHide;

  /// 行内「上一次」小字（如「上次驱虫 2026年8月8日 · 距今 40 天」）；没有传或返回
  /// 空串就不占位。护理记录 / 疫苗本是唯一真源，由调用方查好后交进来。
  final String Function(PetReminder reminder)? historyNoteOf;

  /// 通知点击定位到的那条提醒：对应行铺一层桃色底，其余行不受影响；为空表示没有定位。
  final String? highlightedReminderId;

  /// 收起时最多展示几条（再多就在纸尾给一条整宽的「展开全部」）。
  static const collapsedCount = 3;

  @override
  State<PetPinnedReminderCard> createState() => _PetPinnedReminderCardState();
}

class _PetPinnedReminderCardState extends State<PetPinnedReminderCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    final all = widget.reminders;
    if (all.isEmpty) return const SizedBox.shrink();
    final visible = _expanded
        ? all
        : all
              .take(PetPinnedReminderCard.collapsedCount)
              .toList(growable: false);
    final hidden = all.length - visible.length;
    return Container(
      key: const ValueKey('task-center-pinned-reminders'),
      clipBehavior: Clip.antiAlias,
      // 一页**纯白**的纸（用户口径 2026-09-17：不要暖奶白、不要粉色底与粉色装订线），
      // 描边与页面上其它卡同一档，收敛成一张白卡。
      decoration: BoxDecoration(
        color: PetColors.memoPaper,
        borderRadius: BorderRadius.circular(PetRadius.card),
        border: Border.all(color: PetColors.surfaceBorder),
        boxShadow: PetShadows.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              PetSpacing.s3,
              PetSpacing.s4,
              PetSpacing.s4,
              PetSpacing.s2,
            ),
            child: Row(
              children: [
                // 纯白纸面上不再垫粉色底块，只留一枚珊瑚色小图标。
                const ComicIcon(
                  LucideIcons.notebookPen,
                  size: PetSpacing.s5,
                  color: PetColors.coral,
                ),
                const SizedBox(width: PetSpacing.s2),
                Expanded(
                  child: Text(
                    messages.memoTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.bodyLarge,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
                const SizedBox(width: PetSpacing.s2),
                PetPressable(
                  key: const ValueKey('task-center-pinned-calendar'),
                  borderRadius: PetRadius.round,
                  semanticLabel: messages.memoCalendarAction,
                  onTap: widget.onOpenCalendar,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: PetSpacing.s3,
                      vertical: PetSpacing.s1,
                    ),
                    decoration: BoxDecoration(
                      color: PetColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(PetRadius.round),
                    ),
                    child: Row(
                      children: [
                        // 2026-10-27 用户口径：日期选择器按钮统一换成日历成品贴纸。
                        // 胶囊是行内小尺寸：贴纸取 16dp（原字形 12dp；2026-10-27 第二版按用户口径
                        // 「日期的稍微大一些」从 14dp 再提一档），只多占几 dp、
                        // 挤不动胶囊高度，右侧「日历」文字与语义都不动。
                        const PetStickerIcon(
                          PetAssets.calendarEntryIcon,
                          size: 16,
                        ),
                        const SizedBox(width: PetSpacing.s1),
                        Text(
                          messages.memoCalendarAction,
                          textScaler: PetType.fixedTextScaler,
                          style: const TextStyle(
                            color: PetColors.textSecondary,
                            fontSize: PetTextSize.micro,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (var index = 0; index < visible.length; index++) ...[
            if (index > 0) const _MemoRowDivider(),
            _MemoRow(
              reminder: visible[index],
              messages: messages,
              now: widget.now,
              highlighted:
                  visible[index].reminderId == widget.highlightedReminderId,
              historyNote: widget.historyNoteOf?.call(visible[index]) ?? '',
              onToggleDone: () => widget.onToggleDone(visible[index]),
              onEdit: () => widget.onEdit(visible[index]),
              onTogglePin: () => widget.onTogglePin(visible[index]),
              onHide: () => widget.onHide(visible[index]),
            ),
          ],
          if (hidden > 0 || _expanded) ...[
            const _MemoRowDivider(),
            PetPressable(
              key: const ValueKey('task-center-pinned-toggle'),
              borderRadius: PetRadius.card,
              semanticLabel: _expanded
                  ? messages.memoCollapse
                  : messages.memoShowAll(hidden),
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PetSpacing.s4,
                  vertical: PetSpacing.s3,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _expanded
                          ? messages.memoCollapse
                          : messages.memoShowAll(hidden),
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.coral,
                        fontSize: PetTextSize.label,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    const SizedBox(width: PetSpacing.s1),
                    ComicIcon(
                      _expanded
                          ? LucideIcons.chevronUp
                          : LucideIcons.chevronDown,
                      size: PetSpacing.s4,
                      color: PetColors.coral,
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: PetSpacing.s1),
        ],
      ),
    );
  }
}

/// 备忘录上两条之间的细分隔线（清单的「一行一条」靠它分界）。
class _MemoRowDivider extends StatelessWidget {
  const _MemoRowDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(
      height: 1,
      thickness: 1,
      indent: PetSpacing.s3,
      endIndent: PetSpacing.s4,
      color: PetColors.surfaceBorder,
    );
  }
}

/// 备忘录上的一行：行首方框 + 标题 + 上一次小字 + 到期/记录时间，行尾一枚「⋯」。
class _MemoRow extends StatelessWidget {
  const _MemoRow({
    required this.reminder,
    required this.messages,
    required this.now,
    required this.historyNote,
    required this.onToggleDone,
    required this.onEdit,
    required this.onTogglePin,
    required this.onHide,
    required this.highlighted,
  });

  final PetReminder reminder;
  final PetArchiveMessageCatalog messages;
  final DateTime now;
  final String historyNote;
  final VoidCallback onToggleDone;
  final VoidCallback onEdit;
  final VoidCallback onTogglePin;
  final VoidCallback onHide;

  /// 是否是通知点击定位到的那一条：铺一层桃色底提示「就是它」，几秒后自动恢复。
  /// 只加背景色，行高、间距、字重与其它行完全一致（AGENTS §22/§29）。
  final bool highlighted;

  /// 行尾「⋯」：只放**改这条提醒**的三件事（编辑 / 置顶或取消置顶 / 从备忘录收起）。
  ///
  /// 复用共享的信息清单弹层 `showPetInfoSheet`（AGENTS §56/§57），不另写一套骨架；
  /// 选中后先关弹层再执行动作，避免弹层盖住随后打开的编辑弹层。
  Future<void> _openActions(BuildContext context) {
    final pinned = reminder.isManuallyPinned;
    return showPetInfoSheet(
      context,
      keyPrefix: 'task-center-pinned-menu-${reminder.reminderId}',
      title: messages.reminderTitle(reminder),
      subtitle: messages.memoDue(reminder.scheduledAt, now),
      rows: <PetInfoSheetRow>[
        PetInfoSheetRow(
          icon: LucideIcons.pencil,
          iconColor: PetColors.coral,
          title: messages.memoEditAction,
          subtitle: messages.memoEditHint,
          onTap: () {
            Navigator.of(context).pop();
            onEdit();
          },
        ),
        PetInfoSheetRow(
          icon: pinned ? LucideIcons.pin : LucideIcons.pin,
          iconColor: PetColors.honey,
          title: pinned ? messages.memoUnpinAction : messages.memoPinAction,
          subtitle: pinned ? messages.memoUnpinHint : messages.memoPinHint,
          onTap: () {
            Navigator.of(context).pop();
            onTogglePin();
          },
        ),
        PetInfoSheetRow(
          icon: LucideIcons.eyeOff,
          iconColor: PetColors.textSecondary,
          title: messages.memoHideAction,
          subtitle: messages.memoHideHint,
          onTap: () {
            Navigator.of(context).pop();
            onHide();
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ticked = reminder.isDone;
    final due = !ticked && reminder.daysFrom(now) <= 0;
    final dueColor = switch ((ticked, due)) {
      (true, _) => PetColors.textTertiary,
      (_, true) => PetColors.coral,
      _ => PetColors.textSecondary,
    };
    // 条尾那行小字：记录时间优先（用户口径 2026-09-17），旧数据没有创建时刻时
    // 才回退到「你约的 / 你记的」这类来源说法。
    final recorded = messages.memoRecordedAt(reminder, now);
    final tail = recorded.isEmpty
        ? messages.memoSourceNote(reminder.kind)
        : recorded;
    return DecoratedBox(
      key: ValueKey('task-center-pinned-${reminder.reminderId}'),
      decoration: highlighted
          ? const BoxDecoration(color: PetColors.peach)
          : const BoxDecoration(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          PetSpacing.s1,
          PetSpacing.s2,
          PetSpacing.s2,
          PetSpacing.s2,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 行首方框：可见图形 24dp（圆环 / 实心绿勾），触控区仍是 44×44
            // （AGENTS §22：可见几何不被最小触控尺寸撑开）。
            PetPressable(
              key: ValueKey('task-center-pinned-check-${reminder.reminderId}'),
              borderRadius: PetRadius.round,
              semanticLabel: ticked
                  ? messages.memoMarkUndone
                  : messages.memoMarkDone,
              onTap: onToggleDone,
              child: SizedBox(
                width: PetSizes.touchTarget,
                height: PetSizes.touchTarget,
                child: Center(child: _MemoCheckMark(ticked: ticked)),
              ),
            ),
            const SizedBox(width: PetSpacing.s1),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: PetSpacing.s1),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      messages.reminderTitle(reminder),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textScaler: PetType.fixedTextScaler,
                      style: TextStyle(
                        // 完成的那条只是置灰，不划线（用户口径：完成就是打个勾）。
                        color: ticked ? PetColors.textTertiary : PetColors.text,
                        fontSize: PetTextSize.label,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    if (historyNote.isNotEmpty) ...[
                      const SizedBox(height: PetSpacing.s1),
                      // 「上一次是哪年哪月哪日做的、距今多久」：护理记录 / 疫苗本里的
                      // 事实，缺数据时整行不占位。
                      Text(
                        historyNote,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.textSecondary,
                          fontSize: PetTextSize.caption,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.medium,
                        ),
                      ),
                    ],
                    const SizedBox(height: PetSpacing.s2),
                    // 到期时间 + 记录时间：窄屏上整段换行而不是截掉（AGENTS §30）。
                    Wrap(
                      spacing: PetSpacing.s2,
                      runSpacing: PetSpacing.s1,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (ticked)
                          Text(
                            messages.memoDoneLabel(reminder.kind),
                            textScaler: PetType.fixedTextScaler,
                            style: const TextStyle(
                              color: PetColors.success,
                              fontSize: PetTextSize.micro,
                              fontWeight: PetTextWeight.heavy,
                            ),
                          ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (reminder.isManuallyPinned) ...[
                              const ComicIcon(
                                LucideIcons.pin,
                                size: PetSpacing.s3,
                                color: PetColors.coral,
                              ),
                              const SizedBox(width: PetSpacing.s1),
                            ],
                            ComicIcon(
                              due ? LucideIcons.bellRing : LucideIcons.clock,
                              size: PetSpacing.s3,
                              color: dueColor,
                            ),
                            const SizedBox(width: PetSpacing.s1),
                            // 日期在窄屏 / 大字下自己折行（`Flexible` 而不是截断，
                            // AGENTS §30：不截断、不溢出）。
                            Flexible(
                              child: Text(
                                messages.memoDue(reminder.scheduledAt, now),
                                textScaler: PetType.fixedTextScaler,
                                style: TextStyle(
                                  color: dueColor,
                                  fontSize: PetTextSize.caption,
                                  fontWeight: PetTextWeight.heavy,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          tail,
                          textScaler: PetType.fixedTextScaler,
                          style: const TextStyle(
                            color: PetColors.textTertiary,
                            fontSize: PetTextSize.micro,
                            fontWeight: PetTextWeight.medium,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // 行尾那枚「⋯」：可见图形 20dp，触控区仍是 44×44（AGENTS §22）。
            PetPressable(
              key: ValueKey('task-center-pinned-more-${reminder.reminderId}'),
              borderRadius: PetRadius.sm,
              semanticLabel: messages.memoMenuSemantic,
              onTap: () => _openActions(context),
              child: const SizedBox(
                width: PetSizes.touchTarget,
                height: PetSizes.touchTarget,
                child: Center(
                  child: ComicIcon(
                    LucideIcons.ellipsis,
                    size: PetSpacing.s5,
                    color: PetColors.textTertiary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 行首方框的可见图形：没打勾是一枚暖色圆环，打过勾是实心绿圆 + 白勾。
class _MemoCheckMark extends StatelessWidget {
  const _MemoCheckMark({required this.ticked});

  final bool ticked;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: PetSpacing.s6,
      height: PetSpacing.s6,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        // 未打勾时圆内就是纸面的纯白（不留比纸面更暖的一圈底色）。
        color: ticked ? PetColors.success : PetColors.memoPaper,
        shape: BoxShape.circle,
        border: Border.all(
          color: ticked ? PetColors.success : PetColors.memoCheckRing,
          width: 2,
        ),
      ),
      child: ticked
          ? const ComicIcon(
              LucideIcons.check,
              size: PetSpacing.s3,
              color: PetColors.memoPaper,
            )
          : null,
    );
  }
}
