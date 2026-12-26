import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../app/providers/pet_vaccine_providers.dart';
import '../pet_vaccine/pet_vaccine_messages.dart';
import '../pet_vaccine/pet_vaccine_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_confirm_dialog.dart';
import '../widgets/pet_calendar_sheet.dart';
import 'care_common.dart';
import 'care_vaccine_plan_card.dart';

import '../theme/pet_typography.dart';

/// 一支疫苗的单独页面，按「疫苗本 / 接种记录」这类页面通行的表达来排：
/// **接种状态与剂次 → 每一针的接种记录 → 接种程序 → 预防什么 → 品种提示 → 免责**。
///
/// 用户口径 2026-10-29（第三轮）：「点击疫苗进入的应该是一个单独页面…这流程不对啊，
/// 一般打疫苗之间这么短吗，这个页面的布局不是很对，你去参考一下打疫苗的 app 或者页面，
/// 是不是这样的交互布局，页面表达是否正确」。
///
/// 上一版把「今天 / 昨天 / 前天」摊在页面正中当作记录入口，读起来像天天要打一针；
/// 疫苗的真实节奏是**一针一针、隔几周 / 几个月 / 几年**，所以这一版：
///
/// - 记录入口只留页面底部一颗「记录接种」主按钮：点开全 App 共用的日历（默认今天），
///   选完日期按「确认记录」才落库——与疫苗预约类 App「添加接种记录」的交互一致；
/// - 记录按**剂次**列成时间线（第 2 针 / 第 1 针 + 日期 + 多久之前），节奏一眼可见；
/// - 状态卡只说两件事：**已经接种几针、上次是哪天**（没记录过就说没接种）；
/// - 「下次什么时候打」不代算日期：目录里的接种程序是文字口径，页面照实给
///   「接种程序」全文（与护理流「疫苗 / 体检不显示倒计时」的既有口径一致）。
///
/// 写疫苗本只有一处：本页的 [_CareVaccineDetailPageState._record]
/// （先改状态、再落盘、失败回滚，与护理记录同一口径）；同一天重复记会被拦下。
class CareVaccineDetailPage extends ConsumerStatefulWidget {
  const CareVaccineDetailPage({
    required this.petId,
    required this.entry,
    super.key,
  });

  final String petId;
  final PetVaccineEntry entry;

  @override
  ConsumerState<CareVaccineDetailPage> createState() =>
      _CareVaccineDetailPageState();
}

