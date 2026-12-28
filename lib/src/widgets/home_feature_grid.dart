import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'home_auto_advance.dart';
import 'knowledge_qa_widgets.dart';
import 'maoqiu_butler_orb.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

/// 建议问题胶囊高度（含上下透明热区后为 44dp）。
const _askChipHeight = 28.0;

/// 问答入口的 orb 底板 / 图形、右上跳转位与助手头像尺寸。
const _askOrbTileSize = 40.0;
const _askOrbGlyphSize = 36.0;
const _askActionSize = 32.0;
const _askAssistantAvatarSize = 28.0;
const _askAssistantGlyphSize = 25.0;

/// 养宠问答卡**标题行**（图标 + 标题）相对卡片内容区的左移量。
///
/// 用户口径 2026-10-26：在「三卡图标左对齐」之后又连着两轮说「稍微往右移动一些」——
/// 现在只把这一行右移 6dp，对话气泡与建议问题仍贴卡片内边距。
const double _askTitleInset = 6;

/// 建议问题小胶囊文字（扁平口径的 soft 档前景色）。
/// 建议胶囊的文字：这张卡自己的冷调墨色。
///
/// 与对话气泡同族：卡面是冷调浅青白，文字沿用本卡既有的 `homeEntryAskInk`。
const _askChipStyle = TextStyle(
  color: PetColors.homeEntryAskInk,
  fontSize: PetTextSize.micro,
  height: PetTextHeight.title,
  fontWeight: PetTextWeight.medium,
);

/// 「问问毛球」入口卡的数据槽位。
///
/// 这张卡是 AI 对话预览式入口（自动打字的用户气泡 + 助手思考气泡 + 建议问题），
/// 信息结构与普通入口卡不同，因此单独一个槽位类型。
final class HomeAskEntry {
  const HomeAskEntry({
    required this.id,
    required this.pillLabel,
    required this.aiBadgeLabel,
    required this.thinkingLabel,
    required this.questions,
    required this.suggestions,
    required this.semanticLabel,
    required this.onAsk,
  });

  final String id;

  /// 左上胶囊标签（如「养宠问答」）。
  final String pillLabel;

  /// 标题旁的 AI 标识。
  final String aiBadgeLabel;

  /// 助手气泡里的思考提示。
  final String thinkingLabel;

  /// 对话预览里自动打字的示例问题（循环「输入 → 删除 → 换下一句」）。
  final List<String> questions;

  /// 对话预览下方的建议问题（点击直接带着问题进问答页）。
  final List<String> suggestions;

  final String semanticLabel;

  /// 进问答页：带问题预填；传 null 表示只打开页面（点整卡时用）。
  final ValueChanged<String?> onAsk;
}

/// 首页功能入口区：养宠问答入口卡。
///
/// 组件不承担业务状态，展示值由首页按 provider 计算后传入。
class HomePetFeatureGrid extends StatelessWidget {
  const HomePetFeatureGrid({this.ask, super.key});

  /// 数据源未装配时传 null，整块入口不渲染。
  final HomeAskEntry? ask;

  @override
  Widget build(BuildContext context) {
    if (ask case final entry?) {
      return _AskEntryCard(entry: entry);
    }
    return const SizedBox.shrink();
  }
}

/// 入口卡外壳：按压反馈的统一包裹。
class _EntryCardShell extends StatelessWidget {
  const _EntryCardShell({
    required this.id,
    required this.semanticLabel,
    required this.onTap,
    required this.borderRadius,
    required this.child,
  });

  final String id;
  final String semanticLabel;

  /// 整卡点击；null 表示当前卡面不可点（如入口卡还在加载）。
  final VoidCallback? onTap;

  final double borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      key: ValueKey('home-feature-$id'),
      borderRadius: borderRadius,
      semanticLabel: semanticLabel,
      clip: false,
      onTap: onTap,
      child: child,
    );
  }
}

/// 问问毛球卡：整宽 AI 对话预览入口——标题行 + 双气泡对话 + 一行建议问题胶囊。
///
/// 对话是**装饰态**：用户气泡自动「输入 → 停顿 → 删除 → 换下一句」，助手气泡
/// 展示三点思考动效。点整卡或建议问题都会进问答页，建议问题会带过去预填。
class _AskEntryCard extends StatelessWidget {
  const _AskEntryCard({required this.entry});

  final HomeAskEntry entry;

