import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/app_providers.dart';
import '../../../app/providers/infrastructure_providers.dart';
import '../../../theme/health_dashboard_tokens.dart';
import '../../../theme/health_detail_tokens.dart';
import '../../../theme/health_report_tokens.dart';
import '../../../theme/pet_tokens.dart';
import '../../../theme/pet_typography.dart';
import '../../../widgets/profile_back_button.dart';
import '../../domain/health_models.dart';
import '../../domain/health_trend_models.dart';
import '../health_messages.dart';
import '../providers/health_domain_trend_provider.dart';
import '../providers/health_pet_provider.dart';
import '../widgets/health_common.dart';
import '../widgets/health_trend_chart.dart';

/// 健康领域卡点击后的趋势详情页。
///
/// 第一版只做视频里的“日 / 周 / 月 / 年 + 周期头 + 大数字 + 柱状趋势图”：
/// 不做占比、科普说明，也不做图下的目标进度 / 累计日均卡。标题沿用卡片名，
/// 主指标与卡片主值一致，视觉全部落在 App 现有主题 token 上。
final class HealthDomainDetailPage extends ConsumerStatefulWidget {
  const HealthDomainDetailPage({required this.domain, super.key});

  final HealthDomain domain;

  @override
  ConsumerState<HealthDomainDetailPage> createState() =>
      _HealthDomainDetailPageState();
}

