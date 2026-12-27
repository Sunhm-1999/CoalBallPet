import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/pet_press_feedback_tokens.dart';
import '../theme/pet_tokens.dart';

/// 按压反馈强度。
enum PetPressFeedback {
  /// 无按压视觉反馈：卡面固定不动，仅保留点击与语义，用于不希望出现
  /// 按压缩放/下沉的整卡（如自动炫光会员卡）。
  none,

  /// 轻反馈：轻微缩小 + 下沉，保持既有交互语义。
  subtle,

  /// 强反馈：按下轻微放大、松开回弹，适合商品卡等大面积卡片。
  strong,

  /// 按下缩小回弹：按下缩到 [PetPressFeedbackSpec.scale]（90ms ease-out），
  /// 松手用 [PetPressFeedbackSpec.releaseCurve]（320ms）弹回；减少动态时不缩放，
  /// 按下改为整体变暗。
  pressBounce,

  /// 果冻反馈：按下把整块**压扁**（纵向压缩的同时横向鼓出，非等比），松开弹回时
  /// 反向过冲、再振荡两下收回——像一块软糖被指尖按下去又弹起来。
  ///
  /// 与 [subtle] / [strong] 的区别就在「等比 vs 非等比」：那两档是整块一起放大 / 缩小，
  /// 读起来是「按钮被推远 / 拉近」；果冻的关键是**体积感**——一压一鼓、松手弹过头。
  ///
  /// 用户口径 2026-10-15：「登录注册主页的登录、注册按钮效果不够好呀，只是放大、
  /// 缩小效果，一定要跟果冻一样的效果」。
  jelly,
}

