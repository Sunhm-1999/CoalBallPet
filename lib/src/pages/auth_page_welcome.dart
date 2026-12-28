import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../auth/auth_messages.dart';
import '../auth/auth_models.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';

/// 登录欢迎页，以及表单页头（返回键 + 标题 + 副标题）。
///
/// 2026-12-24 对齐 `furball_home_v2` 的登录页结构：宠物拼贴 → Hello 大字 →
/// 欢迎标题 / 说明 → 底部主行动；表单页则是返回键 + 18 号标题 + 14 号说明 →
/// 白底圆角输入框 + 单一主按钮 + 协议行。v2 的嫩黄绿全部换成本 App 的蓝色。
class AuthWelcomeView extends StatelessWidget {
  const AuthWelcomeView({
    required this.safeTop,
    required this.safeBottom,
    required this.scale,
    required this.authMode,
    required this.authTransition,
    required this.onLogin,
    required this.onBack,
    required this.entryAnimation,
    this.identityType = AuthIdentityType.phone,
    this.messages = const AuthMessageCatalog.chinese(),
    super.key,
  });

  final double safeTop;
  final double safeBottom;
  final double scale;
  final bool authMode;
  final Animation<double> authTransition;
  final VoidCallback onLogin;
  final VoidCallback onBack;
  final Animation<double> entryAnimation;
  final AuthIdentityType identityType;
  final AuthMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    if (authMode) {
      return AuthWelcomeHeader(
        safeTop: safeTop,
        scale: scale,
        transition: authTransition,
        identityType: identityType,
        onBack: onBack,
        messages: messages,
      );
    }

