import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'viewport_visibility.dart';

/// 逐词模糊浮现（Word blur reveal）文本。
///
/// 把一句话切成一个个行内小段，每段从透明、模糊（起始模糊半径见
/// [blur]）变成清楚，后一段比前一段晚 [stagger] 开始，每段自身持续
/// [duration]；第一段再额外延迟 [delay]。拆开后仍是同一句话，读屏按原文
/// 连续朗读。
///
/// 进入视口的触发由外层 [ViewportVisibility] 提供：本组件从
/// [ViewportVisibilityScope] 读取可见性，每次「离开 → 重新进入」视口都会
/// 从头播放；外层没有 [ViewportVisibility] 时只在挂载时播一次。
///
/// 内容默认直接以最终状态绘制：只有动画真正开始时才切到模糊 / 透明，
/// 系统开启「减少动态」时始终保持最终状态、不播放动画。
///
/// 中文等不以空格分词的文本请用 [segments] 手动按词切开（拼回去必须与
/// [text] 完全一致）；不传时仅按空白分词，适合英文。
class WordBlurRevealText extends StatefulWidget {
  const WordBlurRevealText({
    required this.text,
    this.segments,
    this.style,
    this.maxLines,
    this.overflow,
    this.textAlign = TextAlign.start,
    this.textScaler,
    this.duration = PetMotion.wordBlurRevealDuration,
    this.stagger = PetMotion.wordBlurRevealStagger,
    this.delay = PetMotion.wordBlurRevealDelay,
    this.blur = PetMotion.wordBlurRevealBlur,
    this.curve = PetMotion.wordBlurRevealCurve,
    super.key,
  }) : assert(segments == null || segments.length > 0, '至少要有一个词'),
       assert(duration > Duration.zero, '每个词的时长必须大于零');

  /// 完整原文（也是读屏朗读的内容）。
  final String text;

  /// 手动拆好的逐词小段；按顺序拼起来必须与 [text] 完全一致。
  final List<String>? segments;

  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign textAlign;
  final TextScaler? textScaler;

  /// 每个词从模糊到清楚的时长。
  final Duration duration;

  /// 相邻两个词开始时间的间隔。
  final Duration stagger;

  /// 第一个词的起始延迟。
  final Duration delay;

  /// 起始模糊半径（sigma）。
  final double blur;

  /// 每个词的缓动曲线。
  final Curve curve;

  @override
  State<WordBlurRevealText> createState() => _WordBlurRevealTextState();
}

class _WordBlurRevealTextState extends State<WordBlurRevealText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  /// 上一次读到的可见性。
  bool _visible = false;

  /// 本轮进入视口的动画是否已经真正开始。
  ///
  /// `false` 时按最终状态绘制（内容始终可见）；开始后按进度逐词模糊 / 透明。
  bool _revealed = false;

  bool _reduceMotion = false;
  bool _revealScheduled = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
  }

  @override
  void didUpdateWidget(covariant WordBlurRevealText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text == widget.text &&
        listEquals(oldWidget.segments, widget.segments)) {
      return;
    }
    // 文案（如切换语言）变了：停掉旧动画，按新文案重新准备。
    _controller.stop();
    _controller.value = 0;
    _revealed = false;
    if (_visible && !_reduceMotion) _scheduleReveal();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final visible = ViewportVisibilityScope.maybeVisibleOf(context) ?? true;
    _reduceMotion = reduceMotion;

    if (reduceMotion) {
      // 减少动态：不播放、直接显示最终状态。
      _controller.stop();
      _controller.value = 0;
      _revealed = false;
      _visible = visible;
      return;
    }

    final becameVisible = visible && !_visible;
    _visible = visible;
    if (!visible) {
      // 离开视口：停止并回到最终状态，下次进入时从头播。
      _controller.stop();
      _controller.value = 0;
      _revealed = false;
      return;
    }
    if (becameVisible || !_revealed) _scheduleReveal();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<String> _resolveSegments() {
    final explicit = widget.segments;
    if (explicit != null) return explicit;
    // 英文等空格分词的文本：把词和它后面的空白打包成一段，拼回后与原文一致。
    return RegExp(
      r'\S+\s*',
    ).allMatches(widget.text).map((match) => match.group(0)!).toList();
  }

  Duration _totalDurationFor(int count) =>
      widget.delay + widget.stagger * (count - 1) + widget.duration;

  /// 推迟到帧末再开播：先保证「动画开始前」这一帧按最终状态绘制。
  void _scheduleReveal() {
    if (_revealScheduled) return;
    _revealScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealScheduled = false;
      if (!mounted || _reduceMotion || !_visible) return;
      final segments = _resolveSegments();
      _controller.duration = _totalDurationFor(segments.length);
      setState(() {
        _revealed = true;
      });
      _controller.forward(from: 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_reduceMotion) {
      // 减少动态：与改动前的普通 Text 完全一致，直接显示最终状态。
      return Text(
        widget.text,
        style: widget.style,
        maxLines: widget.maxLines,
        overflow: widget.overflow,
        textAlign: widget.textAlign,
        textScaler: widget.textScaler,
      );
    }

    final baseStyle = DefaultTextStyle.of(context).style.merge(widget.style);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final segments = _resolveSegments();
        final elapsedMicros =
            _controller.value *
            _totalDurationFor(segments.length).inMicroseconds;
        return Text.rich(
          TextSpan(
            style: baseStyle,
            children: [
              for (var i = 0; i < segments.length; i++)
                _buildSegment(
                  segments[i],
                  baseStyle,
                  _progressAt(i, elapsedMicros),
                ),
            ],
          ),
          maxLines: widget.maxLines,
          overflow: widget.overflow,
          textAlign: widget.textAlign,
          textScaler: widget.textScaler,
        );
      },
    );
  }

  /// 第 [index] 个词在整段动画进行到 [elapsedMicros] 微秒时的进度（0~1）。
  ///
  /// 动画尚未开始（[_revealed] 为 false）时恒为 1：字以最终状态显示。
  double _progressAt(int index, double elapsedMicros) {
    if (!_revealed) return 1;
    final start = widget.delay + widget.stagger * index;
    final raw =
        (elapsedMicros - start.inMicroseconds) / widget.duration.inMicroseconds;
    if (raw <= 0) return 0;
    if (raw >= 1) return 1;
    return widget.curve.transform(raw);
  }

  InlineSpan _buildSegment(String word, TextStyle baseStyle, double progress) {
    if (progress >= 1) return TextSpan(text: word);
    final color = baseStyle.color ?? const Color(0xFF000000);
    final blur = widget.blur * (1 - progress);
    final paint = Paint()
      ..color = color.withValues(alpha: color.a * progress)
      ..maskFilter = blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur) : null;
    return TextSpan(
      text: word,
      style: baseStyle.copyWith(color: null, foreground: paint),
    );
  }
}
