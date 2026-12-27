import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/pet_step_indicator_tokens.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';

/// 「步骤条切换」：左锚定的缩放进度线 + 可点击 / 键盘切换的步骤节点。
///
/// - 进度线只对 X 轴做缩放，锚点在左侧，不改变布局宽度；
/// - 已完成节点可点击返回，当前节点通过 `Semantics.selected` 标记；
/// - 聚焦步骤条后，左右方向键按当前序号切换步骤；
/// - 系统开启「减少动态」时关闭进度线与节点过渡，直接显示最终状态。
class PetStepIndicator extends StatefulWidget {
  const PetStepIndicator({
    required this.currentIndex,
    required this.stepSemanticLabels,
    required this.onStepSelected,
    this.semanticLabel,
    this.enabled = true,
    this.keyPrefix = 'pet-step-indicator',
    super.key,
  });

  /// 当前步骤下标（从 0 开始）。
  final int currentIndex;

  /// 每个步骤的无障碍名称，按步骤顺序排列。
  final List<String> stepSemanticLabels;

  /// 请求切换步骤；外层负责校验并决定是否接受该步骤。
  final ValueChanged<int> onStepSelected;

  /// 整个步骤条的无障碍分组名称。
  final String? semanticLabel;

  /// 是否允许交互；提交中可置为 false。
  final bool enabled;

  /// 用于给进度线、节点和进度填充生成稳定的 ValueKey 前缀。
  final String keyPrefix;

  @override
  State<PetStepIndicator> createState() => _PetStepIndicatorState();
}

class _PetStepIndicatorState extends State<PetStepIndicator> {
  final FocusNode _focusNode = FocusNode(debugLabel: 'pet-step-indicator');
  bool _focused = false;

  int get _stepCount => widget.stepSemanticLabels.length;

  int get _currentIndex => widget.currentIndex.clamp(0, _stepCount - 1);

  bool get _interactive => widget.enabled && _stepCount > 1;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (!_interactive) return;
    final next = index.clamp(0, _stepCount - 1);
    if (next == _currentIndex) return;
    widget.onStepSelected(next);
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (!_interactive || (event is! KeyDownEvent && event is! KeyRepeatEvent)) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _select(_currentIndex - 1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      _select(_currentIndex + 1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    if (_stepCount < 2) return const SizedBox.shrink();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion
        ? Duration.zero
        : PetStepIndicatorStyle.progressDuration;
    final progress = _currentIndex / (_stepCount - 1);

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.semanticLabel,
      child: Focus(
        focusNode: _focusNode,
        onFocusChange: (focused) {
          if (_focused == focused) return;
          setState(() => _focused = focused);
        },
        onKeyEvent: _handleKeyEvent,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (!constraints.hasBoundedWidth) {
              return const SizedBox.shrink();
            }
            final trackInset = constraints.maxWidth / _stepCount / 2;
            return SizedBox(
              height: PetSizes.touchTarget,
              child: Stack(
                children: [
                  Positioned(
                    left: trackInset,
                    right: trackInset,
                    top:
                        (PetSizes.touchTarget -
                            PetStepIndicatorStyle.trackHeight) /
                        2,
                    height: PetStepIndicatorStyle.trackHeight,
                    child: ExcludeSemantics(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          DecoratedBox(
                            key: ValueKey('${widget.keyPrefix}-progress-track'),
                            decoration: BoxDecoration(
                              color: PetColors.surfaceBorder,
                              borderRadius: BorderRadius.circular(
                                PetRadius.round,
                              ),
                            ),
                          ),
                          AnimatedContainer(
                            key: ValueKey('${widget.keyPrefix}-progress-fill'),
                            duration: duration,
                            curve: PetStepIndicatorStyle.progressCurve,
                            transformAlignment: Alignment.centerLeft,
                            transform: Matrix4.diagonal3Values(progress, 1, 1),
                            decoration: BoxDecoration(
                              color: PetColors.coral,
                              borderRadius: BorderRadius.circular(
                                PetRadius.round,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var index = 0; index < _stepCount; index++)
                        Expanded(
                          child: _StepNode(
                            keyPrefix: widget.keyPrefix,
                            index: index,
                            isCurrent: index == _currentIndex,
                            isDone: index < _currentIndex,
                            isReachable: _interactive && index <= _currentIndex,
                            isFocused: _focused && index == _currentIndex,
                            duration: duration,
                            semanticLabel: widget.stepSemanticLabels[index],
                            onTap: _interactive
                                ? () {
                                    _focusNode.requestFocus();
                                    if (index != _currentIndex) {
                                      widget.onStepSelected(index);
                                    }
                                  }
                                : null,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _StepNode extends StatelessWidget {
  const _StepNode({
    required this.keyPrefix,
    required this.index,
    required this.isCurrent,
    required this.isDone,
    required this.isReachable,
    required this.isFocused,
    required this.duration,
    required this.semanticLabel,
    required this.onTap,
  });

  final String keyPrefix;
  final int index;
  final bool isCurrent;
  final bool isDone;
  final bool isReachable;
  final bool isFocused;
  final Duration duration;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isHighlighted = isCurrent || isDone;
    final dot = AnimatedContainer(
      key: ValueKey('$keyPrefix-dot-${index + 1}'),
      duration: duration,
      curve: PetStepIndicatorStyle.progressCurve,
      width: PetStepIndicatorStyle.dotSize,
      height: PetStepIndicatorStyle.dotSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isHighlighted ? PetColors.coral : PetColors.surface,
        shape: BoxShape.circle,
        border: isHighlighted
            ? null
            : Border.all(
                color: PetColors.surfaceBorder,
                width: PetStepIndicatorStyle.borderWidth,
              ),
      ),
      child: Text(
        '${index + 1}',
        textScaler: PetType.fixedTextScaler,
        style: PetTypography.caption.copyWith(
          color: isHighlighted ? PetColors.onCoral : PetColors.textSecondary,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );

    return Semantics(
      container: true,
      button: true,
      enabled: isReachable,
      selected: isCurrent,
      label: semanticLabel,
      child: GestureDetector(
        key: ValueKey('$keyPrefix-step-${index + 1}'),
        behavior: HitTestBehavior.opaque,
        onTap: isReachable ? onTap : null,
        child: SizedBox(
          height: PetSizes.touchTarget,
          child: Center(
            child: ExcludeSemantics(
              child: SizedBox.square(
                dimension: PetStepIndicatorStyle.focusRingSize,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedOpacity(
                      opacity: isFocused ? 1 : 0,
                      duration: duration,
                      curve: PetStepIndicatorStyle.progressCurve,
                      child: DecoratedBox(
                        key: ValueKey('$keyPrefix-focus-ring-${index + 1}'),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: PetColors.coral,
                            width: PetStepIndicatorStyle.focusRingWidth,
                          ),
                        ),
                        child: const SizedBox.square(
                          dimension: PetStepIndicatorStyle.focusRingSize,
                        ),
                      ),
                    ),
                    SizedBox.square(
                      dimension: PetStepIndicatorStyle.activeHaloSize,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          AnimatedOpacity(
                            opacity: isCurrent ? 1 : 0,
                            duration: duration,
                            curve: PetStepIndicatorStyle.progressCurve,
                            child: const DecoratedBox(
                              decoration: BoxDecoration(
                                color: PetColors.coralSoft,
                                shape: BoxShape.circle,
                              ),
                              child: SizedBox.square(
                                dimension: PetStepIndicatorStyle.activeHaloSize,
                              ),
                            ),
                          ),
                          dot,
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
