import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../app/providers/pet_archive_calendar_providers.dart';
import '../home/home_models.dart';
import '../pet_archive_calendar/care_archive_messages.dart';
import '../pet_archive_calendar/care_archive_models.dart';
import '../pet_archive_calendar/care_archive_queries.dart';
import '../pet_archive_calendar/widgets/care_month_grid.dart';
import '../pet_archive_calendar/widgets/care_page_widgets.dart';
import '../pet_archive_calendar/widgets/care_quick_add_sheet.dart';
import '../pet_archive_calendar/widgets/care_week_strip.dart';
import '../theme/pet_archive_calendar_tokens.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/furball_toast.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/pet_pressable.dart';
import 'care_entry_detail_page.dart';

enum _CalendarViewMode { week, month }

/// 煤球小日子：默认一周日期条 + 当天事项，右上角切换完整月历。
///
/// 日期和事项不再按当前宠物过滤：所有宠物的记录都在同一份日历里，快捷记录
/// 可以关联零只、一只或多只宠物。
class CareCalendarPage extends ConsumerStatefulWidget {
  const CareCalendarPage({this.initialDate, super.key});

  final DateTime? initialDate;

  @override
  ConsumerState<CareCalendarPage> createState() => _CareCalendarPageState();
}

class _CareCalendarPageState extends ConsumerState<CareCalendarPage> {
  late DateTime _selectedDay;
  _CalendarViewMode _view = _CalendarViewMode.week;
  bool _initialEnsureScheduled = false;

  @override
  void initState() {
    super.initState();
    _selectedDay = dateOnly(widget.initialDate ?? ref.read(careTodayProvider));
  }

  void _ensureMonthLoaded() {
    final end = DateTime(_selectedDay.year, _selectedDay.month + 1, 0);
    unawaited(ref.read(careArchiveProvider.notifier).ensureSeriesThrough(end));
  }

  void _selectDay(DateTime day) {
    final normalized = dateOnly(day);
    setState(() => _selectedDay = normalized);
    _ensureMonthLoaded();
  }

  void _goToday(DateTime today) {
    if (isSameLocalDay(_selectedDay, today)) return;
    _selectDay(today);
  }

  void _movePeriod(int delta) {
    final selected = _selectedDay;
    if (_view == _CalendarViewMode.month) {
      final total = selected.year * 12 + selected.month - 1 + delta;
      final year = total ~/ 12;
      final month = total % 12 + 1;
      _selectDay(
        DateTime(year, month, math.min(selected.day, daysInMonth(year, month))),
      );
      return;
    }
    _selectDay(selected.add(Duration(days: 7 * delta)));
  }

  void _toggleView() {
    setState(() {
      _view = _view == _CalendarViewMode.week
          ? _CalendarViewMode.month
          : _CalendarViewMode.week;
    });
  }

  Future<void> _openQuickAdd(PetArchiveCalendarMessages messages) async {
    final savedDate = await showCareQuickAddSheet(
      context,
      initialDate: _selectedDay,
    );
    if (!mounted || savedDate == null) return;
    _selectDay(savedDate);
    showFurballToast(context, message: messages.saved);
  }

