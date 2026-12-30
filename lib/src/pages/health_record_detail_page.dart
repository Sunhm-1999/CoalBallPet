import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/health_record_providers.dart';
import '../health_record/health_record_messages.dart';
import '../health_record/health_record_models.dart';
import '../health_record/health_record_style.dart';
import '../home/home_controller_notifier.dart';
import '../home/home_models.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/comic_icon.dart';
import '../widgets/health_record_amount_sheet.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_detail_bottom_bar.dart';
import '../widgets/pet_pressable.dart';

/// 「记数据」某一项的详情页（步数 / 饮食 / 饮水 / 睡眠）。
///
/// 版式沿用「每日必做」详情页（用户口径 2026-11-25 指定图 3）：顶部 hero 是目标 +
/// 今天的进度，中间「今天的记录」逐笔列出，底部是贴底的「记录」主按钮。
///
/// 与「每日必做」详情页的差别只在数据来源：这里读的是本机手动记录
/// （[healthRecordStateProvider]），不连服务端、不涉及任何毛球奖励；记完一笔后
/// 没有成功弹窗 / 飞行动画，进度与列表直接刷新。
class HealthRecordDetailPage extends ConsumerStatefulWidget {
  const HealthRecordDetailPage({
    required this.pet,
    required this.kind,
    super.key,
  });

  final HomePet pet;
  final HealthRecordKind kind;

  @override
  ConsumerState<HealthRecordDetailPage> createState() =>
      _HealthRecordDetailPageState();
}

