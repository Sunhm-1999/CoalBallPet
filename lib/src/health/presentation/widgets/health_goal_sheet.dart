import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../theme/health_dashboard_tokens.dart';
import '../../../theme/pet_tokens.dart';
import '../../../theme/pet_typography.dart';
import '../../domain/health_goals.dart';
import '../health_messages.dart';
import 'health_common.dart';

Future<HealthGoals?> showHealthGoalSheet({
  required BuildContext context,
  required HealthGoals initial,
  required HealthGoals defaults,
  required HealthMessages messages,
}) {
  return showModalBottomSheet<HealthGoals>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PetColors.surface,
    barrierColor: PetColors.modalScrim,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(HealthDashboardSpacing.heroRadius),
      ),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (context) => _HealthGoalSheet(
      initial: initial,
      defaults: defaults,
      messages: messages,
    ),
  );
}

final class _HealthGoalSheet extends StatefulWidget {
  const _HealthGoalSheet({
    required this.initial,
    required this.defaults,
    required this.messages,
  });

  final HealthGoals initial;
  final HealthGoals defaults;
  final HealthMessages messages;

  @override
  State<_HealthGoalSheet> createState() => _HealthGoalSheetState();
}

final class _HealthGoalSheetState extends State<_HealthGoalSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _calories;
  late final TextEditingController _distance;
  late final TextEditingController _hours;

  @override
  void initState() {
    super.initState();
    _calories = TextEditingController(text: '${widget.initial.calories}');
    _distance = TextEditingController(
      text: widget.messages.goalDistanceInput(widget.initial.distanceKm),
    );
    _hours = TextEditingController(
      text: widget.messages.formatGoalHours(widget.initial.activeHours),
    );
  }

  @override
  void dispose() {
    _calories.dispose();
    _distance.dispose();
    _hours.dispose();
    super.dispose();
  }

  void _useDefaults() {
    _calories.text = '${widget.defaults.calories}';
    _distance.text = widget.messages.goalDistanceInput(
      widget.defaults.distanceKm,
    );
    _hours.text = widget.messages.formatGoalHours(widget.defaults.activeHours);
    _formKey.currentState?.validate();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final distance = double.parse(_distance.text.trim().replaceAll(',', '.'));
    final hours = double.parse(_hours.text.trim().replaceAll(',', '.'));
    Navigator.of(context).pop(
      HealthGoals(
        calories: int.parse(_calories.text.trim()),
        distanceKm: distance,
        activeHours: hours,
      ),
    );
  }

  String? _validateCalories(String? raw) {
    final value = int.tryParse((raw ?? '').trim());
    if (value == null || value < 1 || value > 100000) {
      return widget.messages.invalidCalories;
    }
    return null;
  }

  String? _validateDistance(String? raw) {
    final value = double.tryParse((raw ?? '').trim().replaceAll(',', '.'));
    if (value == null || value < 0.1 || value > 1000) {
      return widget.messages.invalidDistance;
    }
    return null;
  }

  String? _validateHours(String? raw) {
    final value = double.tryParse((raw ?? '').trim().replaceAll(',', '.'));
    if (value == null || value < 0.1 || value > 24) {
      return widget.messages.invalidHours;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.viewInsetsOf(context);
    return AnimatedPadding(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : PetMotion.fast,
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Align(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: PetColors.textTertiary.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: healthSoftTint(HealthDashboardColors.move),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.target,
                      size: 20,
                      color: HealthDashboardColors.move,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.messages.goalsTitle,
                      style: PetTypography.pageTitle,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: widget.messages.close,
                    constraints: const BoxConstraints.tightFor(
                      width: 44,
                      height: 44,
                    ),
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      LucideIcons.x,
                      size: 20,
                      color: PetColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                widget.messages.goalsSubtitle,
                style: PetTypography.body.copyWith(
                  color: PetColors.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              _GoalField(
                label: widget.messages.caloriesGoal,
                controller: _calories,
                suffix: widget.messages.kcalUnit,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                validator: _validateCalories,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              _GoalField(
                label: widget.messages.distanceGoal,
                controller: _distance,
                suffix: widget.messages.kmUnit,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                validator: _validateDistance,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              _GoalField(
                label: widget.messages.activeHoursGoal,
                controller: _hours,
                suffix: widget.messages.hourUnit,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                validator: _validateHours,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 22),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextButton(
                      onPressed: _useDefaults,
                      style: TextButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: Text(widget.messages.resetDefaults),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _save,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: Text(widget.messages.save),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _GoalField extends StatelessWidget {
  const _GoalField({
    required this.label,
    required this.controller,
    required this.suffix,
    required this.keyboardType,
    required this.inputFormatters,
    required this.validator,
    required this.textInputAction,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final String suffix;
  final TextInputType keyboardType;
  final List<TextInputFormatter> inputFormatters;
  final FormFieldValidator<String> validator;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          flex: 5,
          child: Padding(
            padding: const EdgeInsets.only(top: 15),
            child: Text(
              label,
              style: PetTypography.body.copyWith(
                fontWeight: PetTextWeight.medium,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 5,
          child: TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
            validator: validator,
            textInputAction: textInputAction,
            onFieldSubmitted: onSubmitted,
            style: PetTypography.bodyLarge.copyWith(
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: PetColors.surfaceMuted,
              suffixText: suffix,
              suffixStyle: PetTypography.caption,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              errorMaxLines: 2,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PetRadius.control),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PetRadius.control),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PetRadius.control),
                borderSide: const BorderSide(
                  color: PetColors.coral,
                  width: 1.4,
                ),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PetRadius.control),
                borderSide: const BorderSide(color: PetColors.danger),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PetRadius.control),
                borderSide: const BorderSide(
                  color: PetColors.danger,
                  width: 1.4,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
