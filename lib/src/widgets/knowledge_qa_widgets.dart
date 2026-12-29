import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../knowledge_qa/knowledge_qa_messages.dart';
import '../knowledge_qa/knowledge_qa_models.dart';
import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'knowledge_qa_mascot.dart';
import 'pet_avatar_frame.dart';
import 'pet_avatar_image.dart';
import 'pet_accent_capsule.dart';
import 'pet_sticker_icon.dart';
import 'pet_action_button.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

/// 问答页空态：引导问题 + 免费额度说明（免责声明统一放在输入栏上方，避免重复）。
class KnowledgeQaEmptyState extends StatelessWidget {
  const KnowledgeQaEmptyState({
    required this.messages,
    required this.questions,
    required this.onQuestionTap,
    required this.onQuestionsNext,
    required this.onQuestionsPrevious,
    required this.onQuestionsRetry,
    this.questionsLoading = false,
    this.questionsFailure,
    this.questionsExhausted = false,
    this.keyboardOpen = false,
    super.key,
  });

  final KnowledgeQaMessageCatalog messages;
  final List<KnowledgeQaGuidedQuestion> questions;
  final ValueChanged<String> onQuestionTap;

  /// 引导问题是否正在拉取下一批。
  final bool questionsLoading;

  /// 拉取下一批失败时的原因。
  final KnowledgeQaFailure? questionsFailure;

  /// 是否已经没有可换的新一批问题。
  final bool questionsExhausted;

  /// 向上滑动（或点「换一批」）时触发：拉取下一批热度更高的问题。
  final VoidCallback onQuestionsNext;

  /// 向下滑动时触发：回看上一批。
  final VoidCallback onQuestionsPrevious;

  /// 拉取失败后重试。
  final VoidCallback onQuestionsRetry;

