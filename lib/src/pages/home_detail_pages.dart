import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../home/home_messages.dart';
import '../home/home_models.dart';
import '../home/home_repository.dart';
import 'home_detail_controller_notifier.dart';
import '../widgets/furball_toast.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/home_daily_detail_widgets.dart';

enum HomeDailyMetric { water, food }

class HomeDailyDetailPage extends ConsumerStatefulWidget {
  const HomeDailyDetailPage({
    required this.metric,
    this.petId,
    this.repository,
    this.messages,
    super.key,
  });

  final HomeDailyMetric metric;
  final String? petId;
  final HomeRepository? repository;
  final HomeMessageCatalog? messages;

  @override
  ConsumerState<HomeDailyDetailPage> createState() =>
      _HomeDailyDetailPageState();
}

class _HomeDailyDetailPageState extends ConsumerState<HomeDailyDetailPage> {
  late final Object _scopeKey = Object();
  bool _initialized = false;
  int _handledNoticeSequence = 0;

  HomeDailyDetailArgs get _args => (
    kind: widget.metric == HomeDailyMetric.water
        ? HomeMetricKind.water
        : HomeMetricKind.food,
    petId: widget.petId,
    repository: widget.repository,
    messages: widget.messages,
  );

  (Object, HomeDailyDetailArgs) get _scope => (_scopeKey, _args);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    ref.listenManual<HomeDailyDetailState>(
      homeDailyDetailStateProvider(_scope),
      _handleStateChanged,
      fireImmediately: true,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(homeDailyDetailStateProvider(_scope).notifier).initialize(),
      );
    });
  }

  void _handleStateChanged(
    HomeDailyDetailState? previous,
    HomeDailyDetailState next,
  ) {
    if (!mounted || next.noticeSequence <= _handledNoticeSequence) return;
    _handledNoticeSequence = next.noticeSequence;
    final notice = next.notice;
    if (notice == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showToast(notice);
    });
  }

  String _time(DateTime? value) {
    if (value == null) return '—';
    final local = value.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  void _showToast(String message) {
    showFurballToast(context, message: message);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(homeDailyDetailStateProvider(_scope));
    final HomeMessageCatalog messages =
        widget.messages ?? ref.watch(homeMessagesProvider);
    final week = state.range == '7d';
    // 只渲染属于当前档位的数据：切档请求在飞时 state.detail 还是上一档的，
    // 直接用会把上一档的事件列表画到新档位下（表现为「记录闪一下又消失」）。
    final events = state.currentDetail?.events ?? const <HomeMetricEvent>[];
    return DailyDetailFrame(
      title: messages.dailyDetailTitle(water: state.isWater),
      messages: messages,
      child: ListView(
        key: ValueKey('home-${state.isWater ? 'water' : 'food'}-detail'),
        padding: EdgeInsets.fromLTRB(
          18,
          16,
          18,
          28 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          DailyRangeTabs(
            selected: state.range,
            messages: messages,
            onSelected: (value) => unawaited(
              ref
                  .read(homeDailyDetailStateProvider(_scope).notifier)
                  .selectRange(value),
            ),
          ),
          const SizedBox(height: 13),
          if (week) ...[
            DailySummaryGrid(
              water: state.isWater,
              messages: messages,
              unit: state.unit,
              amount: state.amount,
              count: state.count,
              last: state.latestOccurred,
            ),
            const SizedBox(height: 17),
            DailySectionTitle(
              title: messages.recent7DayTrendTitle(water: state.isWater),
            ),
            const SizedBox(height: 9),
            Container(
              key: const ValueKey('daily-trend-frame'),
              height: 118,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFFFF),
                border: Border.all(color: const Color(0xFFE5E7EB)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: RepaintBoundary(
                child: CustomPaint(
                  key: ValueKey(
                    'daily-${state.isWater ? 'water' : 'food'}-trend',
                  ),
                  painter: DailyTrendPainter(
                    water: state.isWater,
                    messages: messages,
                    // 趋势图只画确实属于 7 天档位的数据：切档窗口期里
                    // trendDetail 可能还是别的档位，不能拿来画。
                    values:
                        state.sevenDayTrend?.trend
                            .map((point) => point.amount)
                            .toList() ??
                        const <int>[],
                  ),
                ),
              ),
            ),
          ] else ...[
            // 2026-11-10 用户口径（逐字）：「删除进食详情页里的今天的设备事件的标题」——
            // 今天 / 昨天两档的分区标题（`todayDeviceEventsTitle` /
            // `yesterdayDeviceEventsTitle`）整块下线，事件列表直接接在切换器下面。
            for (var index = 0; index < events.length; index++) ...[
              DailyEventRow(
                key: ValueKey('daily-event-${events[index].eventId}'),
                messages: messages,
                time: _time(events[index].occurredAt),
                amount: '${events[index].amount} ${state.unit}',
                device: state.device,
              ),
              if (index != events.length - 1) const SizedBox(height: 7),
            ],
          ],
          // The source section is temporarily hidden by product request.
          // Keep this block commented so it can be restored later.
          /*
          const SizedBox(height: 14),
          _ReadonlyNote(
            '来源：$_device · 最后同步 $_synced。设备事件 source=device，只读且不能在首页编辑或删除。',
          ),
          */
        ],
      ),
    );
  }
}
