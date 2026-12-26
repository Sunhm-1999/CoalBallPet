import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/pet_archive_calendar_providers.dart';
import '../home/home_models.dart';
import '../pet_archive_calendar/care_archive_messages.dart';
import '../pet_archive_calendar/care_archive_models.dart';
import '../pet_archive_calendar/care_archive_queries.dart';
import '../pet_archive_calendar/widgets/care_entry_pickers.dart';
import '../pet_archive_calendar/widgets/care_form_widgets.dart';
import '../pet_archive_calendar/widgets/care_month_grid.dart';
import '../pet_archive_calendar/widgets/care_page_widgets.dart';
import '../theme/pet_archive_calendar_tokens.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/pet_pressable.dart';
import 'care_entry_detail_page.dart';
import 'care_entry_form_page.dart';

/// 照护日历：当前宠物切换 → 接下来 → 月历 → 选中日清单（全部 / 预约 / 记录）。
class CareCalendarPage extends ConsumerStatefulWidget {
  const CareCalendarPage({this.initialDate, super.key});

  final DateTime? initialDate;

  @override
  ConsumerState<CareCalendarPage> createState() => _CareCalendarPageState();
}

class _CareCalendarPageState extends ConsumerState<CareCalendarPage> {
  late DateTime _selectedDay;
  late DateTime _visibleMonth;
  CareCalendarFilter _filter = CareCalendarFilter.all;
  bool _initialEnsureScheduled = false;

  @override
  void initState() {
    super.initState();
    final day = dateOnly(widget.initialDate ?? ref.read(careTodayProvider));
    _selectedDay = day;
    _visibleMonth = DateTime(day.year, day.month);
  }

  void _ensureMonthLoaded() {
    final end = DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0);
    unawaited(ref.read(careArchiveProvider.notifier).ensureSeriesThrough(end));
  }

  void _onSelectDay(DateTime day) {
    final normalized = dateOnly(day);
    setState(() {
      _selectedDay = normalized;
      _visibleMonth = DateTime(normalized.year, normalized.month);
    });
  }

  void _changeMonth(int delta) {
    final next = DateTime(_visibleMonth.year, _visibleMonth.month + delta);
    final last = daysInMonth(next.year, next.month);
    final nextSelected = DateTime(
      next.year,
      next.month,
      math.min(_selectedDay.day, last),
    );
    setState(() {
      _visibleMonth = next;
      _selectedDay = nextSelected;
    });
    _ensureMonthLoaded();
  }

  void _goToday(DateTime today) {
    setState(() {
      _visibleMonth = DateTime(today.year, today.month);
      _selectedDay = today;
    });
    _ensureMonthLoaded();
  }

  Future<void> _addEntry({
    required HomePet pet,
    required PetArchiveCalendarMessages messages,
  }) async {
    final choice = await showCareEntryModeSheet(context, messages: messages);
    if (!mounted || choice == null) return;
    final type = await showCareEntryTypeSheet(context, messages: messages);
    if (!mounted || type == null) return;
    await Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => CareEntryFormPage(
          petId: pet.petId,
          initialType: type,
          startAsAppointment: choice == CareEntryFormChoice.appointment,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final homeMessages = ref.watch(homeMessagesProvider);
    final pet = ref.watch(careCurrentPetProvider);
    final state = ref.watch(careArchiveProvider);
    final today = ref.watch(careTodayProvider);
    if (!_initialEnsureScheduled && pet != null) {
      _initialEnsureScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ensureMonthLoaded();
      });
    }

    final Widget body;
    if (pet == null) {
      body = ListView(
        padding: const EdgeInsets.only(
          top: PetArchiveCalendarStyle.smallGap,
          bottom: PetArchiveCalendarStyle.blockGap,
        ),
        children: const [CareNoPetView()],
      );
    } else if (state.phase == CareArchivePhase.loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (state.phase == CareArchivePhase.error) {
      body = Center(
        child: Padding(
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
        pet: pet,
        data: state.value,
        today: today,
        messages: messages,
        selectedDay: _selectedDay,
        visibleMonth: _visibleMonth,
        filter: _filter,
        onSelectDay: _onSelectDay,
        onPreviousMonth: () => _changeMonth(-1),
        onNextMonth: () => _changeMonth(1),
        onToday: () => _goToday(today),
        onFilter: (value) => setState(() => _filter = value),
      );
    }
    return HomeDetailFrame(
      title: messages.calendarTitle,
      messages: homeMessages,
      trailing: pet == null
          ? null
          : Semantics(
              button: true,
              label: messages.addEntrySemantic,
              child: PetPressable(
                onTap: () => unawaited(_addEntry(pet: pet, messages: messages)),
                borderRadius: PetRadius.round,
                child: const SizedBox.square(
                  dimension: PetArchiveCalendarStyle.touchTarget,
                  child: Icon(
                    LucideIcons.plus,
                    size: PetArchiveCalendarStyle.iconLarge,
                    color: PetColors.coral,
                  ),
                ),
              ),
            ),
      trailingWidth: PetArchiveCalendarStyle.touchTarget,
      child: body,
    );
  }
}