    return LayoutBuilder(
      key: const ValueKey('welcome-view'),
      builder: (BuildContext context, BoxConstraints constraints) {
        final double collageSize = math.min(
          AuthCleanStyle.welcomeCollageSize,
          constraints.maxWidth * AuthCleanStyle.welcomeCollageWidthFactor,
        );
        final double minHeight = math.max(
          0.0,
          constraints.maxHeight - safeTop - safeBottom,
        );
        return SingleChildScrollView(
          padding: EdgeInsets.only(top: safeTop, bottom: safeBottom),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: IntrinsicHeight(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AuthCleanStyle.pagePadding,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: AuthCleanStyle.welcomeTopGap),
                    Center(
                      child: SizedBox(
                        width: collageSize,
                        height:
                            collageSize /
                            AuthCleanStyle.welcomeCollageAspectRatio,
                        child: Image.asset(
                          'assets/pet_app/auth-welcome-collage.png',
                          fit: BoxFit.contain,
                          semanticLabel: messages.brandName,
                        ),
                      ),
                    ),
                    const SizedBox(height: AuthCleanStyle.welcomeCollageGap),
                    const FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Hello',
                        style: TextStyle(
                          color: PetColors.coral,
                          fontSize: AuthCleanStyle.welcomeHelloSize,
                          height: 1,
                          fontWeight: AuthCleanStyle.welcomeHelloWeight,
                          letterSpacing:
                              AuthCleanStyle.welcomeHelloLetterSpacing,
                          fontFamily: PetFonts.sans,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      messages.authWelcomeTitle,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: AuthCleanStyle.welcomeTitleSize,
                        height: AuthCleanStyle.welcomeTitleHeight,
                        fontWeight: PetTextWeight.heavy,
                        letterSpacing: AuthCleanStyle.welcomeTitleLetterSpacing,
                        fontFamily: PetFonts.sans,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      messages.authWelcomeSummary,
                      style: const TextStyle(
                        color: PetColors.textSecondary,
                        fontSize: AuthCleanStyle.welcomeSummarySize,
                        height: 1.5,
                        fontWeight: PetTextWeight.regular,
                        fontFamily: PetFonts.sans,
                      ),
                    ),
                    const Spacer(flex: 3),
                    const SizedBox(height: 24),
                    WelcomeAction(
                      key: const ValueKey('welcome-login-action'),
                      label: messages.signInLabel,
                      primary: true,
                      onTap: onLogin,
                    ),
                    const Spacer(flex: 1),
                    const SizedBox(height: AuthCleanStyle.welcomeBottomGap),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// v2 欢迎页底部的同款大按钮：56dp 高、登录流程统一圆角、纯色无阴影。
class WelcomeAction extends StatelessWidget {
  const WelcomeAction({
    required this.label,
    required this.primary,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AuthCleanStyle.welcomeActionHeight,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: primary ? PetColors.coral : PetColors.text,
          foregroundColor: PetColors.onCoral,
          elevation: 0,
          minimumSize: const Size.fromHeight(
            AuthCleanStyle.welcomeActionHeight,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          textStyle: const TextStyle(
            fontSize: AuthCleanStyle.actionLabelSize,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.bold,
            fontFamily: PetFonts.sans,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AuthCleanStyle.actionRadius),
          ),
        ),
        child: Text(label),
      ),
    );
  }
}

/// 登录页头（2026-12-25 对齐 QQ）：48dp 顶栏动作区 + 24dp 居中标题 +
/// 16dp 居中说明。
class AuthWelcomeHeader extends StatelessWidget {
  const AuthWelcomeHeader({
    required this.safeTop,
    required this.scale,
    required this.transition,
    this.identityType = AuthIdentityType.phone,
    required this.onBack,
    this.messages = const AuthMessageCatalog.chinese(),
    super.key,
  });

  final double safeTop;
  final double scale;
  final Animation<double> transition;
  final AuthIdentityType identityType;
  final VoidCallback onBack;
  final AuthMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: const ValueKey('auth-welcome-view'),
      children: [
        Positioned(
          left: AuthCleanStyle.backLeft,
          top: safeTop,
          child: SizedBox(
            width: AuthCleanStyle.backTarget,
            height: AuthCleanStyle.topActionHeight,
            child: IconButton(
              key: const ValueKey('auth-back-button'),
              padding: EdgeInsets.zero,
              // 对齐 QQ 的返回箭头：32dp 图标贴顶，再向上抬 5dp；48dp 热区
              // 仍全部位于安全区之下，视觉大小和中心都与 QQ 一致。
              alignment: Alignment.topLeft,
              tooltip: messages.backToAuthHomeSemantic,
              onPressed: onBack,
              style: IconButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    AuthCleanStyle.controlRadius,
                  ),
                ),
              ),
              icon: Transform.translate(
                offset: const Offset(0, -AuthCleanStyle.backLift),
                child: const Icon(
                  LucideIcons.chevronLeft,
                  size: AuthCleanStyle.iconSize,
                  color: PetColors.text,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: AuthCleanStyle.pagePadding,
          right: AuthCleanStyle.pagePadding,
          top: safeTop + AuthCleanStyle.headerTop,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                messages.loginHeaderTitleFor(identityType),
                key: const ValueKey('auth-login-header-title'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: AuthCleanStyle.headerTitleSize,
                  height: 1.2,
                  fontWeight: PetTextWeight.bold,
                  letterSpacing: 0,
                  fontFamily: PetFonts.sans,
                ),
              ),
              const SizedBox(height: AuthCleanStyle.headerTitleGap),
              Text(
                messages.loginAutoRegisterHintFor(identityType),
                key: const ValueKey('auth-login-header-hint'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: AuthCleanStyle.headerSubtitleSize,
                  height: 1.4,
                  fontWeight: PetTextWeight.regular,
                  fontFamily: PetFonts.sans,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 从表单返回欢迎页时的轻量过渡：淡入 + 上移 12dp，不再缩放 / 模糊。
class WelcomeReturnEffect extends StatelessWidget {
  const WelcomeReturnEffect({
    required this.animation,
    required this.child,
    super.key,
  });

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final double progress = Curves.easeOutCubic.transform(animation.value);
        return Opacity(
          opacity: progress,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - progress)),
            child: child,
          ),
        );
      },
    );
  }
}
