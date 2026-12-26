import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'dart:async';

enum AuthTransitionKind { pet, bubble, field }

class AuthTransitionEffect extends StatelessWidget {
  const AuthTransitionEffect({
    required this.animation,
    required this.kind,
    required this.child,
    this.index = 0,
    super.key,
  });

  static const _timelineMs = 1500.0;
  static const _ease = Cubic(0.2, 0.8, 0.2, 1);

  final Animation<double> animation;
  final AuthTransitionKind kind;
  final int index;
  final Widget child;

  double _sample(double progress, List<(double, double)> frames) {
    if (progress <= frames.first.$1) return frames.first.$2;
    for (var i = 1; i < frames.length; i += 1) {
      final start = frames[i - 1];
      final end = frames[i];
      if (progress > end.$1) continue;
      final span = end.$1 - start.$1;
      final local = span <= 0 ? 1.0 : (progress - start.$1) / span;
      return ui.lerpDouble(start.$2, end.$2, _ease.transform(local))!;
    }
    return frames.last.$2;
  }

  @override
  Widget build(BuildContext context) {
    final delayMs = switch (kind) {
      AuthTransitionKind.pet => 0.0,
      AuthTransitionKind.bubble => 420.0,
      AuthTransitionKind.field => 740.0 + index * 40.0,
    };
    final durationMs = switch (kind) {
      AuthTransitionKind.pet => 460.0,
      AuthTransitionKind.bubble => 500.0,
      AuthTransitionKind.field => 360.0,
    };
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final elapsed = animation.value * _timelineMs;
        final local = ((elapsed - delayMs) / durationMs).clamp(0.0, 1.0);
        final eased = _ease.transform(local);
        final double opacity;
        final double translateX;
        final double translateY;
        final double scaleX;
        final double scaleY;
        switch (kind) {
          case AuthTransitionKind.pet:
            opacity = _sample(local, const [(0, 0), (0.56, 1), (1, 1)]);
            translateX = 0;
            translateY = _sample(local, const [
              (0, 18),
              (0.56, -2),
              (0.78, 1),
              (1, 0),
            ]);
            scaleX = _sample(local, const [
              (0, 0.78),
              (0.56, 1.08),
              (0.78, 0.97),
              (1, 1),
            ]);
            scaleY = scaleX;
          case AuthTransitionKind.bubble:
            opacity = _sample(local, const [(0, 0), (0.54, 1), (1, 1)]);
            translateX = _sample(local, const [
              (0, -14),
              (0.54, 3),
              (0.76, -1),
              (1, 0),
            ]);
            translateY = 0;
            scaleX = _sample(local, const [
              (0, 0.76),
              (0.54, 1.05),
              (0.76, 0.98),
              (1, 1),
            ]);
            scaleY = _sample(local, const [
              (0, 0.84),
              (0.54, 1.04),
              (0.76, 0.99),
              (1, 1),
            ]);
          case AuthTransitionKind.field:
            opacity = eased;
            translateX = 0;
            translateY = _sample(local, const [(0, 10), (0.7, -1), (1, 0)]);
            scaleX = 1;
            scaleY = 1;
        }
        return Opacity(
          key: ValueKey('auth-transition-${kind.name}-$index'),
          opacity: opacity,
          alwaysIncludeSemantics: true,
          child: Transform.translate(
            offset: Offset(translateX, translateY),
            child: Transform.scale(
              scaleX: scaleX,
              scaleY: scaleY,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

class AuthMotionScope extends InheritedWidget {
  const AuthMotionScope({
    required this.animation,
    required this.errorPulse,
    required this.submitIndex,
    required this.termsIndex,
    required super.child,
    super.key,
  });

  final Animation<double> animation;
  final int errorPulse;
  final int submitIndex;
  final int? termsIndex;

  static AuthMotionScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AuthMotionScope>();
  }

  static Widget wrap(BuildContext context, int? index, Widget child) {
    if (index == null) return child;
    final scope = maybeOf(context);
    if (scope == null) return child;
    return AuthTransitionEffect(
      animation: scope.animation,
      kind: AuthTransitionKind.field,
      index: index,
      child: child,
    );
  }

  @override
  bool updateShouldNotify(AuthMotionScope oldWidget) {
    return animation != oldWidget.animation ||
        errorPulse != oldWidget.errorPulse ||
        submitIndex != oldWidget.submitIndex ||
        termsIndex != oldWidget.termsIndex;
  }
}

class AuthErrorPulse extends StatefulWidget {
  const AuthErrorPulse({
    required this.token,
    required this.enabled,
    required this.horizontalShift,
    required this.child,
    super.key,
  });

  final int token;
  final bool enabled;
  final double horizontalShift;
  final Widget child;

  @override
  State<AuthErrorPulse> createState() => AuthErrorPulseState();
}

class AuthErrorPulseState extends State<AuthErrorPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
      value: 1,
    );
  }

  @override
  void didUpdateWidget(covariant AuthErrorPulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.token == oldWidget.token) return;
    if (!widget.enabled || MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      return;
    }
    unawaited(_controller.forward(from: 0));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _offset(double progress) {
    const frames = <(double, double)>[
      (0, 0),
      (0.25, -1),
      (0.5, 0.8),
      (0.75, -0.4),
      (1, 0),
    ];
    if (progress <= frames.first.$1) {
      return frames.first.$2 * widget.horizontalShift;
    }
    for (var i = 1; i < frames.length; i += 1) {
      final start = frames[i - 1];
      final end = frames[i];
      if (progress > end.$1) continue;
      final local = (progress - start.$1) / (end.$1 - start.$1);
      return ui.lerpDouble(start.$2, end.$2, Curves.ease.transform(local))! *
          widget.horizontalShift;
    }
    return frames.last.$2 * widget.horizontalShift;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(_offset(_controller.value), 0),
          child: child,
        );
      },
    );
  }
}