  /// 键盘是否弹起。键盘弹起时输入栏会浮到「大家都在问」这块引导问题上面（页面本身
  /// 不重排，见 `KnowledgeQaPage`），所以这时不再绘制引导问题胶囊——但仍占住原位置，
  /// 上方内容一个像素都不动，键盘收起即恢复（用户口径 2026-09-23）。
  final bool keyboardOpen;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    // 空态内容在可用高度内垂直居中：内容少时居中，多时可滚动（避免顶对齐 + 底部悬空）。
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                PetSizes.pageGutter,
                PetSpacing.s6,
                PetSizes.pageGutter,
                PetSpacing.s6,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: KnowledgeQaMascot(size: 84)),
                  const SizedBox(height: PetSpacing.s4),
                  Text(
                    messages.emptyTitle,
                    textAlign: TextAlign.center,
                    // 2026-10-12：主标题由 20 提到 [PetType.page]（24）、字重由 w800 收到
                    // w700，顶栏标题同时由 w800 收到 w600——两级不再互相抢焦点。
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.page,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                  const SizedBox(height: PetSpacing.s2),
                  Text(
                    messages.emptySubtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.body,
                      height: PetTextHeight.title,
                    ),
                  ),
                  const SizedBox(height: PetSpacing.s8),
                  Visibility(
                    visible: !keyboardOpen,
                    // 只隐藏绘制，不收回占位：空态整体仍垂直居中在原处，
                    // 键盘开合不会让标题 / AI 形象上下跳。
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: AnimatedOpacity(
                      // 隐藏那一下仍由 `Visibility` 立即生效（既有手感与几何断言都不变）；
                      // 这里只补「键盘收起后淡回来」——隐藏期间 `AnimatedOpacity` 自己把
                      // 目标值走到 0，重新可见时是淡入而不是硬切。
                      opacity: keyboardOpen ? 0 : 1,
                      duration: reduceMotion ? Duration.zero : PetMotion.normal,
                      curve: Curves.easeOut,
                      child: IgnorePointer(
                        ignoring: keyboardOpen,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 2026-11-25 用户口径（逐字）：「养宠问答页面的大家都在问
                            // 应该是一个那种标题文案，左边是这个符号」——段头从一行
                            // 淡灰小字升级成「图标 + 标题」的区块标题：左侧 28dp 的
                            // 3D 问号气泡贴纸，标题用正文墨色 + heavy（与「严选合作
                            // 学校」「正在学习的课」同一套段头语言）。
                            Semantics(
                              header: true,
                              child: Row(
                                children: <Widget>[
                                  const PetStickerIcon(
                                    PetAssets.qaHotQuestionsIcon,
                                    size: 28,
                                  ),
                                  const SizedBox(width: PetSpacing.s2),
                                  Expanded(
                                    child: Text(
                                      messages.hotPrefix,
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
                            ),
                            const SizedBox(height: PetSpacing.s2),
                            _GuidedQuestionPager(
                              messages: messages,
                              questions: questions,
                              loading: questionsLoading,
                              failure: questionsFailure,
                              exhausted: questionsExhausted,
                              onQuestionTap: onQuestionTap,
                              onNext: onQuestionsNext,
                              onPrevious: onQuestionsPrevious,
                              onRetry: onQuestionsRetry,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 「大家都在问」底部的提示 / 重试文案样式。
const TextStyle _guidedQuestionsFooterStyle = TextStyle(
  color: PetColors.textSecondary,
  fontSize: PetTextSize.caption,
  height: PetTextHeight.title,
);

/// 空态的「大家都在问」滚动区：首屏最多 5 条，向上滑取下一批、向下滑回上一批。
///
/// 卡片本身不放进独立的固定高度滚动容器，避免窄屏 / 大字时行高变化被裁切；
/// 在卡片区域纵向滑动优先用于翻批次，问题行的点击仍然正常响应。
class _GuidedQuestionPager extends StatefulWidget {
  const _GuidedQuestionPager({
    required this.messages,
    required this.questions,
    required this.loading,
    required this.failure,
    required this.exhausted,
    required this.onQuestionTap,
    required this.onNext,
    required this.onPrevious,
    required this.onRetry,
  });

  final KnowledgeQaMessageCatalog messages;
  final List<KnowledgeQaGuidedQuestion> questions;
  final bool loading;
  final KnowledgeQaFailure? failure;
  final bool exhausted;
  final ValueChanged<String> onQuestionTap;
  final VoidCallback onNext;
  final VoidCallback onPrevious;
  final VoidCallback onRetry;

  @override
  State<_GuidedQuestionPager> createState() => _GuidedQuestionPagerState();
}

class _GuidedQuestionPagerState extends State<_GuidedQuestionPager> {
  static const double _swipeDistanceThreshold = 24;
  static const double _swipeVelocityThreshold = 240;

  double _dragDistance = 0;

  /// 1 表示切换方向是「下一批（从下往上）」，-1 表示「上一批（从上往下）」。
  int _direction = 1;

  void _handleDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final distance = _dragDistance;
    _dragDistance = 0;
    final wantsNext =
        distance <= -_swipeDistanceThreshold ||
        velocity <= -_swipeVelocityThreshold;
    final wantsPrevious =
        distance >= _swipeDistanceThreshold ||
        velocity >= _swipeVelocityThreshold;
    if (wantsNext) {
      _direction = 1;
      widget.onNext();
    } else if (wantsPrevious) {
      _direction = -1;
      widget.onPrevious();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.questions.isEmpty) return const SizedBox.shrink();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final batchKey = ValueKey<String>(
      'knowledge_qa_guided_batch_${widget.questions.map((q) => q.id).join('|')}',
    );
    final switchDuration = reduceMotion ? Duration.zero : PetMotion.normal;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onVerticalDragStart: (_) => _dragDistance = 0,
          onVerticalDragUpdate: (details) {
            _dragDistance += details.primaryDelta ?? 0;
          },
          onVerticalDragEnd: _handleDragEnd,
          onVerticalDragCancel: () => _dragDistance = 0,
          child: AnimatedSize(
            duration: switchDuration,
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: switchDuration,
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (child, animation) {
                final offset = Tween<Offset>(
                  begin: Offset(0, 0.08 * _direction),
                  end: Offset.zero,
                ).animate(animation);
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(position: offset, child: child),
                );
              },
              layoutBuilder: (currentChild, previousChildren) => Stack(
                alignment: Alignment.topCenter,
                children: <Widget>[...previousChildren, ?currentChild],
              ),
              child: KeyedSubtree(
                key: batchKey,
                child: _GuidedQuestionCard(
                  questions: widget.questions,
                  onQuestionTap: widget.onQuestionTap,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: PetSpacing.s2),
        _GuidedQuestionsFooter(
          messages: widget.messages,
          loading: widget.loading,
          failure: widget.failure,
          exhausted: widget.exhausted,
          onNext: widget.onNext,
          onRetry: widget.onRetry,
        ),
      ],
    );
  }
}

/// 卡片底部：默认提示可上下滑动（也是无障碍可点的「换一批」入口）；加载中、
/// 失败重试、没有更多内容各占同一块位置，避免切换状态时布局跳动。
class _GuidedQuestionsFooter extends StatelessWidget {
  const _GuidedQuestionsFooter({
    required this.messages,
    required this.loading,
    required this.failure,
    required this.exhausted,
    required this.onNext,
    required this.onRetry,
  });

  final KnowledgeQaMessageCatalog messages;
  final bool loading;
  final KnowledgeQaFailure? failure;
  final bool exhausted;
  final VoidCallback onNext;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final failure = this.failure;
    if (failure != null) {
      return _GuidedQuestionsFooterAction(
        icon: LucideIcons.refreshCw,
        label: '${messages.presentFailure(failure)} · ${messages.retryLabel}',
        onTap: onRetry,
      );
    }
    if (loading) {
      return _GuidedQuestionsFooterStatus(
        icon: const SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: PetColors.textTertiary,
          ),
        ),
        labelKey: 'knowledge_qa_guided_questions_loading',
        label: messages.hotQuestionsLoading,
      );
    }
    if (exhausted) {
      return _GuidedQuestionsFooterStatus(
        icon: const ComicIcon(
          LucideIcons.check,
          size: 14,
          color: PetColors.textTertiary,
        ),
        labelKey: 'knowledge_qa_guided_questions_exhausted',
        label: messages.hotQuestionsExhausted,
      );
    }
    return _GuidedQuestionsFooterAction(
      icon: LucideIcons.chevronsUpDown,
      label: messages.hotQuestionsSwipeHint,
      onTap: onNext,
    );
  }
}

/// 底部可点的换一批入口：整行至少 44dp 触控区。
class _GuidedQuestionsFooterAction extends StatelessWidget {
  const _GuidedQuestionsFooterAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      clip: false,
      semanticLabel: label,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ComicIcon(icon, size: 14, color: PetColors.textTertiary),
            const SizedBox(width: PetSpacing.s1),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: _guidedQuestionsFooterStyle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 底部只读状态（加载中 / 没有更多）。
class _GuidedQuestionsFooterStatus extends StatelessWidget {
  const _GuidedQuestionsFooterStatus({
    required this.icon,
    required this.label,
    required this.labelKey,
  });

  final Widget icon;
  final String label;
  final String labelKey;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      key: ValueKey<String>(labelKey),
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          icon,
          if (label.isNotEmpty) ...[
            const SizedBox(width: PetSpacing.s1),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: _guidedQuestionsFooterStyle,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 空态的「大家都在问」：**一张白瓷内嵌分组卡**（iOS 内嵌分组列表语言）。
///
/// 2026-10-12（用户口径）：原来是 5 枚各自带描边与落影的白胶囊，在 `Wrap` 里居中——
/// 一屏五层同权重阴影互相抵消层级，左缘还因为每个文案长短不同而参差约 18pt，
/// 读成「一堆浮起来的按钮」。改成「一张容器 + 行 + 发丝分隔线」之后：
/// ① 全页只剩一张「面」，分离由面/底明度差承担，不再靠五层阴影；
/// ② 行高 ≥ [PetSizes.controlLarge]（52dp），点击目标从 35dp 提到 52dp（AGENTS §22）；
/// ③ 行尾一枚轻 chevron 给出「可点」的形状线索（不依赖颜色表达可点）。
class _GuidedQuestionCard extends StatelessWidget {
  const _GuidedQuestionCard({
    required this.questions,
    required this.onQuestionTap,
  });

  final List<KnowledgeQaGuidedQuestion> questions;
  final ValueChanged<String> onQuestionTap;

  @override
  Widget build(BuildContext context) {
    if (questions.isEmpty) return const SizedBox.shrink();
    return ClipRRect(
      key: const ValueKey('knowledge_qa_guided_card'),
      // 外圈裁一刀：行内的按压位移 / 分隔线都不会溢出圆角。
      borderRadius: BorderRadius.circular(PetRadius.card),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: PetColors.knowledgeQaSurface,
          border: Border.all(color: PetColors.knowledgeQaSurfaceBorder),
          borderRadius: BorderRadius.circular(PetRadius.card),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var index = 0; index < questions.length; index++) ...[
              if (index > 0)
                const Divider(
                  height: 1,
                  thickness: 1,
                  // 分隔线左内缩到文案左缘（iOS 惯例），右端通到卡缘。
                  indent: PetSpacing.s4,
                  color: PetColors.knowledgeQaDivider,
                ),
              _GuidedQuestionRow(
                label: questions[index].question,
                onTap: () => onQuestionTap(questions[index].question),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 分组卡里的一行引导问题：文案 + 行尾 chevron，整行可点。
class _GuidedQuestionRow extends StatelessWidget {
  const _GuidedQuestionRow({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      // 行是卡内的连续行，自己不做圆角，也不需要裁剪（内容不会溢出本行）。
      borderRadius: 0,
      clip: false,
      semanticLabel: label,
      onTap: onTap,
      child: ConstrainedBox(
        // 用 minHeight 而不是固定高度：窄屏 / 大字下文案折到两行时行高跟着长，
        // 既保住 52dp 的触控区，也不会把第二行裁掉（AGENTS §30）。
        constraints: const BoxConstraints(minHeight: PetSizes.controlLarge),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.body,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
              ),
              const SizedBox(width: PetSpacing.s2),
              const ComicIcon(
                LucideIcons.chevronRight,
                size: 16,
                color: PetColors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 单条问答气泡（用户右侧珊瑚色 / AI 左侧白底 + 毛球头像）。
class KnowledgeQaChatMessage extends StatelessWidget {
  const KnowledgeQaChatMessage({
    required this.message,
    required this.messages,
    this.chargeInfo,
    this.streaming = false,
    this.petNetworkUrl,
    this.petAvatarAsset,
    super.key,
  });

  final KnowledgeQaMessage message;
  final KnowledgeQaMessageCatalog messages;
  final KnowledgeQaAnswerCharge? chargeInfo;

  /// AI 气泡左侧那枚头像：**当前入口选中的宠物本人的头像**
  /// （2026-10-27 用户口径：「对面回复的内容的左边的头像就改为入口选择的宠物的头像」）。
  /// 服务端签名 `avatarUrl` 优先，取不到时回退 [petAvatarAsset]；两者都没有时
  /// 仍显示原来那枚爪印圆标。
  final String? petNetworkUrl;
  final String? petAvatarAsset;

  /// 流式生成中的半成品（仅 AI 侧使用）。
  final bool streaming;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == KnowledgeQaMessageRole.user;
    if (message.isEmergency) {
      return Align(
        alignment: Alignment.centerLeft,
        child: _EmergencyCard(message: message, title: messages.emergencyTitle),
      );
    }
    final bubble = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width - 100,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isUser ? PetColors.coral : PetColors.surface,
        border: isUser ? null : Border.all(color: PetColors.surfaceBorder),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(14),
          topRight: const Radius.circular(14),
          bottomLeft: Radius.circular(isUser ? 18 : 6),
          bottomRight: Radius.circular(isUser ? 6 : 18),
        ),
        boxShadow: isUser
            ? const [
                BoxShadow(
                  color: Color(0x261978E4),
                  offset: Offset(0, 4),
                  blurRadius: 10,
                ),
              ]
            : null,
      ),
      child: SelectableText(
        message.content,
        style: TextStyle(
          color: isUser ? Colors.white : PetColors.text,
          fontSize: PetTextSize.body,
          height: PetTextHeight.body,
          fontWeight: isUser ? PetTextWeight.medium : PetTextWeight.regular,
        ),
      ),
    );

    final charge = chargeInfo;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: isUser
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        bubble,
        if (!isUser && charge != null && !message.isEmergency) ...[
          const SizedBox(height: 5),
          _AnswerChargeLabel(messages: messages, charge: charge),
        ],
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            KnowledgeQaPetAvatar(
              networkUrl: petNetworkUrl,
              asset: petAvatarAsset,
            ),
            const SizedBox(width: 8),
          ],
          Flexible(child: content),
        ],
      ),
    );
  }
}

/// AI 回答底部的小字计费提示（本次免费/剩余次数/本次消耗）+ 生成来源提示。
class _AnswerChargeLabel extends StatelessWidget {
  const _AnswerChargeLabel({required this.messages, required this.charge});

  final KnowledgeQaMessageCatalog messages;
  final KnowledgeQaAnswerCharge charge;

  @override
  Widget build(BuildContext context) {
    final label = charge.chargedPoints > 0
        ? messages.answerCharged(charge.chargedPoints)
        : charge.freeRemainingAfter > 0
        ? messages.answerFreeWithRemaining(charge.freeRemainingAfter)
        : messages.answerFreeExhausted;
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: _chargeLabelStyle),
          const SizedBox(height: 2),
          Text(messages.answerAiGeneratedNotice, style: _chargeLabelStyle),
        ],
      ),
    );
  }
}

/// 回答底部小字统一样式（计费提示与生成来源提示共用）。
const TextStyle _chargeLabelStyle = TextStyle(
  color: PetColors.textTertiary,
  fontSize: PetTextSize.micro,
  height: PetTextHeight.title,
  fontWeight: PetTextWeight.medium,
);

/// AI 气泡左侧的头像：**与毛球小屋左上角那枚同款**（红环 + 宠物本人头像）。
///
/// 用户口径 2026-10-27：「养宠问答回复的头像就跟毛球小屋右上角的一样」（按首页左上角
/// 那枚头像理解）：用全工程唯一的 [PetAvatarFrame] 抛光档（蜜金→珊瑚→深珊瑚红环 +
/// 定向光边 + 照片玻璃），几何按 56 / 19 / 4 / 15 等比缩到 40dp 放进气泡左侧。
/// 没有宠物信息时（历史会话页 / 未选宠物）仍回退原来那枚爪印圆标。
/// AI 气泡 / 历史会话行左侧的**当前宠物头像**（与毛球小屋左上角同款「红环 + 宠物本人」
/// 抛光框；没有宠物信息时回退那枚爪印圆标）。
///
/// 2026-10-30 用户口径：「历史问答页面的每一条左边的图标还不是当前的宠物头像」——
/// 历史列表行原先写死一枚爪印圆标，这里把它提成公开组件，与会话消息共用一份。
class KnowledgeQaPetAvatar extends StatelessWidget {
  const KnowledgeQaPetAvatar({this.networkUrl, this.asset, super.key});

  final String? networkUrl;
  final String? asset;

  @override
  Widget build(BuildContext context) {
    final assetPath = asset;
    if (assetPath == null) {
      return Container(
        width: _pawSize,
        height: _pawSize,
        decoration: const BoxDecoration(
          color: PetColors.peach,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: const ComicIcon(
          LucideIcons.pawPrint,
          size: 17,
          color: PetColors.coral,
        ),
      );
    }
    return PetAvatarFrame(
      style: PetAvatarFrameStyle.polished,
      size: _size,
      radius: _radius,
      inset: _inset,
      imageRadius: _imageRadius,
      child: PetAvatarImage(
        asset: assetPath,
        networkUrl: networkUrl,
        imageKey: const ValueKey('knowledge-qa-assistant-avatar'),
        fit: BoxFit.cover,
        alignment: Alignment.center,
        decodeWidth: (_size * 4).round(),
      ),
    );
  }

  /// 头像边长（气泡左侧 40dp：比原来那枚 30dp 爪印标大一档，仍不挤压气泡）。
  static const double _size = 40;

  /// 与毛球小屋那枚 56dp 头像框同一套比例（56 / 19 / 4 / 15）等比缩到 40dp。
  static const double _radius = 14;
  static const double _inset = 3;
  static const double _imageRadius = 11;

  /// 没有宠物信息时的爪印圆标直径（改造前的原值）。
  static const double _pawSize = 30;
}

/// 急诊红线「需要立即就医」警示卡。
class _EmergencyCard extends StatelessWidget {
  const _EmergencyCard({required this.message, required this.title});

  final KnowledgeQaMessage message;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: PetColors.danger.withValues(alpha: 0.08),
        border: Border.all(color: PetColors.danger.withValues(alpha: 0.35)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const ComicIcon(
                LucideIcons.siren,
                size: 18,
                color: PetColors.danger,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.cardTitle,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(
            message.content,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.label,
              height: PetTextHeight.body,
            ),
          ),
        ],
      ),
    );
  }
}