class _CareVaccineDetailPageState extends ConsumerState<CareVaccineDetailPage> {
  /// 疫苗本曝光只上报一次（`care_health.vaccine_view`）。
  bool _reportedVaccineView = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _reportedVaccineView) return;
      _reportedVaccineView = true;
      final records = ref.read(petVaccineRecordsProvider(widget.petId));
      ref
          .read(analyticsClientProvider)
          .track(
            AnalyticsEventKey.vaccineView,
            etype: AnalyticsEtype.page,
            pageId: AnalyticsPageId.careVaccineDetail,
            flowId: AnalyticsFlowId.careHealth,
            params: <String, Object?>{
              'count': records.records.length,
              // 到期针次只由服务端下发（本机疫苗本没有 due 口径）：拿不到就不编造。
            },
          );
    });
  }

  /// 记某一天：选今天按当前时刻存、选别的日子按当天中午存（与护理记录一致）。
  Future<void> _record(DateTime date) async {
    final messages = ref.read(petVaccineMessagesProvider);
    final now = ref.read(appClockProvider)();
    // 同一天已经记过这一针就不再写第二条（重复点、或日历里再选同一天都拦在这里）。
    final history = ref
        .read(petVaccineRecordsProvider(widget.petId))
        .historyFor(widget.entry.key);
    if (history.any((record) => isSameCalendarDay(record.givenAtLocal, date))) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(content: Text(messages.alreadyRecordedOn(date))),
      );
      return;
    }
    final givenAt = isSameCalendarDay(date, now)
        ? now
        : DateTime(date.year, date.month, date.day, 12);
    final notifier = ref.read(petVaccineRecordsProvider(widget.petId).notifier);
    final saved = await notifier.record(
      vaccineKey: widget.entry.key,
      givenAt: givenAt,
    );
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    if (!saved) {
      messenger.showSnackBar(SnackBar(content: Text(messages.failed)));
      return;
    }
    // 记录成功统一用屏幕中部弹窗反馈（2026-11-25 用户口径：不要底部 toast）；
    // 页面上的接种记录已经在弹窗后面刷新。记错日期就回到「接种记录」里删那一针。
    await showFurballNoticeDialog(
      context,
      title: messages.recordSavedTitle,
      message: messages.recordedOn(givenAt),
      confirmLabel: messages.recordSavedConfirm,
    );
  }

  /// 记录接种：先选日期（共用日历，默认今天），确认后才写。
  Future<void> _pickDate() async {
    final date = await _openVaccineCalendar();
    if (!mounted || date == null) return;
    await _record(date);
  }

  /// 删除某一针（先确认，再删；失败如实提示）。
  Future<void> _delete(PetVaccineRecord record) async {
    final messages = ref.read(petVaccineMessagesProvider);
    final confirmed = await showFurballConfirmDialog(
      context,
      title: messages.deleteTitle,
      message: messages.deleteMessage(
        widget.entry.name,
        messages.dateWithYear(record.givenAtLocal),
      ),
      cancelLabel: messages.cancel,
      confirmLabel: messages.deleteConfirm,
      danger: true,
    );
    if (!confirmed || !mounted) return;
    final removed = await ref
        .read(petVaccineRecordsProvider(widget.petId).notifier)
        .remove(record);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(removed ? messages.deleted : messages.deleteFailed),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petVaccineMessagesProvider);
    final entry = widget.entry;
    final history = ref
        .watch(petVaccineRecordsProvider(widget.petId))
        .historyFor(entry.key);
    final now = ref.read(appClockProvider)();
    final latest = history.isEmpty ? null : history.first;
    return CarePageScaffold(
      title: entry.name,
      // 单数主行动：整页只有一个记录入口，沉在底部随时可点。
      bottomBar: CareBottomBar(
        wideButton: true,
        button: CarePrimaryButton(
          label: messages.recordAction,
          onTap: () => unawaited(_pickDate()),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _StatusCard(
            entry: entry,
            messages: messages,
            latest: latest,
            doses: history.length,
            now: now,
          ),
          const SizedBox(height: PetSpacing.s3),
          _HistoryCard(
            messages: messages,
            history: history,
            now: now,
            onDelete: (record) => unawaited(_delete(record)),
          ),
          const SizedBox(height: PetSpacing.s3),
          _InfoCard(title: messages.scheduleLabel, body: entry.schedule),
          const SizedBox(height: PetSpacing.s3),
          _InfoCard(title: messages.preventsTitle, body: entry.prevents),
          if (entry.hasBreedNote) ...[
            const SizedBox(height: PetSpacing.s3),
            _InfoCard(
              title: messages.breedNoteLabel,
              body: entry.breedNote,
              ink: PetColors.careNoteInk,
            ),
          ],
          const SizedBox(height: PetSpacing.s2),
          Text(
            messages.disclaimer,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: _PageType.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ],
      ),
    );
  }

  /// 共用日历底：默认选中今天，日期格按疫苗本里记过的日子挂珊瑚圆点。
  Future<DateTime?> _openVaccineCalendar() async {
    final messages = ref.read(petVaccineMessagesProvider);
    final now = ref.read(appClockProvider)();
    final firstDate = DateTime(now.year - 15);
    final today = DateUtils.dateOnly(now);
    var selected = today;
    var month = DateTime(selected.year, selected.month);
    final dosesByDay = <int, int>{};
    for (final record
        in ref.read(petVaccineRecordsProvider(widget.petId)).records) {
      final day = record.givenAtLocal;
      final key = _dayKey(day);
      dosesByDay[key] = (dosesByDay[key] ?? 0) + 1;
    }
    return showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => PetCalendarSheet(
          keyPrefix: 'pet-vaccine',
          overlay: false,
          year: month.year,
          month: month.month,
          title: messages.recordDateTitle(widget.entry.name),
          monthTitle: messages.calendarMonthTitle(month.year, month.month),
          weekdays: messages.weekdays,
          canGoPrevious: month.isAfter(firstDate),
          canGoNext: month.isBefore(DateTime(now.year, now.month)),
          confirmLabel: messages.recordDateConfirm,
          onConfirm: () => Navigator.of(sheetContext).pop(selected),
          onClose: () => Navigator.of(sheetContext).pop(),
          onPreviousMonth: () => setSheetState(
            () => month = DateTime(month.year, month.month - 1),
          ),
          onNextMonth: () => setSheetState(
            () => month = DateTime(month.year, month.month + 1),
          ),
          dayCellBuilder: (context, date) {
            final disabled = date.isBefore(firstDate) || date.isAfter(today);
            final doses = dosesByDay[_dayKey(date)] ?? 0;
            return PetCalendarDayCell(
              date: date,
              selected: isSameCalendarDay(date, selected),
              today: isSameCalendarDay(date, today),
              disabled: disabled,
              dotColors: doses > 0
                  ? const <Color>[PetColors.coral]
                  : const <Color>[],
              label: messages.calendarDayLabel(date, doses),
              onTap: disabled
                  ? null
                  : () => setSheetState(() => selected = date),
            );
          },
        ),
      ),
    );
  }
}

