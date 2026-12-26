import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/knowledge_qa_providers.dart';
import '../home/home_models.dart';
import '../knowledge_qa/knowledge_qa_messages.dart';
import '../knowledge_qa/knowledge_qa_history_day_notifier.dart';
import '../knowledge_qa/knowledge_qa_sessions_notifier.dart';
import '../knowledge_qa/knowledge_qa_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/knowledge_qa_widgets.dart';
import '../widgets/maoqiu_orb_empty_state.dart';
import '../widgets/pet_aurora_scaffold.dart';
import '../widgets/pet_sticker_icon.dart';
import '../widgets/profile_back_button.dart';
import 'knowledge_qa_history_day_page.dart';

import '../theme/pet_typography.dart';

/// 「问问毛球」历史会话列表页。
class KnowledgeQaHistoryPage extends ConsumerStatefulWidget {
  const KnowledgeQaHistoryPage({super.key});

  @override
  ConsumerState<KnowledgeQaHistoryPage> createState() =>
      _KnowledgeQaHistoryPageState();
}

class _KnowledgeQaHistoryPageState
    extends ConsumerState<KnowledgeQaHistoryPage> {
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(knowledgeQaSessionsProvider.notifier).load());
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(knowledgeQaMessagesProvider);
    final state = ref.watch(knowledgeQaSessionsProvider);
    // 2026-10-30 用户口径（逐字）：「历史问答页面的每一条左边的图标还不是当前的宠物
    // 头像」——列表行左侧原先是写死的爪印圆标，与会话页 / 当天记录页统一成
    // 「问答链路认的当前宠物」头像（网络头像优先，取不到回退物种剪影）。
    final pet = ref.watch(knowledgeQaSelectedPetProvider);
    final petAvatarAsset = pet == null
        ? null
        : pet.species == HomePetSpecies.cat
        ? PetAssets.homeCatGenericIdleStill
        : PetAssets.homeCorgiIdleAStill;
    // 2026-10-08（第二轮口径）：本页并入全 App 极光底（极光铺在 Scaffold 之下，
    // Scaffold 与 AppBar 透明；布局一行未动）。
    return PetAuroraScaffold(
      appBar: AppBar(
        toolbarHeight: PetSizes.pageHeaderHeight,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        // 统一返回按钮（与签到 / 剧本 / 任务中心等二级页同一枚），不再用
        // Material 默认的返回箭头图标。
        leadingWidth: profileBackLeadingWidth,
        leading: ProfileBackLeading(
          onPressed: () => Navigator.of(context).pop(),
          semanticLabel: messages.backLabel,
        ),
        // AppBar 在 Android 上默认左对齐标题；二级页顶栏统一居中。
        centerTitle: true,
        title: Text(
          messages.historyTitle,
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetTextSize.pageTitle,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: _buildBody(
          messages,
          state,
          petNetworkUrl: pet?.avatarUrl,
          petAvatarAsset: petAvatarAsset,
        ),
      ),
    );
  }

  Widget _buildBody(
    KnowledgeQaMessageCatalog messages,
    KnowledgeQaSessionsState state, {
    required String? petNetworkUrl,
    required String? petAvatarAsset,
  }) {
    if (state.loading && !state.loaded) {
      return const Center(
        child: CircularProgressIndicator(color: PetColors.coral),
      );
    }
    // 拉取失败与「确实没有记录」统一按空态展示（用户口径 2026-09-21）：
    // 历史列表的后端依赖故障（如 503）时，不给用户一个像出了错、还能重试的页面，
    // 直接显示毛小球 + 空文案；失败原因改由 Notifier 打调试日志，页面不再提示。
    if (state.sessions.isEmpty) {
      // 拉取失败与确实没有记录共用同一个空态（用户口径 2026-09-21）：
      // 不暴露错误与重试，失败原因只进日志。
      return MaoqiuOrbEmptyState(
        keyPrefix: 'knowledge-qa-history',
        message: messages.historyEmpty,
      );
    }
    // 用户口径（2026-10-12）：按**自然日**分组——每天一组（组头是日期），组内按时间
    // 列出当天的每个会话；点进去是**当天记录**（见 [_openDay]）。
    // 2026-11-23 用户口径：「点击历史问答进去后不能继续问，用户想要在历史问答继续问」
    // ——当天记录页底部恢复输入栏；点组头续当天最后一段、点某条会话续那一条，
    // 发送后直接 pop 回问答页（不再 push 第二页问答页，返回栈不会叠层）。
    final groups = groupSessionsByDay(state.sessions);
    final rows = <_HistoryRow>[];
    for (final group in groups) {
      rows.add(_DayHeaderRow(group));
      for (final session in group.sessions) {
        rows.add(_SessionRow(group, session));
      }
    }
    final now = DateTime.now();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final row = rows[index];
        return switch (row) {
          _DayHeaderRow(:final group) => _DayHeader(
            group: group,
            messages: messages,
            now: now,
            onTap: () => _openDay(group),
          ),
          _SessionRow(:final group, :final session) => _SessionTile(
            session: session,
            messages: messages,
            deleting: state.deletingIds.contains(session.sessionId),
            petNetworkUrl: petNetworkUrl,
            petAvatarAsset: petAvatarAsset,
            onTap: () => _openDay(group, targetSessionId: session.sessionId),
            onDelete: () => _confirmDelete(messages, session),
          ),
        };
      },
    );
  }

  /// 进入「当天记录」（底部输入栏可继续提问）。
  ///
  /// 2026-10-12 原口径是「只读、不能再提问」；2026-11-23 用户要求历史里能继续问，
  /// 本页因此改成：当天记录页底部挂输入栏，发送时把
  /// [KnowledgeQaHistoryContinuation]（续哪段会话 + 问题原文）pop 回来，这里继续往上
  /// pop 到养宠问答页，由那一页载入会话并发出问题——整条栈始终只有一页问答页。
  ///
  /// 「续哪一段」在打开当天记录页时就定下来：
  /// - 点日期组头 → 当天最后一段（[KnowledgeQaDayGroup.sessions] 按时间升序，取末尾）；
  /// - 点某条会话 → 用户点的那一条。
  Future<void> _openDay(
    KnowledgeQaDayGroup group, {
    String? targetSessionId,
  }) async {
    final target = targetSessionId ?? group.sessions.last.sessionId;
    final continuation = await Navigator.of(context)
        .push<KnowledgeQaHistoryContinuation>(
          MaterialPageRoute<KnowledgeQaHistoryContinuation>(
            builder: (_) => KnowledgeQaHistoryDayPage(
              day: group.day,
              sessions: group.sessions,
              targetSessionId: target,
            ),
          ),
        );
    if (!mounted) return;
    if (continuation != null) {
      Navigator.of(context).pop(continuation);
      return;
    }
    await ref.read(knowledgeQaSessionsProvider.notifier).load();
  }

  Future<void> _confirmDelete(
    KnowledgeQaMessageCatalog messages,
    KnowledgeQaSessionSummary session,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(messages.deleteTitle),
          content: Text(messages.deleteBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(messages.cancelLabel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(messages.deleteLabel),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    await ref
        .read(knowledgeQaSessionsProvider.notifier)
        .delete(session.sessionId);
  }
}

/// 历史页扁平化后的一行：日期组头，或组内某个会话。
sealed class _HistoryRow {
  const _HistoryRow(this.group);

  final KnowledgeQaDayGroup group;
}

final class _DayHeaderRow extends _HistoryRow {
  const _DayHeaderRow(super.group);
}

final class _SessionRow extends _HistoryRow {
  const _SessionRow(super.group, this.session);

  final KnowledgeQaSessionSummary session;
}

/// 日期组头：今天 / 昨天 / M月D日；整行可点，进「当天记录」（底部可继续提问）。
class _DayHeader extends StatelessWidget {
  const _DayHeader({
    required this.group,
    required this.messages,
    required this.now,
    required this.onTap,
  });

  final KnowledgeQaDayGroup group;
  final KnowledgeQaMessageCatalog messages;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 用户口径（2026-10-12）：组头**只留日期**，不再显示当天汇总的「N 条消息」。
    return GestureDetector(
      key: ValueKey<String>(
        'knowledge-qa-history-day-${group.day.toIso8601String()}',
      ),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
        child: Text(
          messages.historyDayTitle(group.day, now: now),
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetTextSize.body,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ),
    );
  }
}