/// 生成中的三点呼吸动效（尊重系统关闭动画设置）。
class KnowledgeQaTypingDots extends StatefulWidget {
  const KnowledgeQaTypingDots({super.key});

  @override
  State<KnowledgeQaTypingDots> createState() => _KnowledgeQaTypingDotsState();
}

class _KnowledgeQaTypingDotsState extends State<KnowledgeQaTypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool? _animationsDisabled;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (_animationsDisabled == disabled) return;
    _animationsDisabled = disabled;
    if (disabled) {
      _controller.stop();
    } else {
      unawaited(_controller.repeat());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final disabled = _animationsDisabled ?? false;
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var index = 0; index < 3; index++)
                Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: _Dot(
                    opacity: disabled
                        ? 0.45
                        : 0.3 +
                              0.7 *
                                  (0.5 +
                                      0.5 *
                                          math.sin(
                                            (_controller.value * 2 * 3.14159) -
                                                index * 0.9,
                                          )),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.opacity});

  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        color: PetColors.coral.withValues(alpha: opacity),
        shape: BoxShape.circle,
      ),
    );
  }
}

/// 回答后的追问题 chips。
class KnowledgeQaFollowUpChips extends StatelessWidget {
  const KnowledgeQaFollowUpChips({
    required this.questions,
    required this.onTap,
    super.key,
  });