/// 状态卡：**已经接种几针、上次是哪天**——疫苗本类页面第一眼要看的两件事。
class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.entry,
    required this.messages,
    required this.latest,
    required this.doses,
    required this.now,
  });

  final PetVaccineEntry entry;
  final PetVaccineMessages messages;
  final PetVaccineRecord? latest;

  /// 这一支一共记录过几针。
  final int doses;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final record = latest;
    return CareSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  record == null
                      ? messages.statusNoneHeadline
                      : messages.dosesCount(doses),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: _PageType.hero,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
              const SizedBox(width: PetSpacing.s2),
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: CareStatePill(
                  label: messages.requirementLabel(entry.requirement),
                  tone: careToneOfVaccineRequirement(entry.requirement),
                  fontSize: _PageType.caption,
                  height: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: PetSpacing.s2),
          if (record == null)
            Text(
              messages.statusNoneMeta,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: _PageType.label,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.medium,
              ),
            )
          else ...[
            Text(
              messages.lastDoseLine(record.givenAtLocal),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: _PageType.title,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              messages.agoLabel(record.givenAtLocal, now),
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: _PageType.label,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 接种记录卡：按**剂次**排的时间线（第 2 针 / 第 1 针），每针可单独删除。
class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.messages,
    required this.history,
    required this.now,
    required this.onDelete,
  });

  final PetVaccineMessages messages;

  /// 最新在前。
  final List<PetVaccineRecord> history;
  final DateTime now;
  final ValueChanged<PetVaccineRecord> onDelete;

  @override
  Widget build(BuildContext context) {
    return CareSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                messages.historyTitle,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: _PageType.title,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
              if (history.isNotEmpty) ...[
                const SizedBox(width: PetSpacing.s2),
                Expanded(
                  child: Text(
                    messages.timesCounted(history.length),
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.success,
                      fontSize: _PageType.caption,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: PetSpacing.s1),
          if (history.isEmpty)
            Text(
              messages.emptyRecordsLine,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: _PageType.label,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.medium,
              ),
            )
          else
            for (var index = 0; index < history.length; index++) ...[
              if (index > 0) const CareDashedDivider(),
              _HistoryRow(
                // 最新在前，所以第 0 条是最后一针。
                dose: history.length - index,
                messages: messages,
                record: history[index],
                now: now,
                onDelete: () => onDelete(history[index]),
              ),
            ],
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.dose,
    required this.messages,
    required this.record,
    required this.now,
    required this.onDelete,
  });

  /// 第几针（按记录顺序从早到晚数）。
  final int dose;
  final PetVaccineMessages messages;
  final PetVaccineRecord record;
  final DateTime now;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    messages.doseLabel(dose),
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: _PageType.label,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(width: PetSpacing.s2),
                  Text(
                    messages.agoLabel(record.givenAtLocal, now),
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.textTertiary,
                      fontSize: _PageType.caption,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ],
              ),
              Text(
                messages.dateWithYear(record.givenAtLocal),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.textSecondary,
                  fontSize: _PageType.label,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onDelete,
          icon: const Icon(LucideIcons.trash2, size: 18),
          color: PetColors.textTertiary,
          tooltip: messages.deleteRecordSemantic,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(
            minWidth: PetSizes.touchTarget,
            minHeight: PetSizes.touchTarget,
          ),
        ),
      ],
    );
  }
}

/// 说明卡：接种程序 / 预防什么 / 品种提示。
class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.title,
    required this.body,
    this.ink = PetColors.text,
  });

  final String title;
  final String body;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return CareSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            textScaler: PetType.fixedTextScaler,
            style: TextStyle(
              color: ink,
              fontSize: _PageType.title,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: PetSpacing.s1),
          Text(
            body,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: _PageType.body,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ],
      ),
    );
  }
}

int _dayKey(DateTime day) => day.year * 10000 + day.month * 100 + day.day;

/// 本页的字号档（与护理笔记页同一套角色派生，不写裸数字）。
abstract final class _PageType {
  /// 状态卡第一行（`已接种 2 针` / `还没接种`）。
  static const double hero = PetType.section;

  /// 卡内小标题 / 上次接种那一行 / 剂次行。
  static const double title = PetType.bodyLarge;

  /// 正文段落。
  static const double body = PetType.caption + 2;

  /// 说明与次要行。
  static const double label = PetType.compactButton;

  /// 脚注 / 胶囊。
  static const double caption = PetType.caption;
}
