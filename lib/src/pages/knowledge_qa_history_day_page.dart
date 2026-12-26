import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/knowledge_qa_providers.dart';
import '../home/home_models.dart';
import '../knowledge_qa/knowledge_qa_history_day_notifier.dart';
import '../knowledge_qa/knowledge_qa_messages.dart';
import '../knowledge_qa/knowledge_qa_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/knowledge_qa_widgets.dart';
import '../widgets/maoqiu_orb_empty_state.dart';
import '../widgets/pet_aurora_scaffold.dart';
import '../widgets/profile_back_button.dart';

import '../theme/pet_typography.dart';

/// 当天记录页底部输入栏上方那行「继续提问 · 会话标题」的样式。
///
/// 与问答页底部的免责声明同一档（caption / textSecondary，约 5.3:1），
/// 不抢记录正文的层级。
const TextStyle _continueHintStyle = TextStyle(
  color: PetColors.textSecondary,
  fontSize: PetTextSize.caption,
  height: PetTextHeight.title,
);

/// 「历史问答 · 当天记录」页：当天全部记录（合并展示）+ 底部输入栏可继续提问。
///
/// 用户口径（2026-10-12）：历史里点进去要的是「**那一天的全部记录**」——按自然日分组后，
/// 组内是当天各个会话按时间合并的消息。
///
/// 2026-11-23 用户口径（本轮）：「点击历史问答进去后不能继续问，用户想要在历史问答
/// 继续问」——本页底部重新挂上输入栏，但**发送不在本页发起请求**：
/// - 「续哪一段会话」在打开本页时就已确定（点日期组头 → 当天最后一段；点某条会话 →
///   那一条），输入栏上方那行提示会写明会话标题；
/// - 点发送时把 [KnowledgeQaHistoryContinuation]（会话 id + 问题原文）作为路由结果 pop，
///   历史页收到后继续往上 pop，最终回到原来那页「养宠问答」页，由它载入会话并发问。
///   这样既能续问，又不会再出现 2026-10-12 反馈的「历史里点一条叠一层问答页」的栈叠层。
///
/// 消息气泡仍复用 [KnowledgeQaChatMessage]（问答页 / 历史页同一份渲染，AGENTS §56/§58）。
class KnowledgeQaHistoryDayPage extends ConsumerStatefulWidget {
  const KnowledgeQaHistoryDayPage({
    required this.day,
    required this.sessions,
    this.targetSessionId,
    super.key,
  });

  /// 当天零点（本地时间）。
  final DateTime day;

  /// 当天的会话摘要（按时间升序，由历史页的分组结果给出）。
  final List<KnowledgeQaSessionSummary> sessions;

  /// 本页输入栏要接续的会话 id。
  ///
  /// 为空时回落当天最后一段（[sessions] 末尾，兼容既有直接构造本页的调用）；
  /// 历史页正常进入时一定会显式传入——点组头是当天最后一段，点某条会话是那一条。
  final String? targetSessionId;

  @override
  ConsumerState<KnowledgeQaHistoryDayPage> createState() =>
      _KnowledgeQaHistoryDayPageState();
}