class _CalendarBody extends StatelessWidget {
  const _CalendarBody({
    required this.pet,
    required this.data,
    required this.today,
    required this.messages,
    required this.selectedDay,
    required this.visibleMonth,
    required this.filter,
    required this.onSelectDay,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onToday,
    required this.onFilter,
  });

  final HomePet pet;
  final CareArchiveData data;
  final DateTime today;
  final PetArchiveCalendarMessages messages;
  final DateTime selectedDay;
  final DateTime visibleMonth;
  final CareCalendarFilter filter;
  final ValueChanged<DateTime> onSelectDay;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onToday;
  final ValueChanged<CareCalendarFilter> onFilter;

  @override
  Widget build(BuildContext context) {
    final monthEntries = entriesInMonth(
      data.entries,
      petId: pet.petId,
      year: visibleMonth.year,
      month: visibleMonth.month,
    );
    final dayEntries = entriesOnDay(
      data.entries,
      petId: pet.petId,
      day: selectedDay,
      filter: filter,
    );
    final upcoming = upcomingAppointments(
      data.entries,
      petId: pet.petId,
      today: today,
    );
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ListView(
      padding: EdgeInsets.only(
        top: PetArchiveCalendarStyle.smallGap,
        bottom: bottom + PetArchiveCalendarStyle.sectionGap,
      ),
      children: [
        Padding(
          padding: PetArchiveCalendarStyle.pagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const CarePetSwitcher(),
              const SizedBox(height: PetArchiveCalendarStyle.smallGap),
              CareLocalOnlyNote(messages: messages),
              const SizedBox(height: PetArchiveCalendarStyle.blockGap),
              CareNotificationStatusBanner(
                hasPendingReminders: hasActiveReminders(
                  data.entries,
                  pet.petId,
                ),
              ),
            ],
          ),
        ),
        if (upcoming.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PetArchiveCalendarStyle.pageGutter,
            ),
            child: CareSectionHeader(title: messages.upcomingTitle),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PetArchiveCalendarStyle.pageGutter,
            ),
            child: Column(
              children: [
                for (final entry in upcoming)
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: PetArchiveCalendarStyle.smallGap,
                    ),
                    child: CareEntryTile(
                      entry: entry,
                      messages: messages,
                      today: today,
                      onTap: () => _openDetail(context, entry),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: PetArchiveCalendarStyle.smallGap),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final narrow =
                constraints.maxWidth <
                PetArchiveCalendarStyle.monthNarrowBreakpoint;
            final gutter = narrow
                ? PetArchiveCalendarStyle.monthNarrowGutter
                : PetArchiveCalendarStyle.monthWideGutter;
            final width = math.min(
              constraints.maxWidth - gutter * 2,
              PetArchiveCalendarStyle.monthMaxWidth,
            );
            return Center(
              child: SizedBox(
                width: width,
                child: _MonthBlock(
                  petId: pet.petId,
                  entries: data.entries,
                  today: today,
                  selectedDay: selectedDay,
                  visibleMonth: visibleMonth,
                  messages: messages,
                  onSelectDay: onSelectDay,
                  onPreviousMonth: onPreviousMonth,
                  onNextMonth: onNextMonth,
                  onToday: onToday,
                ),
              ),
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            PetArchiveCalendarStyle.pageGutter,
            PetArchiveCalendarStyle.blockGap,
            PetArchiveCalendarStyle.pageGutter,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                messages.dateWithWeekday(selectedDay),
                style: PetTypography.section,
              ),
              const SizedBox(height: PetArchiveCalendarStyle.smallGap),
              Wrap(
                spacing: PetArchiveCalendarStyle.smallGap,
                runSpacing: PetArchiveCalendarStyle.smallGap,
                children: [
                  CareChoiceChip(
                    label: messages.allFilter,
                    selected: filter == CareCalendarFilter.all,
                    onTap: () => onFilter(CareCalendarFilter.all),
                  ),
                  CareChoiceChip(
                    label: messages.plansFilter,
                    selected: filter == CareCalendarFilter.plans,
                    onTap: () => onFilter(CareCalendarFilter.plans),
                  ),
                  CareChoiceChip(
                    label: messages.recordsFilter,
                    selected: filter == CareCalendarFilter.records,
                    onTap: () => onFilter(CareCalendarFilter.records),
                  ),
                ],
              ),
              const SizedBox(height: PetArchiveCalendarStyle.blockGap),
              if (monthEntries.isEmpty)
                CareEmptyState(
                  icon: LucideIcons.calendarDays,
                  title: messages.noMonthItems,
                  hint: messages.noMonthItemsHint,
                )
              else if (dayEntries.isEmpty)
                CareEmptyState(
                  icon: LucideIcons.calendarCheck,
                  title: filter == CareCalendarFilter.all
                      ? (isSameLocalDay(selectedDay, today)
                            ? messages.noTodayPlans
                            : messages.noDayPlans)
                      : messages.noFilterItems,
                  hint: messages.noMonthItemsHint,
                )
              else
                for (final entry in dayEntries)
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: PetArchiveCalendarStyle.smallGap,
                    ),
                    child: CareEntryTile(
                      entry: entry,
                      messages: messages,
                      today: today,
                      showDate: false,
                      onTap: () => _openDetail(context, entry),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  void _openDetail(BuildContext context, CareEntry entry) {
    Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => CareEntryDetailPage(entryId: entry.id),
      ),
    );
  }
}

