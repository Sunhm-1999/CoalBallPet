import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_page_view.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/knowledge_qa_providers.dart';
import '../home/home_models.dart';
import '../knowledge_qa/knowledge_qa_messages.dart';
import '../knowledge_qa/knowledge_qa_controller_notifier.dart';
import '../knowledge_qa/knowledge_qa_history_day_notifier.dart';
import '../knowledge_qa/knowledge_qa_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_toast.dart';
import '../widgets/knowledge_qa_widgets.dart';
import '../widgets/pet_aurora_scaffold.dart';
import '../widgets/pet_glass_icon_button.dart';
import '../widgets/pet_sticker_icon.dart';
import '../widgets/profile_back_button.dart';
import 'knowledge_qa_history_page.dart';

import '../theme/pet_typography.dart';

/// 输入栏上方那一行说明（计费提示 · 免责声明）的统一文字样式。
///
/// 2026-10-12：原来是两行细字（10dp 计费提示 + 9dp 免责声明），合成一行后统一到
/// [PetType.caption]（12）与 [PetColors.textSecondary]。免责声明原用
/// [PetColors.textTertiary]，它压在画布上只有约 3.1:1、不达 WCAG AA 的 4.5:1；
/// 次文字约 5.3:1。
const TextStyle _footerStyle = TextStyle(
  color: PetColors.textSecondary,
  fontSize: PetTextSize.caption,
  height: PetTextHeight.title,
);

/// 「问问毛球」问答页。
///
/// [sessionId] 非空时加载历史会话；[initialQuestion] 非空时**只预填到输入框**
/// 供用户编辑/确认，不自动发送——是否提问由用户自己决定（首页问问卡把问题
/// 带过来时走这条路径）。
class KnowledgeQaPage extends ConsumerStatefulWidget {
  const KnowledgeQaPage({this.sessionId, this.initialQuestion, super.key});

  final String? sessionId;
  final String? initialQuestion;

  @override
  ConsumerState<KnowledgeQaPage> createState() => _KnowledgeQaPageState();
}