  void _openDetail(CareEntry entry) {
    unawaited(
      Navigator.of(context).push<void>(
        petSlideRoute<void>(
          pageBuilder: (_) => CareEntryDetailPage(entryId: entry.id),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final homeMessages = ref.watch(homeMessagesProvider);
    final today = ref.watch(careTodayProvider);
    final archiveState = ref.watch(careArchiveProvider);
    final pets = ref.watch(homePetsProvider);

    if (!_initialEnsureScheduled) {
      _initialEnsureScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ensureMonthLoaded();
      });
    }

    final Widget body;
    if (archiveState.phase == CareArchivePhase.loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (archiveState.phase == CareArchivePhase.error) {
      body = Center(
        child: SingleChildScrollView(
          padding: PetArchiveCalendarStyle.pagePadding,
          child: CareEmptyState(
            icon: LucideIcons.circleAlert,
            title: messages.loadFailed,
            hint: messages.localOnlyNote,
            actionLabel: messages.retry,
            onAction: () =>
                unawaited(ref.read(careArchiveProvider.notifier).retry()),
          ),
        ),
      );
    } else {
      body = _CalendarBody(
        messages: messages,
        data: archiveState.value,
        today: today,
        pets: pets,
        selectedDay: _selectedDay,
        viewMode: _view,
        onSelectDay: _selectDay,
        onPrevious: () => _movePeriod(-1),
        onNext: () => _movePeriod(1),
        onToday: () => _goToday(today),
        onOpenEntry: _openDetail,
      );
    }

    final ready = archiveState.phase == CareArchivePhase.ready;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return HomeDetailFrame(
      title: messages.calendarTitle,
      messages: homeMessages,
      trailingWidth: PetArchiveCalendarStyle.touchTarget,
      trailing: _ViewSwitchButton(
        view: _view,
        label: _view == _CalendarViewMode.week
            ? messages.switchToMonthView
            : messages.switchToWeekView,
        onTap: _toggleView,
      ),
      child: Stack(
        children: [
          Positioned.fill(child: body),
          if (ready)
            Positioned(
              right: PetArchiveCalendarStyle.calendarFabMargin,
              bottom: bottom + PetArchiveCalendarStyle.calendarFabMargin,
              child: _CalendarAddButton(
                label: messages.addEntrySemantic,
                onTap: () => unawaited(_openQuickAdd(messages)),
              ),
            ),
        ],
      ),
    );
  }
}

class _CalendarBody extends StatelessWidget {
  const _CalendarBody({
    required this.messages,
    required this.data,
    required this.today,
    required this.pets,
    required this.selectedDay,
    required this.viewMode,
    required this.onSelectDay,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
    required this.onOpenEntry,
  });

  final PetArchiveCalendarMessages messages;
  final CareArchiveData data;
  final DateTime today;
  final List<HomePet> pets;
  final DateTime selectedDay;
  final _CalendarViewMode viewMode;
  final ValueChanged<DateTime> onSelectDay;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToday;
  final ValueChanged<CareEntry> onOpenEntry;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final dayEntries = entriesOnDay(data.entries, day: selectedDay);
    final weekStart = selectedDay.subtract(
      Duration(days: selectedDay.weekday - DateTime.monday),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow =
            constraints.maxWidth <
            PetArchiveCalendarStyle.monthNarrowBreakpoint;
        final gutter = narrow
            ? PetArchiveCalendarStyle.monthNarrowGutter
            : PetArchiveCalendarStyle.pageGutter;
        return CustomScrollView(
          key: ValueKey<_CalendarViewMode>(viewMode),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  PetArchiveCalendarStyle.smallGap,
                  gutter,
                  0,
                ),
                child: _PeriodNavRow(
                  messages: messages,
                  viewMode: viewMode,
                  monthTitle: messages.monthTitle(
                    selectedDay.year,
                    selectedDay.month,
                  ),
                  onPrevious: onPrevious,
                  onNext: onNext,
                  onToday: onToday,
                ),
              ),
            ),
            const SliverToBoxAdapter(
              child: SizedBox(height: PetArchiveCalendarStyle.smallGap),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: gutter),
                child: Container(
                  decoration: PetArchiveCalendarStyle.cardDecoration(
                    radius: PetRadius.cardLarge,
                    shadow: true,
                  ),
                  padding: const EdgeInsets.only(
                    top: PetArchiveCalendarStyle.smallGap,
                    bottom: PetArchiveCalendarStyle.blockGap,
                  ),
                  child: viewMode == _CalendarViewMode.week
                      ? CareWeekStrip(
                          weekStart: weekStart,
                          selectedDay: selectedDay,
                          today: today,
                          entries: data.entries,
                          messages: messages,
                          onSelected: onSelectDay,
                        )
                      : CareMonthGrid(
                          year: selectedDay.year,
                          month: selectedDay.month,
                          selectedDay: selectedDay,
                          today: today,
                          entries: data.entries,
                          messages: messages,
                          onSelected: onSelectDay,
                        ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  PetArchiveCalendarStyle.blockGap,
                  gutter,
                  0,
                ),
                child: _DayHeading(
                  selectedDay: selectedDay,
                  today: today,
                  messages: messages,
                ),
              ),
            ),
            if (dayEntries.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      gutter,
                      PetArchiveCalendarStyle.smallGap,
                      gutter,
                      bottom + PetArchiveCalendarStyle.calendarListBottomGap,
                    ),
                    child: _CalendarEmptyState(
                      selectedDay: selectedDay,
                      today: today,
                      messages: messages,
                    ),
                  ),
                ),
              )
            else ...[
              const SliverToBoxAdapter(
                child: SizedBox(height: PetArchiveCalendarStyle.smallGap),
              ),
              SliverList.builder(
                itemCount: dayEntries.length,
                itemBuilder: (context, index) {
                  final entry = dayEntries[index];
                  return Padding(
                    padding: EdgeInsets.fromLTRB(
                      gutter,
                      0,
                      gutter,
                      PetArchiveCalendarStyle.smallGap,
                    ),
                    child: CareEntryTile(
                      entry: entry,
                      messages: messages,
                      today: today,
                      petLabel: careEntryPetLabel(entry, pets, messages),
                      showDate: false,
                      showChevron: false,
                      onTap: () => onOpenEntry(entry),
                    ),
                  );
                },
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height:
                      bottom + PetArchiveCalendarStyle.calendarListBottomGap,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _PeriodNavRow extends StatelessWidget {
  const _PeriodNavRow({
    required this.messages,
    required this.viewMode,
    required this.monthTitle,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
  });

  final PetArchiveCalendarMessages messages;
  final _CalendarViewMode viewMode;
  final String monthTitle;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final monthMode = viewMode == _CalendarViewMode.month;
    return Row(
      children: [
        _CalendarNavButton(
          icon: LucideIcons.chevronLeft,
          label: monthMode ? messages.previousMonth : messages.previousWeek,
          onTap: onPrevious,
        ),
        Expanded(
          child: Semantics(
            header: true,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(monthTitle, style: PetTypography.section),
              ),
            ),
          ),
        ),
        _CalendarNavButton(
          icon: LucideIcons.chevronRight,
          label: monthMode ? messages.nextMonth : messages.nextWeek,
          onTap: onNext,
        ),
        _TodayShortcut(label: messages.backToToday, onTap: onToday),
      ],
    );
  }
}

