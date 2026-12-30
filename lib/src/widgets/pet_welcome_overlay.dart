import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../first_use/first_use_messages.dart';
import '../first_use/first_use_models.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'pet_action_button.dart';
import 'pet_avatar_image.dart';
import 'pet_celebration_confetti.dart';
import 'pet_pressable.dart';

/// 极速建档成功后的「欢迎吊牌」。
///
/// 吊牌从屏幕上方落下，压暗当前页面并显示刚创建宠物的现有资料。按钮「继续完善」
/// 与「稍候完善」都交回调用方处理，本组件只负责入场与卡片内容。
class PetWelcomeOverlay extends StatefulWidget {
  const PetWelcomeOverlay({
    required this.pet,
    required this.messages,
    required this.completionSteps,
    required this.onContinue,
    required this.onLater,
    super.key,
  });

  final FirstUsePet pet;
  final FirstUseMessageCatalog messages;
  final int completionSteps;
  final VoidCallback onContinue;
  final VoidCallback onLater;

  @override
  State<PetWelcomeOverlay> createState() => _PetWelcomeOverlayState();
}

class _PetWelcomeOverlayState extends State<PetWelcomeOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _drop;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: PetMotion.feedback,
    );
    _drop = Tween<Offset>(
      begin: const Offset(0, -1.35),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Material(
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final scrim = CurvedAnimation(
                parent: _controller,
                curve: const Interval(0, 0.45, curve: Curves.easeOut),
              ).value;
              return ModalBarrier(
                dismissible: false,
                color: Color.lerp(
                  Colors.transparent,
                  PetColors.modalScrim,
                  scrim,
                ),
              );
            },
          ),
          const Positioned.fill(
            child: IgnorePointer(child: PetCelebrationConfetti()),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              const side = PetSpacing.s4;
              final top = math.max(
                media.padding.top + PetSpacing.s2,
                constraints.maxHeight * 0.06,
              );
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  side,
                  top,
                  side,
                  media.padding.bottom + PetSpacing.s5,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: SlideTransition(
                      position: _drop,
                      child: _WelcomeTag(
                        pet: widget.pet,
                        messages: widget.messages,
                        completionSteps: widget.completionSteps,
                        onContinue: widget.onContinue,
                        onLater: widget.onLater,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _WelcomeTag extends StatelessWidget {
  const _WelcomeTag({
    required this.pet,
    required this.messages,
    required this.completionSteps,
    required this.onContinue,
    required this.onLater,
  });

  final FirstUsePet pet;
  final FirstUseMessageCatalog messages;
  final int completionSteps;
  final VoidCallback onContinue;
  final VoidCallback onLater;

  String _missing(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? '-' : trimmed;
  }

  String _birthdayLabel() {
    final date = pet.birthDate;
    if (date == null) return '-';
    final local = date.toLocal();
    return '${local.year}.${local.month.toString().padLeft(2, '0')}.'
        '${local.day.toString().padLeft(2, '0')}';
  }

  String _ageLabel() {
    if (pet.ageMonths case final months?) {
      return messages.petAgeMonthsLabel(months);
    }
    if (pet.ageYears case final years?) {
      return messages.petAge(years, 0);
    }
    return '-';
  }

  String _issueDate() {
    final date = (pet.createdAt ?? DateTime.now()).toLocal();
    return '${date.year}'
        '${date.month.toString().padLeft(2, '0')}'
        '${date.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '${messages.petWelcomeHello} ${messages.petWelcomeHeadline}',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            height: 54,
            width: 120,
            child: CustomPaint(painter: _TagCordPainter()),
          ),
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Positioned(
                top: -32,
                child: Container(
                  width: 132,
                  height: 80,
                  decoration: const BoxDecoration(
                    color: PetColors.surface,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(PetRadius.cardLarge),
                    ),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(
                  PetSpacing.s5,
                  PetSpacing.s6 + PetSpacing.s2,
                  PetSpacing.s5,
                  PetSpacing.s5,
                ),
                decoration: BoxDecoration(
                  color: PetColors.surface,
                  borderRadius: BorderRadius.circular(PetRadius.cardLarge),
                  boxShadow: PetShadows.xs,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                messages.petWelcomeHello,
                                style: PetTypography.page.copyWith(
                                  fontWeight: PetTextWeight.heavy,
                                ),
                              ),
                              const SizedBox(height: PetSpacing.s1),
                              Text(
                                messages.petWelcomeHeadline,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: PetTypography.cardTitle.copyWith(
                                  fontSize: PetTextSize.bodyLarge,
                                  fontWeight: PetTextWeight.heavy,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: PetSpacing.s3),
                        _IncompleteStamp(
                          label: messages.petWelcomeIncompleteStamp,
                        ),
                      ],
                    ),
                    const SizedBox(height: PetSpacing.s4),
                    _PetSummaryCard(
                      pet: pet,
                      messages: messages,
                      ageLabel: _ageLabel(),
                      birthdayLabel: _birthdayLabel(),
                      photoValue: pet.avatarUrl?.trim().isNotEmpty == true
                          ? messages.petWelcomeUploadedValue
                          : '-',
                      sexValue: pet.sex.isKnown
                          ? pet.sex.displayLabel(messages.language)
                          : '-',
                      breedValue: _missing(pet.breed),
                      issueDateLabel: _issueDate(),
                    ),
                    const SizedBox(height: PetSpacing.s4),
                    Text(
                      messages.petWelcomeCompleteHint,
                      textAlign: TextAlign.center,
                      style: PetTypography.body.copyWith(
                        color: PetColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: PetSpacing.s3),
                    PetPrimaryActionButton(
                      label: messages.petWelcomeContinueAction(completionSteps),
                      onTap: onContinue,
                      height: PetSizes.controlLarge,
                      fontSize: PetTextSize.cardTitle,
                      radius: PetRadius.round,
                      fontWeight: PetTextWeight.heavy,
                      feedback: PetPressFeedback.none,
                    ),
                    const SizedBox(height: PetSpacing.s1),
                    _WelcomeLaterButton(
                      label: messages.petWelcomeLaterAction,
                      onTap: onLater,
                    ),
                  ],
                ),
              ),
              Positioned(
                top: -30,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: PetColors.canvas,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: PetColors.surfaceBorder,
                      width: 3,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WelcomeLaterButton extends StatelessWidget {
  const _WelcomeLaterButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.round,
        semanticLabel: label,
        feedback: PetPressFeedback.none,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: PetSizes.touchTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s5),
            child: Center(
              child: Text(
                label,
                style: PetTypography.label.copyWith(
                  color: PetColors.textSecondary,
                  fontWeight: PetTextWeight.medium,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PetSummaryCard extends StatelessWidget {
  const _PetSummaryCard({
    required this.pet,
    required this.messages,
    required this.ageLabel,
    required this.birthdayLabel,
    required this.photoValue,
    required this.sexValue,
    required this.breedValue,
    required this.issueDateLabel,
  });

  final FirstUsePet pet;
  final FirstUseMessageCatalog messages;
  final String ageLabel;
  final String birthdayLabel;
  final String photoValue;
  final String sexValue;
  final String breedValue;
  final String issueDateLabel;

  String _asset() => pet.species == PetSpecies.cat
      ? PetAssets.petTypeCatPortrait
      : PetAssets.petTypeDogPortrait;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: BoxDecoration(
        color: PetColors.surfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.control),
        border: Border.all(color: PetColors.surfaceBorder),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: PetColors.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: PetColors.surfaceBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: PetAvatarImage(
                    imageKey: ValueKey('pet-welcome-avatar-${pet.petId}'),
                    asset: _asset(),
                    networkUrl: pet.avatarUrl,
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                    decodeWidth: 144,
                  ),
                ),
              ),
              const SizedBox(width: PetSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _LabelValue(
                      label: messages.petWelcomeNameLabel,
                      value: pet.name,
                      emphasize: true,
                    ),
                    const SizedBox(height: PetSpacing.s2),
                    _LabelValue(
                      label: messages.petWelcomeAgeLabel,
                      value: ageLabel,
                      inline: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: PetSpacing.s3),
          _Pair(
            first: _LabelValue(
              label: messages.petWelcomePhotoLabel,
              value: photoValue,
            ),
            second: _LabelValue(
              label: messages.petWelcomeSexLabel,
              value: sexValue,
            ),
          ),
          const SizedBox(height: PetSpacing.s2),
          _Pair(
            first: _LabelValue(
              label: messages.petWelcomeBreedLabel,
              value: breedValue,
            ),
            second: _LabelValue(
              label: messages.petWelcomeBirthdayLabel,
              value: birthdayLabel,
            ),
          ),
          const SizedBox(height: PetSpacing.s3),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${messages.petWelcomeIssueDateLabel} $issueDateLabel',
                  maxLines: 2,
                  style: PetTypography.micro.copyWith(
                    color: PetColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: PetSpacing.s2),
              const ExcludeSemantics(
                child: SizedBox(
                  width: 72,
                  height: 22,
                  child: CustomPaint(painter: _BarcodePainter()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pair extends StatelessWidget {
  const _Pair({required this.first, required this.second});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        const SizedBox(width: PetSpacing.s3),
        Expanded(child: second),
      ],
    );
  }
}

class _LabelValue extends StatelessWidget {
  const _LabelValue({
    required this.label,
    required this.value,
    this.emphasize = false,
    this.inline = false,
  });

  final String label;
  final String value;
  final bool emphasize;
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final labelWidget = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: PetTypography.caption.copyWith(color: PetColors.textSecondary),
    );
    final valueStyle = emphasize
        ? PetTypography.section.copyWith(fontWeight: PetTextWeight.heavy)
        : PetTypography.body.copyWith(
            color: value == '-' ? PetColors.textTertiary : PetColors.text,
            fontWeight: PetTextWeight.medium,
          );
    if (inline) {
      return Row(
        children: [
          labelWidget,
          const SizedBox(width: PetSpacing.s1),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: valueStyle,
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        labelWidget,
        const SizedBox(height: PetSpacing.s1),
        Text(
          value,
          maxLines: emphasize ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          style: valueStyle,
        ),
      ],
    );
  }
}

class _IncompleteStamp extends StatelessWidget {
  const _IncompleteStamp({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.14,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: PetSpacing.s2,
          vertical: PetSpacing.s1,
        ),
        decoration: BoxDecoration(
          border: Border.all(color: PetColors.danger, width: 1.5),
          borderRadius: BorderRadius.circular(PetRadius.xs),
        ),
        child: Text(
          label,
          style: PetTypography.caption.copyWith(
            color: PetColors.danger,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ),
    );
  }
}

class _TagCordPainter extends CustomPainter {
  const _TagCordPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.width / 2;
    final paint = Paint()
      ..color = PetColors.honey
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(center, 0)
      ..cubicTo(
        center - 25,
        size.height * 0.19,
        center - 25,
        size.height * 0.56,
        center,
        size.height,
      )
      ..cubicTo(
        center + 25,
        size.height * 0.56,
        center + 25,
        size.height * 0.19,
        center,
        0,
      );
    canvas.drawPath(path, paint);
    canvas.drawCircle(
      Offset(center, size.height - 4),
      4,
      Paint()..color = PetColors.honey,
    );
  }

  @override
  bool shouldRepaint(covariant _TagCordPainter oldDelegate) => false;
}

class _BarcodePainter extends CustomPainter {
  const _BarcodePainter();

  static const _pattern = <int>[
    2,
    1,
    2,
    3,
    1,
    1,
    2,
    2,
    1,
    3,
    2,
    1,
    1,
    2,
    2,
    1,
    3,
    1,
    2,
    1,
    1,
    2,
    3,
    1,
    2,
    1,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / _pattern.fold<int>(0, (sum, n) => sum + n);
    final paint = Paint()..color = PetColors.textSecondary;
    var x = 0.0;
    for (var i = 0; i < _pattern.length; i++) {
      final width = _pattern[i] * unit;
      if (i.isEven) {
        canvas.drawRect(Rect.fromLTWH(x, 0, width, size.height), paint);
      }
      x += width;
    }
  }

  @override
  bool shouldRepaint(covariant _BarcodePainter oldDelegate) => false;
}