  final List<String> questions;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final question in questions)
          PetPressable(
            // 2026-10-12：原来是裸 `GestureDetector`（读屏读不出「按钮」，触控区
            // 也只有约 32dp）；换成全 App 统一的按压反馈组件，并补足 44dp 触控区。
            borderRadius: PetRadius.round,
            semanticLabel: question,
            onTap: () => onTap(question),
            child: Container(
              // 宽度上限随屏宽给，不再写死 320（§28）；360dp 屏上与原先的 320 等价。
              constraints: BoxConstraints(
                maxWidth:
                    MediaQuery.sizeOf(context).width - PetSizes.pageGutter * 2,
                minHeight: PetSizes.touchTarget,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: PetSpacing.s3,
                vertical: PetSpacing.s2,
              ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                // 扁平口径（用户 2026-12）：追问胶囊走 wash 档——极淡珊瑚水洗底 +
                // 一条发丝珊瑚描边 + 珊瑚深字，不再铺 40% 桃底与桃色亮边。
                color: PetFlatButtons.washFace,
                borderRadius: BorderRadius.circular(PetRadius.round),
                border: Border.all(
                  color: PetFlatButtons.washBorder,
                  width: PetFlatButtons.borderWidth,
                ),
              ),
              child: Text(
                question,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: PetFlatButtons.washInk,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.medium,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 问答输入栏的键盘避让口径（养宠问答页 / 历史当天记录页共用同一份实现）。
///
/// 这两页都不随键盘重排（`resizeToAvoidBottomInset: false`）：
/// ① 底部安全区按 `viewPadding` 固定——键盘弹起时 `MediaQuery.padding.bottom` 会被
///    键盘抵消成 0，交给 `SafeArea` 会让整页内容下沉一个手势条的高度；
/// ② 只有输入栏按键盘高度向上平移、浮在键盘上沿；
/// ③ 消息区另加同高的底部内边距，让最新内容停在浮起的输入栏之上（列表本身不重排）。
///
/// 2026-11-23：历史当天记录页恢复可提问后需要同一套口径，因此从 `KnowledgeQaPage`
/// 内联计算收敛到这里（数值与公式逐字未变，AGENTS §57/§58）。
final class KnowledgeQaKeyboardLayout {
  const KnowledgeQaKeyboardLayout({
    required this.viewPaddingBottom,
    required this.lift,
  });

  /// 页面底部固定保留的安全区高度。
  final double viewPaddingBottom;

  /// 输入栏需要向上平移的高度（键盘盖住安全区之外的那一段）。
  final double lift;

  /// 键盘是否已弹起。
  bool get keyboardOpen => lift > 0;
}

/// 读取当前键盘 / 安全区，得到问答输入栏的避让参数。
KnowledgeQaKeyboardLayout knowledgeQaKeyboardLayoutOf(BuildContext context) {
  final viewPaddingBottom = MediaQuery.viewPaddingOf(context).bottom;
  final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
  return KnowledgeQaKeyboardLayout(
    viewPaddingBottom: viewPaddingBottom,
    lift: keyboardInset > viewPaddingBottom
        ? keyboardInset - viewPaddingBottom
        : 0,
  );
}

/// 输入栏（养宠问答只支持手动输入）：文本输入框 + 发送/停止。
///
/// 回车在输入框内换行，发送只由右侧「发送」按钮触发；不存在语音入口。
class KnowledgeQaInputBar extends StatefulWidget {
  const KnowledgeQaInputBar({
    required this.messages,
    required this.isStreaming,
    required this.onSend,
    required this.onStop,
    this.onChanged,
    this.initialText,
    super.key,
  });

  final KnowledgeQaMessageCatalog messages;
  final bool isStreaming;
  final ValueChanged<String> onSend;
  final VoidCallback onStop;
  final ValueChanged<String>? onChanged;

  /// 进入页面时**预填**到输入框里的文本：只填进输入框供用户编辑/确认，
  /// 不会自动发送（是否提问由用户自己决定）。
  final String? initialText;

  @override
  State<KnowledgeQaInputBar> createState() => _KnowledgeQaInputBarState();
}

class _KnowledgeQaInputBarState extends State<KnowledgeQaInputBar> {
  final TextEditingController _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    final initial = widget.initialText?.trim();
    if (initial == null || initial.isEmpty) return;
    _controller.text = initial;
    _controller.selection = TextSelection.collapsed(offset: initial.length);
    // onChanged 交给首帧后回调：避免在父级 build/initState 期间触发 setState。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onChanged?.call(initial);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty || widget.isStreaming) return;
    widget.onSend(text);
    _controller.clear();
    widget.onChanged?.call('');
    // 发送后收起键盘：让输入条落回屏幕底部、消息区恢复完整高度，
    // 避免输入条停留在键盘上方的中间位置。
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    return Padding(
      // 底部留白要比顶/左右大一档（16）：输入条是整页最后一个模块，8dp 时它几乎
      // 贴在屏幕底边（无安全区的机型只剩 8dp、键盘弹起后 SafeArea 底部不再生效，
      // 输入框紧压键盘上沿），点选/长按都别扭。抬高一档后仍随 SafeArea 一起
      // 让开手势条；键盘弹起时这 16dp 就是输入框与键盘之间的呼吸位。
      padding: const EdgeInsets.fromLTRB(
        PetSpacing.s3,
        PetSpacing.s2,
        PetSpacing.s3,
        PetSpacing.s4,
      ),
      // 白色圆角输入框 + 发送/停止按钮平铺一行。
      child: IntrinsicHeight(
        child: Row(
          // 输入框与发送/停止按钮同高：行高由输入框内容决定（App 全局
          // textScale 1.08 时单行约 46），stretch 让按钮外框拉到同一
          // 高度并垂直居中，顶底始终齐平。
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 白色圆角输入框：仅包含文本框，发送/停止按钮在框外。
            Expanded(
              child: Container(
                key: const ValueKey('knowledge_qa_input_field_box'),
                // 单行时外框与右侧发送/停止按钮等高（默认 scale 1.08 下约
                // 46），输入多行时随内容向上增高；行高由本框内容驱动，
                // IntrinsicHeight + stretch 让按钮同步拉伸对齐。
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  // 2026-10-12：与空态那张分组卡同一材质（暖白瓷面 + 极弱暖暗边），
                  // 圆角由 [PetRadius.xs]（8）提到 [PetRadius.control]，与右侧发送
                  // 按钮同族——原来一行里 8 与 16 并排，读成两个来源的控件。
                  color: PetColors.knowledgeQaSurface,
                  borderRadius: BorderRadius.circular(PetRadius.control),
                  border: Border.all(color: PetColors.knowledgeQaSurfaceBorder),
                  boxShadow: PetShadows.xs,
                ),
                child: _buildTextField(messages),
              ),
            ),
            const SizedBox(width: 8),
            // 发送/停止按钮常驻。
            widget.isStreaming
                ? _RoundActionButton(
                    icon: LucideIcons.square,
                    tooltip: messages.stopLabel,
                    onTap: widget.onStop,
                  )
                : _SendButton(label: messages.sendLabel, onTap: _submit),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(KnowledgeQaMessageCatalog messages) {
    return TextField(
      controller: _controller,
      minLines: 1,
      maxLines: 4,
      textInputAction: TextInputAction.newline,
      onChanged: widget.onChanged,
      decoration: InputDecoration(
        hintText: messages.inputHint,
        hintStyle: const TextStyle(
          color: PetColors.textTertiary,
          fontSize: PetTextSize.label,
        ),
        border: InputBorder.none,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      ),
    );
  }
}

/// 发送按钮（扁平主行动面 + 白色「发送」文字）。
///
/// 材质是全 App 唯一的主行动按钮 [PetPrimaryActionButton]（用户口径
/// 2026-10-15「所有类似的自写珊瑚按钮都按新按钮规范做」，AGENTS §56/§58；
/// 2026-12 那一轮主行动面已统一成**扁平**——一条品牌珊瑚渐变 + 一层柔影）：
/// 圆角并入规范的 [PetRadius.control]，字号/字重与横向内距沿用原值。
/// 原实现是裸 `GestureDetector`，只有「按下把实色加深一档」这一种按压态
/// （没有缩放/下沉）——面片不再接受实色覆盖，故按本次口径传
/// [PetPressFeedback.none]，原 `coralPressed` 那层实色按压态随材质一并下线。
class _SendButton extends StatelessWidget {
  const _SendButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  /// 单行档的名义高度：输入栏是 `IntrinsicHeight` + `crossAxisAlignment: stretch`，
  /// 面片拿到的是**紧**高度约束（会被外框覆盖成与输入框同高，单行约 46、
  /// 多行随输入框增高），这里传的值只是面片自己的名义高度。
  static const double _nominalHeight = 46;

  @override
  Widget build(BuildContext context) {
    return PetPrimaryActionButton(
      key: const ValueKey('knowledge_qa_send_button'),
      label: label,
      onTap: onTap,
      height: _nominalHeight,
      fontSize: PetTextSize.cardTitle,
      fontWeight: PetTextWeight.medium,
      // 原来是横向内距 12；扁平化之前面片外框自带 1.5dp 发丝亮边，减掉它内容盒宽
      // 才不变。亮边已随扁平材质下线，但 `defaultRimWidth` 仍按 1.5 保留成兼容常量
      // （改它会让这颗按钮的内容盒宽跳动），所以这里的换算一字未动。
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 12 - PetAccentCapsuleFace.defaultRimWidth,
      ),
      feedback: PetPressFeedback.none,
    );
  }
}

class _RoundActionButton extends StatelessWidget {
  const _RoundActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          alignment: Alignment.center,
          child: Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              // 扁平口径（用户 2026-12）：停止键是纯图标的圆形主行动面——形状与
              // 珊瑚实底都不动，只把原来那层柔影去掉。
              color: PetColors.coral,
              shape: BoxShape.circle,
            ),
            child: ComicIcon(icon, color: PetColors.onCoral, size: 18),
          ),
        ),
      ),
    );
  }
}

/// 失败横幅（可重试）。
class KnowledgeQaErrorBanner extends StatelessWidget {
  const KnowledgeQaErrorBanner({
    required this.message,
    required this.retryLabel,
    required this.canRetry,
    required this.onRetry,
    super.key,
  });

  final String message;
  final String retryLabel;
  final bool canRetry;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: PetColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PetColors.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const ComicIcon(
            LucideIcons.circleAlert,
            size: 16,
            color: PetColors.danger,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.title,
              ),
            ),
          ),
          if (canRetry)
            GestureDetector(
              onTap: onRetry,
              child: Padding(
                padding: const EdgeInsets.only(left: 8, top: 6, bottom: 6),
                child: Text(
                  retryLabel,
                  style: const TextStyle(
                    color: PetColors.coral,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