class _MonthBlock extends StatelessWidget {
  const _MonthBlock({
    required this.petId,
    required this.entries,
    required this.today,
    required this.selectedDay,
    required this.visibleMonth,
    required this.messages,
    required this.onSelectDay,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onToday,
  });

  final String petId;
  final List<CareEntry> entries;
  final DateTime today;
  final DateTime selectedDay;
  final DateTime visibleMonth;
  final PetArchiveCalendarMessages messages;
  final ValueChanged<DateTime> onSelectDay;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _MonthNavButton(
              icon: LucideIcons.chevronLeft,
              label: messages.previousMonth,
              onTap: onPreviousMonth,
            ),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  messages.monthTitle(visibleMonth.year, visibleMonth.month),
                  textAlign: TextAlign.center,
                  style: PetTypography.section,
                ),
              ),
            ),
            _MonthNavButton(
              icon: LucideIcons.chevronRight,
              label: messages.nextMonth,
              onTap: onNextMonth,
            ),
            _MonthNavButton(label: messages.backToToday, onTap: onToday),
          ],
        ),
        const SizedBox(height: PetArchiveCalendarStyle.smallGap),
        Container(
          padding: const EdgeInsets.only(
            top: PetArchiveCalendarStyle.smallGap,
            bottom: PetArchiveCalendarStyle.monthGridBottomGap,
          ),
          decoration: PetArchiveCalendarStyle.cardDecoration(),
          child: Column(
            children: [
              CareMonthGrid(
                year: visibleMonth.year,
                month: visibleMonth.month,
                selectedDay: selectedDay,
                today: today,
                entries: entries,
                petId: petId,
                messages: messages,
                onSelected: onSelectDay,
              ),
              const SizedBox(height: PetArchiveCalendarStyle.smallGap),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: PetArchiveCalendarStyle.blockGap,
                runSpacing: PetArchiveCalendarStyle.tightGap,
                children: [
                  _LegendItem(
                    label: messages.recordDotLegend,
                    filled: true,
                    color: PetColors.coral,
                  ),
                  _LegendItem(
                    label: messages.planDotLegend,
                    filled: false,
                    color: PetColors.warning,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MonthNavButton extends StatelessWidget {
  const _MonthNavButton({required this.label, required this.onTap, this.icon});

  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.round,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: PetArchiveCalendarStyle.monthNavSize,
            minHeight: PetArchiveCalendarStyle.monthNavSize,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PetArchiveCalendarStyle.tightGap,
            ),
            child: Center(
              child: icon != null
                  ? Icon(
                      icon,
                      size: PetArchiveCalendarStyle.iconLarge,
                      color: PetColors.textSecondary,
                    )
                  : Text(
                      label,
                      style: PetTypography.label.copyWith(
                        color: PetColors.coralDeep,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.label,
    required this.filled,
    required this.color,
  });

  final String label;
  final bool filled;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: PetArchiveCalendarStyle.legendDot,
          height: PetArchiveCalendarStyle.legendDot,
          decoration: BoxDecoration(
            color: filled ? color : Colors.transparent,
            shape: filled ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: filled
                ? null
                : BorderRadius.circular(PetArchiveCalendarStyle.markRadius),
            border: filled
                ? null
                : Border.all(
                    color: color,
                    width: PetArchiveCalendarStyle.markBorderWidth,
                  ),
          ),
        ),
        const SizedBox(width: PetArchiveCalendarStyle.tightGap),
        Text(label, style: PetTypography.caption),
      ],
    );
  }
}