/// 历史问答空态：毛小球形象 + 空数据文案（与问答页空态同一枚形象）。
class _SessionTile extends StatelessWidget {
  const _SessionTile({
    required this.session,
    required this.messages,
    required this.deleting,
    required this.petNetworkUrl,
    required this.petAvatarAsset,
    required this.onTap,
    required this.onDelete,
  });

  final KnowledgeQaSessionSummary session;
  final KnowledgeQaMessageCatalog messages;
  final bool deleting;

  /// 行左侧的当前宠物头像（与消息气泡同一枚组件、同一套回落）。
  final String? petNetworkUrl;
  final String? petAvatarAsset;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: deleting ? null : onTap,
        // 2026-10-27 用户口径：**白色卡片恢复**（上一轮误改到列表上，用户要的是
        // 问答页右上角那枚历史按钮去掉白底，不是这里）；行内几何回到原实现，
        // 只保留「删除按钮大一些」这一条：贴纸图标 20 → 26dp。
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          decoration: BoxDecoration(
            color: PetColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: PetColors.surfaceBorder),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A0F172A),
                offset: Offset(0, 4),
                blurRadius: 10,
              ),
            ],
          ),
          child: Row(
            children: [
              KnowledgeQaPetAvatar(
                networkUrl: petNetworkUrl,
                asset: petAvatarAsset,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.body,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${_formatTime(session.updatedAt)} · ${messages.messageCount(session.messageCount)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: PetColors.textTertiary,
                        fontSize: PetTextSize.micro,
                        height: PetTextHeight.title,
                      ),
                    ),
                  ],
                ),
              ),
              if (deleting)
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: PetColors.coral,
                    ),
                  ),
                )
              else
                IconButton(
                  tooltip: messages.deleteLabel,
                  onPressed: onDelete,
                  // 2026-10-27 用户口径：删除按钮换成需求方给的 3D 贴纸
                  //（垃圾桶 + 叉，`qa-history-delete-icon.png`），尺寸按用户反馈调档：
                  // 20 → 26 → 32 → **28dp**（32 被反馈「太大了」，取中间档；
                  // 触控区仍是 IconButton 的 48dp，语义 / 删除确认流程不变）。
                  icon: const PetStickerIcon(
                    PetAssets.knowledgeHistoryDeleteIcon,
                    size: 28,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatTime(DateTime value) {
    final local = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.month)}-${two(local.day)} ${two(local.hour)}:${two(local.minute)}';
  }
}