class _KnowledgeQaHistoryDayPageState
    extends ConsumerState<KnowledgeQaHistoryDayPage> {
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(knowledgeQaHistoryDayProvider.notifier).load(widget.sessions),
      );
    });
  }

  /// 本次续问的目标会话；当天没有任何会话（理论上不会出现）时返回 null。
  KnowledgeQaSessionSummary? get _targetSession {
    final sessions = widget.sessions;
    if (sessions.isEmpty) return null;
    final targetId = widget.targetSessionId;
    if (targetId != null) {
      for (final session in sessions) {
        if (session.sessionId == targetId) return session;
      }
    }
    return sessions.last;
  }

  /// 从这里继续提问：把「续哪段会话 + 问题原文」交给调用方逐层 pop 回问答页。
  void _continue(String question) {
    final target = _targetSession;
    if (target == null) return;
    Navigator.of(context).pop(
      KnowledgeQaHistoryContinuation(
        sessionId: target.sessionId,
        question: question,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(knowledgeQaMessagesProvider);
    final state = ref.watch(knowledgeQaHistoryDayProvider);
    // 2026-10-27 用户口径：「怎么历史问答里面的每一条的头像不是宠物头像呀」——
    // 历史页与问答页共用 [KnowledgeQaChatMessage]，头像也要一起换成当前宠物。
    //
    // 2026-10-30 用户口径：「怎么现在是宠物的爪印图标」——原来直接读首页快照
    // （`snapshot?.pet`），从「我的 → 历史问答」这类入口进来时首页快照还没装配，
    // pet 为 null，头像就落回了爪印圆标。改用问答链路认的「当前宠物」
    // [knowledgeQaSelectedPetProvider]：首页选中优先，快照为空时回落到第一只自有宠物，
    // 与问答主页同一口径。
    final pet = ref.watch(knowledgeQaSelectedPetProvider);
    final petAvatarAsset = pet == null
        ? null
        : pet.species == HomePetSpecies.cat
        ? PetAssets.homeCatGenericIdleStill
        : PetAssets.homeCorgiIdleAStill;
    // 与问答页同一套键盘避让口径：页面不随键盘重排，只有底部输入栏上浮。
    final keyboard = knowledgeQaKeyboardLayoutOf(context);
    final target = _targetSession;
    return PetAuroraScaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        toolbarHeight: PetSizes.pageHeaderHeight,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leadingWidth: profileBackLeadingWidth,
        leading: ProfileBackLeading(
          onPressed: () => Navigator.of(context).pop(),
          semanticLabel: messages.backLabel,
        ),
        centerTitle: true,
        title: Text(
          messages.historyDayTitle(widget.day),
          key: const ValueKey('knowledge-qa-history-day-title'),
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
        // 底部安全区按 viewPadding 自己固定：键盘开合时这一条不变，记录区不动，
        // 只有输入栏按键盘高度平移（与养宠问答页一致，见 [knowledgeQaKeyboardLayoutOf]）。
        bottom: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: keyboard.viewPaddingBottom),
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => FocusScope.of(context).unfocus(),
            child: Column(
              children: [
                Expanded(
                  child: _buildBody(
                    messages,
                    state,
                    keyboardLift: keyboard.lift,
                    petNetworkUrl: pet?.avatarUrl,
                    petAvatarAsset: petAvatarAsset,
                  ),
                ),
                if (target != null)
                  Transform.translate(
                    offset: Offset(0, -keyboard.lift),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // 当天记录是当天多段会话的合并流，必须写明这次续的是哪一段。
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            PetSizes.pageGutter,
                            PetSpacing.s2,
                            PetSizes.pageGutter,
                            0,
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              messages.historyContinueHint(target.title),
                              key: const ValueKey(
                                'knowledge-qa-history-continue-hint',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _continueHintStyle,
                            ),
                          ),
                        ),
                        KnowledgeQaInputBar(
                          key: const ValueKey(
                            'knowledge-qa-history-continue-bar',
                          ),
                          messages: messages,
                          // 发送后本页就 pop 回问答页，回答在那边流式生成：
                          // 本页不存在「生成中」状态，停止按钮永远不会出现。
                          isStreaming: false,
                          onSend: _continue,
                          onStop: () {},
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    KnowledgeQaMessageCatalog messages,
    KnowledgeQaHistoryDayState state, {
    required double keyboardLift,
    required String? petNetworkUrl,
    required String? petAvatarAsset,
  }) {
    if (state.loading && !state.loaded) {
      return const Center(
        child: CircularProgressIndicator(color: PetColors.coral),
      );
    }
    // 与历史列表同一口径（用户口径 2026-09-21）：取不到记录时按空态展示，
    // 不给一个像出了错、还能重试的页面；失败原因只进 Notifier 的调试日志。
    if (state.messages.isEmpty) {
      return MaoqiuOrbEmptyState(
        keyPrefix: 'knowledge-qa-history-day',
        message: messages.historyEmpty,
      );
    }
    return ListView.builder(
      key: const ValueKey('knowledge-qa-history-day-list'),
      // 键盘弹起时输入栏浮到记录区之上，这里补出同高的底部内边距，
      // 让最后一条记录停在浮起的输入栏之上（列表本身不重排）。
      padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + keyboardLift),
      itemCount: state.messages.length,
      itemBuilder: (context, index) {
        final message = state.messages[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: KnowledgeQaChatMessage(
            message: message,
            messages: messages,
            petNetworkUrl: petNetworkUrl,
            petAvatarAsset: petAvatarAsset,
          ),
        );
      },
    );
  }
}