class _HealthDomainDetailPageState
    extends ConsumerState<HealthDomainDetailPage> {
  HealthTrendPeriod _period = HealthTrendPeriod.day;
  late DateTime _anchor;
  bool _slideForward = true;

  @override
  void initState() {
    super.initState();
    _anchor = _dateOnly(ref.read(appClockProvider)());
  }

  @override
  Widget build(BuildContext context) {
    final messages = HealthMessages(ref.watch(appLanguageProvider));
    final pet = ref.watch(healthPetProvider);
    final today = _dateOnly(ref.watch(appClockProvider)());
    final title = messages.domainTitle(widget.domain);
    final periodStart = _periodStartFor(_period, _anchor);
    final canGoNext = _periodStartFor(
      _period,
      _anchor,
    ).isBefore(_periodStartFor(_period, today));
    final accent = healthDomainAccent(widget.domain);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: HealthReportSystemUi.onLight,
      child: Scaffold(
        backgroundColor: PetColors.canvas,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: HealthDashboardColors.pageBackground,
          ),
          child: SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = math.min(
                  constraints.maxWidth,
                  PetLayout.contentMaxWidth,
                );
                return Center(
                  child: SizedBox(
                    width: width,
                    height: constraints.maxHeight,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _DetailHeader(title: title, backLabel: messages.back),
                        Expanded(
                          child: pet == null
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: PetSizes.pageGutter,
                                    ),
                                    child: Text(
                                      messages.trendEmpty,
                                      textAlign: TextAlign.center,
                                      style: PetTypography.body.copyWith(
                                        color: PetColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                )
                              : SingleChildScrollView(
                                  padding: EdgeInsets.fromLTRB(
                                    PetSizes.pageGutter,
                                    HealthDetailLayout.pageTopGap,
                                    PetSizes.pageGutter,
                                    bottomInset +
                                        HealthDetailLayout.pageBottomGap,
                                  ),
                                  physics: const AlwaysScrollableScrollPhysics(
                                    parent: ClampingScrollPhysics(),
                                  ),
                                  child: DecoratedBox(
                                    decoration: PetCardDecoration.surface(),
                                    child: Material(
                                      color: PetColors.surface.withValues(
                                        alpha: 0,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          PetRadius.card,
                                        ),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: Padding(
                                        padding: const EdgeInsets.all(
                                          HealthDetailLayout.cardPadding,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: <Widget>[
                                            _PeriodTabs(
                                              messages: messages,
                                              selected: _period,
                                              accent: accent,
                                              onSelected: _selectPeriod,
                                            ),
                                            const SizedBox(
                                              height: HealthDetailLayout
                                                  .periodHeaderGap,
                                            ),
                                            AnimatedSwitcher(
                                              duration: reduceMotion
                                                  ? Duration.zero
                                                  : PetMotion.slow,
                                              reverseDuration: reduceMotion
                                                  ? Duration.zero
                                                  : PetMotion.slow,
                                              switchInCurve:
                                                  Curves.easeOutCubic,
                                              switchOutCurve:
                                                  Curves.easeInCubic,
                                              transitionBuilder:
                                                  _buildPeriodTransition,
                                              layoutBuilder:
                                                  (currentChild, previous) {
                                                    return Stack(
                                                      alignment:
                                                          Alignment.topCenter,
                                                      children: <Widget>[
                                                        ...previous,
                                                        ?currentChild,
                                                      ],
                                                    );
                                                  },
                                              child: _PeriodSection(
                                                key: ValueKey<String>(
                                                  _pageKey(
                                                    _period,
                                                    periodStart,
                                                  ),
                                                ),
                                                domain: widget.domain,
                                                period: _period,
                                                periodStart: periodStart,
                                                anchor: _anchor,
                                                today: today,
                                                messages: messages,
                                                selectedIndex:
                                                    _selectedIndexFor(
                                                      _period,
                                                      _anchor,
                                                    ),
                                                canGoNext: canGoNext,
                                                onPrevious: () {
                                                  _shiftPeriod(-1);
                                                },
                                                onNext: () {
                                                  _shiftPeriod(1);
                                                },
                                                onPickDate: () {
                                                  unawaited(
                                                    _pickDate(messages),
                                                  );
                                                },
                                                onSelectIndex: _selectIndex,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPeriodTransition(Widget child, Animation<double> animation) {
    final currentKey = ValueKey<String>(
      _pageKey(_period, _periodStartFor(_period, _anchor)),
    );
    final incoming = child.key == currentKey;
    final signedFraction =
        HealthDetailLayout.periodSwitchSlideFraction * (_slideForward ? 1 : -1);
    final offset = Offset(signedFraction, 0);
    final slide = Tween<Offset>(
      begin: incoming ? offset : -offset,
      end: Offset.zero,
    ).animate(animation);

    return IgnorePointer(
      ignoring: !incoming,
      child: FadeTransition(
        opacity: animation,
        child: SlideTransition(position: slide, child: child),
      ),
    );
  }

  void _selectPeriod(HealthTrendPeriod next) {
    if (next == _period) return;
    setState(() {
      _slideForward = next.index > _period.index;
      _period = next;
    });
  }

  void _shiftPeriod(int direction) {
    final today = _dateOnly(ref.read(appClockProvider)());
    final next = _shiftAnchor(_period, _anchor, direction);
    final currentPeriodStart = _periodStartFor(_period, today);
    if (direction > 0 &&
        _periodStartFor(_period, next).isAfter(currentPeriodStart)) {
      return;
    }
    setState(() {
      _slideForward = direction > 0;
      _anchor = _dateOnly(next);
    });
  }

  void _selectIndex(int index) {
    final next = switch (_period) {
      HealthTrendPeriod.day => _anchor,
      HealthTrendPeriod.week => _addDays(
        _periodStartFor(HealthTrendPeriod.week, _anchor),
        index,
      ),
      HealthTrendPeriod.month => DateTime(
        _anchor.year,
        _anchor.month,
        index + 1,
      ),
      HealthTrendPeriod.year => DateTime(
        _anchor.year,
        index + 1,
        math.min(_anchor.day, _daysInMonth(_anchor.year, index + 1)),
      ),
    };
    if (_sameDay(next, _anchor)) return;
    setState(() {
      _anchor = _dateOnly(next);
    });
  }

  Future<void> _pickDate(HealthMessages messages) async {
    final today = _dateOnly(ref.read(appClockProvider)());
    final initial = _anchor.isAfter(today) ? today : _anchor;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: today,
      helpText: messages.trendChooseDate,
      cancelText: messages.cancel,
      confirmText: messages.confirm,
      builder: (dialogContext, child) {
        final theme = Theme.of(dialogContext);
        return Theme(
          data: theme.copyWith(
            colorScheme: ColorScheme.fromSeed(seedColor: PetColors.coral),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked == null || !mounted) return;
    final next = _dateOnly(picked);
    final oldStart = _periodStartFor(_period, _anchor);
    final nextStart = _periodStartFor(_period, next);
    setState(() {
      if (oldStart != nextStart) {
        _slideForward = next.isAfter(_anchor);
      }
      _anchor = next;
    });
  }

  String _pageKey(HealthTrendPeriod period, DateTime start) =>
      '${period.index}:${start.millisecondsSinceEpoch}';

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  DateTime _addDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  DateTime _shiftAnchor(
    HealthTrendPeriod period,
    DateTime anchor,
    int direction,
  ) {
    return switch (period) {
      HealthTrendPeriod.day => _addDays(anchor, direction),
      HealthTrendPeriod.week => _addDays(anchor, 7 * direction),
      HealthTrendPeriod.month => _addMonths(anchor, direction),
      HealthTrendPeriod.year => _addMonths(anchor, 12 * direction),
    };
  }

  DateTime _periodStartFor(HealthTrendPeriod period, DateTime date) {
    final day = _dateOnly(date);
    return switch (period) {
      HealthTrendPeriod.day => day,
      HealthTrendPeriod.week => _addDays(day, -(day.weekday - 1)),
      HealthTrendPeriod.month => DateTime(day.year, day.month),
      HealthTrendPeriod.year => DateTime(day.year),
    };
  }

  DateTime _addMonths(DateTime date, int months) {
    final total = date.year * 12 + (date.month - 1) + months;
    final year = total ~/ 12;
    final month = total % 12 + 1;
    return DateTime(year, month, math.min(date.day, _daysInMonth(year, month)));
  }

  int _daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

  int? _selectedIndexFor(HealthTrendPeriod period, DateTime anchor) {
    return switch (period) {
      HealthTrendPeriod.day => null,
      HealthTrendPeriod.week => anchor.weekday - 1,
      HealthTrendPeriod.month => anchor.day - 1,
      HealthTrendPeriod.year => anchor.month - 1,
    };
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

final class _DetailHeader extends StatelessWidget {
  const _DetailHeader({required this.title, required this.backLabel});

  final String title;
  final String backLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: PetSizes.pageGutter),
      child: SizedBox(
        height: PetSizes.pageHeaderHeight,
        child: Row(
          children: <Widget>[
            ProfileBackButton(
              onPressed: () => Navigator.of(context).pop(),
              semanticLabel: backLabel,
            ),
            const SizedBox(width: PetSpacing.s2),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PetTypography.pageTitle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _PeriodTabs extends StatelessWidget {
  const _PeriodTabs({
    required this.messages,
    required this.selected,
    required this.accent,
    required this.onSelected,
  });

  final HealthMessages messages;
  final HealthTrendPeriod selected;
  final Color accent;
  final ValueChanged<HealthTrendPeriod> onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (final period in HealthTrendPeriod.values)
          Expanded(
            child: Semantics(
              button: true,
              selected: period == selected,
              label: messages.trendPeriodLabel(period),
              onTap: () => onSelected(period),
              excludeSemantics: true,
              child: InkWell(
                onTap: () => onSelected(period),
                borderRadius: BorderRadius.circular(PetRadius.xs),
                child: SizedBox(
                  height: HealthDetailLayout.tabRowHeight,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          messages.trendPeriodLabel(period),
                          maxLines: 1,
                          style: PetTypography.body.copyWith(
                            color: period == selected
                                ? PetColors.text
                                : PetColors.textSecondary,
                            fontWeight: period == selected
                                ? PetTextWeight.bold
                                : PetTextWeight.regular,
                          ),
                        ),
                      ),
                      const SizedBox(
                        height: HealthDetailLayout.tabUnderlineGap,
                      ),
                      Container(
                        width: HealthDetailLayout.tabUnderlineWidth,
                        height: HealthDetailLayout.tabUnderlineHeight,
                        decoration: BoxDecoration(
                          color: period == selected
                              ? accent
                              : PetColors.surface.withValues(alpha: 0),
                          borderRadius: BorderRadius.circular(
                            HealthDetailLayout.tabUnderlineHeight / 2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

final class _PeriodSection extends ConsumerWidget {
  const _PeriodSection({
    required this.domain,
    required this.period,
    required this.periodStart,
    required this.anchor,
    required this.today,
    required this.messages,
    required this.selectedIndex,
    required this.canGoNext,
    required this.onPrevious,
    required this.onNext,
    required this.onPickDate,
    required this.onSelectIndex,
    super.key,
  });

  final HealthDomain domain;
  final HealthTrendPeriod period;
  final DateTime periodStart;
  final DateTime anchor;
  final DateTime today;
  final HealthMessages messages;
  final int? selectedIndex;
  final bool canGoNext;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onPickDate;
  final ValueChanged<int> onSelectIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = HealthDomainTrendQuery(
      domain: domain,
      period: period,
      periodStart: periodStart,
    );
    final trendAsync = ref.watch(healthDomainTrendProvider(query));
    final trend = trendAsync.value;
    final accent = healthDomainAccent(domain);
    final title = _titleFor(period, anchor, periodStart, today);
    final subtitle = _subtitleFor(period, anchor);
    final value = _selectedValueFor(trend, period, anchor);
    final hasData =
        trend != null && trend.points.any((point) => point.value != null);

    final Widget hero;
    if (trend == null && trendAsync.isLoading) {
      hero = Semantics(
        label: messages.trendLoading,
        child: SizedBox.square(
          dimension: HealthDetailLayout.heroLoadingSize,
          child: CircularProgressIndicator(
            strokeWidth: HealthDetailLayout.loadingStrokeWidth,
            color: accent,
          ),
        ),
      );
    } else if (value == null) {
      hero = Text(
        messages.trendNoValue,
        style: PetTypography.numberHero.copyWith(color: PetColors.textTertiary),
      );
    } else {
      final valueText = messages.formatTrendValue(domain, value);
      final unit = messages.trendUnit(domain);
      final prefix = period == HealthTrendPeriod.year
          ? messages.trendDailyAverage
          : null;
      hero = _HeroValue(
        prefix: prefix,
        value: valueText,
        unit: unit,
        semanticLabel: <String>[
          messages.domainPrimaryLabel(domain),
          ?prefix,
          valueText,
          unit,
        ].join(' '),
      );
    }

    final Widget chartBody;
    if (trendAsync.hasError && trend == null) {
      chartBody = _TrendStateMessage(
        message: messages.trendLoadFailed,
        retryLabel: messages.trendRetry,
        onRetry: () {
          ref.invalidate(healthDomainTrendProvider(query));
        },
      );
    } else if (trend == null || !hasData) {
      chartBody = trendAsync.isLoading
          ? _TrendLoading(messages: messages, accent: accent)
          : _TrendStateMessage(message: messages.trendEmpty);
    } else {
      final chartLabel = <String>[
        messages.trendChart,
        title,
        if (subtitle.isNotEmpty) subtitle,
        if (value != null) ...[
          if (period == HealthTrendPeriod.year) messages.trendDailyAverage,
          messages.formatTrendValue(domain, value),
          messages.trendUnit(domain),
        ],
      ].join(', ');
      chartBody = HealthTrendChart(
        points: trend.points,
        period: period,
        selectedIndex: selectedIndex,
        accent: accent,
        messages: messages,
        semanticLabel: chartLabel,
        onSelected: onSelectIndex,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _PeriodHeader(
          title: title,
          subtitle: subtitle,
          messages: messages,
          value: hero,
          canGoNext: canGoNext,
          onPrevious: onPrevious,
          onNext: onNext,
          onPickDate: onPickDate,
        ),
        chartBody,
      ],
    );
  }

  String _titleFor(
    HealthTrendPeriod period,
    DateTime anchor,
    DateTime periodStart,
    DateTime today,
  ) {
    return switch (period) {
      HealthTrendPeriod.day => messages.monthDayWeekday(anchor),
      HealthTrendPeriod.week => messages.weekRange(
        periodStart,
        DateTime(periodStart.year, periodStart.month, periodStart.day + 6),
      ),
      HealthTrendPeriod.month => messages.monthHeading(periodStart, today),
      HealthTrendPeriod.year => messages.yearHeading(periodStart),
    };
  }

  String _subtitleFor(HealthTrendPeriod period, DateTime anchor) {
    return switch (period) {
      HealthTrendPeriod.day => messages.dayTimeRange,
      HealthTrendPeriod.week ||
      HealthTrendPeriod.month => messages.monthDay(anchor),
      HealthTrendPeriod.year => messages.monthShort(anchor),
    };
  }
}

final class _PeriodHeader extends StatelessWidget {
  const _PeriodHeader({
    required this.title,
    required this.subtitle,
    required this.messages,
    required this.value,
    required this.canGoNext,
    required this.onPrevious,
    required this.onNext,
    required this.onPickDate,
  });

  final String title;
  final String subtitle;
  final HealthMessages messages;
  final Widget value;
  final bool canGoNext;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _PeriodArrowButton(
              vector: MiuixIcons.os4.chevronBackward,
              label: messages.trendPreviousPeriod,
              onPressed: onPrevious,
            ),
            Expanded(
              child: Semantics(
                button: true,
                label: '${messages.trendChooseDate}, $title, $subtitle',
                onTap: onPickDate,
                excludeSemantics: true,
                child: InkWell(
                  onTap: onPickDate,
                  borderRadius: BorderRadius.circular(PetRadius.sm),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: HealthDetailLayout.periodTitleRowHeight,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                title,
                                maxLines: 1,
                                style: PetTypography.body.copyWith(
                                  color: PetColors.text,
                                  fontWeight: PetTextWeight.bold,
                                ),
                              ),
                              const SizedBox(width: PetSpacing.s1),
                              MiuixIcon(
                                vector: MiuixIcons.os4.expandMore,
                                size: HealthDetailLayout.caretIconSize,
                                tint: PetColors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: PetSpacing.s1),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            style: PetTypography.caption.copyWith(
                              color: PetColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (canGoNext)
              _PeriodArrowButton(
                vector: MiuixIcons.os4.chevronForward,
                label: messages.trendNextPeriod,
                onPressed: onNext,
              )
            else
              const SizedBox.square(
                dimension: HealthDetailLayout.arrowTouchSize,
              ),
          ],
        ),
        const SizedBox(height: HealthDetailLayout.heroTopGap),
        SizedBox(
          height: PetTextSize.numberHero,
          child: Center(child: value),
        ),
        const SizedBox(height: HealthDetailLayout.periodHeaderBottomGap),
      ],
    );
  }
}

final class _PeriodArrowButton extends StatelessWidget {
  const _PeriodArrowButton({
    required this.vector,
    required this.label,
    required this.onPressed,
  });

  final MiuixVectorIcon vector;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      onTap: onPressed,
      excludeSemantics: true,
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: SizedBox.square(
          dimension: HealthDetailLayout.arrowTouchSize,
          child: Center(
            child: MiuixIcon(
              vector: vector,
              size: HealthDetailLayout.arrowIconSize,
              tint: PetColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

final class _HeroValue extends StatelessWidget {
  const _HeroValue({
    required this.value,
    required this.unit,
    required this.semanticLabel,
    this.prefix,
  });

  final String? prefix;
  final String value;
  final String unit;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            if (prefix != null) ...<Widget>[
              Text(
                prefix!,
                style: PetTypography.body.copyWith(
                  color: PetColors.textSecondary,
                  fontWeight: PetTextWeight.medium,
                ),
              ),
              const SizedBox(width: PetSpacing.s2),
            ],
            Text(
              value,
              style: PetTypography.numberHero.copyWith(
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
            if (unit.isNotEmpty) ...<Widget>[
              const SizedBox(width: PetSpacing.s1),
              Text(
                unit,
                style: PetTypography.body.copyWith(
                  color: PetColors.textSecondary,
                  fontWeight: PetTextWeight.medium,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

final class _TrendLoading extends StatelessWidget {
  const _TrendLoading({required this.messages, required this.accent});

  final HealthMessages messages;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: HealthTrendChartTokens.stateHeight,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox.square(
              dimension: HealthDetailLayout.loadingSize,
              child: CircularProgressIndicator(
                strokeWidth: HealthDetailLayout.loadingStrokeWidth,
                color: accent,
              ),
            ),
            const SizedBox(height: PetSpacing.s3),
            Text(
              messages.trendLoading,
              style: PetTypography.body.copyWith(
                color: PetColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _TrendStateMessage extends StatelessWidget {
  const _TrendStateMessage({
    required this.message,
    this.onRetry,
    this.retryLabel,
  });

  final String message;
  final VoidCallback? onRetry;
  final String? retryLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: HealthTrendChartTokens.stateHeight,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              message,
              textAlign: TextAlign.center,
              style: PetTypography.body.copyWith(
                color: PetColors.textSecondary,
              ),
            ),
            if (onRetry != null) ...<Widget>[
              const SizedBox(height: HealthDetailLayout.retryGap),
              TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  foregroundColor: HealthDashboardColors.actionText,
                  textStyle: PetTypography.button,
                  minimumSize: const Size(
                    PetSizes.touchTarget,
                    PetSizes.touchTarget,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: PetSpacing.s4,
                  ),
                  shape: const StadiumBorder(),
                ),
                child: Text(retryLabel ?? ''),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

double? _selectedValueFor(
  HealthDomainTrend? trend,
  HealthTrendPeriod period,
  DateTime anchor,
) {
  if (trend == null || trend.points.isEmpty) return null;
  switch (period) {
    case HealthTrendPeriod.day:
      final values = trend.points
          .map((point) => point.value)
          .whereType<double>()
          .toList(growable: false);
      if (values.isEmpty) return null;
      if (trend.cumulative) {
        return values.fold<double>(0, (sum, value) => sum + value);
      }
      return values.reduce((a, b) => a + b) / values.length;
    case HealthTrendPeriod.week:
      return _valueAt(trend.points, anchor.weekday - 1);
    case HealthTrendPeriod.month:
      return _valueAt(trend.points, anchor.day - 1);
    case HealthTrendPeriod.year:
      return _valueAt(trend.points, anchor.month - 1);
  }
}

double? _valueAt(List<HealthTrendPoint> points, int index) {
  if (index < 0 || index >= points.length) return null;
  return points[index].value;
}
