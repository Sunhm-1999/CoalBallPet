import 'dart:async';

import 'package:flutter/material.dart';

/// 全 App 唯一的「正在收音」波形（AGENTS §56/§58：同一结构只留一份实现）。
///
/// 五根胶囊：宽 3、高 7 / 13 / 20 / 13 / 7、相邻间距 3，整体在 1 → 1.7 之间起伏
/// （680ms 往返、每根错开 0.12 相位）。这套几何与节奏原来只写在「按住对讲」的
/// 悬浮提示里，出粮语音的录音态要的是同一个「正在收音」的语言，所以提到这里共用，
/// 而不是在页面里再画一份。
///
/// 颜色由调用方给：对讲是压在深色面板上的浅粉，出粮语音的录音卡是珊瑚。系统开启
/// 「减少动态效果」时调用方传 [animate] = false，五根保持静止（判断只做一处）。
class PetWaveform extends StatefulWidget {
  const PetWaveform({required this.color, this.animate = true, super.key});

  /// 五根胶囊的填充色。
  final Color color;

  /// 是否起伏；`false` 时停在原状（读作静态波形图标）。
  final bool animate;

  /// 单根胶囊宽度（逻辑像素）。
  static const double barWidth = 3;

  /// 五根胶囊的高度（逻辑像素），中间最高。
  static const List<double> barHeights = <double>[7, 13, 20, 13, 7];

  /// 相邻两根之间的净间距（逻辑像素）。
  ///
  /// 实现上每根左右各留 [barGap] / 2，因此首尾也各有一半留白：整块宽度 =
  /// 5 × 3 + 4 × 3 + 3 = 30，与对讲那边逐像素一致。
  static const double barGap = 3;

  /// 一个完整起伏往返的时长。
  static const Duration cycle = Duration(milliseconds: 680);

  /// 起伏峰值：纵向缩放 = `1 + peak × 曲线值`。
  static const double peak = 0.7;

  @override
  State<PetWaveform> createState() => _PetWaveformState();
}

class _PetWaveformState extends State<PetWaveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<Animation<double>> _scales;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: PetWaveform.cycle);
    _scales = List<Animation<double>>.generate(PetWaveform.barHeights.length, (
      index,
    ) {
      return CurvedAnimation(
        parent: _controller,
        curve: Interval(
          index * 0.12,
          0.5 + index * 0.1,
          curve: Curves.easeInOut,
        ),
      );
    });
    _syncAnimation();
  }

  void _syncAnimation() {
    if (widget.animate) {
      unawaited(_controller.repeat(reverse: true));
    } else {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void didUpdateWidget(covariant PetWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate != oldWidget.animate) _syncAnimation();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: List<Widget>.generate(PetWaveform.barHeights.length, (index) {
        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: PetWaveform.barGap / 2,
          ),
          child: AnimatedBuilder(
            animation: _scales[index],
            builder: (context, child) {
              return Transform.scale(
                scaleY: 1 + PetWaveform.peak * _scales[index].value,
                child: child,
              );
            },
            child: Container(
              width: PetWaveform.barWidth,
              height: PetWaveform.barHeights[index],
              decoration: BoxDecoration(
                color: widget.color,
                // 半圆端头（原实现写 99，效果等价于取宽度的一半）。
                borderRadius: BorderRadius.circular(PetWaveform.barWidth / 2),
              ),
            ),
          ),
        );
      }),
    );
  }
}
