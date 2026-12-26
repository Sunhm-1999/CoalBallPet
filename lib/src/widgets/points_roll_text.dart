import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'profile_formatters.dart';
import 'warm_points_text.dart';
import 'dart:async';

/// 毛球数量滚动显示：与首页-毛球小屋右上角余额一致的动效。
///
/// 余额变化（或页面重新可见、`TickerMode` 重新启用、系统关闭动画后重新
/// 开启）时，数字从 0 按 [PetMotion.pointsRoll] + easeOutCubic 滚动到目标值；
/// 滚动期间数字轻微上浮（1/18 行高）并降为 0.82 透明度，结束后以
/// [PetMotion.pointsSettle] 回落。遵循 `MediaQuery.disableAnimationsOf` 与
/// `TickerMode`；余额为 null 时静态显示 [placeholder]（不滚动）。
///
/// 由首页-毛球小屋右上角、签到余额卡、福利中心余额卡、我的-会员卡共用，
/// 保证四处余额数字动效一致。
class PointsRollText extends StatefulWidget {
  const PointsRollText({
    super.key,
    required this.balance,
    required this.style,
    required this.textScaler,
    this.placeholder = '0',
    this.placeholderWarm = true,
    this.digitColor,
    this.align,
  });

  /// 目标毛球数；为 null 时静态显示 [placeholder]。
  final int? balance;

  final TextStyle style;

  final TextScaler textScaler;

  /// 余额未知时显示的内容（默认 `0`，与「默认值 0 + 单位」口径一致）。
  final String placeholder;

  /// 余额未知时的占位是否走暖色数字配色（首页/签到为 true，我的页为 false）。
  final bool placeholderWarm;

  /// 非 null 时数字**不再逐位取暖色**，整串改用这一种颜色（[style] 的颜色被覆盖）。
  ///
  /// 用户口径（2026-10-08 红圈批注）：首页顶栏余额胶囊改走强调色，数字取
  /// `PetColors.pointsChipInk` 单一深珊瑚；其余三处（签到卡 / 福利中心 /
  /// 我的会员卡）不传，保持原有四位暖色。
  final Color? digitColor;

  /// 非 null 时用 `FittedBox(fit: BoxFit.scaleDown, alignment: align)` 包裹
  /// 数字（首页居中、签到/我的页由外层 FittedBox 控制时传 null）。
  final Alignment? align;

  @override
  State<PointsRollText> createState() => _PointsRollTextState();
}

class _PointsRollTextState extends State<PointsRollText>
    with SingleTickerProviderStateMixin {
  // 与首页-毛球小屋右上角计数中的位移一致。
  static const _countingOffset = Offset(0, -1 / 18);

  late final AnimationController _rollController;
  bool _counting = false;
  bool _animationsDisabled = false;
  bool _lastTickerEnabled = false;

  @override
  void initState() {
    super.initState();
    _rollController = AnimationController(
      vsync: this,
      duration: PetMotion.pointsRoll,
    )..addStatusListener(_handleRollStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final wasDisabled = _animationsDisabled;
    final disabled = MediaQuery.disableAnimationsOf(context);
    final tickerEnabled = TickerMode.valuesOf(context).enabled;
    _animationsDisabled = disabled;
    if (disabled) {
      _rollController
        ..stop()
        ..value = 1;
      _counting = false;
    }
    if (!disabled && (wasDisabled || (tickerEnabled && !_lastTickerEnabled))) {
      _startRoll();
    }
    _lastTickerEnabled = tickerEnabled;
  }

  @override
  void didUpdateWidget(covariant PointsRollText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.balance == oldWidget.balance) return;
    if (widget.balance == null) {
      _rollController.stop();
      _counting = false;
      return;
    }
    // 首帧还没读到读数（`null` → 真值）时**直接落位**，不从 0 滚上来。
    //
    // 滚动数字表达的是「余额从 A 变动到 B」；而 `null → 1077` 不是一次变动，是
    // 「刚拿到读数」。从 0 滚上去会先念出 `0`（用户 2026-12-03 截图里的
    // 「0 → 1077」跳变），读成"余额从 0 开始"。后续真实增减（签到、充值、消费）
    // 仍走原来的滚动。
    if (oldWidget.balance == null) {
      _rollController
        ..stop()
        ..value = 1;
      _counting = false;
      return;
    }
    _startRoll();
  }

  @override
  void dispose() {
    _rollController
      ..removeStatusListener(_handleRollStatus)
      ..dispose();
    super.dispose();
  }

  void _startRoll() {
    if (_animationsDisabled || widget.balance == null) return;
    _rollController
      ..stop()
      ..value = 0;
    _counting = true;
    unawaited(_rollController.forward(from: 0));
  }

  void _handleRollStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    setState(() => _counting = false);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _rollController,
      builder: (context, child) {
        final target = widget.balance;
        final eased = Curves.easeOutCubic.transform(_rollController.value);
        final displayBalance = target == null ? 0 : (target * eased).round();
        final useWarm = widget.placeholderWarm || target != null;
        final value = target == null
            ? widget.placeholder
            : formatProfilePoints(displayBalance);
        final solidDigitColor = widget.digitColor;
        final Widget text;
        if (solidDigitColor != null) {
          text = Text(
            value,
            maxLines: 1,
            softWrap: false,
            textScaler: widget.textScaler,
            style: widget.style.copyWith(color: solidDigitColor),
          );
        } else if (useWarm) {
          text = WarmPointsText(
            value,
            maxLines: 1,
            softWrap: false,
            textScaler: widget.textScaler,
            style: widget.style,
          );
        } else {
          text = Text(
            value,
            maxLines: 1,
            softWrap: false,
            textScaler: widget.textScaler,
            style: widget.style,
          );
        }
        final align = widget.align;
        return AnimatedSlide(
          offset: _counting ? _countingOffset : Offset.zero,
          duration: PetMotion.pointsSettle,
          curve: Curves.ease,
          child: AnimatedOpacity(
            opacity: _counting ? 0.82 : 1,
            duration: PetMotion.pointsSettle,
            curve: Curves.ease,
            child: align == null
                ? text
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: align,
                    child: text,
                  ),
          ),
        );
      },
    );
  }
}
