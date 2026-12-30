// 喂食记录行（数据来自服务端喂食记录接口）。
//
// 2026-11-11 起记录带执行结论：`skipped` / `failed` / `unknown` 在标题右侧加一枚
// 状态徽标，并把原因（碗满 / 设备未出粮 / 未收到设备结果）拼进明细行；**跳过与
// 失败的记录不展示克数**（那次没有出粮，写「约 5 g」是假数据）。服务端没下发
// 新字段时（老记录 / 手动喂食）渲染与改造前逐字一致。
//
// 2026-11-18 起记录不再自带「一张一张分开的小卡」，而是喂食记录页那块白面板
// （`DeviceCarePanel`）里的一条条：行本身只给内边距。原先行间还画一条发丝线，
// 2026-11-23 用户口径（逐字）「每两个数据之间的横线去掉」后不再画。

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../device/feeding_record_models.dart';
import '../device/device_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_status_chip.dart';
import 'devices_common.dart';

import '../theme/pet_typography.dart';

class FeedingRecordCard extends StatelessWidget {
  const FeedingRecordCard({
    super.key,
    required this.record,
    required this.messages,
    required this.now,
  });

  final FeedingRecord record;
  final DeviceMessageCatalog messages;

  /// 计算「今天/昨天」相对时间的基准时刻（测试可注入固定值）。
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final badge = messages.feedingRecordStatusBadge(record.status);
    final reason = messages.feedingRecordSkipReason(record.skipReason);
    // 计划名兜底：老记录只有 title，新记录可能只带 planName。
    final title = record.title.trim().isNotEmpty
        ? record.title
        : record.planName.trim();
    // 明细：仓标识 · 来源 · 操作人（手动喂食才可能有操作人）· 跳过/失败原因。
    // 跳过 / 失败 / 未知时**不写来源**：来源文案是「自动喂食成功 / 喂食完成」这类
    // 完成态，与这次没有出粮（或结果不明）的结论冲突，改用原因说明。
    //
    // 计划喂食行（2026-11-23 用户口径，逐字）：「所有的计划喂食数据，下面的时间后面
    // 不要加自动喂食成功」——计划记录的来源恒为 schedule（「自动喂食成功」），而标题
    // 已经写明「计划喂食」、右侧还有出粮克数，这半句在每一条里重复出现是噪音；
    // 计划行因此不再拼来源，只留「今天 07:52 · 01 仓」这类事实。
    final showSource =
        record.kind != FeedingRecordKind.plan &&
        record.status != FeedingRecordStatus.skipped &&
        record.status != FeedingRecordStatus.failed &&
        record.status != FeedingRecordStatus.unknown;
    final details = <String>[
      if (record.binLabel.trim().isNotEmpty) record.binLabel.trim(),
      if (showSource) messages.feedingRecordSourceLabel(record.source),
      messages.feedingRecordOperatorLabel(record.operator?.displayName ?? ''),
      if (reason.isNotEmpty) reason,
    ].where((part) => part.isNotEmpty).toList(growable: false);
    return Container(
      // 行高与内边距：图标仍占 46dp，上下各让 12dp（原来是小卡时是 14dp，去掉卡片
      // 自己的描边与 8dp 卡间距后，整块面板里的记录条数明显变多、密度与如厕记录一致）。
      constraints: const BoxConstraints(minHeight: 70),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          // 2026-11-11 用户口径（逐字）：「自动喂食和手动喂食的图标后面不要粉色的卡片呀」
          // ——去掉原来那层 46dp 浅珊瑚底 + 圆角，图标直接作为列表项左缘的标识；
          // 尺寸与外边距保持不变（图标仍是 38dp，居中对齐）。
          SizedBox(
            width: 46,
            height: 46,
            child: Center(
              child: Icon(
                record.kind == FeedingRecordKind.plan
                    ? LucideIcons.calendarClock
                    : LucideIcons.hand,
                size: 30,
                color: record.kind == FeedingRecordKind.plan
                    ? PetColors.iconFaceAmber
                    : PetColors.iconFaceCoral,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        messages.feedingRecordTitle(record.kind, title),
                        textScaler: deviceTextScaler,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.label,
                          height: PetTextHeight.single,
                          fontWeight: PetTextWeight.bold,
                        ),
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: PetSpacing.s1),
                      _FeedingRecordStatusBadge(
                        status: record.status,
                        label: badge,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  '${messages.feedingRecordTime(now, record.occurredAt)}'
                  '${details.isEmpty ? '' : ' · ${details.join(' · ')}'}',
                  textScaler: deviceTextScaler,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF918078),
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.title,
                  ),
                ),
              ],
            ),
          ),
          // 跳过 / 失败没有出粮：不展示克数，把「没喂成」这件事交给徽标与原因。
          if (record.didDispense) ...[
            const SizedBox(width: 8),
            Text(
              messages.feedingRecordAmount(
                record.weightGrams,
                record.approximateWeightGrams ?? 0,
              ),
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF4E423D),
                fontSize: PetTextSize.label,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 记录卡标题右侧的状态徽标（已跳过 / 失败 / 未知）。
///
/// 颜色与圆角全部走 token：跳过错用暖橙（提示「这次没吃上」）、失败用危险柔底、
/// 未知用信息冷底，与页面其它语义色同一套口径。
class _FeedingRecordStatusBadge extends StatelessWidget {
  const _FeedingRecordStatusBadge({required this.status, required this.label});

  final FeedingRecordStatus status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final (face, ink) = switch (status) {
      FeedingRecordStatus.skipped => (PetColors.peach, PetColors.warning),
      FeedingRecordStatus.failed => (PetColors.dangerSoft, PetColors.danger),
      _ => (PetColors.infoSoft, PetColors.info),
    };
    return PetStatusChip(label: label, face: face, ink: ink);
  }
}