class PetPressable extends StatefulWidget {
  const PetPressable({
    required this.child,
    this.onTap,
    this.onLongPress,
    this.borderRadius = PetRadius.control,
    this.semanticLabel,
    this.feedback = PetPressFeedback.subtle,
    this.clip = true,
    this.enabled = true,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;

  /// 长按回调（可选）：与 [onTap] 走同一个触控区与按压反馈。
  ///
  /// 用于"点一下是选中、按住是另一个动作"的格子（如装扮模式里长按收起一件绿植）。
  /// 不传＝保持既有行为，老调用方一个字段都没变。
  final VoidCallback? onLongPress;

  final double borderRadius;
  final String? semanticLabel;

  /// 是否可点：`false` 时**不响应点击、也不做按压反馈**，并在无障碍语义上标成
  /// 「不可用」（动作弹层里「这个品种还没交付这支素材」的那些格子用它）。
  ///
  /// 默认 `true`＝保持既有行为；开着的那些控件语义树一个字段都没变（只有 `false`
  /// 才显式写 `enabled: false`，见 [build]）。
  final bool enabled;

  /// 按压反馈强度，默认 [PetPressFeedback.subtle] 保持既有行为。
  final PetPressFeedback feedback;

  /// 是否用 [borderRadius] 裁剪内容。
  /// 卡片自带阴影或需要完整绘制时置为 false，避免阴影被裁掉。
  final bool clip;

  @override
  State<PetPressable> createState() => _PetPressableState();
}

class _PetPressableState extends State<PetPressable>
    with TickerProviderStateMixin {
  static const _strongPressScale = 1.03;
  static const _strongBouncePeak = 1.02;

  /// 减少动态时把整枚按钮的亮度压到 [PetPressFeedbackSpec.dimBrightness]。
  static const _pressDimMatrix = <double>[
    PetPressFeedbackSpec.dimBrightness,
    0,
    0,
    0,
    0,
    0,
    PetPressFeedbackSpec.dimBrightness,
    0,
    0,
    0,
    0,
    0,
    PetPressFeedbackSpec.dimBrightness,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];

  /// 果冻按压：压到最扁时的纵向压缩（14.5%），横向同时鼓出 [_jellyPressStretch]。
  ///
  /// 两个方向一压一鼓（而不是等比缩小）才有「软糖被按住」的体积感。幅度取 14.5% / 8.2%：
  /// 2026-11-19 用户口径（逐字）：「感觉登录、注册欢迎页底部的两个登录、注册按钮，
  /// 不够Q弹，就是弹的时候，高度不够高，宽度不够窄」——按压与松手回弹共用这一组
  /// 幅度，旧值 12% / 7% 配旧过冲 -0.70，松手只弹高约 8%、收窄约 5%，读成"轻轻沉了
  /// 一下"；现在 14.5% / 8.2% 配 -0.82，松手纵向拉长约 12%、横向收窄约 6.7%
  /// （66dp 主面高约 +7.9dp、350dp 宽约 -23.5dp），与自动呼吸弹跳那一档
  /// （12% / 5.4%）对齐，两种"弹"的手感才是一套。
  ///
  /// 同日用户「稍微降低一丢丢」：第一版给到 16% / 9% 配 -0.88（拉高约 14%）略冲，
  /// 整体收一档到现在这组。
  static const _jellyPressSquash = 0.145;
  static const _jellyPressStretch = 0.082;

  bool _pressed = false;
  late final AnimationController _strongController;
  late final Animation<double> _strongScale;

  /// 果冻那条时间轴：按住与松手都用它 `0 → 1` 走完一条（时长在按下 / 回弹之间切换，
  /// 见 [_setPressed]）。
  late final AnimationController _jellyController;

  /// 按住那条形变曲线：从 `from`（按住那一刻屏幕上的压扁量）压到最扁 `1`。
  ///
  /// 起点逐次重建的原因与 [_jellyReleaseFor] 相同——上一次回弹还没收完就又按下去时，
  /// 从当前形变接着往下压，而不是先跳回原状。
  late Animation<double> _jellyPress;

  /// 松开时**衰减振荡**的压扁量曲线：`1` = 最扁、`0` = 原状、**负值** = 反向弹高
  /// （纵向拉长 + 横向收窄）。
  ///
  /// 四段就是「弹起 → 回摔 → 再弹一点 → 停」：
  /// `起点 → -0.82`（快速弹过头，easeOutCubic）→ `0.26`（回摔，easeInOutSine）→
  /// `-0.10`（余震，easeInOutSine）→ `0`（归位，easeOut）。
  ///
  /// 为什么不用现成的 `Curves.elasticOut` / `Curves.easeOutBack`：它们的过冲峰值只有
  /// 1.25 倍上下，落到压扁量上不过 -0.25，按 14.5% 换算只有约 3.6% 的反向形变——看不出
  /// 「弹了一下」；这里显式给到 -0.82，反向弹高约 12%、收窄约 6.7%，果冻感才立得住。
  ///
  /// 起点在每次松手时按 [_jellyReleaseFor] 重建，见那里的说明。
  late Animation<double> _jellyRelease;

  /// 「按下缩小回弹」的按压量：0 = 原状，1 = 缩到
  /// [PetPressFeedbackSpec.scale]；松手缓动会短暂越过 0（略大于 1 倍）再归位。
  late final AnimationController _pressController;

  /// 当前系统是否开启「减少动态」，随 [didChangeDependencies] 同步。
  bool _reduceMotion = false;

  Animation<double> _jellyPressFor(double from) => Tween(
    begin: from,
    end: 1.0,
  ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(_jellyController);

  /// 按 [from]（松手那一刻的压扁量）为起点重建回弹序列。
  ///
  /// 为什么不写死在 `initState`：轻点（按住不足 120ms）时压扁还没走到 1，若从写死的
  /// `1` 起播，会先「啪」地跳到最扁再弹回；从当前值起播，短按与长按看到的都是
  /// 「接着压下去的那点余量 + 弹回」，手感连续。
  Animation<double> _jellyReleaseFor(double from) => TweenSequence<double>([
    // 段权重按 28 / 27 / 23 / 22 分配 520ms：前半段（≈285ms）收掉主要弹跳，
    // 后半段留给两下余震，整体读起来是「弹一下、抖两下、停住」。
    TweenSequenceItem(
      tween: Tween(
        begin: from,
        end: -0.82,
      ).chain(CurveTween(curve: Curves.easeOutCubic)),
      weight: 28,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: -0.82,
        end: 0.26,
      ).chain(CurveTween(curve: Curves.easeInOutSine)),
      weight: 27,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 0.26,
        end: -0.10,
      ).chain(CurveTween(curve: Curves.easeInOutSine)),
      weight: 23,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: -0.10,
        end: 0.0,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 22,
    ),
  ]).animate(_jellyController);

  @override
  void initState() {
    super.initState();
    _strongController = AnimationController(
      vsync: this,
      duration: PetMotion.normal,
    );
    _strongScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: _strongPressScale,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: _strongBouncePeak,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: _strongBouncePeak,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
    ]).animate(_strongController);
    _jellyController = AnimationController(
      vsync: this,
      duration: PetMotion.feedback,
    );
    _jellyPress = _jellyPressFor(1);
    _jellyRelease = _jellyReleaseFor(1);
    _pressController = AnimationController.unbounded(vsync: this, value: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _resetPressScale();
    } else if (_reduceMotion &&
        _pressed &&
        widget.feedback == PetPressFeedback.pressBounce) {
      _animatePressIn();
    }
    _reduceMotion = reduceMotion;
  }

  @override
  void didUpdateWidget(covariant PetPressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 按住期间按钮被外部切成 loading / 禁用时，原始指针的抬手事件不会再回到
    // 已替换的手势树；这里补一次松手，避免停在按下的缩放状态。
    if (_pressed && (!widget.enabled || widget.onTap == null)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_pressed) return;
        if (widget.enabled && widget.onTap != null) return;
        _setPressed(false);
      });
    }
  }

  @override
  void dispose() {
    _strongController.dispose();
    _jellyController.dispose();
    _pressController.dispose();
    super.dispose();
  }

  void _resetPressScale() {
    if (!_pressController.isAnimating && _pressController.value == 0) return;
    _pressController.stop();
    _pressController.value = 0;
  }

  void _animatePressIn() {
    _pressController.stop();
    unawaited(
      _pressController.animateTo(
        1,
        duration: PetPressFeedbackSpec.pressDuration,
        curve: Curves.easeOut,
      ),
    );
  }

  void _animatePressOut() {
    _pressController.stop();
    unawaited(
      _pressController.animateTo(
        0,
        duration: PetPressFeedbackSpec.releaseDuration,
        curve: PetPressFeedbackSpec.releaseCurve,
      ),
    );
  }

  void _setPressed(bool value, {bool bounceOnRelease = true}) {
    if (_pressed == value) return;
    if (value && (!widget.enabled || widget.onTap == null)) return;
    if (widget.feedback == PetPressFeedback.none) return;
    // 果冻要「接着屏幕上的形变继续」：先记下此刻的压扁量，再翻 `_pressed`
    //（[_jellySquashValue] 按 `_pressed` 分支，翻过之后读到的就是另一条曲线了）。
    final jellyFrom = widget.feedback == PetPressFeedback.jelly
        ? _jellySquashValue()
        : 0.0;
    setState(() => _pressed = value);
    if (widget.feedback == PetPressFeedback.pressBounce) {
      if (_reduceMotion || !bounceOnRelease) {
        _resetPressScale();
      } else if (value) {
        _animatePressIn();
      } else {
        _animatePressOut();
      }
      return;
    }
    if (widget.feedback == PetPressFeedback.jelly) {
      if (value) {
        // 按下去要「立刻」扁：按压段 120ms（[PetMotion.fast]），比 `strong` 的 220ms
        // 短一档——果冻是被指尖压住的即时形变，慢下来就读成缩放。
        _jellyController.stop();
        if (MediaQuery.disableAnimationsOf(context)) {
          _jellyController.value = 1;
        } else {
          _jellyController.duration = PetMotion.fast;
          _jellyPress = _jellyPressFor(jellyFrom);
          unawaited(_jellyController.forward(from: 0));
        }
      } else if (bounceOnRelease && !MediaQuery.disableAnimationsOf(context)) {
        // 回弹段 520ms（[PetMotion.feedback]）：弹过头 + 两下余震要放得下。
        _jellyController.duration = PetMotion.feedback;
        _jellyRelease = _jellyReleaseFor(jellyFrom);
        unawaited(_jellyController.forward(from: 0));
      } else {
        // 滑动取消 / 系统「减弱动态效果」：不弹，直接回原状。
        _jellyController.stop();
        _jellyController.value = 0;
      }
      return;
    }
    if (widget.feedback != PetPressFeedback.strong) return;
    if (value) {
      _strongController.stop();
      _strongController.value = 0;
    } else if (bounceOnRelease && !MediaQuery.disableAnimationsOf(context)) {
      unawaited(_strongController.forward(from: 0));
    }
  }

  double _strongScaleValue() {
    if (_pressed) return _strongPressScale;
    if (_strongController.isAnimating) return _strongScale.value;
    return 1;
  }

  /// 当前压扁量：按住时取按压曲线 [_jellyPress]（从按住那一刻的形变压到最扁 1），
  /// 松开后取衰减振荡曲线 [_jellyRelease]（可过冲到负值 = 反向弹高），静止时为 0。
  double _jellySquashValue() {
    if (_pressed) return _jellyPress.value;
    if (_jellyController.isAnimating) return _jellyRelease.value;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    // 先按圆角裁好内容，再套按压变换（顺序不能反）。
    //
    // 反过来「先变换再裁」时，按下那一下的位移/缩放有一部分落在裁剪框之外：
    // `subtle` 会往下滑 4.5% 高度，带描边的控件底边就会被裁掉一条（出生日期这类
    // 输入框按下时底线整条不见，就是这个原因）。裁剪放在变换里面，按下时整块
    // ——含描边、阴影、圆角——一起动，动画参数一点没变。
    final Widget base = widget.clip
        ? ClipRRect(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            child: widget.child,
          )
        : widget.child;

    final Widget content;
    if (widget.feedback == PetPressFeedback.strong) {
      content = AnimatedBuilder(
        animation: _strongController,
        builder: (context, child) {
          return Transform.scale(scale: _strongScaleValue(), child: child);
        },
        child: base,
      );
    } else if (widget.feedback == PetPressFeedback.pressBounce) {
      content = AnimatedBuilder(
        animation: _pressController,
        builder: (context, child) {
          Widget result = child!;
          if (reduceMotion) {
            if (_pressed) {
              result = ColorFiltered(
                colorFilter: const ColorFilter.matrix(_pressDimMatrix),
                child: result,
              );
            }
          } else {
            result = Transform.scale(
              scale:
                  1 - _pressController.value * (1 - PetPressFeedbackSpec.scale),
              child: result,
            );
          }
          return result;
        },
        child: base,
      );
    } else if (widget.feedback == PetPressFeedback.jelly) {
      content = AnimatedBuilder(
        animation: _jellyController,
        builder: (context, child) {
          final squash = _jellySquashValue();
          // 一压一鼓：纵向压扁多少，横向就鼓出多少（等比缩放读不出「软」）；
          // 松开的过冲段 `squash` 为负，两个方向自动反过来（弹高 + 收窄）。
          //
          // 缩放中心必须显式给 `center`：`Transform` 不给 `alignment` 时以左上角为
          // 原点，按钮会朝右下「缩水」。命中区域跟着一起变（`transformHitTests`
          // 默认开），按住后手指即使滑到边缘也仍算在这一枚按钮上。
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.diagonal3Values(
              1 + _jellyPressStretch * squash,
              1 - _jellyPressSquash * squash,
              1,
            ),
            child: child,
          );
        },
        child: base,
      );
    } else if (widget.feedback == PetPressFeedback.none) {
      content = base;
    } else {
      content = AnimatedScale(
        scale: _pressed ? 0.985 : 1,
        duration: reduceMotion ? Duration.zero : PetMotion.instant,
        curve: Curves.easeOut,
        child: AnimatedSlide(
          offset: _pressed ? const Offset(0, 0.045) : Offset.zero,
          duration: reduceMotion ? Duration.zero : PetMotion.instant,
          curve: Curves.easeOut,
          child: base,
        ),
      );
    }

    final semantics = Semantics(
      button: true,
      // 只在禁用时显式标注：可用状态不写这个字段，既有控件的语义树因此一个标志
      // 都没多（`_setPressed` 里 `onTap == null` 已经拦住按压反馈，这里再把
      // onTap 摘掉，禁用的格子连 hit 回执都不产生）。
      enabled: widget.enabled ? null : false,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false, bounceOnRelease: false),
        onTapUp: (_) => _setPressed(false),
        onTap: widget.enabled ? widget.onTap : null,
        onLongPress: widget.enabled ? widget.onLongPress : null,
        child: Focus(child: content),
      ),
    );
    // 滚动容器里的点击识别要等手势竞技场（约 100ms）才回调 onTapDown；这档效果
    // 改由原始指针事件在按下瞬间缩一下，抬手 / 取消仍交给上面的手势识别收尾。
    if (widget.feedback != PetPressFeedback.pressBounce ||
        !widget.enabled ||
        widget.onTap == null) {
      return semantics;
    }
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false, bounceOnRelease: false),
      child: semantics,
    );
  }
}