  @override
  Widget build(BuildContext context) {
    return _EntryCardShell(
      id: entry.id,
      semanticLabel: entry.semanticLabel,
      onTap: () => entry.onAsk(null),
      borderRadius: PetRadius.card,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: PetCardDecoration.face(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              PetColors.homeEntryAskAuroraStart,
              PetColors.homeEntryAskAuroraMid,
              PetColors.homeEntryAskAuroraEnd,
            ],
            stops: [0, 0.52, 1],
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            PetSpacing.s4,
            PetSpacing.s3,
            PetSpacing.s4,
            entry.suggestions.isEmpty ? PetSpacing.s3 : PetSpacing.s1,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: _askTitleInset),
                child: Row(
                  key: ValueKey('home-feature-ask-title-${entry.id}'),
                  children: [
                    const _AskOrb(
                      size: _askOrbTileSize,
                      glyphSize: _askOrbGlyphSize,
                    ),
                    const SizedBox(width: PetSpacing.s2),
                    Expanded(
                      child: Text(
                        entry.pillLabel,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: PetTypography.pageTitle,
                      ),
                    ),
                    const SizedBox(width: PetSpacing.s2),
                    _AiBadge(label: entry.aiBadgeLabel),
                    const SizedBox(width: PetSpacing.s1),
                    const ExcludeSemantics(child: _AskActionGlyph()),
                  ],
                ),
              ),
              const SizedBox(height: PetSpacing.s2),
              _AskConversationPreview(
                id: entry.id,
                questions: entry.questions,
                thinkingLabel: entry.thinkingLabel,
              ),
              if (entry.suggestions.isNotEmpty)
                _AskSuggestionChips(
                  id: entry.id,
                  suggestions: entry.suggestions,
                  onAsk: entry.onAsk,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 毛小球 AI 图标底板。
class _AskOrb extends StatelessWidget {
  const _AskOrb({required this.size, required this.glyphSize});

  final double size;
  final double glyphSize;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all((size - glyphSize) / 2),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              PetColors.homeEntryAskAuroraMid,
              PetColors.homeEntryAskSoft,
            ],
          ),
          borderRadius: BorderRadius.circular(PetRadius.sm),
          border: Border.all(color: PetColors.homeEntryAskFieldBorder),
        ),
        child: SizedBox.square(
          dimension: glyphSize,
          child: const CustomPaint(painter: ButlerPainter()),
        ),
      ),
    );
  }
}

/// 标题旁的 AI 小标识。
class _AiBadge extends StatelessWidget {
  const _AiBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s2,
        vertical: PetSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetRadius.round),
        border: Border.all(color: PetColors.homeEntryAskFieldBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ComicIcon(
            LucideIcons.sparkles,
            size: 12,
            color: PetColors.knowledgeQaAccent,
          ),
          const SizedBox(width: PetSpacing.s1),
          Text(
            label,
            maxLines: 1,
            style: PetTypography.micro.copyWith(
              color: PetColors.homeEntryAskInk,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ],
      ),
    );
  }
}

/// 标题行右侧的进入提示（整卡本身可点，图标不重复读屏）。
class _AskActionGlyph extends StatelessWidget {
  const _AskActionGlyph();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _askActionSize,
      height: _askActionSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: PetColors.surface,
        shape: BoxShape.circle,
        border: Border.all(color: PetColors.homeEntryAskFieldBorder),
      ),
      child: const Icon(
        LucideIcons.arrowUpRight,
        size: 18,
        color: PetColors.knowledgeQaAccent,
      ),
    );
  }
}

/// AI 对话预览：右上是正在自动打字的用户问题气泡，左下是助手思考气泡。
///
/// 打字节拍由 [homeCardMotionEnabled] 门控（减少动态效果 / 退后台 / 非本 Tab
/// 不推进）；关闭动态效果时静态展示第一句完整文案。
class _AskConversationPreview extends ConsumerStatefulWidget {
  const _AskConversationPreview({
    required this.id,
    required this.questions,
    required this.thinkingLabel,
  });

  final String id;
  final List<String> questions;
  final String thinkingLabel;

  @override
  ConsumerState<_AskConversationPreview> createState() =>
      _AskConversationPreviewState();
}