class _KnowledgeQaPageState extends ConsumerState<KnowledgeQaPage> {
  bool _initialized = false;
  String? _handledSensitiveNotice;
  bool _handledSensitiveFailure = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_init());
    });
  }

  Future<void> _init() async {
    final notifier = ref.read(knowledgeQaControllerProvider.notifier);
    await notifier.init(sessionId: widget.sessionId);
    // 注意：initialQuestion 只作为输入框的预填内容（见 KnowledgeQaInputBar
    // 的 initialText），这里不再自动提问。
  }

  void _showSensitiveNotice(
    KnowledgeQaMessageCatalog messages,
    String? notice,
  ) {
    if (notice == null || _handledSensitiveNotice == notice) return;
    _handledSensitiveNotice = notice;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showFurballToast(
        context,
        message: messages.sensitiveBlockedHint,
        duration: const Duration(seconds: 2),
      );
      ref.read(knowledgeQaControllerProvider.notifier).clearSensitiveNotice();
    });
  }

  void _handleSensitiveFailure(
    KnowledgeQaMessageCatalog messages,
    KnowledgeQaFailure? failure,
  ) {
    if (failure?.kind != KnowledgeQaFailureKind.sensitiveContent ||
        _handledSensitiveFailure) {
      return;
    }
    _handledSensitiveFailure = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showFurballToast(
        context,
        message: messages.sensitiveBlockedHint,
        duration: const Duration(seconds: 2),
      );
      ref.read(knowledgeQaControllerProvider.notifier).clearFailure();
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(knowledgeQaMessagesProvider);
    // 批 2（重建域收窄）：不再 watch 整个问答状态。SSE 每到一个 token 都会写一次
    // `state`（`streamingText` 追加），整对象 watch 会让这个 370 行页面
    //（Scaffold/AppBar/输入栏/免责声明/气泡列表）按 token 频率（10~50Hz）重建。
    // 这里只按页面外壳真正消费的字段 select；流式正文由列表内的
    // `_KnowledgeQaStreamingBubble` 单独订阅，逐 token 只重建那一个气泡。
    // 从历史载入某段会话期间先显示居中转圈：此刻 messages 还是空的，
    // 不拦一下会先闪一帧「想聊点什么」空态（2026-11-23 历史恢复可继续提问）。
    final loading = ref.watch(
      knowledgeQaControllerProvider.select(
        (state) => state.phase == KnowledgeQaPhase.loading,
      ),
    );
    final hasMessages = ref.watch(
      knowledgeQaControllerProvider.select(
        (state) => state.messages.isNotEmpty,
      ),
    );
    final streaming = ref.watch(
      knowledgeQaControllerProvider.select((state) => state.isStreaming),
    );
    final failure = ref.watch(
      knowledgeQaControllerProvider.select((state) => state.failure),
    );
    final canRetry = ref.watch(
      knowledgeQaControllerProvider.select(
        (state) => state.lastPendingContent != null,
      ),
    );
    final followUpQuestions = ref.watch(
      knowledgeQaControllerProvider.select((state) => state.followUpQuestions),
    );
    // 敏感问题一次性提示：订阅该字段只为在它变化时触发下面的 toast 副作用
    //（`_showSensitiveNotice` 内部仍是一次性去重 + 展示后清空）。
    final sensitiveNotice = ref.watch(
      knowledgeQaControllerProvider.select((state) => state.sensitiveNotice),
    );
    final guidedQuestions = ref.watch(knowledgeQaGuidedQuestionsProvider);
    _showSensitiveNotice(messages, sensitiveNotice);
    _handleSensitiveFailure(messages, failure);

    // 键盘只「把键盘自己拉起来」，本页不跟着重排（用户口径 2026-09-23）。为此：
    // ① `resizeToAvoidBottomInset: false`：Scaffold 不再按键盘收窄 body，空态 /
    //    消息区 / 提示两行在键盘开合时都待在原坐标；
    // ② 底部安全区改用 `viewPadding`（键盘弹起时 `MediaQuery.padding.bottom` 会被
    //    键盘抵消成 0，交给 `SafeArea` 会让整页内容下沉一个手势条的高度）；
    // ③ 只有输入栏按键盘高度平移上去浮在键盘上沿，消息区另加同高的底部内边距，
    //    让最新内容停在浮起的输入栏之上（列表本身不重排，只是内容着地点上移）。
    // 订阅 viewInsets/viewPadding 只在键盘开合时重建，属用户操作级频率，
    // 与 §19 的逐 token 收窄无关。
    // 键盘避让口径与历史当天记录页共用一份实现（AGENTS §57/§58）：
    // 页面不随键盘重排，只有输入栏按键盘高度上浮，列表另加同高底部内边距。
    final keyboard = knowledgeQaKeyboardLayoutOf(context);
    final viewPaddingBottom = keyboard.viewPaddingBottom;
    final keyboardLift = keyboard.lift;
    // 空态要冻结（见上），所以键盘弹起时仍为贴底那几块占位；开始对话后它们
    // 只是被键盘盖住，让出高度反而让最新消息更贴近输入栏。
    final keepBottomBlock =
        !keyboard.keyboardOpen || (!hasMessages && !streaming);
    // 「减少动效」下本轮新增的动画一律退化成零时长（AGENTS §23）。
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    // 2026-10-08（第二轮口径）：本页并入全 App 极光底——骨架把极光铺在整个
    // Scaffold 之下，Scaffold 与 AppBar 的底色改成透明（布局一行未动）。
    return AnalyticsPageView(
      pageId: AnalyticsPageId.qaChat,
      flowId: AnalyticsFlowId.qaChat,
      entry: 'push',
      child: PetAuroraScaffold(
        // 见上：页面不因键盘重排，抬升只发生在输入栏自己身上。
        resizeToAvoidBottomInset: false,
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
          centerTitle: true,
          title: Text(
            messages.pageTitle,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.pageTitle,
              height: PetTextHeight.title,
              // 2026-10-12：字重由 w800 收到 w600（iOS 导航栏标题是 semibold，粗体只留给
              // 大标题）。原来它与正文里 20dp/w800 的「想聊点什么？」同为超粗黑体，两个
              // 都在喊，首屏没有唯一焦点。
              fontWeight: PetTextWeight.medium,
            ),
          ),
          actions: [
            // 2026-10-12：右侧这枚「历史记录」原本是**裸图标**（无容器、无落影、22dp
            // 灰图标），与同一行左侧那枚 42dp 玻璃返回键读成两种语言——顶栏左右不对称
            // 是截图里最扎眼的拼装感。改成与返回键**同族同尺寸**的玻璃工具钮，
            // 材质与几何由 `PetGlassIconButton` 单点给出，右缘留白与左侧对称
            //（`profileBackLeadingWidth` = 20 + 44）。
            Padding(
              padding: const EdgeInsets.only(right: PetSizes.pageGutter),
              child: PetGlassIconButton(
                key: const ValueKey('knowledge_qa_history_button'),
                onPressed: _openHistory,
                semanticLabel: messages.historyEntryLabel,
                tooltip: messages.historyEntryLabel,
                // 2026-10-27 用户口径（改到这一枚）：「不要白色卡片背景，按钮大一些」——
                // 去掉那层 42dp 白色面片与描边（`plate: false`），贴纸图标本身按用户后续
                // 反馈调档：20 → 30 → 40 → **34dp**（40 被反馈「太大了」，取中间档；
                // `contentSize` 一起给，否则图标会被内容盒裁住）；触控区仍是 44dp，
                // 语义 / 提示 / 点击行为都不动。
                plate: false,
                // 2026-10-28 用户口径：「太大了」——图上换成了满幅的蓝色回看圆盘，
                // 38dp 顶到按钮上沿太抢眼，收到 **32dp**（触控区仍 44dp）。
                contentSize: 32,
                child: const PetStickerIcon(
                  // 2026-10-28 用户口径：这枚「历史问答」图标换成蓝色回看时钟贴纸
                  // （`qa-history-icon.png`）。
                  PetAssets.knowledgeHistoryIcon,
                  size: 32,
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          // 底部安全区按 viewPadding 自己固定（见上 ②）：键盘开合时这一条不变，
          // 页面内容因此一个像素都不动；左右两侧（横屏刘海）仍交给 SafeArea。
          bottom: false,
          child: Padding(
            padding: EdgeInsets.only(bottom: viewPaddingBottom),
            // 点击输入框以外的内容（消息区/空态/免责声明等）时收起键盘，
            // 输入条随之落回屏幕底部；输入框与追问 chips 的内部点击由内层手势处理，不受影响。
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => FocusScope.of(context).unfocus(),
              child: Column(
                children: [
                  Expanded(
                    // 空态 ↔ 对话的一次**页内**状态切换：原来是一个三元表达式硬切，
                    // 选中第一条问题（或第一条回答到达）时整块闪一下。这里只做 220ms
                    // 淡入淡出，用 `StackFit.expand` 保持「Expanded 给的是紧约束」这条
                    // 既有契约（空态的 LayoutBuilder 仍拿到整块可用高度）。
                    // 注意：这不是整页 / Tab 转场（AGENTS §34 的约束不涉及页内状态切换）。
                    child: AnimatedSwitcher(
                      duration: reduceMotion ? Duration.zero : PetMotion.normal,
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      layoutBuilder: (currentChild, previousChildren) => Stack(
                        fit: StackFit.expand,
                        alignment: Alignment.center,
                        children: [...previousChildren, ?currentChild],
                      ),
                      // 从历史载入会话期间先转圈：此阶段 messages 还是空的，不拦一下
                      // 会先闪一帧「想聊点什么」空态（2026-11-23 历史恢复可继续提问）。
                      child: loading
                          ? const Center(
                              key: ValueKey('knowledge_qa_session_loading'),
                              child: CircularProgressIndicator(
                                color: PetColors.coral,
                              ),
                            )
                          : !hasMessages && !streaming
                          ? KnowledgeQaEmptyState(
                              key: const ValueKey('knowledge_qa_empty_state'),
                              messages: messages,
                              questions: guidedQuestions.visibleQuestions,
                              questionsLoading: guidedQuestions.loading,
                              questionsFailure: guidedQuestions.failure,
                              questionsExhausted: guidedQuestions.exhausted,
                              keyboardOpen: keyboardLift > 0,
                              onQuestionTap: (question) => unawaited(
                                ref
                                    .read(
                                      knowledgeQaControllerProvider.notifier,
                                    )
                                    .ask(question),
                              ),
                              onQuestionsNext: () => unawaited(
                                ref
                                    .read(
                                      knowledgeQaGuidedQuestionsProvider
                                          .notifier,
                                    )
                                    .loadNext(),
                              ),
                              onQuestionsPrevious: () => ref
                                  .read(
                                    knowledgeQaGuidedQuestionsProvider.notifier,
                                  )
                                  .previous(),
                              onQuestionsRetry: () => unawaited(
                                ref
                                    .read(
                                      knowledgeQaGuidedQuestionsProvider
                                          .notifier,
                                    )
                                    .loadNext(),
                              ),
                            )
                          : _MessageList(
                              key: const ValueKey('knowledge_qa_message_list'),
                              messages: messages,
                              keyboardLift: keyboardLift,
                            ),
                    ),
                  ),
                  // 键盘弹起时，贴底这几块（错误条 / 追问 chips / 计费提示 / 免责声明）
                  // 全都压在键盘底下——它们离屏幕底边不足一指高，键盘至少盖住三指。
                  // 空态里内容整体居中，必须继续为它们占位，否则空态会整块下移；
                  // 一旦开始对话就让出这段高度给消息列表：列表配上等高的底部内边距，
                  // 把最新内容停在浮起的输入栏正上方，而不是在输入栏上方空出一条。
                  // config 未加载（失败/未就绪）时计费提示不展示，避免渲染错误的默认值。
                  if (keepBottomBlock) ...[
                    if (failure != null)
                      KnowledgeQaErrorBanner(
                        message: messages.presentFailure(failure),
                        retryLabel: messages.retryLabel,
                        canRetry: canRetry,
                        onRetry: () => unawaited(
                          ref
                              .read(knowledgeQaControllerProvider.notifier)
                              .retry(),
                        ),
                      ),
                    // 追问 chips 由「回答结束」瞬间挂出来 / 收纳（原来是一个 if 直接
                    // 增删整块），这里让高度与淡出都走 220ms，底部那几块不再跳一下。
                    AnimatedSize(
                      duration: reduceMotion ? Duration.zero : PetMotion.normal,
                      curve: Curves.easeOut,
                      alignment: Alignment.topCenter,
                      child: followUpQuestions.isNotEmpty && !streaming
                          ? Padding(
                              padding: const EdgeInsets.fromLTRB(
                                PetSpacing.s4,
                                PetSpacing.s2,
                                PetSpacing.s4,
                                0,
                              ),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: KnowledgeQaFollowUpChips(
                                  questions: followUpQuestions,
                                  onTap: (question) => unawaited(
                                    ref
                                        .read(
                                          knowledgeQaControllerProvider
                                              .notifier,
                                        )
                                        .ask(question),
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    // 底部说明：2026-11-17 起**只保留免责声明**（用户口径：剩余免费
                    // 次数 / 免费次数已用完不再展示，连同之间那个分隔符一起去掉）。
                    // 颜色保持 textSecondary（约 5.3:1）；窄屏 / 大字靠 `Text` 自己折行，
                    // 不会截断（AGENTS §30）。
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        PetSizes.pageGutter,
                        PetSpacing.s2,
                        PetSizes.pageGutter,
                        PetSpacing.s2,
                      ),
                      child: Text(
                        messages.disclaimer,
                        textAlign: TextAlign.center,
                        style: _footerStyle,
                      ),
                    ),
                  ],
                  // 输入栏是唯一跟着键盘走的东西：按键盘高度平移上去，浮在键盘上沿；
                  // Transform 不参与布局，页面其余部分（含它自己原来的槽位）都不动。
                  Transform.translate(
                    offset: Offset(0, -keyboardLift),
                    // 载入历史会话期间输入栏不接受点击：此时会话详情还没回来，
                    // 发出去的问题会落在半载入的状态上（见 `_continueInHistory`）。
                    child: IgnorePointer(
                      ignoring: loading,
                      child: KnowledgeQaInputBar(
                        messages: messages,
                        initialText: widget.initialQuestion,
                        isStreaming: streaming,
                        onSend: (content) => unawaited(
                          ref
                              .read(knowledgeQaControllerProvider.notifier)
                              .ask(content),
                        ),
                        onStop: () => ref
                            .read(knowledgeQaControllerProvider.notifier)
                            .stopStreaming(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 打开历史；从历史里选了某段会话并在当天记录页写了问题时会带着
  /// [KnowledgeQaHistoryContinuation] 回来，交给 [_continueInHistory] 在本页续问。
  ///
  /// 2026-11-23：历史页在用户点发送时连同当天记录页一起 pop 掉，所以这里拿到的
  /// 结果相当于「历史里挑中的会话 + 待问的问题」，返回栈始终只有这一页问答页。
  Future<void> _openHistory() async {
    final continuation = await Navigator.of(context)
        .push<KnowledgeQaHistoryContinuation>(
          MaterialPageRoute<KnowledgeQaHistoryContinuation>(
            builder: (_) => const KnowledgeQaHistoryPage(),
          ),
        );
    if (!mounted || continuation == null) return;
    unawaited(_continueInHistory(continuation));
  }

  /// 续问历史会话：先载入会话详情，再把用户在当天记录页写下的问题发出去。
  ///
  /// 载入失败（会话已删 / 网络故障）时不发问题：否则会拿着空上下文提问，
  /// 用户看到的是「续上了但历史不见了」的半截状态。失败仍由页面底部失败横幅展示。
  Future<void> _continueInHistory(
    KnowledgeQaHistoryContinuation continuation,
  ) async {
    final notifier = ref.read(knowledgeQaControllerProvider.notifier);
    await notifier.init(sessionId: continuation.sessionId);
    if (!mounted) return;
    final state = ref.read(knowledgeQaControllerProvider);
    if (state.failure != null || state.sessionId != continuation.sessionId) {
      return;
    }
    await notifier.ask(continuation.question);
  }
}

class _MessageList extends ConsumerWidget {
  const _MessageList({
    required this.messages,
    required this.keyboardLift,
    super.key,
  });

  final KnowledgeQaMessageCatalog messages;

  /// 键盘弹起时输入栏浮起的高度：作为列表额外的底部内边距，让最新一条消息
  /// 停在浮起的输入栏之上。列表本身不重排（页面不因键盘重排），只是内容的
  /// 着地点上移，否则正在流式输出的回答会被键盘挡住。
  final double keyboardLift;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // SSE 流式输出逐 token 更新状态：直接按 reverse index 惰性构建气泡，
    // 不再把全部历史气泡 + 流式尾巴整体组装成 items 列表再交给 builder，
    // 避免每次 token 到达都全量构造一遍所有历史消息。
    // 订阅也按字段收窄：逐 token 只重建下面那个流式气泡（`streamingText` 变化
    // 不改变 messages/isStreaming/answerCharges，本列表与历史气泡都不重建）。
    final history = ref.watch(
      knowledgeQaControllerProvider.select((state) => state.messages),
    );
    final streaming = ref.watch(
      knowledgeQaControllerProvider.select((state) => state.isStreaming),
    );
    // AI 气泡左侧的头像用**入口选中的那只宠物**（2026-10-27 用户口径）。
    //
    // 2026-10-30：改用 [knowledgeQaSelectedPetProvider]（首页选中优先、快照为空时
    // 回落第一只自有宠物）——直接读 `snapshot?.pet` 在冷启动 / 历史入口时会拿到
    // null，头像就退化成爪印圆标（用户口径：「现在是宠物的爪印图标」）。
    final pet = ref.watch(knowledgeQaSelectedPetProvider);
    final petAvatarAsset = pet == null
        ? null
        : pet.species == HomePetSpecies.cat
        ? PetAssets.homeCatGenericIdleStill
        : PetAssets.homeCorgiIdleAStill;
    final messagesCount = history.length;
    final itemCount = messagesCount + (streaming ? 1 : 0);
    return ListView.builder(
      reverse: true,
      padding: EdgeInsets.fromLTRB(16, 16, 16, 8 + keyboardLift),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        final fromBottom = itemCount - 1 - index;
        if (fromBottom == messagesCount && streaming) {
          return _KnowledgeQaStreamingBubble(
            messages: messages,
            petNetworkUrl: pet?.avatarUrl,
            petAvatarAsset: petAvatarAsset,
          );
        }
        final message = history[fromBottom];
        return KnowledgeQaChatMessage(
          message: message,
          messages: messages,
          petNetworkUrl: pet?.avatarUrl,
          petAvatarAsset: petAvatarAsset,
        );
      },
    );
  }
}

/// 流式回答气泡：只订阅 [KnowledgeQaState.streamingText] 一个字段。
///
/// SSE 每到一个 token 只重建这一个气泡，页面外壳、输入栏与历史气泡都不受影响；
/// 气泡内容与 `createdAt` 取值逻辑与改造前逐字一致。
class _KnowledgeQaStreamingBubble extends ConsumerWidget {
  const _KnowledgeQaStreamingBubble({
    required this.messages,
    this.petNetworkUrl,
    this.petAvatarAsset,
  });

  final KnowledgeQaMessageCatalog messages;

  /// 与历史气泡同一枚宠物头像（流式尾巴也要跟着换，不能只换历史那条）。
  final String? petNetworkUrl;
  final String? petAvatarAsset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streamingText = ref.watch(
      knowledgeQaControllerProvider.select((state) => state.streamingText),
    );
    return KnowledgeQaChatMessage(
      message: KnowledgeQaMessage(
        messageId: 'streaming',
        role: KnowledgeQaMessageRole.assistant,
        content: streamingText.isEmpty ? ' ' : streamingText,
        createdAt: DateTime.now(),
      ),
      messages: messages,
      petNetworkUrl: petNetworkUrl,
      petAvatarAsset: petAvatarAsset,
    );
  }
}
