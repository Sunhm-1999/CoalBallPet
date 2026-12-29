import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'comic_icon.dart';
import 'home_auto_advance.dart';
import 'knowledge_qa_mascot.dart';
import 'pet_pressable.dart';

/// 首页养宠问答卡的 AI 形象与右侧箭头圆尺寸。
const double _askMascotSize = 72;
const double _askCtaArrowSize = 36;

/// 首页养宠问答入口卡的数据槽位。
///
/// 卡片本身只负责展示与一个整卡点击；问答页的会话、建议问题与追问不在这里预览。
final class HomeAskEntry {
  const HomeAskEntry({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.typingQuestions,
    required this.ctaLabel,
    required this.semanticLabel,
    required this.onTap,
  });

  final String id;

  /// 卡片标题（如「问问煤球」）。
  final String title;

  /// 标题下方的一句说明。
  final String subtitle;

  /// 底部问句条里自动打字的示例问题（逐字输入 → 停顿 → 逐字删空 → 换下一句）。
  final List<String> typingQuestions;

  /// 示例问题为空时问句条的兜底文案。
  final String ctaLabel;

  final String semanticLabel;

  /// 进问答页。
  final VoidCallback onTap;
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

/// 养宠问答入口：上方 AI 形象 + 标题/说明，底部整宽问句条。
///
/// 整张卡只有一个点击目标；示例问题只做逐字输入 / 删除的装饰态，不单独触发提问。
class _AskEntryCard extends StatelessWidget {
  const _AskEntryCard({required this.entry});

  final HomeAskEntry entry;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      key: ValueKey('home-feature-${entry.id}'),
      borderRadius: PetRadius.card,
      semanticLabel: entry.semanticLabel,
      clip: false,
      onTap: entry.onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: PetCardDecoration.surface(),
        padding: const EdgeInsets.all(PetSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const KnowledgeQaMascot(size: _askMascotSize),
                const SizedBox(width: PetSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PetTypography.pageTitle,
                      ),
                      const SizedBox(height: PetSpacing.s1),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const ExcludeSemantics(
                            child: Padding(
                              padding: EdgeInsets.only(top: PetSpacing.s1 / 2),
                              child: ComicIcon(
                                LucideIcons.sparkles,
                                size: 12,
                                color: PetColors.homeEntryAskDeep,
                              ),
                            ),
                          ),
                          const SizedBox(width: PetSpacing.s1),
                          Expanded(
                            child: Text(
                              entry.subtitle,
                              style: PetTypography.caption.copyWith(
                                color: PetColors.homeEntryCardCaption,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: PetSpacing.s3),
            _AskCtaBar(
              id: entry.id,
              questions: entry.typingQuestions,
              fallbackLabel: entry.ctaLabel,
            ),
          ],
        ),
      ),
    );
  }
}

/// 底部问句条：示例问题在条内逐字输入 → 停顿 → 逐字删空 → 换下一句。
///
/// 视觉上的主 CTA；整张卡才是唯一的点击区域。减少动态时静态展示第一句完整
/// 问题；退后台、切离毛球小屋时由 [homeCardMotionEnabled] 暂停推进。打字文本
/// 不参与读屏，避免逐字变化造成语义抖动。
class _AskCtaBar extends ConsumerStatefulWidget {
  const _AskCtaBar({
    required this.id,
    required this.questions,
    required this.fallbackLabel,
  });

  final String id;
  final List<String> questions;
  final String fallbackLabel;

  @override
  ConsumerState<_AskCtaBar> createState() => _AskCtaBarState();
}

class _AskCtaBarState extends ConsumerState<_AskCtaBar> {
  Timer? _timer;
  int _index = 0;
  int _chars = 0;
  bool _deleting = false;
  Duration _held = Duration.zero;

  String get _current =>
      widget.questions.isEmpty ? '' : widget.questions[_index];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restart();
  }

  @override
  void didUpdateWidget(covariant _AskCtaBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.questions, widget.questions)) {
      _index = 0;
      _chars = 0;
      _deleting = false;
      _held = Duration.zero;
      _restart();
    }
  }

  void _restart() {
    _timer?.cancel();
    if (widget.questions.isEmpty) {
      _index = 0;
      _chars = 0;
      _deleting = false;
      _held = Duration.zero;
      return;
    }
    if (!homeCardMotionEnabled(context, ref)) {
      _index = 0;
      _deleting = false;
      _held = Duration.zero;
      _chars = _current.length;
      return;
    }
    _timer = Timer.periodic(PetMotion.homeAskTypingTick, (_) => _advance());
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
      _held += PetMotion.homeAskTypingTick;
      if (_held >= PetMotion.homeAskTypingHold) {
        _held = Duration.zero;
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
    final question = _current;
    final shown = widget.questions.isEmpty
        ? widget.fallbackLabel
        : (question.length <= _chars
              ? question
              : question.substring(0, _chars));
    return Container(
      constraints: const BoxConstraints(minHeight: PetSizes.touchTarget),
      padding: const EdgeInsets.only(left: PetSpacing.s3, right: PetSpacing.s2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(PetRadius.control),
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            PetColors.homeEntryAskBarStart,
            PetColors.homeEntryAskBarEnd,
          ],
        ),
      ),
      child: Row(
        children: [
          const ExcludeSemantics(
            child: ComicIcon(
              LucideIcons.sparkles,
              size: PetIconSize.inline,
              color: PetColors.homeEntryAskDeep,
            ),
          ),
          const SizedBox(width: PetSpacing.s2),
          Expanded(
            child: ExcludeSemantics(
              child: Text(
                shown,
                key: ValueKey('home-feature-ask-typing-${widget.id}'),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: PetTypography.body.copyWith(
                  color: PetColors.homeEntryAskBarInk,
                  fontWeight: PetTextWeight.medium,
                ),
              ),
            ),
          ),
          const SizedBox(width: PetSpacing.s2),
          ExcludeSemantics(
            child: Container(
              width: _askCtaArrowSize,
              height: _askCtaArrowSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: PetColors.referenceGradient,
                boxShadow: PetShadows.xs,
              ),
              child: const Icon(
                LucideIcons.arrowRight,
                size: PetIconSize.inline,
                color: PetColors.onCoral,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