class _CalendarNavButton extends StatelessWidget {
  const _CalendarNavButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.round,
        child: SizedBox.square(
          dimension: PetArchiveCalendarStyle.monthNavSize,
          child: Icon(
            icon,
            size: PetArchiveCalendarStyle.iconLarge,
            color: PetColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _TodayShortcut extends StatelessWidget {
  const _TodayShortcut({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.round,
        child: SizedBox.square(
          dimension: PetArchiveCalendarStyle.touchTarget,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: PetTypography.label.copyWith(color: PetColors.coralDeep),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DayHeading extends StatelessWidget {
  const _DayHeading({
    required this.selectedDay,
    required this.today,
    required this.messages,
  });

  final DateTime selectedDay;
  final DateTime today;
  final PetArchiveCalendarMessages messages;

  @override
  Widget build(BuildContext context) {
    final isToday = isSameLocalDay(selectedDay, today);
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: PetArchiveCalendarStyle.calendarDayHeadingMinHeight,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              messages.monthDayWithWeekday(selectedDay),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PetTypography.section,
            ),
          ),
          if (isToday) ...[
            const SizedBox(width: PetArchiveCalendarStyle.smallGap),
            Container(
              padding: PetArchiveCalendarStyle.subtlePadding,
              decoration: BoxDecoration(
                color: PetColors.peach,
                borderRadius: BorderRadius.circular(
                  PetArchiveCalendarStyle.chipRadius,
                ),
              ),
              child: Text(
                messages.dayLabel(selectedDay, today),
                style: PetTypography.caption.copyWith(
                  color: PetColors.coralDeep,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CalendarEmptyState extends StatelessWidget {
  const _CalendarEmptyState({
    required this.selectedDay,
    required this.today,
    required this.messages,
  });

  final DateTime selectedDay;
  final DateTime today;
  final PetArchiveCalendarMessages messages;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _CalendarEmptyArt(),
        const SizedBox(height: PetArchiveCalendarStyle.smallGap),
        Text(
          isSameLocalDay(selectedDay, today)
              ? messages.noTodayPlans
              : messages.noDayPlans,
          textAlign: TextAlign.center,
          style: PetTypography.section.copyWith(
            color: PetColors.textSecondary,
            fontWeight: PetTextWeight.bold,
          ),
        ),
        const SizedBox(height: PetArchiveCalendarStyle.tightGap),
        Text(
          messages.noTasksHint,
          textAlign: TextAlign.center,
          style: PetTypography.caption.copyWith(color: PetColors.textTertiary),
        ),
      ],
    );
  }
}

class _CalendarEmptyArt extends StatelessWidget {
  const _CalendarEmptyArt();

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: PetArchiveCalendarStyle.calendarEmptyArtSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            decoration: const BoxDecoration(
              color: PetColors.peach,
              shape: BoxShape.circle,
            ),
          ),
          Container(
            width: PetArchiveCalendarStyle.calendarEmptyCardSize,
            height: PetArchiveCalendarStyle.calendarEmptyCardSize,
            decoration: BoxDecoration(
              color: PetColors.surface,
              borderRadius: BorderRadius.circular(PetRadius.cardLarge),
              border: Border.all(color: PetColors.coralLine),
              boxShadow: PetShadows.xs,
            ),
            child: const Icon(
              LucideIcons.calendarHeart,
              size: PetArchiveCalendarStyle.calendarEmptyIconSize,
              color: PetColors.coral,
            ),
          ),
          const Positioned(
            top: PetArchiveCalendarStyle.smallGap,
            right: PetArchiveCalendarStyle.smallGap,
            child: Icon(
              LucideIcons.sparkles,
              size: PetArchiveCalendarStyle.calendarEmptySparkleSize,
              color: PetColors.coral,
            ),
          ),
          Positioned(
            left: PetArchiveCalendarStyle.tinyGap,
            bottom: PetArchiveCalendarStyle.smallGap,
            child: Container(
              width: PetArchiveCalendarStyle.calendarEmptyPawSize,
              height: PetArchiveCalendarStyle.calendarEmptyPawSize,
              decoration: const BoxDecoration(
                color: PetColors.surface,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.pawPrint,
                size: PetArchiveCalendarStyle.calendarEmptyPawIconSize,
                color: PetColors.coral,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewSwitchButton extends StatelessWidget {
  const _ViewSwitchButton({
    required this.view,
    required this.label,
    required this.onTap,
  });

  final _CalendarViewMode view;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final icon = view == _CalendarViewMode.week
        ? LucideIcons.calendarDays
        : LucideIcons.calendarRange;
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: label,
        child: PetPressable(
          onTap: onTap,
          borderRadius: PetRadius.round,
          child: SizedBox.square(
            dimension: PetArchiveCalendarStyle.touchTarget,
            child: AnimatedSwitcher(
              duration: reduceMotion ? Duration.zero : PetMotion.fast,
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              child: Icon(
                icon,
                key: ValueKey<_CalendarViewMode>(view),
                size: PetArchiveCalendarStyle.iconLarge,
                color: PetColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarAddButton extends StatelessWidget {
  const _CalendarAddButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.round,
        child: Container(
          width: PetArchiveCalendarStyle.calendarFabSize,
          height: PetArchiveCalendarStyle.calendarFabSize,
          decoration: BoxDecoration(
            color: PetColors.coral,
            shape: BoxShape.circle,
            boxShadow: PetArchiveCalendarStyle.cardShadow,
          ),
          child: const Icon(
            LucideIcons.plus,
            size: PetArchiveCalendarStyle.calendarFabIconSize,
            color: PetColors.onCoral,
          ),
        ),
      ),
    );
  }
}
