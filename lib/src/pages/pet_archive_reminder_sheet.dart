import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../analytics/analytics_page_view.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/pet_archive_providers.dart';
import '../data/content_safety.dart';
import '../pet_archive/pet_reminder_notifier.dart';

import '../pet_archive/pet_archive_messages.dart';
import '../pet_archive/pet_reminder_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_birth_month_picker.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/pet_calendar_sheet.dart';
import '../widgets/pet_pressable.dart';
import 'pet_archive_common.dart';

import '../theme/pet_typography.dart';

/// 宠物提醒的两个底部弹层：提醒日历与日期选择（提醒编辑弹层见
/// [showPetReminderEditSheet]）。
///
/// 日历直接复用全项目统一的 `PetCalendarSheet` / `PetCalendarDayCell`
/// （宠物日记、快乐时光、护理日历同款），不另起一套日历（AGENTS §56/§57）。
/// 提醒日打圆点，点某天展开当天的安排，可就地「已处理 / 不再提醒 / 置顶」。
Future<void> showPetArchiveCalendarSheet(
  BuildContext context, {
  required String petId,
  required PetArchiveMessageCatalog messages,
  required DateTime now,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (sheetContext) =>
        _PetArchiveCalendarSheet(petId: petId, messages: messages, now: now),
  );
}

/// 日历弹层自己订阅提醒状态：在弹层里「已处理 / 不再提醒 / 置顶」后
/// 当天列表即时刷新，不需要调用方把快照传进来再手动重建。
class _PetArchiveCalendarSheet extends ConsumerStatefulWidget {
  const _PetArchiveCalendarSheet({
    required this.petId,
    required this.messages,
    required this.now,
  });

  final String petId;
  final PetArchiveMessageCatalog messages;
  final DateTime now;

  @override
  ConsumerState<_PetArchiveCalendarSheet> createState() =>
      _PetArchiveCalendarSheetState();
}

