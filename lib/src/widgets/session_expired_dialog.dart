import '../theme/pet_tokens.dart';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_miuix/miuix.dart';

import '../app/providers/app_providers.dart';
import '../auth/auth_messages.dart';
import 'pet_action_button.dart';

import '../theme/pet_typography.dart';

/// 取当前语言的登录文案目录。
///
/// 优先用调用方显式传入的目录；没传时尝试从最近的 `ProviderScope` 读取
/// （`app.dart` 在 Navigator 上弹出本弹窗，作用域一定在），**没有 ProviderScope
/// 时回落中文目录**——裸 `MaterialApp` 的测试/预览因此保持既有中文输出。
AuthMessageCatalog resolveAuthMessages(
  BuildContext context, [
  AuthMessageCatalog? override,
]) {
  if (override != null) return override;
  try {
    return ProviderScope.containerOf(
      context,
      listen: false,
    ).read(authMessagesProvider);
  } on Object {
    return const AuthMessageCatalog.chinese();
  }
}

Future<void> showSessionExpiredDialog({
  required BuildContext context,
  required VoidCallback onRelogin,
  AuthMessageCatalog? messages,
}) {
  final catalog = resolveAuthMessages(context, messages);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: catalog.sessionExpiredTitle,
    barrierColor: Colors.transparent,
    transitionDuration: Duration.zero,
    transitionBuilder: (_, _, _, child) => child,
    pageBuilder: (dialogContext, _, _) =>
        SessionExpiredDialog(onRelogin: onRelogin, messages: catalog),
  );
}

class SessionExpiredDialog extends StatefulWidget {
  const SessionExpiredDialog({
    required this.onRelogin,
    this.messages,
    super.key,
  });

  final VoidCallback onRelogin;

  /// 文案目录；为空时由 [resolveAuthMessages] 按当前语言解析（无作用域则中文）。
  final AuthMessageCatalog? messages;

  @override
  State<SessionExpiredDialog> createState() => _SessionExpiredDialogState();
}

class _SessionExpiredDialogState extends State<SessionExpiredDialog>
    with SingleTickerProviderStateMixin {
  static const _curve = Cubic(0.2, 0.8, 0.2, 1);

  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _slide;
  late final Animation<double> _scale;
  bool _animationPrepared = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: 0,
    );
    final animation = CurvedAnimation(parent: _controller, curve: _curve);
    _opacity = animation;
    _slide = Tween<double>(begin: 10, end: 0).animate(animation);
    _scale = Tween<double>(begin: 0.96, end: 1).animate(animation);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_animationPrepared) return;
    _animationPrepared = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      unawaited(_controller.forward());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final messages = resolveAuthMessages(context, widget.messages);
    return _SessionExpiredTextScaleScope(
      // 透明 Material：本弹层走 `showGeneralDialog`（`RawDialogRoute`）——它不像
      // `showDialog` 那样把调用方的 `DefaultTextStyle` 捕获进弹层，弹层又不在任何
      // Scaffold 里，于是整棵树的文字都继承 `MaterialApp` 的兜底样式（纯黄双下划线 +
      // monospace）。「重新登录」那颗主按钮就是这么带上黄线的（用户 2026-10-12）。
      // 这里补一层 Material 从主题拿 DefaultTextStyle，顺带把字体拉回工程字体。
      child: Material(
        type: MaterialType.transparency,
        child: Semantics(
          container: true,
          liveRegion: true,
          label: messages.sessionExpiredSemantic,
          child: PopScope(
            canPop: false,
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
              child: ColoredBox(
                color: const Color(0x57362B27),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      // 与其它居中确认弹窗同档的卡片宽度。
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: AnimatedBuilder(
                        animation: _controller,
                        builder: (context, child) {
                          return Opacity(
                            opacity: _opacity.value,
                            child: Transform.translate(
                              offset: Offset(0, _slide.value),
                              child: Transform.scale(
                                scale: _scale.value,
                                child: child,
                              ),
                            ),
                          );
                        },
                        child: _SessionExpiredCard(
                          onRelogin: widget.onRelogin,
                          messages: messages,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SessionExpiredTextScaleScope extends StatelessWidget {
  const _SessionExpiredTextScaleScope({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final platformTextScaler = MediaQueryData.fromView(
      View.of(context),
    ).textScaler;
    return MediaQuery(
      data: mediaQuery.copyWith(textScaler: platformTextScaler),
      child: child,
    );
  }
}

class _SessionExpiredCard extends StatelessWidget {
  const _SessionExpiredCard({required this.onRelogin, required this.messages});

  final VoidCallback onRelogin;
  final AuthMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('session-expired-dialog'),
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
      decoration: ShapeDecoration(
        color: MiuixTheme.of(context).colors.surfaceVariant,
        shape: const MiuixSquircleBorder(
          cornerRadius: MiuixDialogDefaults.cornerRadius,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            messages.sessionExpiredTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: PetColors.text,
              decoration: TextDecoration.none,
              fontSize: PetTextSize.section,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
              letterSpacing: 0,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            messages.sessionExpiredBody,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: PetColors.textSecondary,
              decoration: TextDecoration.none,
              fontSize: PetTextSize.label,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.medium,
              letterSpacing: 0,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: PetDialogActionButton(
              key: const ValueKey('session-expired-relogin'),
              label: messages.reloginLabel,
              primary: true,
              onTap: onRelogin,
              fontSize: PetTextSize.body,
              semanticLabel: messages.reloginLabel,
            ),
          ),
        ],
      ),
    );
  }
}