class _AskConversationPreviewState
    extends ConsumerState<_AskConversationPreview> {
  /// 打字节拍：每题「逐字输入 → 停顿 → 逐字删除 → 换下一句」，整体放慢一档
  /// （160ms/字 + 3.2s 停顿），避免首页一直抢注意力。
  static const _tick = Duration(milliseconds: 160);
  static const _holdTicks = 20;

  Timer? _timer;
  int _index = 0;
  int _chars = 0;
  bool _deleting = false;
  int _held = 0;

  String get _current =>
      widget.questions.isEmpty ? '' : widget.questions[_index];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restart();
  }

  @override
  void didUpdateWidget(covariant _AskConversationPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.questions, widget.questions)) {
      _index = 0;
      _chars = 0;
      _deleting = false;
      _held = 0;
      _restart();
    }
  }

  void _restart() {
    _timer?.cancel();
    if (widget.questions.isEmpty) return;
    if (!homeCardMotionEnabled(context, ref)) {
      // 关闭动态效果：静态展示第一句完整文案。
      _index = 0;
      _deleting = false;
      _held = 0;
      _chars = _current.length;
      return;
    }
    _timer = Timer.periodic(_tick, (_) => _advance());
  }

  void _advance() {
    if (!mounted || widget.questions.isEmpty) return;
    if (!homeCardMotionEnabled(context, ref)) return;
    setState(() {
      if (_deleting) {
        if (_chars > 0) {
          _chars -= 1;
          return;
        }
        _deleting = false;
        _index = (_index + 1) % widget.questions.length;
        return;
      }
      if (_chars < _current.length) {
        _chars += 1;
        return;
      }
      _held += 1;
      if (_held >= _holdTicks) {
        _held = 0;
        _deleting = true;
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final text = _current;
    final shown = _chars >= text.length ? text : text.substring(0, _chars);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Flexible(
              child: Container(
                key: ValueKey('home-feature-ask-bubble-${widget.id}'),
                padding: const EdgeInsets.symmetric(
                  horizontal: PetSpacing.s3,
                  vertical: PetSpacing.s2,
                ),
                decoration: BoxDecoration(
                  color: PetColors.homeEntryAskSoft,
                  borderRadius: BorderRadius.circular(PetRadius.control),
                ),
                child: Text(
                  shown,
                  key: ValueKey('home-feature-ask-typing-${widget.id}'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PetTypography.label.copyWith(
                    color: PetColors.text,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: PetSpacing.s2),
        Row(
          children: [
            const _AskOrb(
              size: _askAssistantAvatarSize,
              glyphSize: _askAssistantGlyphSize,
            ),
            const SizedBox(width: PetSpacing.s2),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: PetSpacing.s3,
                  vertical: PetSpacing.s2,
                ),
                decoration: BoxDecoration(
                  color: PetColors.surface,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(PetRadius.xs),
                    topRight: Radius.circular(PetRadius.control),
                    bottomLeft: Radius.circular(PetRadius.control),
                    bottomRight: Radius.circular(PetRadius.control),
                  ),
                  border: Border.all(color: PetColors.homeEntryAskFieldBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (reduceMotion)
                      Icon(
                        LucideIcons.sparkles,
                        size: 14,
                        color: PetColors.knowledgeQaAccent.withValues(
                          alpha: 0.72,
                        ),
                      )
                    else
                      const KnowledgeQaTypingDots(),
                    const SizedBox(width: PetSpacing.s2),
                    Flexible(
                      child: Text(
                        widget.thinkingLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PetTypography.caption.copyWith(
                          color: PetColors.homeEntryAskInk,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 对话预览下方的建议问题小胶囊：点击带着该问题进问答页。
class _AskSuggestionChips extends StatelessWidget {
  const _AskSuggestionChips({
    required this.id,
    required this.suggestions,
    required this.onAsk,
  });

  final String id;
  final List<String> suggestions;
  final ValueChanged<String?> onAsk;

  @override
  Widget build(BuildContext context) {
    if (suggestions.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: PetSpacing.s2,
      children: [
        for (var i = 0; i < suggestions.length; i++)
          PetPressable(
            key: ValueKey('home-feature-ask-chip-$id-$i'),
            onTap: () => onAsk(suggestions[i]),
            semanticLabel: suggestions[i],
            borderRadius: PetRadius.round,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: PetSpacing.s2),
              child: Container(
                height: _askChipHeight,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s3),
                decoration: BoxDecoration(
                  color: PetColors.surface,
                  borderRadius: BorderRadius.circular(PetRadius.round),
                  border: Border.all(color: PetColors.homeEntryAskFieldBorder),
                ),
                child: Text(
                  suggestions[i],
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: _askChipStyle,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