class _PetArchiveCalendarSheetState
    extends ConsumerState<_PetArchiveCalendarSheet> {
  late DateTime _month = DateTime(widget.now.year, widget.now.month);
  late DateTime _selected = DateTime(
    widget.now.year,
    widget.now.month,
    widget.now.day,
  );

  PetReminderNotifier get _notifier =>
      ref.read(petReminderStateProvider(widget.petId).notifier);

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    final all = ref.watch(
      petReminderStateProvider(widget.petId).select((state) => state.reminders),
    );
    final marked = <int>{
      for (final item in all)
        if (item.status != PetReminderStatus.cancelled)
          item.scheduledAt.year * 10000 +
              item.scheduledAt.month * 100 +
              item.scheduledAt.day,
    };
    final dayItems = <PetReminder>[
      for (final item in all)
        if (item.isOnCalendarDay(_selected) &&
            item.status != PetReminderStatus.cancelled)
          item,
    ]..sort(comparePetReminders);

    return Container(
      constraints: BoxConstraints(
        maxWidth: 600,
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      width: double.infinity,
      decoration: const BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PetRadius.cardLarge),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PetCalendarSheet(
            keyPrefix: 'pet-archive',
            overlay: false,
            year: _month.year,
            month: _month.month,
            title: messages.calendarTitle,
            monthTitle: messages.calendarMonthTitle(_month.year, _month.month),
            weekdays: messages.weekdays,
            canGoPrevious: true,
            canGoNext: true,
            onClose: () => Navigator.of(context).pop(),
            onPreviousMonth: () => setState(() {
              _month = DateTime(_month.year, _month.month - 1);
            }),
            onNextMonth: () => setState(() {
              _month = DateTime(_month.year, _month.month + 1);
            }),
            dayCellBuilder: (context, date) {
              final key = date.year * 10000 + date.month * 100 + date.day;
              return PetCalendarDayCell(
                date: date,
                selected: isSameCalendarDay(date, _selected),
                today: isSameCalendarDay(date, widget.now),
                label: messages.calendarDayLabel(date),
                hasPosts: marked.contains(key),
                onTap: () => setState(() {
                  _selected = DateTime(date.year, date.month, date.day);
                }),
              );
            },
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                PetSpacing.s4,
                0,
                PetSpacing.s4,
                PetSpacing.s4 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    messages.dateLabel(_selected),
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.caption,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: PetSpacing.s2),
                  if (dayItems.isEmpty)
                    PetArchiveEmptyLine(
                      key: const ValueKey('pet-archive-calendar-empty'),
                      text: messages.calendarDayEmpty,
                      icon: LucideIcons.calendarX,
                    )
                  else
                    for (final reminder in dayItems)
                      _ReminderRow(
                        reminder: reminder,
                        messages: messages,
                        now: widget.now,
                        onComplete: () =>
                            unawaited(_notifier.complete(reminder)),
                        onCancel: () => unawaited(_notifier.cancel(reminder)),
                        onTogglePin: () => unawaited(
                          _notifier.setPinned(
                            reminder,
                            pinned: !reminder.pinned,
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 一条提醒的完整操作行（日历弹层内用）。
class _ReminderRow extends StatelessWidget {
  const _ReminderRow({
    required this.reminder,
    required this.messages,
    required this.now,
    required this.onComplete,
    required this.onCancel,
    required this.onTogglePin,
  });

  final PetReminder reminder;
  final PetArchiveMessageCatalog messages;
  final DateTime now;
  final VoidCallback onComplete;
  final VoidCallback onCancel;
  final VoidCallback onTogglePin;

  @override
  Widget build(BuildContext context) {
    final done = reminder.status == PetReminderStatus.done;
    return Container(
      key: ValueKey('pet-archive-calendar-${reminder.reminderId}'),
      margin: const EdgeInsets.only(bottom: PetSpacing.s2),
      padding: const EdgeInsets.all(PetSpacing.s2),
      decoration: BoxDecoration(
        color: PetColors.surfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  messages.reminderTitle(reminder),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: TextStyle(
                    color: done ? PetColors.textTertiary : PetColors.text,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                    decoration: done ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
              const SizedBox(width: PetSpacing.s2),
              PetArchiveChip(
                label: messages.reminderDue(reminder.scheduledAt, now),
              ),
            ],
          ),
          const SizedBox(height: PetSpacing.s1),
          Wrap(
            spacing: PetSpacing.s2,
            runSpacing: PetSpacing.s1,
            children: [
              if (!done)
                _MiniAction(
                  actionKey: ValueKey(
                    'pet-archive-reminder-done-${reminder.reminderId}',
                  ),
                  label: messages.reminderDoneAction,
                  onTap: onComplete,
                ),
              if (!done)
                _MiniAction(
                  actionKey: ValueKey(
                    'pet-archive-reminder-pin-${reminder.reminderId}',
                  ),
                  label: reminder.pinned
                      ? messages.reminderUnpinAction
                      : messages.reminderPinAction,
                  onTap: onTogglePin,
                ),
              if (!done)
                _MiniAction(
                  actionKey: ValueKey(
                    'pet-archive-reminder-cancel-${reminder.reminderId}',
                  ),
                  label: messages.reminderCancelAction,
                  onTap: onCancel,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniAction extends StatelessWidget {
  const _MiniAction({
    required this.actionKey,
    required this.label,
    required this.onTap,
  });

  final Key actionKey;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      key: actionKey,
      borderRadius: PetRadius.round,
      semanticLabel: label,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: PetSpacing.s3,
          vertical: PetSpacing.s1,
        ),
        decoration: BoxDecoration(
          color: PetColors.surface,
          borderRadius: BorderRadius.circular(PetRadius.round),
          border: Border.all(color: PetColors.surfaceBorder),
        ),
        child: Text(
          label,
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: PetColors.textSecondary,
            fontSize: PetTextSize.micro,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ),
    );
  }
}

/// 备忘录「⋯ → 编辑」弹层：改**到期时间 / 门店 / 标题**（用户口径 2026-09-17）。
///
/// 返回 null 表示取消。日期沿用提醒域那个统一的日期弹层（[showPetArchiveDateSheet]），
/// 不另写一套日历；门店与标题是普通输入框，都可以清空（清空即回到默认叫法）。
Future<({DateTime scheduledAt, String storeName, String title})?>
showPetReminderEditSheet(
  BuildContext context, {
  required PetArchiveMessageCatalog messages,
  required DateTime now,
  required PetReminder reminder,
}) {
  return showModalBottomSheet<
    ({DateTime scheduledAt, String storeName, String title})
  >(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (sheetContext) => AnalyticsPageView(
      pageId: AnalyticsPageId.petReminderSheet,
      entry: 'dialog',
      child: _PetReminderEditSheet(
        messages: messages,
        now: now,
        reminder: reminder,
      ),
    ),
  );
}

class _PetReminderEditSheet extends StatefulWidget {
  const _PetReminderEditSheet({
    required this.messages,
    required this.now,
    required this.reminder,
  });

  final PetArchiveMessageCatalog messages;
  final DateTime now;
  final PetReminder reminder;

  @override
  State<_PetReminderEditSheet> createState() => _PetReminderEditSheetState();
}

class _PetReminderEditSheetState extends State<_PetReminderEditSheet> {
  late final TextEditingController _title = TextEditingController(
    text: widget.reminder.title,
  );
  late final TextEditingController _store = TextEditingController(
    text: widget.reminder.storeName,
  );
  late DateTime _at = widget.reminder.scheduledAt;

  /// 标题命中内容安全词库时的就地提示（null = 没有提示）。
  String? _titleError;

  @override
  void dispose() {
    _title.dispose();
    _store.dispose();
    super.dispose();
  }

  /// 保存：先过客户端内容安全预检，再交出结果。
  ///
  /// 标题是公开展示的 UGC（提醒 / 记录卡片上会显示），命中词库时就地提示并
  /// **不关闭弹层、不落库**；服务端 `user_rpc` 会用同一套词表独立判定。
  /// 标题留空是允许的（用默认叫法），空串不经过这道校验。
  void _submit() {
    final title = _title.text.trim();
    if (shortNameContainsSensitive(title)) {
      setState(() => _titleError = widget.messages.memoEditNameSensitive);
      return;
    }
    Navigator.of(
      context,
    ).pop((scheduledAt: _at, storeName: _store.text.trim(), title: title));
  }

  Future<void> _pickDate() async {
    final picked = await showPetArchiveDateSheet(
      context,
      messages: widget.messages,
      now: widget.now,
      title: widget.messages.memoEditDueLabel,
      initial: _at,
      allowPast: true,
      // 编辑必须能改到分钟：门店电话预约的时间精确到分钟，只给整点档位会把
      // 用户写好的 10:37 悄悄改成 10:00（见 `showPetArchiveDateSheet`）。
      withMinutes: true,
    );
    if (!mounted || picked == null) return;
    setState(() => _at = picked);
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: PetBottomSheetSurface(
        constraints: const BoxConstraints(maxWidth: 600),
        padding: EdgeInsets.fromLTRB(
          PetSpacing.s5,
          PetSpacing.s5,
          PetSpacing.s5,
          PetSpacing.s5 + MediaQuery.paddingOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                messages.memoEditTitle,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.section,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
              const SizedBox(height: PetSpacing.s3),
              _ReminderEditField(
                fieldKey: const ValueKey('pet-reminder-edit-title'),
                controller: _title,
                label: messages.memoEditNameLabel,
                hint: messages.memoEditNameHint,
                // 用户一动键盘就收起上一次的敏感词提示（提示只描述刚提交的那一次）。
                onChanged: (_) {
                  if (_titleError != null) setState(() => _titleError = null);
                },
              ),
              if (_titleError != null) ...<Widget>[
                const SizedBox(height: PetSpacing.s1),
                Text(
                  _titleError!,
                  key: const ValueKey('pet-reminder-edit-title-error'),
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.danger,
                    fontSize: PetTextSize.caption,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ],
              const SizedBox(height: PetSpacing.s3),
              _ReminderEditField(
                fieldKey: const ValueKey('pet-reminder-edit-store'),
                controller: _store,
                label: messages.memoEditStoreLabel,
                hint: messages.memoEditStoreHint,
              ),
              const SizedBox(height: PetSpacing.s3),
              PetPressable(
                key: const ValueKey('pet-reminder-edit-date'),
                borderRadius: PetRadius.round,
                semanticLabel: messages.memoEditDueLabel,
                onTap: _pickDate,
                child: PetArchiveChip(
                  // 日期 + 时分都写出来：小时也是这个弹层能改的。
                  label: messages.dateTimeLabel(_at),
                  icon: LucideIcons.calendarDays,
                ),
              ),
              const SizedBox(height: PetSpacing.s4),
              Row(
                children: [
                  Expanded(
                    child: PetArchiveActionPill(
                      pillKey: const ValueKey('pet-reminder-edit-cancel'),
                      label: messages.memoEditCancel,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: PetSpacing.s2),
                  Expanded(
                    child: PetArchiveActionPill(
                      pillKey: const ValueKey('pet-reminder-edit-save'),
                      label: messages.memoEditSave,
                      primary: true,
                      onTap: _submit,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 编辑弹层里的一个输入框：小标题 + 输入行 + 提示。
class _ReminderEditField extends StatelessWidget {
  const _ReminderEditField({
    required this.fieldKey,
    required this.controller,
    required this.label,
    required this.hint,
    this.onChanged,
  });

  final Key fieldKey;
  final TextEditingController controller;
  final String label;
  final String hint;

  /// 内容变化回调（可选）：标题框用它收起上一次的敏感词提示。
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: PetColors.textSecondary,
            fontSize: PetTextSize.micro,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
        const SizedBox(height: PetSpacing.s1),
        TextField(
          key: fieldKey,
          controller: controller,
          textInputAction: TextInputAction.done,
          maxLines: 1,
          onChanged: onChanged,
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetTextSize.caption,
            fontWeight: PetTextWeight.bold,
          ),
          decoration: InputDecoration(
            hintText: hint,
            isDense: true,
            filled: true,
            fillColor: PetColors.surfaceMuted,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: PetSpacing.s3,
              vertical: PetSpacing.s2,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(PetRadius.sm),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }
}

/// 选一个日期（提醒排期用）；返回 null 表示取消。
///
/// [withMinutes] 打开后，时间从「六个整点档位」换成「小时 + 分钟」两个滚轮，
/// 可以精确到分钟（用户口径 2026-09-22：门店电话预约要写清哪天哪点）。
/// 默认关闭（各调用方的原有行为不变）；需要分钟精度的调用方显式打开，
/// 见 `_PetReminderEditSheet._pickDate` 与到店预约链路。
Future<DateTime?> showPetArchiveDateSheet(
  BuildContext context, {
  required PetArchiveMessageCatalog messages,
  required DateTime now,
  required String title,
  DateTime? initial,
  bool allowPast = false,
  bool withMinutes = false,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (sheetContext) => _PetArchiveDateSheet(
      messages: messages,
      now: now,
      title: title,
      initial: initial ?? now,
      allowPast: allowPast,
      withMinutes: withMinutes,
    ),
  );
}

class _PetArchiveDateSheet extends StatefulWidget {
  const _PetArchiveDateSheet({
    required this.messages,
    required this.now,
    required this.title,
    required this.initial,
    required this.allowPast,
    required this.withMinutes,
  });

  final PetArchiveMessageCatalog messages;
  final DateTime now;
  final String title;
  final DateTime initial;
  final bool allowPast;

  /// 时间是否精确到分钟（见 [showPetArchiveDateSheet]）。
  final bool withMinutes;

  @override
  State<_PetArchiveDateSheet> createState() => _PetArchiveDateSheetState();
}

/// 可选的时间档（整点）；提醒只需要「上午/下午」的粒度，不做分钟级选择。
const _petArchiveHours = <int>[9, 10, 14, 15, 16, 19];

class _PetArchiveDateSheetState extends State<_PetArchiveDateSheet> {
  late DateTime _month = DateTime(widget.initial.year, widget.initial.month);
  late DateTime _selected = DateTime(
    widget.initial.year,
    widget.initial.month,
    widget.initial.day,
  );
  late int _hour = widget.initial.hour;
  late int _minute = widget.initial.minute;

  /// 小时 / 分钟滚轮控制器只在 [showPetArchiveDateSheet.withMinutes] 打开时会被用到，
  /// 但仍在这里一次性建好并在 `dispose` 释放（§21：控制器必须有明确归属）。
  late final FixedExtentScrollController _hourController =
      FixedExtentScrollController(initialItem: _hour);
  late final FixedExtentScrollController _minuteController =
      FixedExtentScrollController(initialItem: _minute);

  @override
  void dispose() {
    _hourController.dispose();
    _minuteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    final firstDate = DateTime(widget.now.year - 15);
    final today = DateTime(widget.now.year, widget.now.month, widget.now.day);
    final forwardLimit = DateTime(widget.now.year + 5);
    return Container(
      constraints: BoxConstraints(
        maxWidth: 600,
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      width: double.infinity,
      decoration: const BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PetRadius.cardLarge),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PetCalendarSheet(
            keyPrefix: 'pet-archive-date',
            overlay: false,
            year: _month.year,
            month: _month.month,
            title: widget.title,
            monthTitle: messages.calendarMonthTitle(_month.year, _month.month),
            weekdays: messages.weekdays,
            canGoPrevious: _month.isAfter(
              DateTime(firstDate.year, firstDate.month),
            ),
            canGoNext: _month.isBefore(
              DateTime(forwardLimit.year, forwardLimit.month),
            ),
            onClose: () => Navigator.of(context).pop(),
            onPreviousMonth: () => setState(() {
              _month = DateTime(_month.year, _month.month - 1);
            }),
            onNextMonth: () => setState(() {
              _month = DateTime(_month.year, _month.month + 1);
            }),
            dayCellBuilder: (context, date) {
              final day = DateTime(date.year, date.month, date.day);
              final disabled =
                  day.isBefore(firstDate) ||
                  (!widget.allowPast && day.isBefore(today));
              return PetCalendarDayCell(
                date: date,
                selected: isSameCalendarDay(date, _selected),
                today: isSameCalendarDay(date, widget.now),
                disabled: disabled,
                label: messages.calendarDayLabel(date),
                onTap: disabled
                    ? null
                    : () => setState(() {
                        _selected = day;
                      }),
              );
            },
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                PetSpacing.s4,
                0,
                PetSpacing.s4,
                PetSpacing.s4 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    messages.reminderTimeTitle,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.caption,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: PetSpacing.s2),
                  if (widget.withMinutes)
                    _TimeWheelRow(
                      hourController: _hourController,
                      minuteController: _minuteController,
                      hour: _hour,
                      minute: _minute,
                      labels: messages,
                      onHourChanged: (hour) => setState(() => _hour = hour),
                      onMinuteChanged: (minute) =>
                          setState(() => _minute = minute),
                    )
                  else
                    Wrap(
                      spacing: PetSpacing.s2,
                      runSpacing: PetSpacing.s2,
                      children: [
                        for (final hour in _petArchiveHours)
                          PetPressable(
                            key: ValueKey('pet-archive-hour-$hour'),
                            borderRadius: PetRadius.round,
                            semanticLabel:
                                '${hour.toString().padLeft(2, '0')}:00',
                            onTap: () => setState(() => _hour = hour),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: PetSpacing.s3,
                                vertical: PetSpacing.s2,
                              ),
                              decoration: BoxDecoration(
                                color: hour == _hour
                                    ? PetColors.coral
                                    : PetColors.surfaceMuted,
                                borderRadius: BorderRadius.circular(
                                  PetRadius.round,
                                ),
                              ),
                              child: Text(
                                '${hour.toString().padLeft(2, '0')}:00',
                                textScaler: PetType.fixedTextScaler,
                                style: TextStyle(
                                  color: hour == _hour
                                      ? PetColors.surface
                                      : PetColors.textSecondary,
                                  fontSize: PetTextSize.micro,
                                  fontWeight: PetTextWeight.heavy,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: PetSpacing.s4),
                  SizedBox(
                    width: double.infinity,
                    child: PetArchiveActionPill(
                      pillKey: const ValueKey('pet-archive-date-confirm'),
                      label: messages.reminderDateConfirm,
                      primary: true,
                      onTap: () => Navigator.of(context).pop(
                        DateTime(
                          _selected.year,
                          _selected.month,
                          _selected.day,
                          _hour,
                          // 不开分钟档时分钟固定为 0：只要整点精度的调用方
                          // （编辑提醒等）拿到的值与改动前一致。
                          widget.withMinutes ? _minute : 0,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 「小时 + 分钟」两个滚轮（[showPetArchiveDateSheet] 打开 `withMinutes` 时用它
/// 替换整点档位胶囊）。
///
/// 复用全项目统一的滚轮原语 `PetListWheel`（出生年月选择器同族），不另写一套
/// 滚轮样式（AGENTS §56/§57）；滚轮高度固定，切换选中项时不改变弹层高度（§22），
/// 文字用 `PetType` token，不随系统字号放大（与既有选择器同一约定，§29）。
class _TimeWheelRow extends StatelessWidget {
  const _TimeWheelRow({
    required this.hourController,
    required this.minuteController,
    required this.hour,
    required this.minute,
    required this.labels,
    required this.onHourChanged,
    required this.onMinuteChanged,
  });

  /// 滚轮视口高度：约三行（itemExtent 42）。
  static const _wheelHeight = 132.0;

  final FixedExtentScrollController hourController;
  final FixedExtentScrollController minuteController;
  final int hour;
  final int minute;
  final PetArchiveMessageCatalog labels;
  final ValueChanged<int> onHourChanged;
  final ValueChanged<int> onMinuteChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Semantics(
            label: labels.reminderHourLabel,
            container: true,
            child: SizedBox(
              height: _wheelHeight,
              child: PetListWheel(
                key: const ValueKey('pet-archive-time-hour'),
                controller: hourController,
                itemCount: 24,
                selectedIndex: hour,
                onSelectedItemChanged: onHourChanged,
                itemBuilder: (context, index, selected) =>
                    _TimeWheelItem(value: index, selected: selected),
              ),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: PetSpacing.s1),
          child: Text(
            ':',
            textScaler: PetType.fixedTextScaler,
            style: TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.bodyLarge,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
        Expanded(
          child: Semantics(
            label: labels.reminderMinuteLabel,
            container: true,
            child: SizedBox(
              height: _wheelHeight,
              child: PetListWheel(
                key: const ValueKey('pet-archive-time-minute'),
                controller: minuteController,
                itemCount: 60,
                selectedIndex: minute,
                onSelectedItemChanged: onMinuteChanged,
                itemBuilder: (context, index, selected) =>
                    _TimeWheelItem(value: index, selected: selected),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 滚轮里的一格（两位数字）。
class _TimeWheelItem extends StatelessWidget {
  const _TimeWheelItem({required this.value, required this.selected});

  final int value;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        value.toString().padLeft(2, '0'),
        maxLines: 1,
        softWrap: false,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: selected ? PetColors.text : PetColors.textSecondary,
          fontSize: selected ? PetType.label : PetType.caption,
          fontWeight: selected ? PetTextWeight.heavy : PetTextWeight.bold,
        ),
      ),
    );
  }
}