class _HealthRecordDetailPageState
    extends ConsumerState<HealthRecordDetailPage> {
  Future<void> _record() async {
    final messages = ref.read(healthRecordMessagesProvider);
    final today = ref.read(healthRecordClockProvider)();
    final entries = ref
        .read(healthRecordStateProvider(widget.pet.petId))
        .entriesOf(widget.kind);
    final total = healthRecordTotalOn(entries, today);
    final amount = await showHealthRecordAmountSheet(
      context: context,
      kind: widget.kind,
      messages: messages,
      todayTotal: total,
    );
    if (!mounted || amount == null) return;
    ref
        .read(healthRecordStateProvider(widget.pet.petId).notifier)
        .add(widget.kind, amount);
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(healthRecordMessagesProvider);
    final state = ref.watch(healthRecordStateProvider(widget.pet.petId));
    final now = ref.watch(healthRecordClockProvider)();
    // 步数目标优先用首页项圈卡下发的 `goalSteps`（与运动健康页同一个口径）；
    // 快照还没到 / 不是这只宠物时回落到按物种的参考目标。
    final stepGoal = ref.watch(
      homePageStateProvider.select((home) {
        final snapshot = home.snapshot;
        if (snapshot == null || snapshot.pet.petId != widget.pet.petId) {
          return null;
        }
        return snapshot.activityStats?.goalSteps;
      }),
    );
    final target = healthRecordTargetFor(
      kind: widget.kind,
      species: widget.pet.species,
      stepGoal: stepGoal,
    );
    final todayEntries = healthRecordEntriesOn(
      state.entriesOf(widget.kind),
      now,
    );
    final total = healthRecordTotalOn(todayEntries, now);
    final done = total >= target;
    // 进度条是整数组件（与每日必做详情页共用）：睡眠按 0.5 小时记，乘 10 后再算，
    // 百分比才不会把 0.5 小时四舍五入成 1 小时。
    final progressScale = healthRecordAllowsDecimal(widget.kind) ? 10 : 1;

    return HomeDetailFrame(
      title: messages.kindTitle(widget.kind),
      backSemanticLabel: messages.backSemantic,
      child: Column(
        children: <Widget>[
          Expanded(
            child: state.loading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.fromLTRB(
                      PetSizes.pageGutter,
                      PetSpacing.s4,
                      PetSizes.pageGutter,
                      PetSpacing.s4,
                    ),
                    children: <Widget>[
                      _HealthRecordHero(
                        kind: widget.kind,
                        messages: messages,
                        target: target,
                        total: total,
                        done: done,
                        progressScale: progressScale,
                      ),
                      const SizedBox(height: PetSpacing.s3),
                      _HealthRecordTodayRecords(
                        messages: messages,
                        kind: widget.kind,
                        entries: todayEntries,
                        onRecord: () => unawaited(_record()),
                      ),
                    ],
                  ),
          ),
          PetDetailBottomBar(
            child: SizedBox(
              height: PetSizes.controlLarge,
              width: double.infinity,
              child: PetPrimaryActionButton(
                label: messages.recordAction,
                onTap: () => unawaited(_record()),
                height: PetSizes.controlLarge,
                radius: PetRadius.glassControl,
                fontSize: PetTextSize.button,
                semanticLabel: messages.recordAction,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 顶部主视觉：彩色图标 + 标题 + 目标 + 说明 + 「今天 x/y 单位」+ 进度条。
class _HealthRecordHero extends StatelessWidget {
  const _HealthRecordHero({
    required this.kind,
    required this.messages,
    required this.target,
    required this.total,
    required this.done,
    required this.progressScale,
  });

  final HealthRecordKind kind;
  final HealthRecordMessages messages;
  final double target;
  final double total;
  final bool done;

  /// 进度条的整数换算倍数（睡眠 ×10，其余 ×1）。
  final int progressScale;

  @override
  Widget build(BuildContext context) {
    final accent = healthRecordAccent(kind);
    final targetText = healthRecordAmountText(target);
    final totalText = healthRecordAmountText(total);
    return Container(
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: PetCardDecoration.surface(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: _iconSize,
                height: _iconSize,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: ComicIcon(
                    healthRecordIcon(kind),
                    size: 32,
                    color: PetColors.onCoral,
                  ),
                ),
              ),
              const SizedBox(width: PetSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      messages.kindTitle(kind),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.section,
                        height: PetTextHeight.single,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      messages.targetLabel(kind, targetText),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.textSecondary,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.single,
                        fontWeight: PetTextWeight.medium,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: PetSpacing.s3),
          Text(
            messages.kindDescription(kind),
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.medium,
            ),
          ),
          const SizedBox(height: PetSpacing.s4),
          Text(
            messages.todayProgressLabel(kind, totalText, targetText),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: TextStyle(
              color: done ? PetColors.success : PetColors.text,
              fontSize: PetTextSize.body,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: PetSpacing.s2),
          _HealthRecordProgressRow(
            progress: (total * progressScale).round(),
            target: (target * progressScale).round(),
            done: done,
            barHeight: 8,
            percentWidth: 34,
            percentFontSize: PetTextSize.caption,
          ),
        ],
      ),
    );
  }

  /// hero 图标圆的直径（52dp 控件档 + 12dp）：比弹层那枚 52dp 再大一圈，
  /// 撑住「详情页主视觉」的体量。
  static const double _iconSize = PetSizes.controlLarge + PetSpacing.s3;
}

/// 「今天的记录」卡：逐笔列出今天记下的时间与数量；没有记录时给一句空态。
class _HealthRecordTodayRecords extends StatelessWidget {
  const _HealthRecordTodayRecords({
    required this.messages,
    required this.kind,
    required this.entries,
    required this.onRecord,
  });

  final HealthRecordMessages messages;
  final HealthRecordKind kind;
  final List<HealthRecordEntry> entries;
  final VoidCallback onRecord;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Icon(
              LucideIcons.clipboardList,
              size: 24,
              color: PetColors.text,
            ),
            const SizedBox(width: PetSpacing.s2),
            Expanded(
              child: Text(
                messages.todayRecordsTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.body,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: PetSpacing.s3),
        Container(
          key: const ValueKey('health-record-records'),
          padding: const EdgeInsets.all(PetSpacing.s4),
          decoration: PetCardDecoration.surface(),
          child: entries.isEmpty
              ? Center(
                  child: PetPressable(
                    key: const ValueKey('health-record-empty'),
                    onTap: onRecord,
                    borderRadius: PetRadius.round,
                    semanticLabel: messages.emptyRecordsLabel,
                    child: ExcludeSemantics(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: PetSpacing.s5,
                          vertical: PetSpacing.s2,
                        ),
                        child: Text(
                          messages.emptyRecordsLabel,
                          textAlign: TextAlign.center,
                          textScaler: PetType.fixedTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.caption,
                            height: PetTextHeight.single,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (var index = 0; index < entries.length; index++) ...[
                      if (index > 0) const _RecordDivider(),
                      _HealthRecordRow(
                        entry: entries[index],
                        messages: messages,
                        kind: kind,
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

/// 一笔记录：左侧「手动记录 + 时间」，右侧数量 + 单位。
class _HealthRecordRow extends StatelessWidget {
  const _HealthRecordRow({
    required this.entry,
    required this.messages,
    required this.kind,
  });

  final HealthRecordEntry entry;
  final HealthRecordMessages messages;
  final HealthRecordKind kind;

  @override
  Widget build(BuildContext context) {
    final amount =
        '${healthRecordAmountText(entry.amount)} ${messages.unit(kind)}';
    final time = _clockLabel(entry.at);
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '${messages.manualSourceLabel}，$amount，$time',
      child: Row(
        children: <Widget>[
          Container(
            width: PetSpacing.s2,
            height: PetSpacing.s2,
            decoration: BoxDecoration(
              color: healthRecordAccent(kind),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: PetSpacing.s2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  messages.manualSourceLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  time,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.textTertiary,
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: PetSpacing.s2),
          Text(
            amount,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.label,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordDivider extends StatelessWidget {
  const _RecordDivider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: PetSpacing.s2),
      child: Divider(height: 1, thickness: 1, color: PetColors.taskSkinBorder),
    );
  }
}

/// 记录发生的钟点：`09:12`。
String _clockLabel(DateTime at) =>
    '${at.hour.toString().padLeft(2, '0')}:'
    '${at.minute.toString().padLeft(2, '0')}';

/// 健康记录进度条（原 `PetDailyTaskParts` 里的通用进度条，迁移到本页使用）。
class _HealthRecordProgressRow extends StatelessWidget {
  const _HealthRecordProgressRow({
    required this.progress,
    required this.target,
    required this.done,
    this.barHeight = 6,
    this.percentWidth = 27,
    this.percentFontSize = PetTextSize.caption,
  });

  final int progress;
  final int target;
  final bool done;
  final double barHeight;
  final double percentWidth;
  final double percentFontSize;

  @override
  Widget build(BuildContext context) {
    final percent = target <= 0 ? 0.0 : (progress / target).clamp(0.0, 1.0);
    return Row(
      children: <Widget>[
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(PetRadius.round),
            child: SizedBox(
              height: barHeight,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: ColoredBox(
                      color: done
                          ? PetColors.dailyProgressTrackDone
                          : PetColors.dailyProgressTrack,
                    ),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: percent),
                    duration: const Duration(milliseconds: 550),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, child) => FractionallySizedBox(
                      widthFactor: value,
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: done
                              ? PetColors.dailyProgressFillDone
                              : PetColors.dailyCardBarFill,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 7),
        SizedBox(
          width: percentWidth,
          child: Text(
            '${(percent * 100).round()}%',
            textAlign: TextAlign.right,
            textScaler: PetType.fixedTextScaler,
            style: TextStyle(
              color: done ? PetColors.success : PetColors.dailyProgressPctInk,
              fontSize: percentFontSize,
              height: PetTextHeight.fixed,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ],
    );
  }
}
